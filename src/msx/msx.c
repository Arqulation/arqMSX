/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#include "machine.h"

#include <stdlib.h>
#include <string.h>

// The machine running, for the chips' buses
static struct Msx* msx;

static const char stateMagic[8] = { 'A', 'R', 'Q', 'M', 'S', 'X', '0', '1' };  // (its last is 2 for an MSX2, 3 for an MSX2+, 4 for a turbo R)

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

// The clocks in a frame from where the last one ended. The MSX2's lasts to the end of the VDP's, so that one
// whose length a program changes on the way is whole again by the next.
static int32_t frameClocks(const struct Msx* o) {
	if (o->msx2) {
		const struct V9938* const v = &o->m2.vdp;
		int const line = v->reg[9] & 0x30 ? 1365 : V9938_CLOCKS, most = v->reg[9] & 2 ? V9938_LINES_PAL : V9938_LINES_NTSC;
		int const lines = v->line < most ? most : v->line + 1;
		return o->m.vdpClock + ((lines - v->line) * line - v->clock + 1) / 2;
	}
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
#define TMS9918_ACCESS(o) ((o)->m.vdpAccess)
#define TMS9918_TOO_FAST(o) ((o)->tooFast)
#define TMS9918_ALL_SPRITES(o) ((o)->allSprites)
#define TMS9918_AHEAD(o) ((o)->m.vdpClock - (o)->m.clock)
#include "tms9918.inc"

// The V9938's lines from the border's first, of which the machine shows 240: the display's 192 or 212 are in
// their middle
static int32_t vdp2Row(const struct Msx* o, int y) {
	int const row = y - (o->m2.vdp.reg[9] & 2 ? 29 : 2);
	return row < 0 || row >= MSX_HEIGHT ? -1 : row * MSX2_WIDTH;
}

#define V9938_NAME(x) msxVdp2##x
#define V9938_BUS struct Msx
#define V9938_STATE(o) ((o)->m2.vdp)
#define V9938_PICTURE(o) ((o)->picture2)
#define V9938_ROW(o, y) vdp2Row(o, y)
#define V9938_IRQ(o, level) ((o)->m.irq = (level))
#define V9938_FRAME(o) ((void) (o))
#define V9938_ALL_SPRITES(o) ((o)->allSprites)
#include "v9938.inc"

static void vdpRunTo(struct Msx* o, int32_t clock) {
	struct MsxMachine* const m = &o->m;
	if (o->msx2) {
		if (m->vdpClock < clock) {
			msxVdp2Run(o, (clock - m->vdpClock) * 2);
			m->vdpClock = clock;
		}
		return;
	}
	while (m->vdpClock < clock) {
		m->vdpClock += (int32_t) (m->vdp.stage == 1 ? msxVdpDots(o, (uint32_t) (clock - m->vdpClock)) : msxVdpStep(o));
	}
}

static int32_t vdpQuiet(struct Msx* o) {
	return o->msx2 ? (msxVdp2Quiet(o) + 1) / 2 : (int32_t) msxVdpQuiet(o);
}

static void vdpSync(struct Msx* o) {
	vdpRunTo(o, o->m.clock);
}

// --- The sound

// The joysticks' lines, which the PSG's port B chooses between and drives: a joystick's common line is the
// port's pin 8, so it answers only with that low, and pins 6 and 7 can be held low
// Whether a light gun held at a point of the picture sees light: something bright was drawn within five dots of it from
// a line to 26 lines ago (as measured on a real one by NYYRIKKI, by openMSX's manual)
bool msxLight(struct Msx* o) {
	enum { REACH = 5, LINES = 26 };
	if (o->gunX < 0) {
		return false;
	}
	vdpSync(o);
	int const lines = o->pal ? TMS9918_LINES_PAL : TMS9918_LINES_NTSC;
	int now = o->msx2 ? (int) o->m2.vdp.line - V9938_TOP - (o->m2.vdp.reg[9] & 2 ? 29 : 2) : o->m.vdp.io.vcounter + MSX_BORDER;
	now -= !o->msx2 && now >= lines ? lines : 0;
	for (int y = o->gunY - REACH; y <= o->gunY + REACH; y++) {
		if (y < 0 || y >= MSX_HEIGHT || y >= now || y < now - LINES) {
			continue;
		}
		for (int x = o->gunX - REACH; x <= o->gunX + REACH; x++) {
			int const dx = x - o->gunX, dy = y - o->gunY;
			if (x < 0 || x >= MSX_WIDTH || dx * dx + dy * dy > REACH * REACH) {
				continue;
			}
			if (o->msx2) {
				unsigned const c = o->picture2[y * MSX2_WIDTH + x * 2];
				if ((c >> 10 & 31) * 299 + (c >> 5 & 31) * 587 + (c & 31) * 114 >= 22 * 1000) {
					return true;
				}
			} else if (0xCC80 >> o->picture[y * MSX_WIDTH + x] & 1) {
				return true;  // (cyan, the yellows, gray and white: 0.67 and more of white's luminance)
			}
		}
	}
	return false;
}

static uint8_t psgPort(int port) {
	if (port) {
		return 0xFF;
	}
	uint8_t const b = msx->m.psg.regs[15];
	int const n = b >> 6 & 1;
	uint8_t lines = 0x3F;
	if (msx->device[n]) {
		lines = portLines(msx, n);
	} else if (!(b >> (4 + n) & 1)) {
		lines &= (uint8_t) ~msx->joystick[n];
	}
	lines &= (uint8_t) (0x0F | (b >> (2 * n) & 3) << 4);
	// Bit 6: the keyboard isn't laid out by the kana's order; bit 7: the tape's input
	return (uint8_t) (lines | 0x40 | (msx->tape ? tapeLevel(msx) << 7 : 0));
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
// One of the YM2413's voices at its loudest is about two fifths of a PSG channel; how the machines mix them
// isn't in the manuals, and differs.
enum { MUSIC_LEVEL = 7, MUSIC_SHIFT = 2, AUDIO_SHIFT = 3, UNIT_SHIFT = 4 };
enum { CLICK_LEVEL = 3000, SCC_LEVEL = 20, DAC_LEVEL = 40, PCM_LEVEL = 60 };
// The output's coupling capacitor, as the factor of a high-pass filter run once a sample, in 1/65536: about
// 7 Hz
enum { FILTER_POLE = 65470 };

#define OPLL_NAME(x) msxOpll##x
#include "opll.inc"

// The YM2413 makes a sample every 72 of the Z80's clocks
enum { MUSIC_CLOCKS = 72 * MSX_CPU };

bool msxHasFmPac(const struct Msx* o) {
	return o->cart[0].type == CART_FMPAC || o->cart[1].type == CART_FMPAC;
}

bool msxHasUnit(const struct Msx* o) {
	return o->cart[0].type == CART_UNIT || o->cart[1].type == CART_UNIT;
}

bool msxHasSerial(const struct Msx* o) {
	return o->cart[0].type == CART_SERIAL || o->cart[1].type == CART_SERIAL;
}

static inline bool hasMusic(const struct Msx* o) {
	return (o->music && o->msx2) || msxHasFmPac(o);
}

// So many clocks of it: what it gave, added up over them
static int32_t musicRun(struct MsxMusic* f, int32_t clocks) {
	int64_t area = 0;
	while (clocks) {
		int32_t const run = clocks < f->left ? clocks : f->left;
		area += (int64_t) f->output * run;
		clocks -= run;
		if (!(f->left -= run)) {
			f->left = MUSIC_CLOCKS;
			f->output = msxOpllClock(&f->chip);
		}
	}
	return (int32_t) (area / MSX_PSG_STEP);
}

// A part of the sound as loud as it's wanted, and what of it goes to its side
static inline int32_t louder(const struct Msx* o, int part, int32_t v) {
	return v + (int32_t) ((int64_t) v * o->mix[part].gain >> 8);
}

static inline int32_t aside(const struct Msx* o, int part, int32_t v) {
	return (int32_t) ((int64_t) v * o->mix[part].side >> 8);
}

static int32_t levelSum(const struct Msx* o, bool plain, const uint8_t level[3], int32_t* side) {
	if (plain) {
		*side = 0;
		return levels[level[0]] + levels[level[1]] + levels[level[2]];
	}
	int32_t const a = o->muted & MSX_MUTE_A ? 0 : louder(o, MSX_MIX_A, levels[level[0]]);
	int32_t const b = o->muted & MSX_MUTE_B ? 0 : louder(o, MSX_MIX_B, levels[level[1]]);
	int32_t const c = o->muted & MSX_MUTE_C ? 0 : louder(o, MSX_MIX_C, levels[level[2]]);
	*side = aside(o, MSX_MIX_A, a) + aside(o, MSX_MIX_B, b) + aside(o, MSX_MIX_C, c);
	return a + b + c;
}

static inline int16_t clipped(int32_t v) {
	return (int16_t) (v > INT16_MAX ? INT16_MAX : v < INT16_MIN ? INT16_MIN : v);
}

static void sampleOut(struct Msx* o) {
	struct MsxMachine* const m = &o->m;
	int32_t const in = m->sampleSum / MSX_SAMPLE_STEPS;
	m->filterOut = (int32_t) (((int64_t) FILTER_POLE * (m->filterOut + in - m->filterIn)) >> 16);
	m->filterIn = in;
	int32_t const side = m->sideSum / MSX_SAMPLE_STEPS;
	m->sideOut = (int32_t) (((int64_t) FILTER_POLE * (m->sideOut + side - m->sideIn)) / 65536);
	m->sideIn = side;
	m->sampleSum = m->sideSum = m->sampleSteps = 0;
	if (o->soundFrames < MSX_SOUND_MAX) {
		o->samples[o->soundFrames * 2] = clipped(m->filterOut - m->sideOut);
		o->samples[o->soundFrames * 2 + 1] = clipped(m->filterOut + m->sideOut);
		o->soundFrames++;
	}
}

void msxSoundTo(struct Msx* o, int32_t clock) {
	struct MsxMachine* const m = &o->m;
	if (clock < m->soundClock + MSX_PSG_STEP) {
		return;
	}
	if (o->turbo) {
		// A level the PCM was given is heard from its counter's next tick
		int32_t const due = turboPcmDue(o);
		if (due < clock) {
			msxSoundTo(o, due);
			turboPcmTurn(o);
			msxSoundTo(o, clock);
			return;
		}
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
	if (o->printer == MSX_SIMPL && !(o->muted & MSX_MUTE_CART)) {
		steady += (m->printed - 0x80) * DAC_LEVEL;
	}
	bool const music = hasMusic(o) && o->f.used;
	bool const audio = o->audio && o->a.used, moon = o->moon && o->o.used, unit = msxHasUnit(o) && o->u.used;
	bool const silent = o->turbo && !(o->t.pcm & 0x02);  // (the turbo R's switch for all its sound)
	if (o->turbo && !(o->muted & MSX_MUTE_PCM)) {
		steady += (o->t.heard - 0x80) * PCM_LEVEL;
	}
	bool const second = o->cart[0].psg || o->cart[1].psg;
	bool plain = !(o->muted & (MSX_MUTE_A | MSX_MUTE_B | MSX_MUTE_C));  // (the PSG's channels as the computer has them)
	for (int n = MSX_MIX_A; n <= MSX_MIX_C; n++) {
		plain = plain && !o->mix[n].gain && !o->mix[n].side;
	}
	uint8_t level[3], cartLevel[3];
	msxPsgLevels(&m->psg, level);
	msxPsgLevels(&m->cartPsg, cartLevel);
	int32_t side, sum = levelSum(o, plain, level, &side);
	while (steps) {
		unsigned run = MSX_SAMPLE_STEPS - (unsigned) m->sampleSteps;
		run = msxPsgSkip(&m->psg, run < steps ? run : steps, 7);
		if (!run) {
			msxPsgStep(&m->psg, level);
			sum = levelSum(o, plain, level, &side);
			run = 1;
		}
		int32_t const before = m->sampleSum, sideBefore = m->sideSum;
		m->sampleSum += (sum + steady) * (int32_t) run;
		m->sideSum += side * (int32_t) run;
		if (second) {
			int32_t area = 0;
			for (unsigned left = run; left;) {
				unsigned ran = msxPsgSkip(&m->cartPsg, left, 7);
				if (!ran) {
					msxPsgStep(&m->cartPsg, cartLevel);
					ran = 1;
				}
				area += (levels[cartLevel[0]] + levels[cartLevel[1]] + levels[cartLevel[2]]) * (int32_t) ran;
				left -= ran;
			}
			if (!(o->muted & MSX_MUTE_CART)) {
				int32_t const v = louder(o, MSX_MIX_CART, area);
				m->sampleSum += v;
				m->sideSum += aside(o, MSX_MIX_CART, v);
			}
		}
		if (music) {
			int32_t const area = musicRun(&o->f, (int32_t) run * MSX_PSG_STEP);
			if (!(o->muted & MSX_MUTE_MUSIC)) {
				int32_t const v = louder(o, MSX_MIX_MUSIC, area * MUSIC_LEVEL >> MUSIC_SHIFT);
				m->sampleSum += v;
				m->sideSum += aside(o, MSX_MIX_MUSIC, v);
			}
		}
		if (audio) {
			// (A voice of it as loud as one of MSX-MUSIC's)
			int32_t const area = audioRun(&o->a, (int32_t) run * MSX_PSG_STEP);
			if (!(o->muted & MSX_MUTE_AUDIO)) {
				int32_t const v = louder(o, MSX_MIX_AUDIO, (int32_t) ((int64_t) area * MUSIC_LEVEL >> AUDIO_SHIFT));
				m->sampleSum += v;
				m->sideSum += aside(o, MSX_MIX_AUDIO, v);
			}
		}
		if (moon) {
			// (A voice of its FM half as loud as one of MSX-AUDIO's, with the mix that chip starts with)
			int32_t area[2];
			moonRun(o, (int32_t) run * MSX_PSG_STEP, area);
			if (!(o->muted & MSX_MUTE_MOON)) {
				int32_t const left = louder(o, MSX_MIX_MOON, (int32_t) ((int64_t) area[0] * MUSIC_LEVEL >> AUDIO_SHIFT));
				int32_t const right = louder(o, MSX_MIX_MOON, (int32_t) ((int64_t) area[1] * MUSIC_LEVEL >> AUDIO_SHIFT));
				m->sampleSum += (left + right) / 2;
				m->sideSum += (right - left) / 2;
			}
		}
		if (unit) {
			int32_t area[2];
			unitRun(o, m->soundClock - (int32_t) steps * MSX_PSG_STEP, (int32_t) run, area);
			if (!(o->muted & MSX_MUTE_CART)) {
				int32_t const left = louder(o, MSX_MIX_CART, (int32_t) ((int64_t) area[0] * MUSIC_LEVEL >> UNIT_SHIFT));
				int32_t const right = louder(o, MSX_MIX_CART, (int32_t) ((int64_t) area[1] * MUSIC_LEVEL >> UNIT_SHIFT));
				m->sampleSum += (left + right) / 2;
				m->sideSum += (right - left) / 2;
			}
		}
		for (int n = 0; n < 2; n++) {
			if (scc[n]) {
				// (The SCC's clock is the Z80's: 16 to a step)
				int32_t const area = cartSccRun(&m->cart[n], run * (MSX_PSG_STEP / MSX_CPU));
				if (!(o->muted & MSX_MUTE_CART)) {
					int32_t const v = louder(o, MSX_MIX_CART, area * SCC_LEVEL / (MSX_PSG_STEP / MSX_CPU));
					m->sampleSum += v;
					m->sideSum += aside(o, MSX_MIX_CART, v);
				}
			}
		}
		m->sampleSum = silent ? before : m->sampleSum;
		m->sideSum = silent ? sideBefore : m->sideSum;
		m->sampleSteps += (int32_t) run;
		steps -= run;
		if (m->sampleSteps == MSX_SAMPLE_STEPS) {
			sampleOut(o);
		}
	}
}

// --- The floppy drive

static void diskRunTo(struct Msx* o, int32_t clock) {
	struct MsxDisk* const d = &o->d;
	if (d->clock < clock) {
		// 945/88 of these clocks in a microsecond
		int64_t const time = (int64_t) (clock - d->clock) * 88000 + d->rest;
		d->clock = clock;
		d->rest = (int32_t) (time % 945);
		if (o->turbo || o->diskKind == MSX_DISK_PANASONIC) {
			turboDiskRun(o, (uint32_t) (time / 945));
		} else {
			wd179xRun(&d->fdc, &o->drives, (uint32_t) (time / 945));
		}
	}
}

// The interface's registers as numbers, -1 for an address that's none: 0-3 are the controller's own. 4 and 5 are
// the side and the drive, and 7 its two lines, on Philips's; the others have all of that in 4.
static inline int diskAt(const struct Msx* o, uint16_t address) {
	unsigned const page = address >> 14, at = address & 0x3FFF;
	if (page != 1 && page != 2) {
		return -1;
	}
	return o->diskKind == MSX_DISK_PHILIPS && at >= 0x3FF8 ? (int) (at & 7) :
		o->diskKind == MSX_DISK_PANASONIC && at >= 0x3FF8 && at < 0x3FFC ? (int) (at & 7) :
		o->diskKind == MSX_DISK_NATIONAL && at >= 0x3FB8 && at < 0x3FBD ? (int) (at & 7) : -1;
}

static uint8_t diskRegister(struct Msx* o, int n) {
	struct MsxDisk* const d = &o->d;
	diskRunTo(o, o->m.clock);
	if (o->diskKind == MSX_DISK_PANASONIC) {
		return panasonicDiskRead(o, n);
	}
	if (n < 4) {
		return wd179xRead(&d->fdc, &o->drives, (unsigned) n);
	}
	if (o->diskKind != MSX_DISK_PHILIPS) {
		return (uint8_t) (0x3F | (wd179xDrq(&d->fdc) ? 0 : 0x40) | (wd179xIntrq(&d->fdc) ? 0x80 : 0));
	}
	switch (n) {
	case 4: return (uint8_t) (0xFE | d->side);
	case 5: return (uint8_t) ((d->control & 0x83) | 0x78);
	case 6: return 0xFF;
	default: return (uint8_t) (0x3F | (wd179xIntrq(&d->fdc) ? 0 : 0x40) | (wd179xDrq(&d->fdc) ? 0 : 0x80));
	}
}

static uint8_t diskRead(struct Msx* o, uint16_t address) {
	int const n = diskAt(o, address);
	return n >= 0 ? diskRegister(o, n) : address >> 14 == 1 ? o->diskRom[address & 0x3FFF] : 0xFF;
}

static void diskSelect(struct Msx* o) {
	struct MsxDisk* const d = &o->d;
	unsigned drive = d->control & 3;
	bool motor = d->control & 0x80;
	if (o->diskKind != MSX_DISK_PHILIPS) {
		// A bit for each drive, then the side and the motor
		unsigned const drives = o->diskKind == MSX_DISK_NATIONAL ? 2 : 4, chosen = d->control & ((1u << drives) - 1);
		drive = chosen == 1 ? 0 : chosen == 2 ? 1 : 3;
		d->side = d->control >> drives & 1;
		motor = d->control >> drives & 2;
	}
	wd179xSelect(&d->fdc, drive == 3 ? WD179X_NO_DRIVE : drive & 1, d->side);
	wd179xMotor(&d->fdc, motor);
}

static void diskSetRegister(struct Msx* o, int n, uint8_t v) {
	diskRunTo(o, o->m.clock);
	if (o->diskKind == MSX_DISK_PANASONIC) {
		panasonicDiskWrite(o, n, v);
	} else if (n < 4) {
		if (!n && (v & 0xE0) == 0x80 && !o->d.read) {
			o->d.read = 1;
		}
		wd179xWrite(&o->d.fdc, &o->drives, (unsigned) n, v);
	} else if (o->diskKind != MSX_DISK_PHILIPS || n == 5) {
		o->d.control = v;
		diskSelect(o);
	} else if (n == 4) {
		o->d.side = v & 1;
		diskSelect(o);
	}
}

static void diskWrite(struct Msx* o, uint16_t address, uint8_t v) {
	int const n = diskAt(o, address);
	if (n >= 0) {
		diskSetRegister(o, n, v);
	}
}

// Microsol's has them on ports instead
static inline bool diskPort(const struct Msx* o, uint8_t port) {
	return port >= 0xD0 && port < 0xD5 && o->disk && o->diskKind == MSX_DISK_MICROSOL;
}

// --- The memory

// Slot 0 is the BIOS, 1 and 2 the cartridges, 3 the RAM. None is expanded but the MSX2's slot 3, whose register is
// at FFFF in all of its parts.
enum { SLOT_BIOS, SLOT_CART1, SLOT_CART2, SLOT_RAM };

// What each of slot 3's parts holds: the RAM, the sub-ROM (and an MSX2+'s Kanji BASIC), the floppy drive's ROM and
// MSX-MUSIC's, by the part the RAM is in: the first in most Japanese machines and the third in Philips's (the NMS 8250
// and its kin, with the sub-ROM first and the drive's last). Sony's HB-F700P has it in the fourth.
enum Part { PART_RAM, PART_SUB, PART_DISK, PART_MUSIC };

static inline enum Part partAt(const struct Msx* o, unsigned page) {
	static const uint8_t parts[4][4] = {
		{ PART_RAM, PART_SUB, PART_DISK, PART_MUSIC }, { PART_RAM, PART_SUB, PART_DISK, PART_MUSIC },
		{ PART_SUB, PART_MUSIC, PART_RAM, PART_DISK }, { PART_SUB, PART_MUSIC, PART_DISK, PART_RAM },
	};
	return (enum Part) parts[o->turbo ? 0 : o->ramPart & 3][o->m2.subslots >> (page * 2) & 3];
}

// Which of the two a cartridge slot has. An Arabic MSX has its own ROM, cart[1], before the game
static inline unsigned cartIn(const struct Msx* o, unsigned slot) {
	return o->arabic ? 2 - slot : slot - 1;
}

// Whether slot 2 has the RAM, on an MSX of the makers' who put it there. A drive's interface is in slot 3 then
static inline bool ramInSlot2(const struct Msx* o) {
	return o->ramInSlot2 && !o->msx2 && o->cart[1].type == CART_NONE;
}

// The mapper's RAM, in 16 KB
static inline unsigned ramSegments(const struct Msx* o) {
	return (o->turbo ? TURBO_RAM : MSX2_RAM) / 0x4000;
}

static inline unsigned slotAt(const struct Msx* o, unsigned block) {
	return o->m.portA >> (block & 6) & 3;
}

// Whether the floppy drive's interface is what's there
static inline bool diskSlot(const struct Msx* o, unsigned block) {
	unsigned const slot = slotAt(o, block);
	return o->disk && !o->turbo && (o->msx2 ? slot == SLOT_RAM && partAt(o, block >> 1) == PART_DISK :
		slot == (ramInSlot2(o) ? SLOT_RAM : SLOT_CART2));
}

void msxMapMemory(struct Msx* o) {
	for (unsigned block = 0; block < 8; block++) {
		unsigned const slot = slotAt(o, block);
		o->writeTo[block] = NULL;
		if (o->turbo) {
			turboMap(o, block);
			if (slot == SLOT_BIOS || slot == SLOT_RAM) {
				continue;
			}
		}
		if (diskSlot(o, block)) {
			// (The 8 KB with the registers in are read the slow way)
			o->readFrom[block] = block == 2 ? o->diskRom : NULL;
			continue;
		}
		switch (slot) {
		case SLOT_BIOS:
			o->readFrom[block] = block < 6 ? o->bios + block * 0x2000 : NULL;
			break;
		case SLOT_RAM:
			if (o->msx2) {
				unsigned const page = block >> 1;
				enum Part const part = partAt(o, page);
				o->readFrom[block] = NULL;
				if (part == PART_RAM) {
					o->readFrom[block] = o->writeTo[block] =
						o->m2.ram + (o->m2.segment[page] * 0x4000u + (block & 1) * 0x2000u) % MSX2_RAM;
				} else if (part == PART_SUB && !page) {
					o->readFrom[block] = o->subBios + block * 0x2000;
				} else if (part == PART_SUB && page < 3 && o->plus && o->hasKanjiBasic) {
					o->readFrom[block] = o->kanjiBasic + (block - 2) * 0x2000;
				} else if (part == PART_MUSIC && page == 1 && o->music && !msxHasFmPac(o)) {
					o->readFrom[block] = o->musicRom + (block & 1) * 0x2000;
				}
				break;
			}
			o->readFrom[block] = o->writeTo[block] = ramInSlot2(o) ? NULL : o->m.ram + MSX_RAM_AT(block * 0x2000);
			break;
		default:
			if (slot == SLOT_CART2 && ramInSlot2(o)) {
				o->readFrom[block] = o->writeTo[block] = o->m.ram + MSX_RAM_AT(block * 0x2000);
				break;
			}
			o->readFrom[block] = cartBlock(&o->cart[cartIn(o, slot)], &o->m.cart[cartIn(o, slot)], block);
			break;
		}
	}
}

static void musicWrite(struct Msx* o, unsigned address, uint8_t v) {
	msxSoundTo(o, o->m.clock);
	if (address & 1) {
		o->f.used = 1;
		msxOpllWrite(&o->f.chip, v);
	} else {
		msxOpllAddress(&o->f.chip, v);
	}
}

__attribute__((noinline)) uint8_t msxReadSlow(struct Msx* o, uint16_t address) {
	uint8_t own;
	if (o->turbo && turboRead(o, address, &own)) {
		return own;
	}
	if (address == 0xFFFF) {
		if (o->msx2 && slotAt(o, 7) == SLOT_RAM) {
			return (uint8_t) ~o->m2.subslots;
		}
		if (o->readFrom[7]) {
			return o->readFrom[7][0x1FFF];
		}
	}
	if (diskSlot(o, address >> 13)) {
		return diskRead(o, address);
	}
	unsigned const slot = slotAt(o, address >> 13);
	if (slot != SLOT_CART1 && slot != SLOT_CART2) {
		return 0xFF;
	}
	struct Cart const* const c = &o->cart[cartIn(o, slot)];
	struct CartState* const s = &o->m.cart[cartIn(o, slot)];
	if (cartSccAt(c, s, address)) {
		msxSoundTo(o, o->m.clock);
	}
	uint8_t given;
	if (c->type == CART_UNIT && unitRead(o, address, &given)) {
		return given;
	}
	uint8_t const flags = s->flags, v = cartRead(c, s, address);
	if (s->flags != flags) {
		msxMapMemory(o);
	}
	return v;
}

__attribute__((noinline)) void msxWriteSlow(struct Msx* o, uint16_t address, uint8_t v) {
	if (address == 0xFFFF && !(o->turbo && !slotAt(o, 7))) {
		if (o->msx2 && slotAt(o, 7) == SLOT_RAM) {
			o->m2.subslots = v;
			msxMapMemory(o);
			return;
		}
		if (o->writeTo[7]) {
			o->writeTo[7][0x1FFF] = v;
			return;
		}
	}
	if (!address) {
		// One cartridge's board sees this wherever it goes
		for (int n = 0; n < 2; n++) {
			if (o->cart[n].type == CART_BANK0000) {
				o->m.cart[n].bank[1] = v;
				msxMapMemory(o);
			}
		}
		if (o->writeTo[0]) {
			o->writeTo[0][0] = v;
			return;
		}
	}
	if (o->turbo && turboWrite(o, address, v)) {
		return;
	}
	if (diskSlot(o, address >> 13)) {
		diskWrite(o, address, v);
		return;
	}
	unsigned const slot = slotAt(o, address >> 13);
	if (slot != SLOT_CART1 && slot != SLOT_CART2) {
		return;
	}
	struct Cart const* const c = &o->cart[cartIn(o, slot)];
	struct CartState* const s = &o->m.cart[cartIn(o, slot)];
	if (cartSccAt(c, s, address) || c->type == CART_KONAMI_DAC) {
		msxSoundTo(o, o->m.clock);
	}
	if (c->type == CART_UNIT) {
		unitWrite(o, address, v);
		return;
	}
	if (c->type == CART_FMPAC && (address & 0xFFFE) == 0x7FF4) {
		musicWrite(o, address, v);  // (whether or not 7FF6 lets the ports through)
		return;
	}
	if (cartWrite(c, s, address, v)) {
		msxMapMemory(o);
	}
}

// --- The ports

static void setPortA(struct Msx* o, uint8_t v) {
	if (o->m.portA != v) {
		o->m.portA = v;
		msxMapMemory(o);
	}
}

static void setPortC(struct Msx* o, uint8_t v) {
	if ((o->m.portC ^ v) & 0x80) {
		msxSoundTo(o, o->m.clock);
	}
	if (o->tape && ((o->m.portC ^ v) & 0x10)) {
		tapeTo(o, o->m.clock);
		o->m.clock += tapeStop(o);
	}
	o->m.portC = v;
}

// The Kanji ROM: the first half on D8 and D9, the second on DA and DB. A character is its column and row, and the 32
// bytes of it come one after the other.
static uint8_t kanjiIn(struct Msx* o, unsigned half) {
	uint32_t* const at = &o->m2.kanjiAt[half];
	size_t const from = half * 0x20000u + *at;
	if ((o->plus && !(o->m2.devices >> half & 1)) || from >= o->kanjiSize) {
		return 0xFF;
	}
	*at = (*at & ~0x1Fu) | ((*at + 1) & 0x1F);
	return o->kanji[from];
}

static void kanjiOut(struct Msx* o, uint8_t port, uint8_t v) {
	uint32_t* const at = &o->m2.kanjiAt[port >> 1 & 1];
	*at = port & 1 ? (*at & 0x7E0) | (v & 0x3Fu) << 11 : (*at & 0x1F800) | (v & 0x3Fu) << 5;
}

// The turbo R makes its Z80 wait a clock more for the VDP
static inline void vdpWait(struct Msx* o, uint8_t port) {
	if (o->turbo && !o->t.fast && port >= 0x98 && port <= 0x9B) {
		o->m.clock += MSX_CPU;
	}
}

// The MSX2+'s VDP can hold the Z80 until its last access is done
static inline void vdpHold(struct Msx* o, uint8_t port) {
	if (o->m2.vdp.reg[25] & 4 && port >= 0x98 && port <= 0x9B) {
		vdpSync(o);
		int32_t const held = msxVdp2Wait(o) / 2;
		o->m.vdpClock += held;
		o->m.clock += (held + MSX_CPU - 1) / MSX_CPU * MSX_CPU;
	}
}

uint8_t msxPortRead(struct Msx* o, uint8_t port) {
	struct MsxMachine* const m = &o->m;
	if (port == 0x90 && o->printer == MSX_PRINTER) {
		return 0xFD;  // (never busy)
	}
	if (diskPort(o, port)) {
		return diskRegister(o, port & 7);
	}
	if (o->audio && (port & 0xFE) == 0xC0) {
		return audioIn(o, port);
	}
	if (moonPort(o, port)) {
		return moonIn(o, port);
	}
	if (gfxPort(o, port)) {
		return gfxIn(o, port);
	}
	if ((port & 0xF8) == 0x80 && msxHasSerial(o)) {
		return serialIn(o, port);
	}
	if (o->audio && (port & 0xFE) == 0x04) {
		// The MIDI on Philips' cartridge, a 6850, which programs know it by: ready to send, and nothing has come
		return port & 1 ? 0x00 : 0x02;
	}
	if (o->msx2) {
		uint8_t own;
		if (o->turbo && turboIn(o, port, &own)) {
			return own;
		}
		vdpWait(o, port);
		vdpHold(o, port);
		switch (port) {
		case 0xD9: case 0xDB:
			return kanjiIn(o, port >> 1 & 1);
		case 0xF4:
			return o->plus ? o->m2.started : 0xFF;
		case 0x98:
			vdpSync(o);
			return msxVdp2DataRead(o);
		case 0x99:
			vdpSync(o);
			return msxVdp2Status(o);
		case 0xB5:
			return rp5c01Read(&o->m2.rtc);
		case 0xFC: case 0xFD: case 0xFE: case 0xFF:
			return o->m2.segment[port & 3] | (uint8_t) ~(ramSegments(o) - 1);
		}
	}
	switch (port) {
	case 0x98:
		return msxVdpDataRead(o);
	case 0x99:
		return msxVdpStatus(o);
	case 0x12:
		return !o->cart[0].psg && !o->cart[1].psg ? 0xFF : m->cartPsg.address > 13 ? m->cartPsg.regs[m->cartPsg.address] :
			msxPsgLoad(&m->cartPsg, m->cartPsg.address);
	case 0xA2:
		// The joysticks are read whichever way register 7 has the port, as in the chips that most MSXs have the PSG
		// in: with an AY-3-8910's own way a game that sets it to FF would see its triggers held for ever, and wait
		return m->psg.address == 14 ? psgPort(0) : m->psg.address == 15 ? m->psg.regs[15] : msxPsgLoad(&m->psg, m->psg.address);
	case 0xA8:
		return m->portA;
	case 0xA9: {
		unsigned const row = m->portC & 15;
		uint8_t const held = o->disk && o->d.read < o->holdCtrl && row == MSX_KEY_CTRL >> 3 ? 1u << (MSX_KEY_CTRL & 7) : 0;
		// (A key pressed as it starts would be in the way of the tape's command)
		return row < MSX_KEY_ROWS && !(o->tape && tapeToStart(o)) ? (uint8_t) ~(o->keys[row] | held) : 0xFF;
	}
	case 0xAA:
		return m->portC;
	case 0xAB:
		return m->control;
	default:
		return 0xFF;
	}
}

void msxMidiOut(struct Msx* o, int32_t clock, uint8_t byte) {
	if (o->midiCount < MSX_MIDI) {
		o->midi[o->midiCount].clock = clock;
		o->midi[o->midiCount++].byte = byte;
	}
}

void msxPortWrite(struct Msx* o, uint8_t port, uint8_t v) {
	struct MsxMachine* const m = &o->m;
	if ((port & 0xFE) == 0x90 && o->printer) {
		if (port & 1) {
			msxSoundTo(o, m->clock);
			m->printed = v;
		} else {
			// Its strobe going low has the printer take the byte
			if (o->printer == MSX_PRINTER && m->strobe && !(v & 1) && o->paperCount < MSX_PAPER) {
				o->paper[o->paperCount++] = m->printed;
			}
			m->strobe = v & 1;
		}
		return;
	}
	if (moonPort(o, port)) {
		moonOut(o, port, v);
		return;
	}
	if (gfxPort(o, port)) {
		gfxOut(o, port, v);
		return;
	}
	if (diskPort(o, port)) {
		diskSetRegister(o, port & 7, v);
		return;
	}
	if (o->msx2) {
		if (o->turbo && turboOut(o, port, v)) {
			return;
		}
		vdpWait(o, port);
		vdpHold(o, port);
		switch (port) {
		case 0xD8: case 0xD9: case 0xDA: case 0xDB:
			kanjiOut(o, port, v);
			return;
		case 0xF4:
			o->m2.started = v;
			return;
		case 0xF5:
			o->m2.devices = v;
			return;
		case 0x98:
			vdpSync(o);
			msxVdp2DataWrite(o, v);
			return;
		case 0x99:
			vdpSync(o);
			msxVdp2Control(o, v);
			return;
		case 0x9A:
			vdpSync(o);
			msxVdp2Palette(o, v);
			return;
		case 0x9B:
			vdpSync(o);
			msxVdp2Indirect(o, v);
			return;
		case 0xB4:
			o->m2.rtc.address = v & 15;
			return;
		case 0xB5:
			rp5c01Write(&o->m2.rtc, v);
			return;
		case 0xFC: case 0xFD: case 0xFE: case 0xFF:
			o->m2.segment[port & 3] = (uint8_t) (v & (ramSegments(o) - 1));
			msxMapMemory(o);
			return;
		}
	}
	switch (port) {
	case 0x80: case 0x81: case 0x82: case 0x83: case 0x84: case 0x85: case 0x86: case 0x87:
		if (msxHasSerial(o)) {
			serialOut(o, port, v);
		}
		break;
	case 0x01:
		if (o->audio) {
			msxMidiOut(o, m->clock, v);
		}
		break;
	case 0xC0: case 0xC1:
		if (o->audio) {
			audioOut(o, port, v);
		}
		break;
	case 0x7C: case 0x7D:
		// An FM-PAC listens to them with bit 0 of 7FF6
		if (msxHasFmPac(o) ? (o->cart[0].type == CART_FMPAC && (m->cart[0].flags & 1)) || (o->cart[1].type == CART_FMPAC && (m->cart[1].flags & 1)) :
			hasMusic(o)) {
			musicWrite(o, port, v);
		}
		break;
	case 0x98:
		msxVdpDataWrite(o, v);
		break;
	case 0x99:
		msxVdpControl(o, v);
		break;
	case 0x10:
		m->cartPsg.address = v & 15;
		break;
	case 0x11:
		msxSoundTo(o, m->clock);
		msxPsgStore(&m->cartPsg, m->cartPsg.address, v);
		break;
	case 0xA0:
		m->psg.address = v & 15;
		break;
	case 0xA1:
		msxSoundTo(o, m->clock);
		if (m->psg.address == 15 && (o->device[0] || o->device[1])) {
			portWrite(o, m->psg.regs[15], v);
		}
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
				msxMapMemory(o);
			}
		}
		break;
	}
}

// --- The Z80

#define z80 (msx->m.cpu)
#define Z80_CLOCKS (msx->z80Clocks)
#define Z80_STEP(n) (msx->m.clock += (int32_t) (n) * Z80_CLOCKS)
#define Z80_READ(address) cpuRead(msx, (uint16_t) (address))
// Every opcode fetch waits a clock (the MSX standard's one wait in the M1 cycle)
#define Z80_FETCH(address) (msx->m.clock += Z80_CLOCKS, msxBusRead(msx, (uint16_t) (address)))
#define Z80_WRITE(address, data) cpuWrite(msx, (uint16_t) (address), (uint8_t) (data))
#define Z80_IN(address) cpuIn(msx, (uint8_t) (address))
#define Z80_OUT(address, data) cpuOut(msx, (uint8_t) (address), (uint8_t) (data))
#include "z80.inc"

void msxRunFrame(struct Msx* o) {
	struct MsxMachine* const m = &o->m;
	int32_t const frame = frameClocks(o);
	msx = o;
	o->soundFrames = 0;
	o->midiCount = 0;
	o->paperCount = 0;
	o->serialOutCount = 0;
	o->frameClocks = frame;
	o->z80Clocks = MSX_CPU - (o->tape && !(m->portC & 0x10) ? 0 : o->faster);  // (bit 4 clear has the tape turn)
	if (o->turbo) {
		turboPauseKey(o);
	}
	while (m->clock < frame) {
		// The VDP is left behind until its ports are used or its interrupt is due
		int32_t const due = m->vdpClock + vdpQuiet(o);
		o->runUntil = due < frame ? due : frame - 1;
		if (o->turbo) {
			turboTimer(o);
			int32_t const tick = turboTimerDue(o);
			o->runUntil = tick < o->runUntil ? tick : o->runUntil;
		}
		if (o->audio) {
			int32_t const next = audioDue(o);
			o->runUntil = next < o->runUntil ? next : o->runUntil;
		}
		if (o->moon) {
			int32_t const next = moonDue(o);
			o->runUntil = next < o->runUntil ? next : o->runUntil;
		}
		if (msxHasUnit(o)) {
			int32_t const next = unitDue(o);
			o->runUntil = next < o->runUntil ? next : o->runUntil;
		}
		if (msxHasSerial(o)) {
			int32_t const next = serialDue(o);
			o->runUntil = next < o->runUntil ? next : o->runUntil;
		}
		if (o->gfx) {
			gfxRunTo(o, m->clock);
			int32_t const next = gfxDue(o);
			o->runUntil = next < o->runUntil ? next : o->runUntil;
		}
		while (m->clock <= o->runUntil) {
			if (o->turbo && o->t.fast) {
				turboRun(o);
				continue;
			}
			if (o->turbo && turboWaits(o)) {
				m->clock = o->runUntil + 1;
				break;
			}
			if (o->tape && (m->cpu.pc == o->tapeIn || m->cpu.pc == o->tapeOn)) {
				tapeRoutine(o);
			}
			bool const irq = m->irq || otherIrq(o);
			if (irq && z80Irq(unitVector(o))) {
				m->clock += Z80_CLOCKS;  // the acknowledge is an opcode fetch too
			}
			if (m->cpu.halt) {
				// Halted, it fetches (and waits) until an interrupt: all the way there at once
				int32_t const each = 5 * Z80_CLOCKS, left = o->runUntil + 1 - m->clock;
				if (!irq || !m->cpu.iff1) {
					int32_t const n = left > 0 ? (left + each - 1) / each : 1;
					m->clock += n * each;
					m->cpu.ir.byte.lo = (uint8_t) ((m->cpu.ir.byte.lo & 0x80) | ((m->cpu.ir.byte.lo + n) & 0x7F));
					m->cpu.ei = 0;
					continue;
				}
				m->clock += Z80_CLOCKS;
			}
			debugInstruction(o);
			z80Instruction();
		}
		vdpRunTo(o, m->clock < frame ? m->clock : frame);
	}
	vdpRunTo(o, frame);
	msxSoundTo(o, frame);
	if (o->gfx) {
		gfxRunTo(o, frame);
		o->g.clock = o->g.used ? o->g.clock - frame : 0;
	}
	if (o->disk) {
		diskRunTo(o, frame);
		o->d.clock -= frame;
		o->d.read += o->d.read && o->d.read < MSX_CTRL_FRAMES;
	}
	if (o->turbo) {
		turboFrame(o, frame);
	}
	if (o->tape) {
		tapeFrame(o, frame);
	}
	if (msxHasSerial(o)) {
		serialFrame(o, frame);
	}
	portFrame(o, frame);
	m->clock -= frame;
	m->vdpClock -= frame;
	m->soundClock -= frame;
	m->frame++;
	if (o->msx2) {
		rp5c01Run(&o->m2.rtc, frame, (int32_t) MSX_CRYSTAL);
		o->pal = o->m2.vdp.reg[9] & 2;
	}
}

uint8_t msxPeek(const struct Msx* o, uint16_t address) {
	const uint8_t* const from = o->readFrom[address >> 13];
	return from ? from[address & 0x1FFF] : 0xFF;
}

// --- Loading, power and states

#include "openbios.inc"

// Another machine's BIOS: the turbo R's drive goes with it
static void turboOff(struct Msx* o) {
	if (o->turbo) {
		o->turbo = o->disk = false;
		free(o->firmware);
		o->firmware = NULL;
		o->firmwareSize = 0;
	}
}

bool msxSetBios(struct Msx* o, const uint8_t* bios, size_t size, const uint8_t* logo, size_t logoSize) {
	if (!bios || size < 0x8000) {
		return false;
	}
	memset(o->bios, 0xFF, sizeof(o->bios));
	memcpy(o->bios, bios, size < sizeof(o->bios) ? 0x8000 : sizeof(o->bios));  // (48 KB: all three parts of slot 0)
	if (logo) {
		memcpy(o->bios + 0x8000, logo, logoSize < 0x4000 ? logoSize : 0x4000);
	}
	o->msx2 = o->plus = o->open = false;
	turboOff(o);
	return true;
}

static void setRom(uint8_t* to, size_t size, const uint8_t* from, size_t given, uint8_t fill) {
	memset(to, fill, size);
	memcpy(to, from, given < size ? given : size);
}

bool msx2SetBios(struct Msx* o, const uint8_t* bios, size_t size, const uint8_t* sub, size_t subSize) {
	if (!bios || size < 0x8000 || !sub || subSize < 0x4000) {
		return false;
	}
	memset(o->bios, 0xFF, sizeof(o->bios));
	memcpy(o->bios, bios, size < sizeof(o->bios) ? 0x8000 : sizeof(o->bios));  // (48 KB: all three parts of slot 0)
	memcpy(o->subBios, sub, 0x4000);
	o->msx2 = true, o->plus = o->open = false;
	turboOff(o);
	return true;
}

// The letters, the date, the picture's rate and the keyboard, and what it says of them: all 0 in Japan
static void openBiosFrom(struct Msx* o, bool japanese, unsigned keys) {
	if (japanese) {
		o->bios[0x2B] = o->bios[0x2C] = 0;
		memcpy(o->bios + (o->bios[4] | o->bios[5] << 8), openLetters, sizeof(openLetters));
		memcpy(o->bios + keys, openKeys, sizeof(openKeys));
	}
}

void msxSetOpenBios(struct Msx* o, bool japanese) {
	setRom(o->bios, sizeof(o->bios), openBios, sizeof(openBios), 0xFF);
	openBiosFrom(o, japanese, OPEN_KEYS);
	if (japanese) {
		memcpy(o->bios + 0x0DA5, openKeys, 96);  // (a copy for programs that read the keyboard themselves)
	}
	o->msx2 = o->plus = false, o->open = true;
	turboOff(o);
}

void msx2SetOpenBios(struct Msx* o, bool japanese, bool plus) {
	setRom(o->bios, sizeof(o->bios), openBios2, sizeof(openBios2), 0xFF);
	openBiosFrom(o, japanese, OPEN_KEYS2);
	setRom(o->subBios, 0x4000, openSub, sizeof(openSub), 0xFF);
	o->bios[0x2D] = plus ? 2 : 1;  // (it asks itself which it is)
	o->msx2 = o->open = true, o->plus = plus;
	turboOff(o);
}

// What a turbo R's has of its own, over an MSX2's main ROM and sub-ROM, and its drive's ROM
void msxOpenTurbo(uint8_t* bios, uint8_t* disk, uint8_t* sub) {
	for (size_t i = 0; i < sizeof(openTurbo) / sizeof(openTurbo[0]); i++) {
		bios[openTurbo[i][0]] = (uint8_t) openTurbo[i][1];
	}
	for (size_t i = 0; i < sizeof(openTurboSub) / sizeof(openTurboSub[0]); i++) {
		sub[openTurboSub[i][0]] = (uint8_t) openTurboSub[i][1];
	}
	memcpy(disk, openTurboDisk, sizeof(openTurboDisk));
	memcpy(disk + 0x4000, openDos2, sizeof(openDos2));  // (its second bank is MSX-DOS 2's kernel)
}

// The open BIOS's share of an Arabic MSX, in the slot of the machine's own ROM
bool msxSetOpenArabic(struct Msx* o) {
	static uint8_t rom[0x8000];
	setRom(rom, sizeof(rom), openArabic, sizeof(openArabic), 0xFF);
	o->arabic = o->cart[1].type == CART_NONE && msxInsert(o, 1, rom, sizeof(rom), CART_PLAIN);
	return o->arabic;
}

bool msxSetKanjiBasic(struct Msx* o, const uint8_t* rom, size_t size) {
	o->hasKanjiBasic = rom && size == sizeof(o->kanjiBasic) && rom[0] == 'A' && rom[1] == 'B';
	if (o->hasKanjiBasic) {
		memcpy(o->kanjiBasic, rom, size);
	}
	return o->hasKanjiBasic;
}

void msxSetOpenKanjiBasic(struct Msx* o) {
	setRom(o->kanjiBasic, sizeof(o->kanjiBasic), openKanji, sizeof(openKanji), 0xFF);
	o->hasKanjiBasic = true;
}

bool msxSetMusicRom(struct Msx* o, const uint8_t* rom, size_t size) {
	if (!rom) {
		setRom(o->musicRom, sizeof(o->musicRom), openMusic, sizeof(openMusic), 0xFF);
	} else if (size != sizeof(o->musicRom) || memcmp(rom + 0x18, "APRLOPLL", 8)) {
		return false;  // (what programs look for to know it's built in and always answers)
	} else {
		memcpy(o->musicRom, rom, size);
	}
	o->music = true;
	return true;
}

bool msxSetDiskRom(struct Msx* o, const uint8_t* rom, size_t size) {
	if (o->turbo) {
		return false;  // (it has its own)
	}
	o->disk = false;
	if (!rom) {
		return true;
	}
	if (size != sizeof(o->diskRom) || rom[0] != 'A' || rom[1] != 'B') {
		return false;
	}
	// Whose it is shows in where its program looks for the registers
	bool drive = false, lines = false, national = false, status = false, control = false, motors = false, state = false;
	for (size_t i = 0; i + 2 < size; i++) {
		bool const load = rom[i] == 0x3A || rom[i] == 0x32 || rom[i] == 0x21;
		drive |= load && rom[i + 1] == 0xFD && rom[i + 2] == 0x7F;
		motors |= rom[i] == 0x32 && rom[i + 1] == 0xF9 && rom[i + 2] == 0x7F;
		state |= rom[i] == 0x3A && rom[i + 1] == 0xFA && rom[i + 2] == 0x7F;
		national |= load && rom[i + 1] == 0xBC && rom[i + 2] == 0x7F;
		lines |= (load || rom[i] == 0x11 || rom[i] == 0x01) && rom[i + 1] == 0xFF && (rom[i + 2] == 0x7F || rom[i + 2] == 0xBF);
		status |= rom[i] == 0xDB && rom[i + 1] == 0xD0;
		control |= rom[i] == 0xD3 && rom[i + 1] == 0xD4;
	}
	if (drive && lines) {
		o->diskKind = MSX_DISK_PHILIPS;
	} else if (national) {
		o->diskKind = MSX_DISK_NATIONAL;
	} else if (motors && state) {
		o->diskKind = MSX_DISK_PANASONIC;
		turboDiskDrives(o);
	} else if (status && control) {
		o->diskKind = MSX_DISK_MICROSOL;
	} else {
		return false;
	}
	memcpy(o->diskRom, rom, size);
	o->drives.heads[0] = 2, o->drives.heads[1] = 0;
	o->drives.cylinders = MSX_CYLINDERS;
	o->drives.kind = WD179X_2793;
	// (B0470865 reads right after it starts the motor, and goes over its own program if it's told the drive isn't ready)
	o->drives.alwaysReady = o->diskKind == MSX_DISK_MICROSOL;
	o->disk = true;
	return true;
}

bool msxSetOpenDiskRom(struct Msx* o) {
	uint8_t rom[0x4000];
	setRom(rom, sizeof(rom), openDisk, sizeof(openDisk), 0xFF);
	return msxSetDiskRom(o, rom, sizeof(rom));
}

void msxSetDisk(struct Msx* o, struct ArqDisk* disk, bool protect) {
	o->drives.disk[0] = disk;
	o->drives.protect[0] = protect;
	wd179xChanged(&o->d.fdc);
	o->turboDrives.disk[0] = disk;
	o->turboDrives.protect[0] = protect;
	if (o->turbo) {
		upd765Changed(&o->t.fdc, &o->turboDrives);
		o->t.changed |= 1;
	} else if (o->diskKind == MSX_DISK_PANASONIC) {
		upd765Changed(&o->t.fdc, &o->turboDrives);
	}
}

static bool isIn(const uint32_t* disks, size_t count, uint32_t crc) {
	for (size_t i = 0; i < count; i++) {
		if (disks[i] == crc) {
			return true;
		}
	}
	return false;
}

bool msxWantsCtrl(uint32_t crc) {
	static const uint32_t disks[] = {
#include "ctrl.inc"
	};
	return isIn(disks, sizeof(disks) / sizeof(*disks), crc);
}

bool msxWantsArabic(uint32_t crc) {
	static const uint32_t carts[] = {
		0x36477F60,  // (for an MSX2)
#include "arabic.inc"
	};
	return isIn(carts, sizeof(carts) / sizeof(*carts), crc);
}

bool msxWantsTurbo(uint32_t crc) {
	static const uint32_t disks[] = {
#include "turbor.inc"
	};
	return isIn(disks, sizeof(disks) / sizeof(*disks), crc);
}

bool msxWantsPlus(uint32_t crc) {
	static const uint32_t disks[] = {
#include "plus.inc"
	};
	return isIn(disks, sizeof(disks) / sizeof(*disks), crc);
}

// 96811CC3 stops with an interface whose ROM, to read into 4000-7FFF, takes the memory at 8000 away with interrupts
// on, as Philips's does: its own interrupt's program is there. 2990B188 waits for ever with those that have a WD2793.
// 4A821B70 has its stack where Philips's keeps its own while the drive still turns.
bool msxWantsPanasonic(uint32_t crc) {
	return crc == 0x96811CC3 || crc == 0x2990B188 || crc == 0x4A821B70;
}

// A Brazilian disk that reads itself by Microsol's ports, and calls what's left of its first sector where that
// interface's ROM has read it
bool msxWantsMicrosol(uint32_t crc) {
	return crc == 0xB0470865;
}

// A cartridge that calls its upper half before it's put there, which the Japanese BIOS leaves so that it works
bool msxWantsJapanese(uint32_t crc) {
	return crc == 0x9EBD4CF0;
}

// (a conversion made in Spain of a Japanese game, that names the machines it's for: a Japanese one's BASIC stops it)
bool msxWantsInternational(uint32_t crc) {
	return crc == 0x1B2834E3;
}

// Disks that came with Konami's sound cartridge or ask for one with an SCC, by MAME's software lists, and those found to
// play on it or fill its memory. Others take it for something else, and stop or go wrong with it in
bool msxWantsSoundCart(uint32_t crc) {
	static const uint32_t disks[] = {
		0x022A8AB4, 0x06D5E953, 0x19D9E9D1, 0x2099513A, 0x21F57597, 0x3C1FEC87, 0x45E900C9, 0x46F2047D, 0x599BE48A,
		0x718FA491, 0x74DF1878, 0x79879196, 0x7F3987B0, 0x9A277E94, 0xA9633544, 0xAACCA32D, 0xAC12EB55, 0xAC5474DF,
		0xBFAB140F, 0xD1AE967C, 0xDB1F5926, 0xE7AFB254, 0xEC0ECD55, 0xFAACF3A6,
	};
	return isIn(disks, sizeof(disks) / sizeof(*disks), crc);
}

// Tapes found to stop with the RAM in slot 3 and go on with it in 2. Several are by one maker who put it there
bool msxWantsSlot2(uint32_t crc) {
	static const uint32_t tapes[] = {
		0x0F2F5296, 0x11B75F83, 0x2CED249D, 0x5ACE93ED, 0x5EAD1F9D, 0x7EC002EA, 0x81F85C69, 0x89517540, 0x8B2FF75A,
		0x994EB452, 0xBF2678D3,
		0xB0470865,  // (a disk)
		0x52E694AB,  // (a cartridge that clears the bits of the slot register that would be 3)
	};
	return isIn(tapes, sizeof(tapes) / sizeof(*tapes), crc);
}

// Tapes for an MSX2, or for its 128 KB, by MAME's software lists
bool msxTapeWantsMsx2(uint32_t crc) {
	return crc == 0x5399FD47 || crc == 0x58523F94 || crc == 0xFCED9743 || crc == 0xE3BD39B3 || crc == 0x5383BA81;
}

// Every condition in this one's set asks for 15 at FFEF, where an MSX2's BIOS keeps the V9938's palette register
// The second one's own data runs over BASIC's stack, which an MSX's BIOS doesn't get over and an MSX2's does
bool msxCartSetWantsMsx2(uint32_t crc) {
	return crc == 0xAAE7028B || crc == 0x9EBD4CF0;
}

void msxPoke(struct Msx* o, int segment, uint16_t address, uint8_t v) {
	if (o->msx2) {
		unsigned const at = segment < 0 ? o->m2.segment[address >> 14] : (unsigned) segment;
		(o->turbo ? o->t.ram : o->m2.ram)[at % ramSegments(o) * 0x4000u + (address & 0x3FFF)] = v;
	} else if (segment < 0) {
		o->m.ram[MSX_RAM_AT(address)] = v;
	}
}

// Disks whose loaders set slot 3's register for the machine they were made on, or by its first part being the RAM
int msxRamPartFor(uint32_t crc) {
	static const uint32_t first[] = {
		0x2D757773, 0x668685FA, 0x8AF5521E, 0xB0042660, 0xC4AD48D7, 0xE5814AC4, 0xE9993ECA, 0xEBC63EBE, 0xEBED543B,
		0xFF6FB346,
	};
	static const uint32_t fourth[] = {
		0x02C44970, 0x301256E9, 0x439FBAB5, 0x5E386605, 0x69DF3813, 0x6BAE02D9, 0xB0FA7831, 0xB198FB54, 0xB67623FC,
		0xBBE930E4, 0xCD87FD55, 0xD4405935, 0xDA04542F, 0xDC80CF50, 0xE4BF245F, 0xE7369009, 0xF01A0AF0, 0xF3CBD681,
	};
	return isIn(first, sizeof(first) / sizeof(*first), crc) ? 0 : isIn(fourth, sizeof(fourth) / sizeof(*fourth), crc) ? 3 : 2;
}

// Disks that play on an MSX and stop on an MSX2, whichever part its RAM is in
bool msxDiskWantsMsx(uint32_t crc) {
	static const uint32_t disks[] = {
		0x019D09B0, 0x04B36C79, 0x37C55BB3, 0x4982E03F, 0x4A821B70, 0x4AE7652E, 0x4E08BD31, 0x51264160, 0x58DE2F4D, 0x60FED079,
		0x7262C09F, 0x8CCE9F21, 0x8DA2F456, 0xEA839104, 0x94C2822F, 0xA9C05807, 0xB0470865, 0xCF0C83BC, 0xEE86DC5C, 0xF1C0D444,
	};
	return isIn(disks, sizeof(disks) / sizeof(*disks), crc);
}

struct MsxPad msxPadFor(uint32_t crc) {
	static const struct MsxPad games[] = {
#include "pads.inc"
	};
	for (size_t i = 0; i < sizeof(games) / sizeof(*games); i++) {
		if (games[i].crc == crc) {
			return games[i];
		}
	}
	return (struct MsxPad) { crc, -1, false, false };
}

int msxDeviceFor(uint32_t crc) {
	// (each has been seen to follow it)
	static const uint32_t mouse[] = {
		0x0B47D718, 0x13D533A4, 0x2255AF44, 0x2FFB49C3, 0x325BB241, 0x33C37313, 0x3735F401, 0x3D319C50, 0x481D4290,
		0x49502478, 0x4F69A06C, 0x576A52E2, 0x5BD0508C, 0x6E878ECE, 0x73F59C09, 0x961EC22B, 0x9B447E70, 0x9F852807,
		0xA3AB0257, 0xAA9B895F, 0xB7E86DAF, 0xD59783FA, 0xDAC04ED9, 0xE01BADEE, 0xE3B6DDD1,
	};
	static const uint32_t dial[] = { 0x00D36AF6, 0xC9A22DFC };
	// (these two kinds by MAME's software list)
	static const uint32_t gunstick[] = { 0x0CB203BB, 0x22A9DB2C, 0x7207239A, 0x8DE38F01, 0xA8D056D6 };
	return isIn(mouse, sizeof(mouse) / sizeof(*mouse), crc) ? MSX_MOUSE :
		isIn(dial, sizeof(dial) / sizeof(*dial), crc) ? MSX_DIAL : isIn(gunstick, sizeof(gunstick) / sizeof(*gunstick), crc) ? MSX_GUNSTICK :
		crc == 0x2526E568 ? MSX_LASER : MSX_JOYSTICK;
}

bool msxInsert(struct Msx* o, int slot, const uint8_t* rom, size_t size, enum CartType type) {
	return cartLoad(&o->cart[slot], rom, size, type);
}

void msxSoundCart(struct Msx* o, int slot) {
	for (int n = 0; n < 2; n++) {
		if (o->cart[n].type == CART_SOUND) {
			cartUnload(&o->cart[n]);
		}
	}
	if (slot >= 0 && (!slot || o->msx2 || !o->disk)) {
		struct Cart* const c = &o->cart[slot];
		cartUnload(c);
		c->type = CART_SOUND;
		c->crc = 0x53434349;  // (its name in a state: SCCI)
		c->ram = o->soundRam;
	}
}

void msxUnload(struct Msx* o) {
	cartUnload(&o->cart[0]);
	cartUnload(&o->cart[1]);
	if (o->turbo) {
		turboOff(o);
		o->msx2 = o->plus = false;
	}
}

void msxReset(struct Msx* o) {
	struct MsxMachine* const m = &o->m;
	msx = o;
	z80Reset();
	(void) z80Nmi;
	m->vdp.lines = o->pal ? TMS9918_LINES_PAL : TMS9918_LINES_NTSC;
	msxVdpPower(o);
	if (o->msx2 || o->open) {
		// (An MSX2's BIOS sets the VDP to 50 or 60 Hz by bit 7 of this byte, which is what tells the regions' machines apart,
		// and arqMSX's own times keys and notes by it on an MSX too)
		o->bios[0x2B] = (uint8_t) ((o->bios[0x2B] & 0x7F) | (o->pal ? 0x80 : 0));
	}
	if (o->msx2) {
		msxVdp2Power(o);
		o->m2.vdp.v9958 = o->plus;
		o->m2.subslots = 0;
		o->m2.devices = 0;
		for (int i = 0; i < 4; i++) {
			o->m2.segment[i] = (uint8_t) (3 - i);
		}
	}
	o->z80Clocks = MSX_CPU - o->faster;
	m->irq = 0;
	m->vdpClock = m->clock;
	msxPsgPower(&m->psg);
	msxPsgPower(&m->cartPsg);
	m->portA = m->portC = 0;
	m->control = 0x9B;
	m->printed = 0x80, m->strobe = 1;
	memset(&o->f, 0, sizeof(o->f));
	msxOpllPower(&o->f.chip);
	o->f.left = MUSIC_CLOCKS;
	audioPower(o);
	moonPower(o);
	unitPower(o);
	serialPower(o);
	gfxPower(o);
	tapePower(o);
	cartReset(&o->cart[0], &m->cart[0]);
	cartReset(&o->cart[1], &m->cart[1]);
	if (o->turbo) {
		o->firmware[0x5002B] = o->bios[0x2B];
		o->d.read = 0;
		o->d.clock = m->clock;
		turboReset(o);
		msx = o;
	} else if (o->disk) {
		o->d.side = o->d.control = o->d.read = 0;
		o->d.clock = m->clock;
		if (o->diskKind == MSX_DISK_PANASONIC) {
			panasonicDiskReset(o);
		} else {
			diskSelect(o);
			wd179xReset(&o->d.fdc, &o->drives);
		}
	}
	msxMapMemory(o);
}

void msxPower(struct Msx* o) {
	struct MsxMachine* const m = &o->m;
	// A cartridge's battery keeps its RAM
	static uint8_t kept[2][CART_SRAM_MAX];
	for (int n = 0; n < 2; n++) {
		memcpy(kept[n], m->cart[n].sram, CART_SRAM_MAX);
	}
	memset(m, 0, sizeof(*m));
	memset(&o->d, 0, sizeof(o->d));
	memset(&o->t.fdc, 0, sizeof(o->t.fdc));
	memset(o->soundRam, 0, sizeof(o->soundRam));
	for (int n = 0; n < 2; n++) {
		memcpy(m->cart[n].sram, kept[n], CART_SRAM_MAX);
	}
	msx = o;
	if (o->msx2) {
		static uint8_t settings[2][13];
		memcpy(settings, o->m2.rtc.block[2], sizeof(settings));
		memset(&o->m2, 0, sizeof(o->m2));
		memcpy(o->m2.rtc.block[2], settings, sizeof(settings));
		// Port F4 comes up as zeros or as ones by the machine, and its BIOS complements what it reads of the ones
		for (int i = 0; i < 0x7FFE; i++) {
			o->m2.started |= o->bios[i] == 0xDB && o->bios[i + 1] == 0xF4 && o->bios[i + 2] == 0x2F ? 0xFF : 0;
		}
		const int* const d = o->date;
		if (d[0]) {
			rp5c01Set(&o->m2.rtc, d[0], d[1], d[2], d[3], d[4], d[5], d[6]);
		} else {
			rp5c01Set(&o->m2.rtc, 1988, 1, 1, 5, 0, 0, 0);
		}
		o->m2.rtc.left = (int32_t) MSX_CRYSTAL;
	}
	portPower(o);
	z80Power(MOSFET_NMOS);
	if (o->turbo) {
		turboPower(o);
	}
	msxReset(o);
}

static bool hasSoundCart(const struct Msx* o) {
	return o->cart[0].type == CART_SOUND || o->cart[1].type == CART_SOUND;
}

static size_t turboAt(const struct Msx* o) {
	return sizeof(stateMagic) + 8 + sizeof(struct MsxMachine) + (o->msx2 ? sizeof(struct Msx2Machine) : 0);
}

// The kind of machine, with Moonsound and the Graphics9000 or not
static uint8_t stateKind(const struct Msx* o) {
	return (uint8_t) ((o->moon ? 0x80 : 0) | (o->gfx ? 8 : 0)) | (uint8_t) (o->turbo ? '4' : o->plus ? '3' : o->msx2 ? (o->ramPart == 2 ? 'P' : o->ramPart == 3 ? 'Q' : '2') : ramInSlot2(o) ? 'S' : '1');
}

// Where MSX-MUSIC and the sound cartridge's RAM are in a state
static size_t musicAt(const struct Msx* o) {
	return turboAt(o) + (o->turbo ? sizeof(struct MsxTurbo) : 0);
}

static size_t audioAt(const struct Msx* o) {
	return musicAt(o) + (hasMusic(o) ? sizeof(struct MsxMusic) : 0);
}

static size_t moonAt(const struct Msx* o) {
	return audioAt(o) + (o->audio ? sizeof(struct MsxAudio) : 0);
}

static size_t gfxAt(const struct Msx* o) {
	return moonAt(o) + (o->moon ? sizeof(struct MsxMoon) : 0);
}

static size_t unitAt(const struct Msx* o) {
	return gfxAt(o) + (o->gfx ? sizeof(struct MsxGfx) + GFX_PICTURES : 0);
}

static size_t serialAt(const struct Msx* o) {
	return unitAt(o) + (msxHasUnit(o) ? sizeof(struct MsxUnit) : 0);
}

static size_t tapeAt(const struct Msx* o) {
	return serialAt(o) + (msxHasSerial(o) ? sizeof(struct MsxSerial) : 0);
}

static size_t soundRamAt(const struct Msx* o) {
	return tapeAt(o) + (o->tape ? sizeof(struct MsxTape) : 0);
}

static size_t flashStateAt(const struct Msx* o) {
	return soundRamAt(o) + (hasSoundCart(o) ? CART_SOUND_RAM : 0);
}

static size_t diskStateAt(const struct Msx* o) {
	return flashStateAt(o) + o->cart[0].flashSize + o->cart[1].flashSize;
}

static bool hasPanasonicDisk(const struct Msx* o) {
	return o->disk && o->diskKind == MSX_DISK_PANASONIC;
}

static size_t rowStateAt(const struct Msx* o) {
	return diskStateAt(o) + (o->disk ? sizeof(struct MsxDisk) : 0) + (hasPanasonicDisk(o) ? sizeof(struct Upd765) + 2 : 0);
}

// The picture's line that's being drawn: the instruction that a frame ends in can have drawn the first dots of the next
// one's. NULL for none
static uint8_t* rowDrawn(struct Msx* o, size_t* size) {
	*size = o->msx2 ? MSX2_WIDTH * sizeof(uint16_t) : MSX_WIDTH;
	int32_t const at = o->msx2 ? o->m2.vdp.row : o->m.vdp.dac.output;
	int32_t const most = o->msx2 ? MSX2_WIDTH * (MSX_HEIGHT - 1) : MSX_WIDTH * MSX_HEIGHT;
	return at < 0 || at > most ? NULL : o->msx2 ? (uint8_t*) (o->picture2 + at) : o->picture + at;
}

size_t msxStateSize(const struct Msx* o) {
	return rowStateAt(o) + (o->msx2 ? MSX2_WIDTH * sizeof(uint16_t) : MSX_WIDTH);
}

// What's in it beside the machine: a drive, MSX-MUSIC, both, those with MSX-AUDIO, and all of them with a tape
static uint8_t stateParts(const struct Msx* o) {
	char const parts = "0DMBadmbTUVWtuvw"[(o->disk ? 1 : 0) + (hasMusic(o) ? 2 : 0) + (o->audio ? 4 : 0) + (o->tape ? 8 : 0)];
	return (uint8_t) (parts | (hasPanasonicDisk(o) ? 0x80 : 0));
}

void msxSaveState(const struct Msx* o, uint8_t* out) {
	memcpy(out, stateMagic, sizeof(stateMagic));
	memcpy(out + 8, &o->cart[0].crc, 4);
	memcpy(out + 12, &o->cart[1].crc, 4);
	memcpy(out + 16, &o->m, sizeof(o->m));
	if (o->msx2) {
		memcpy(out + 16 + sizeof(o->m), &o->m2, sizeof(o->m2));
	}
	if (o->turbo) {
		memcpy(out + turboAt(o), &o->t, sizeof(o->t));
	}
	out[7] = stateKind(o);
	out[6] = stateParts(o);
	if (hasMusic(o)) {
		memcpy(out + musicAt(o), &o->f, sizeof(o->f));
	}
	if (o->audio) {
		memcpy(out + audioAt(o), &o->a, sizeof(o->a));
	}
	if (o->moon) {
		memcpy(out + moonAt(o), &o->o, sizeof(o->o));
	}
	if (o->gfx) {
		memcpy(out + gfxAt(o), &o->g, sizeof(o->g));
		gfxSavePictures(o, out + gfxAt(o) + sizeof(o->g));
	}
	if (msxHasUnit(o)) {
		memcpy(out + unitAt(o), &o->u, sizeof(o->u));
	}
	if (msxHasSerial(o)) {
		memcpy(out + serialAt(o), &o->s, sizeof(o->s));
	}
	if (o->tape) {
		memcpy(out + tapeAt(o), &o->c, sizeof(o->c));
	}
	if (hasSoundCart(o)) {
		memcpy(out + soundRamAt(o), o->soundRam, CART_SOUND_RAM);
	}
	for (int n = 0, at = 0; n < 2; at += (int) o->cart[n++].flashSize) {
		if (o->cart[n].flash) {
			memcpy(out + flashStateAt(o) + at, o->cart[n].flash, o->cart[n].flashSize);
		}
	}
	if (o->disk) {
		uint8_t* const at = out + diskStateAt(o);
		memcpy(at, &o->d, sizeof(o->d));
		if (hasPanasonicDisk(o)) {
			memcpy(at + sizeof(o->d), &o->t.fdc, sizeof(o->t.fdc));
			at[sizeof(o->d) + sizeof(o->t.fdc)] = o->t.motors;
			at[sizeof(o->d) + sizeof(o->t.fdc) + 1] = o->t.control;
		}
	}
	size_t size;
	const uint8_t* const row = rowDrawn((struct Msx*) o, &size);
	memset(out + rowStateAt(o), 0, size);
	if (row) {
		memcpy(out + rowStateAt(o), row, size);
	}
}

bool msxLoadState(struct Msx* o, const uint8_t* in, size_t size) {
	if (size < msxStateSize(o) || memcmp(in, stateMagic, 6) || in[6] != stateParts(o) || in[7] != stateKind(o) || memcmp(in + 8, &o->cart[0].crc, 4) ||
		memcmp(in + 12, &o->cart[1].crc, 4)) {
		return false;
	}
	struct MsxMachine* const m = &o->m;
	memcpy(m, in + 16, sizeof(*m));
	msx = o;
	// A crafted state's fields into the range the machine gives them
	z80Loaded();
	if (o->msx2) {
		memcpy(&o->m2, in + 16 + sizeof(*m), sizeof(o->m2));
		for (int i = 0; i < 4; i++) {
			o->m2.segment[i] &= (uint8_t) (ramSegments(o) - 1);
		}
		for (int i = 0; i < 2; i++) {
			o->m2.kanjiAt[i] &= 0x1FFFF;
		}
		rp5c01Loaded(&o->m2.rtc, (int32_t) MSX_CRYSTAL);
	}
	if (!o->msx2) {  // (an MSX2 has no TMS9918: its stays as the state has it)
		m->vdp.lines = o->pal ? TMS9918_LINES_PAL : TMS9918_LINES_NTSC;
	}
	msxVdpLoaded(o);
	if (o->msx2) {
		o->m2.vdp.v9958 = o->plus;
		msxVdp2Loaded(o);
		o->pal = o->m2.vdp.reg[9] & 2;
	}
	msxPsgLoaded(&m->psg);
	msxPsgLoaded(&m->cartPsg);
	m->psg.address &= 15, m->cartPsg.address &= 15;
	// (An MSX2's frame is measured from the VDP's clock, so that's seen to first)
	if (m->vdpClock < -MSX_LINE || m->vdpClock > MSX_LINE * (TMS9918_LINES_PAL + 1)) {
		m->vdpClock = 0;
	}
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
	int32_t* const sums[] = { &m->sampleSum, &m->filterIn, &m->filterOut, &m->sideSum, &m->sideIn, &m->sideOut };
	for (int i = 0; i < 6; i++) {
		if (*sums[i] < -most || *sums[i] > most) {
			*sums[i] = 0;
		}
	}
	m->irq = m->irq != 0;
	portLoaded(o, frame);
	if (o->disk) {
		struct MsxDisk* const d = &o->d;
		const uint8_t* const at = in + diskStateAt(o);
		memcpy(d, at, sizeof(*d));
		d->clock = d->clock < -MSX_LINE || d->clock > frame ? m->clock : d->clock;
		d->rest = d->rest < 0 || d->rest >= 945 ? 0 : d->rest;
		d->side &= 1;
		d->read = d->read < MSX_CTRL_FRAMES ? d->read : MSX_CTRL_FRAMES;
		if (o->turbo) {
			memset(&d->fdc, 0, sizeof(d->fdc));  // (it has another)
		} else if (hasPanasonicDisk(o)) {
			memset(&d->fdc, 0, sizeof(d->fdc));
			memcpy(&o->t.fdc, at + sizeof(*d), sizeof(o->t.fdc));
			o->t.motors = at[sizeof(*d) + sizeof(o->t.fdc)];
			o->t.control = at[sizeof(*d) + sizeof(o->t.fdc) + 1];
			panasonicDiskLoaded(o);
		} else {
			wd179xLoaded(&d->fdc, &o->drives);
			diskSelect(o);
		}
	}
	if (o->turbo) {
		memcpy(&o->t, in + turboAt(o), sizeof(o->t));
		turboLoaded(o, frame);
		msx = o;
	}
	if (hasMusic(o)) {
		struct MsxMusic* const f = &o->f;
		memcpy(f, in + musicAt(o), sizeof(*f));
		msxOpllLoaded(&f->chip);
		f->left = f->left < 1 || f->left > MUSIC_CLOCKS ? MUSIC_CLOCKS : f->left;
		f->output = f->output < -65536 || f->output > 65536 ? 0 : f->output;
		f->used = f->used != 0;
	}
	if (o->audio) {
		memcpy(&o->a, in + audioAt(o), sizeof(o->a));
		audioLoaded(o);
	}
	if (o->moon) {
		memcpy(&o->o, in + moonAt(o), sizeof(o->o));
		moonLoaded(o);
	}
	if (o->gfx) {
		memcpy(&o->g, in + gfxAt(o), sizeof(o->g));
		gfxLoaded(o, frame);
		gfxLoadPictures(o, in + gfxAt(o) + sizeof(o->g));
	}
	if (msxHasUnit(o)) {
		memcpy(&o->u, in + unitAt(o), sizeof(o->u));
		unitLoaded(o);
	}
	if (msxHasSerial(o)) {
		memcpy(&o->s, in + serialAt(o), sizeof(o->s));
		serialLoaded(o);
	}
	if (o->tape) {
		memcpy(&o->c, in + tapeAt(o), sizeof(o->c));
		tapeLoaded(o, frame);
	}
	if (hasSoundCart(o)) {
		memcpy(o->soundRam, in + soundRamAt(o), CART_SOUND_RAM);
	}
	for (int n = 0, at = 0; n < 2; at += (int) o->cart[n++].flashSize) {
		if (o->cart[n].flash) {
			memcpy(o->cart[n].flash, in + flashStateAt(o) + at, o->cart[n].flashSize);
		}
	}
	cartLoaded(&o->cart[0], &m->cart[0]);
	cartLoaded(&o->cart[1], &m->cart[1]);
	msxMapMemory(o);
	size_t length;
	uint8_t* const row = rowDrawn(o, &length);
	if (row) {
		memcpy(row, in + rowStateAt(o), length);
	}
	return true;
}
