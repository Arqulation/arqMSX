/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#include "msx.h"

#include <string.h>

// The machine running, for the chips' buses
static struct Msx* msx;

static const char stateMagic[8] = { 'A', 'R', 'Q', 'M', 'S', 'X', '0', '1' };

// The TMS9918A's colours, as arqMOS and arqGEN have them: Texas Instruments' table of each one's luminance
// and colour difference voltages, turned to RGB
const uint32_t msxColors[16] = {
	0x000000, 0x000000, 0x21c842, 0x5edc78, 0x5455ed, 0x7d76fc, 0xd4524d, 0x42ebf5,
	0xfc5554, 0xff7978, 0xd4c154, 0xe6ce80, 0x21b03b, 0xc95bba, 0xcccccc, 0xffffff,
};

double msxFps(bool pal) {
	return MSX_CRYSTAL / (MSX_LINE * (pal ? TMS9918_LINES_PAL : TMS9918_LINES_NTSC));
}

double msxSoundHz(void) {
	return MSX_CRYSTAL / (MSX_PSG_STEP * MSX_SAMPLE_STEPS);
}

static int32_t frameClocks(const struct Msx* o) {
	return MSX_LINE * (o->pal ? TMS9918_LINES_PAL : TMS9918_LINES_NTSC);
}

// --- The video

static void vdpSync(struct Msx* o);

static int32_t vdpRow(const struct Msx* o, uint32_t y) {
	int32_t const lines = o->pal ? TMS9918_LINES_PAL : TMS9918_LINES_NTSC;
	int32_t row = (int32_t) y + MSX_BORDER;
	if (row >= lines) {
		row -= lines;
	}
	return (row < MSX_HEIGHT ? row : MSX_HEIGHT) * MSX_WIDTH;
}

#define TMS9918_NAME(x) msxVdp##x
#define TMS9918_BUS struct Msx
#define TMS9918_STATE(o) ((o)->m.vdp)
#define TMS9918_DOT uint8_t
#define TMS9918_PICTURE(o) ((o)->picture)
#define TMS9918_ROW(o, y) vdpRow(o, y)
#define TMS9918_IRQ(o, level) ((o)->m.irq = (level))
#define TMS9918_FRAME(o) ((void) (o))
#define TMS9918_SYNC(o) vdpSync(o)
#include "tms9918.inc"

static void vdpRunTo(struct Msx* o, int32_t clock) {
	struct MsxMachine* const m = &o->m;
	while (m->vdpClock < clock) {
		m->vdpClock += (int32_t) msxVdpStep(o);
	}
}

static void vdpSync(struct Msx* o) {
	vdpRunTo(o, o->m.clock);
}

// --- The sound

// The joysticks' lines, which the PSG's port B chooses between and drives: a joystick's common line is the
// port's pin 8, so it answers only with that low, and pins 6 and 7 can be held low
static uint8_t psgPort(int port) {
	if (port) {
		return 0xFF;
	}
	uint8_t const b = msx->m.psg.regs[15];
	int const n = b >> 6 & 1;
	uint8_t lines = 0x3F;
	if (!(b >> (4 + n) & 1)) {
		lines &= (uint8_t) ~msx->joystick[n];
	}
	lines &= (uint8_t) (0x0F | (b >> (2 * n) & 3) << 4);
	// Bit 6: the keyboard isn't laid out by the kana's order; bit 7: the tape's input
	return lines | 0x40;
}

#define AY8910_NAME(x) msxPsg##x
#define AY8910_PORT_IN(s, n) psgPort(n)
#include "ay8910.inc"

// Each of the PSG's levels, in GI's logarithmic steps of 3 dB, for one channel at full scale; the key
// click's; and the SCC's output, whose loudest is 640. A cartridge's sound comes in beside the PSG's
// through resistors of the machine's own, so how loud it is differs between machines: here five SCC
// channels at their loudest are as loud as one and a half of the PSG's.
static const int16_t levels[16] = {
	0, 66, 94, 133, 188, 265, 375, 531, 750, 1061, 1500, 2121, 3000, 4243, 6000, 8485,
};
enum { CLICK_LEVEL = 3000, SCC_LEVEL = 20, DAC_LEVEL = 40 };
// The output's coupling capacitor, as the factor of a high-pass filter run once a sample, in 1/65536: about
// 7 Hz
enum { FILTER_POLE = 65470 };

static int32_t levelSum(const struct Msx* o, const uint8_t level[3]) {
	return (o->muted & MSX_MUTE_A ? 0 : levels[level[0]]) + (o->muted & MSX_MUTE_B ? 0 : levels[level[1]]) +
		(o->muted & MSX_MUTE_C ? 0 : levels[level[2]]);
}

static void sampleOut(struct Msx* o) {
	struct MsxMachine* const m = &o->m;
	int32_t const in = m->sampleSum / MSX_SAMPLE_STEPS;
	m->filterOut = (int32_t) (((int64_t) FILTER_POLE * (m->filterOut + in - m->filterIn)) >> 16);
	m->filterIn = in;
	m->sampleSum = m->sampleSteps = 0;
	if (o->soundFrames < MSX_SOUND_MAX) {
		int32_t const v = m->filterOut;
		o->samples[o->soundFrames * 2] = o->samples[o->soundFrames * 2 + 1] =
			(int16_t) (v > INT16_MAX ? INT16_MAX : v < INT16_MIN ? INT16_MIN : v);
		o->soundFrames++;
	}
}

static void soundRunTo(struct Msx* o, int32_t clock) {
	struct MsxMachine* const m = &o->m;
	if (clock < m->soundClock + MSX_PSG_STEP) {
		return;
	}
	unsigned steps = (unsigned) (clock - m->soundClock) / MSX_PSG_STEP;
	m->soundClock += (int32_t) steps * MSX_PSG_STEP;
	// What doesn't change until the next write: the key click and a cartridge's DAC
	int32_t steady = (m->portC & 0x80) && !(o->muted & MSX_MUTE_CLICK) ? CLICK_LEVEL : 0;
	bool scc[2];
	for (int n = 0; n < 2; n++) {
		scc[n] = cartHasScc(&o->cart[n]);
		if (o->cart[n].type == CART_KONAMI_DAC && !(o->muted & MSX_MUTE_CART)) {
			steady += (m->cart[n].dac - 0x80) * DAC_LEVEL;
		}
	}
	uint8_t level[3];
	msxPsgLevels(&m->psg, level);
	int32_t sum = levelSum(o, level);
	while (steps) {
		unsigned run = MSX_SAMPLE_STEPS - (unsigned) m->sampleSteps;
		run = msxPsgSkip(&m->psg, run < steps ? run : steps, 7);
		if (!run) {
			msxPsgStep(&m->psg, level);
			sum = levelSum(o, level);
			run = 1;
		}
		m->sampleSum += (sum + steady) * (int32_t) run;
		for (int n = 0; n < 2; n++) {
			if (scc[n]) {
				// (The SCC's clock is the Z80's: 16 to a step)
				int32_t const area = cartSccRun(&m->cart[n], run * (MSX_PSG_STEP / MSX_CPU));
				if (!(o->muted & MSX_MUTE_CART)) {
					m->sampleSum += area * SCC_LEVEL / (MSX_PSG_STEP / MSX_CPU);
				}
			}
		}
		m->sampleSteps += (int32_t) run;
		steps -= run;
		if (m->sampleSteps == MSX_SAMPLE_STEPS) {
			sampleOut(o);
		}
	}
}

// --- The memory

// Slot 0 is the BIOS, 1 and 2 the cartridges, 3 the RAM. None is expanded.
enum { SLOT_BIOS, SLOT_CART1, SLOT_CART2, SLOT_RAM };

static inline unsigned slotAt(const struct Msx* o, unsigned block) {
	return o->m.portA >> (block & 6) & 3;
}

static void mapMemory(struct Msx* o) {
	for (unsigned block = 0; block < 8; block++) {
		unsigned const slot = slotAt(o, block);
		o->writeTo[block] = NULL;
		switch (slot) {
		case SLOT_BIOS:
			o->readFrom[block] = block < 6 ? o->bios + block * 0x2000 : NULL;
			break;
		case SLOT_RAM:
			o->readFrom[block] = o->writeTo[block] = o->m.ram + block * 0x2000;
			break;
		default:
			o->readFrom[block] = cartBlock(&o->cart[slot - 1], &o->m.cart[slot - 1], block);
			break;
		}
	}
}

static __attribute__((noinline)) uint8_t readSlow(struct Msx* o, uint16_t address) {
	unsigned const slot = slotAt(o, address >> 13);
	if (slot != SLOT_CART1 && slot != SLOT_CART2) {
		return 0xFF;
	}
	struct Cart const* const c = &o->cart[slot - 1];
	struct CartState* const s = &o->m.cart[slot - 1];
	if (cartSccAt(c, s, address)) {
		soundRunTo(o, o->m.clock);
	}
	uint8_t const flags = s->flags, v = cartRead(c, s, address);
	if (s->flags != flags) {
		mapMemory(o);
	}
	return v;
}

static __attribute__((noinline)) void writeSlow(struct Msx* o, uint16_t address, uint8_t v) {
	unsigned const slot = slotAt(o, address >> 13);
	if (slot != SLOT_CART1 && slot != SLOT_CART2) {
		return;
	}
	struct Cart const* const c = &o->cart[slot - 1];
	struct CartState* const s = &o->m.cart[slot - 1];
	if (cartSccAt(c, s, address) || c->type == CART_KONAMI_DAC) {
		soundRunTo(o, o->m.clock);
	}
	if (cartWrite(c, s, address, v)) {
		mapMemory(o);
	}
}

static inline uint8_t busRead(struct Msx* o, uint16_t address) {
	const uint8_t* const from = o->readFrom[address >> 13];
	return __builtin_expect(from != NULL, 1) ? from[address & 0x1FFF] : readSlow(o, address);
}

static inline void busWrite(struct Msx* o, uint16_t address, uint8_t v) {
	uint8_t* const to = o->writeTo[address >> 13];
	if (__builtin_expect(to != NULL, 1)) {
		to[address & 0x1FFF] = v;
	} else {
		writeSlow(o, address, v);
	}
}

// --- The ports

static void setPortA(struct Msx* o, uint8_t v) {
	if (o->m.portA != v) {
		o->m.portA = v;
		mapMemory(o);
	}
}

static void setPortC(struct Msx* o, uint8_t v) {
	if ((o->m.portC ^ v) & 0x80) {
		soundRunTo(o, o->m.clock);
	}
	o->m.portC = v;
}

static uint8_t portRead(struct Msx* o, uint8_t port) {
	struct MsxMachine* const m = &o->m;
	switch (port) {
	case 0x98:
		return msxVdpDataRead(o);
	case 0x99:
		return msxVdpStatus(o);
	case 0xA2:
		return msxPsgLoad(&m->psg, m->psg.address);
	case 0xA8:
		return m->portA;
	case 0xA9: {
		unsigned const row = m->portC & 15;
		return row < MSX_KEY_ROWS ? (uint8_t) ~o->keys[row] : 0xFF;
	}
	case 0xAA:
		return m->portC;
	case 0xAB:
		return m->control;
	default:
		return 0xFF;
	}
}

static void portWrite(struct Msx* o, uint8_t port, uint8_t v) {
	struct MsxMachine* const m = &o->m;
	switch (port) {
	case 0x98:
		msxVdpDataWrite(o, v);
		break;
	case 0x99:
		msxVdpControl(o, v);
		break;
	case 0xA0:
		m->psg.address = v & 15;
		break;
	case 0xA1:
		soundRunTo(o, m->clock);
		msxPsgStore(&m->psg, m->psg.address, v);
		break;
	case 0xA8:
		setPortA(o, v);
		break;
	case 0xAA:
		setPortC(o, v);
		break;
	case 0xAB:
		if (v & 0x80) {
			// A mode set clears the ports (Intel's data sheet)
			m->control = v;
			setPortA(o, 0);
			setPortC(o, 0);
		} else {
			// One bit of port C set or cleared
			uint8_t const bit = (uint8_t) (1u << (v >> 1 & 7));
			setPortC(o, v & 1 ? m->portC | bit : m->portC & (uint8_t) ~bit);
		}
		break;
	default:
		for (int n = 0; n < 2; n++) {
			if (cartOut(&o->cart[n], &m->cart[n], port, v)) {
				mapMemory(o);
			}
		}
		break;
	}
}

// --- The Z80

#define z80 (msx->m.cpu)
#define Z80_STEP(n) (msx->m.clock += (int32_t) (n) * MSX_CPU)
#define Z80_READ(address) busRead(msx, (uint16_t) (address))
// Every opcode fetch waits a clock (the MSX standard's one wait in the M1 cycle)
#define Z80_FETCH(address) (msx->m.clock += MSX_CPU, busRead(msx, (uint16_t) (address)))
#define Z80_WRITE(address, data) busWrite(msx, (uint16_t) (address), (uint8_t) (data))
#define Z80_IN(address) portRead(msx, (uint8_t) (address))
#define Z80_OUT(address, data) portWrite(msx, (uint8_t) (address), (uint8_t) (data))
#include "z80.inc"

void msxRunFrame(struct Msx* o) {
	struct MsxMachine* const m = &o->m;
	int32_t const frame = frameClocks(o);
	msx = o;
	o->soundFrames = 0;
	while (m->clock < frame) {
		// The VDP is left behind until its ports are used or its interrupt is due
		int32_t const due = m->vdpClock + (int32_t) msxVdpQuiet(o);
		int32_t const until = due < frame ? due : frame;
		while (m->clock <= until && m->clock < frame) {
			if (m->irq && z80Irq(0xFF)) {
				m->clock += MSX_CPU;  // the acknowledge is an opcode fetch too
			}
			if (m->cpu.halt) {
				// Halted, it fetches (and waits) until an interrupt: all the way there at once
				int32_t const each = 5 * MSX_CPU, left = until + 1 - m->clock;
				if (!m->irq || !m->cpu.iff1) {
					int32_t const n = left > 0 ? (left + each - 1) / each : 1;
					m->clock += n * each;
					m->cpu.ir.byte.lo = (uint8_t) ((m->cpu.ir.byte.lo & 0x80) | ((m->cpu.ir.byte.lo + n) & 0x7F));
					m->cpu.ei = 0;
					continue;
				}
				m->clock += MSX_CPU;
			}
			z80Instruction();
		}
		vdpRunTo(o, m->clock < frame ? m->clock : frame);
	}
	vdpRunTo(o, frame);
	soundRunTo(o, frame);
	m->clock -= frame;
	m->vdpClock -= frame;
	m->soundClock -= frame;
	m->frame++;
}

// --- Loading, power and states

#include "cbios.inc"

bool msxSetBios(struct Msx* o, const uint8_t* bios, size_t size, const uint8_t* logo, size_t logoSize) {
	if (!bios || size < 0x8000) {
		return false;
	}
	memset(o->bios, 0xFF, sizeof(o->bios));
	memcpy(o->bios, bios, 0x8000);
	if (logo) {
		memcpy(o->bios + 0x8000, logo, logoSize < 0x4000 ? logoSize : 0x4000);
	}
	return true;
}

void msxSetCbios(struct Msx* o) {
	uint8_t* const logo = o->bios + 0x8000;
	memset(o->bios, cbiosMainFill, 0x8000);
	memcpy(o->bios, cbiosMain, sizeof(cbiosMain));
	memset(logo, cbiosLogoFill, 0x4000);
	memcpy(logo, cbiosLogo, sizeof(cbiosLogo));
}

bool msxInsert(struct Msx* o, int slot, const uint8_t* rom, size_t size, enum CartType type) {
	return cartLoad(&o->cart[slot], rom, size, type);
}

void msxUnload(struct Msx* o) {
	cartUnload(&o->cart[0]);
	cartUnload(&o->cart[1]);
}

void msxReset(struct Msx* o) {
	struct MsxMachine* const m = &o->m;
	msx = o;
	z80Reset();
	(void) z80Nmi;
	m->vdp.lines = o->pal ? TMS9918_LINES_PAL : TMS9918_LINES_NTSC;
	msxVdpPower(o);
	m->irq = 0;
	m->vdpClock = m->clock;
	msxPsgPower(&m->psg);
	m->portA = m->portC = 0;
	m->control = 0x9B;
	cartReset(&o->cart[0], &m->cart[0]);
	cartReset(&o->cart[1], &m->cart[1]);
	mapMemory(o);
}

void msxPower(struct Msx* o) {
	struct MsxMachine* const m = &o->m;
	// A cartridge's battery keeps its RAM
	static uint8_t kept[2][CART_SRAM_MAX];
	for (int n = 0; n < 2; n++) {
		memcpy(kept[n], m->cart[n].sram, CART_SRAM_MAX);
	}
	memset(m, 0, sizeof(*m));
	for (int n = 0; n < 2; n++) {
		memcpy(m->cart[n].sram, kept[n], CART_SRAM_MAX);
	}
	msx = o;
	z80Power(MOSFET_NMOS);
	msxReset(o);
}

size_t msxStateSize(void) {
	return sizeof(stateMagic) + 8 + sizeof(struct MsxMachine);
}

void msxSaveState(const struct Msx* o, uint8_t* out) {
	memcpy(out, stateMagic, sizeof(stateMagic));
	memcpy(out + 8, &o->cart[0].crc, 4);
	memcpy(out + 12, &o->cart[1].crc, 4);
	memcpy(out + 16, &o->m, sizeof(o->m));
}

bool msxLoadState(struct Msx* o, const uint8_t* in, size_t size) {
	if (size < msxStateSize() || memcmp(in, stateMagic, sizeof(stateMagic)) || memcmp(in + 8, &o->cart[0].crc, 4) ||
		memcmp(in + 12, &o->cart[1].crc, 4)) {
		return false;
	}
	struct MsxMachine* const m = &o->m;
	memcpy(m, in + 16, sizeof(*m));
	msx = o;
	// A crafted state's fields into the range the machine gives them
	z80Loaded();
	m->vdp.lines = o->pal ? TMS9918_LINES_PAL : TMS9918_LINES_NTSC;
	msxVdpLoaded(o);
	msxPsgLoaded(&m->psg);
	m->psg.address &= 15;
	int32_t const frame = frameClocks(o);
	int32_t* const clocks[] = { &m->clock, &m->vdpClock, &m->soundClock };
	for (int i = 0; i < 3; i++) {
		if (*clocks[i] < -MSX_LINE || *clocks[i] > frame) {
			*clocks[i] = 0;
		}
	}
	if (m->sampleSteps < 0 || m->sampleSteps >= MSX_SAMPLE_STEPS) {
		m->sampleSteps = 0;
	}
	int32_t const most = 1 << 20;
	int32_t* const sums[] = { &m->sampleSum, &m->filterIn, &m->filterOut };
	for (int i = 0; i < 3; i++) {
		if (*sums[i] < -most || *sums[i] > most) {
			*sums[i] = 0;
		}
	}
	m->irq = m->irq != 0;
	cartLoaded(&o->cart[0], &m->cart[0]);
	cartLoaded(&o->cart[1], &m->cart[1]);
	mapMemory(o);
	return true;
}
