/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#include "machine.h"

#include <stdlib.h>
#include <string.h>

// The MSX turbo R's own parts, after ASCII's turbo R Technical Handbook, Toshiba's TC8566AF data sheet and, for
// where Panasonic's FS-A1GT has its ROMs and registers, MAME's notes. What the R800's accesses take is in r800.h's
// sources: a slot's bus runs at half its clock, and it goes on while that finishes.

static struct Msx* msx;

enum { BUS_DRAM, BUS_ROM, BUS_SLOT };
// The R800's cycles: a ROM's of the machine, a slot's until the R800 goes on and until the bus is free; a port's;
// and those from one of the VDP's ports to its next
enum { ROM_CYCLES = 3, SLOT_CYCLES = 4, SLOT_BUSY = 6, PORT_CYCLES = 6, PORT_BUSY = 8, VDP_CYCLES = 62 };
// What an 8272 takes to be ready for a command's next byte, in nanoseconds
enum { COMMAND_BUSY = 12000 };
// The timer counts every 28 of the R800's cycles
enum { TIMER_CLOCKS = 42 };
// Where the ROMs are in the firmware
enum { ROM_OPTION = 0x48000, ROM_BIOS = 0x50000, ROM_DISK = 0x60000, ROM_SUB = 0x70000, ROM_KANJI = 0x74000, ROM_MUSIC = 0x7C000 };
// The S1990's register 6: the Z80 runs, and the ROMs are read from ROM (else the last 64 KB of the RAM is in their
// place, and can't be written)
enum { CPU_Z80 = 0x20, CPU_ROM = 0x40 };
// Port A5: written levels are heard at once, and the machine's sound is on
enum { PCM_DIRECT = 0x01, PCM_ON = 0x02 };

static uint64_t now(const struct Msx* o) {
	return o->t.base + (uint64_t) (int64_t) o->m.clock;
}

// The PCM's counter, at 15.75 kHz: every 7500/11 clocks
// The pause key: whether it's on (what port A7 has in bit 0) and still down, kept with what's written to the port
enum { PAUSE_Z80_WAITS = 2, PAUSE_WRITTEN = 0x83, PAUSE_ON = 0x10, PAUSE_DOWN = 0x20 };

static uint64_t pcmTick(uint64_t time) {
	return time * 11 / 7500;
}

// --- The memory

static bool inDram(const struct Msx* o) {
	return !(o->t.reg[6] & CPU_ROM);
}

void turboMap(struct Msx* o, unsigned block) {
	struct MsxTurbo* const t = &o->t;
	unsigned const page = block >> 1, slot = o->m.portA >> (page * 2) & 3, half = (block & 1) * 0x2000u;
	o->bus[block] = BUS_SLOT;
	if (slot == 1 || slot == 2) {
		return;
	}
	const uint8_t* from = NULL;
	uint8_t* to = NULL;
	o->bus[block] = BUS_ROM;
	unsigned const sub = (slot ? o->m2.subslots : t->subslots) >> (page * 2) & 3;
	uint8_t* const shadow = t->ram + TURBO_RAM - 0x10000;
	switch (slot << 2 | sub) {
	case 0:
		if (page < 2) {
			from = (inDram(o) ? shadow : o->firmware + ROM_BIOS) + block * 0x2000;
			o->bus[block] = inDram(o) ? BUS_DRAM : BUS_ROM;
			} else if (page == 2 && o->open) {
			from = o->firmware + ROM_BIOS + block * 0x2000;  // (the open BIOS's has a third part there)
		}
		break;
	case 2:
		if (page == 1 && o->music && !msxHasFmPac(o)) {
			from = o->firmware + ROM_MUSIC + half;
		}
		break;
	case 3:
		if (page == 1) {
			from = o->firmware + ROM_OPTION + half;
		}
		break;
	case 12: {
		uint8_t* const ram = t->ram + o->m2.segment[page] * 0x4000u + half;
		from = ram;
		to = inDram(o) && ram >= shadow ? NULL : ram;
		o->bus[block] = BUS_DRAM;
		break;
	}
	case 13:
		if (page < 3) {
			bool const dram = page < 2 && inDram(o);
			from = (dram ? shadow + 0x8000 : o->firmware + ROM_SUB) + block * 0x2000;
			o->bus[block] = dram ? BUS_DRAM : BUS_ROM;
		}
		break;
	case 14:
		// (The 8 KB with the registers in are read the slow way)
		from = block == 2 ? o->firmware + ROM_DISK + t->diskBank * 0x4000u : NULL;
		break;
	case 15: {
		unsigned const bank = t->bank[block];
		if (bank >= 0x180) {
			from = to = t->ram + (bank - 0x180) % (TURBO_RAM / 0x2000) * 0x2000u;
			o->bus[block] = BUS_DRAM;
		} else if (bank >= 0x80 && bank < 0x80 + TURBO_SRAM / 0x2000) {
			from = to = t->sram + (bank - 0x80) * 0x2000u;
		} else if (o->firmwareSize > 0x80000 && (bank + 1) * 0x2000u <= o->firmwareSize) {
			from = o->firmware + bank * 0x2000u;
		}
		if (block == 3) {
			to = NULL;
			from = t->bankControl & 0x04 ? NULL : from;
		}
		break;
	}
	}
	o->readFrom[block] = from;
	o->writeTo[block] = to;
}

// --- The drive

void turboDiskDrives(struct Msx* o) {
	o->turboDrives.heads[0] = 2, o->turboDrives.heads[1] = 0;
	o->turboDrives.cylinders = MSX_CYLINDERS;
	o->turboDrives.clock = 4000000;
}

void turboDiskRun(struct Msx* o, uint32_t time) {
	upd765Run(&o->t.fdc, &o->turboDrives, time);
	o->d.busy = o->d.busy > time ? (uint16_t) (o->d.busy - time) : 0;
}

static uint8_t diskIn(struct Msx* o, unsigned at) {
	struct MsxTurbo* const t = &o->t;
	switch (at) {
	case 0x3FF0:
		return t->diskBank;
	case 0x3FF1: {
		// (Bits 4 and 5: the drives' disks haven't been changed)
		uint8_t const v = (uint8_t) (0x33 & ~(t->changed << 4));
		t->changed = 0;
		return v;
	}
	case 0x3FF4: {
		// Not ready for a while after each byte (its data sheet's figure 5.2.2, which doesn't say how long), but for a
		// sector's own. The ROM counts on it as it waits for the drive's motor: without, the R800 doesn't wait enough
		uint8_t const v = upd765Status(&t->fdc);
		return o->d.busy && !(v & 0x20) ? v & 0x7F : v;
	}
	case 0x3FF5:
		o->d.busy = COMMAND_BUSY;
		return upd765Read(&t->fdc);
	default:
		return 0xFF;
	}
}

static void motor(struct Msx* o) {
	upd765Motor(&o->t.fdc, o->t.motors & 0x30);
}

static void diskOut(struct Msx* o, unsigned at, uint8_t v) {
	struct MsxTurbo* const t = &o->t;
	switch (at) {
	case 0x3FF0:
		t->diskBank = v & 3;
		msxMapMemory(o);
		break;
	case 0x3FF2:
		// Bit 2: not reset; 4 and up: the drives' motors
		if (!(v & 4) || !(t->motors & 4)) {
			upd765Reset(&t->fdc);
		}
		t->motors = v;
		motor(o);
		if ((v & 0x10) && !o->d.read) {
			o->d.read = 1;
		}
		break;
	case 0x3FF3:
		// Its bits go in twos: a value and, over it, that it's to be set. Bit 0 is the end of a transfer.
		if ((v & 3) == 3 && !(t->control & 1)) {
			upd765Tc(&t->fdc);
		}
		for (unsigned i = 0; i < 8; i += 2) {
			if (v & 2u << i) {
				t->control = (uint8_t) ((t->control & ~(1u << i)) | (v & 1u << i));
			}
		}
		break;
	case 0x3FF5:
		o->d.busy = COMMAND_BUSY;
		upd765Write(&t->fdc, &o->turboDrives, v);
		break;
	}
}

// Panasonic's interface has the same controller and two registers, without the ROM's banks and the line that says a
// disk was changed: 0 and 1 are written, 2 is read and 3 is both
uint8_t panasonicDiskRead(struct Msx* o, int n) {
	return n >= 2 ? diskIn(o, 0x3FF2 + (unsigned) n) : 0xFF;
}

void panasonicDiskWrite(struct Msx* o, int n, uint8_t v) {
	if (n != 2) {
		diskOut(o, 0x3FF2 + (unsigned) n, v);
	}
}

void panasonicDiskReset(struct Msx* o) {
	o->t.motors = o->t.control = 0;
	upd765Reset(&o->t.fdc);
	motor(o);
}

void panasonicDiskLoaded(struct Msx* o) {
	upd765Loaded(&o->t.fdc, &o->turboDrives);
	motor(o);
}

// --- What isn't simply memory

static unsigned partAt(const struct Msx* o, uint16_t address) {
	unsigned const page = address >> 14, slot = o->m.portA >> (page * 2) & 3;
	return slot << 2 | ((slot ? o->m2.subslots : o->t.subslots) >> (page * 2) & 3);
}

static void diskTo(struct Msx* o);

bool turboRead(struct Msx* o, uint16_t address, uint8_t* v) {
	struct MsxTurbo* const t = &o->t;
	unsigned const part = partAt(o, address), at = address & 0x3FFF, page = address >> 14;
	if (part >= 4 && part < 12) {
		return false;
	}
	*v = 0xFF;
	if (address == 0xFFFF) {
		*v = (uint8_t) ~(part < 4 ? t->subslots : o->m2.subslots);
	} else if (part == 14 && (page == 1 || page == 2)) {
		if (at >= 0x3FF0) {
			diskTo(o);
			*v = diskIn(o, at);
		} else if (page == 1) {
			*v = o->firmware[ROM_DISK + t->diskBank * 0x4000u + at];
		}
	} else if (part == 15 && address >> 13 == 3) {
		// (Which banks are there, when they're to be read)
		if (at >= 0x3FF0 && at < 0x3FF8) {
			*v = (uint8_t) t->bank[at & 7];
		} else if (at == 0x3FF8) {
			*v = t->bank9;
		} else {
			uint8_t const kept = t->bankControl;
			t->bankControl = 0;
			turboMap(o, 3);
			*v = o->readFrom[3] ? o->readFrom[3][address & 0x1FFF] : 0xFF;
			t->bankControl = kept;
			turboMap(o, 3);
		}
	}
	return true;
}

bool turboWrite(struct Msx* o, uint16_t address, uint8_t v) {
	struct MsxTurbo* const t = &o->t;
	unsigned const part = partAt(o, address), at = address & 0x3FFF, page = address >> 14;
	if (part >= 4 && part < 12) {
		return false;
	}
	if (address == 0xFFFF) {
		*(part < 4 ? &t->subslots : &o->m2.subslots) = v;
		msxMapMemory(o);
	} else if (part == 14 && (page == 1 || page == 2) && at >= 0x3FF0) {
		// (Its ROM uses the second place to read into the memory where it is itself)
		diskTo(o);
		diskOut(o, at, v);
	} else if (part == 15 && address >> 13 == 3) {
		if (address < 0x7FF0) {
			static const uint8_t which[8] = { 0, 1, 2, 3, 4, 6, 5, 7 };
			unsigned const n = which[address >> 10 & 7];
			t->bank[n] = (uint16_t) (v | (t->bankControl & 0x10 && t->bank9 >> n & 1 ? 0x100 : 0));
		} else if (address == 0x7FF8 || address == 0x7FF9) {
			*(address & 1 ? &t->bankControl : &t->bank9) = v;
			for (unsigned n = 0; n < 8; n++) {
				t->bank[n] = (uint16_t) ((t->bank[n] & 0xFF) | (t->bankControl & 0x10 && t->bank9 >> n & 1 ? 0x100 : 0));
			}
		}
		msxMapMemory(o);
	}
	return true;
}

// The drive up to the present
static void diskTo(struct Msx* o) {
	struct MsxDisk* const d = &o->d;
	if (d->clock < o->m.clock) {
		int64_t const time = (int64_t) (o->m.clock - d->clock) * 88000 + d->rest;
		d->clock = o->m.clock;
		d->rest = (int32_t) (time % 945);
		turboDiskRun(o, (uint32_t) (time / 945));
	}
}

// --- The ports

static uint8_t midiIn(struct Msx* o, uint8_t port);
static void midiOut(struct Msx* o, uint8_t port, uint8_t v);

static void choose(struct Msx* o, uint8_t v) {
	struct MsxTurbo* const t = &o->t;
	bool const dram = (v ^ t->reg[6]) & CPU_ROM;
	t->reg[6] = v;
	if (t->fast == ((v & CPU_Z80) != 0)) {
		t->fast = !(v & CPU_Z80);
		t->busFree = t->vdpFree = t->cycles;
	}
	if (dram) {
		msxMapMemory(o);
	}
}

bool turboIn(struct Msx* o, uint8_t port, uint8_t* v) {
	struct MsxTurbo* const t = &o->t;
	switch (port) {
	case 0xA4:
		*v = (uint8_t) ((pcmTick(now(o)) - t->written) & 3);
		return true;
	case 0xA5:
		// Bit 7: the level written is under the input's, which with no microphone is always in the middle
		*v = (uint8_t) ((t->pcm & 0x1F) | (t->level < 0x80 ? 0x80 : 0));
		return true;
	case 0xA7:
		*v = t->pause & PAUSE_ON ? 1 : 0;
		return true;
	case 0xE4:
		*v = t->index;
		return true;
	case 0xE5:
		*v = t->index < 16 && t->index != 5 ? t->reg[t->index] : 0;  // (5: the switch for its own software, off)
		return true;
	case 0xE6: case 0xE7:
		*v = (uint8_t) ((now(o) - t->timer) / TIMER_CLOCKS >> (port & 1 ? 8 : 0));
		return true;
	default:
		if (port >= 0xE8 && port <= 0xEF) {
			*v = midiIn(o, port);
			return true;
		}
		return false;
	}
}

bool turboOut(struct Msx* o, uint8_t port, uint8_t v) {
	struct MsxTurbo* const t = &o->t;
	switch (port) {
	case 0xA4:
		msxSoundTo(o, o->m.clock);
		t->level = v;
		t->written = pcmTick(now(o));
		if (t->pcm & PCM_DIRECT) {
			t->heard = v;
			t->due = 0;
		} else {
			t->due = ((t->written + 1) * 7500 + 10) / 11;
		}
		return true;
	case 0xA5:
		msxSoundTo(o, o->m.clock);
		t->pcm = v & 0x1F;
		if (v & PCM_DIRECT) {
			t->heard = t->level;
			t->due = 0;
		}
		return true;
	case 0xA7:
		t->pause = (uint8_t) ((t->pause & ~PAUSE_WRITTEN) | (v & PAUSE_WRITTEN));
		return true;
	case 0xE4:
		t->index = v;
		return true;
	case 0xE5:
		if (t->index == 6) {
			choose(o, v);
		} else if (t->index < 16) {
			t->reg[t->index] = v;
		}
		return true;
	case 0xE6: case 0xE7:
		t->timer = now(o);
		return true;
	default:
		if (port >= 0xE8 && port <= 0xEF) {
			midiOut(o, port, v);
			return true;
		}
		return false;
	}
}

// --- The MIDI

// The GT's MIDI is Intel's 8251 (ports E8 and E9) and 8254 (EC to EF) at 4 MHz: counter 0 is the 8251's clock,
// counter 2 the timer, whose ticks interrupt, and counter 1 counts those. EA clears the interrupt. What's sent is the
// frontend's to play, and nothing comes.
enum { MIDI_BYTE = 3436 };  // ten bits at 31,250 a second

// The 8254's own ticks so many clocks long, 352 to every 945; and the first clock by which so many are over
static uint64_t ticksIn(uint64_t clocks) {
	return clocks / 945 * 352 + clocks % 945 * 352 / 945;
}

static uint64_t clocksOf(uint64_t ticks) {
	return ticks / 352 * 945 + (ticks % 352 * 945 + 351) / 352;
}

// How many times the timer's output has risen since it was loaded: every time round, or once in modes 0, 1, 4 and 5
static uint64_t rises(const struct Msx* o, uint64_t time) {
	uint32_t const count = o->t.counter[2].count;
	unsigned const mode = o->t.counter[2].mode & 3;
	if (!count || time < o->t.counter[2].from) {
		return 0;
	}
	uint64_t const n = ticksIn(time - o->t.counter[2].from) / count;
	return mode >= 2 ? n : n != 0;
}

int32_t turboTimerDue(const struct Msx* o) {
	const struct MsxTurbo* const t = &o->t;
	uint32_t const count = t->counter[2].count;
	if (!count || t->tick || ((t->counter[2].mode & 3) < 2 && t->ticked)) {
		return INT32_MAX;
	}
	uint64_t const due = t->counter[2].from + clocksOf((t->ticked + 1) * count) - t->base;
	return due < INT32_MAX ? (int32_t) due : INT32_MAX;
}

void turboTimer(struct Msx* o) {
	struct MsxTurbo* const t = &o->t;
	uint64_t const n = rises(o, now(o));
	if (n > t->ticked) {
		t->tick = 1;
	}
	t->ticked = n;
}

static uint8_t counterIn(struct Msx* o, unsigned n) {
	struct MsxTurbo* const t = &o->t;
	uint16_t value = t->counter[n].latch;
	if (!t->counter[n].latched) {
		uint32_t const count = t->counter[n].count;
		uint64_t const past = n == 1 ? rises(o, now(o)) - t->counter[1].from : ticksIn(now(o) - t->counter[n].from);
		value = count ? (uint16_t) (count - past % count) : 0;
	}
	bool const high = t->counter[n].bytes == 2 || (t->counter[n].bytes == 3 && (t->counter[n].second & 2));
	t->counter[n].second ^= t->counter[n].bytes == 3 ? 2 : 0;
	if (t->counter[n].bytes != 3 || high) {
		t->counter[n].latched = 0;
	}
	return (uint8_t) (high ? value >> 8 : value);
}

static void counterOut(struct Msx* o, unsigned n, uint8_t v) {
	struct MsxTurbo* const t = &o->t;
	unsigned const bytes = t->counter[n].bytes;
	if (bytes == 3 && !(t->counter[n].second & 1)) {
		t->counter[n].low = v;
		t->counter[n].second |= 1;
		return;
	}
	t->counter[n].second &= 2;
	unsigned const value = bytes == 1 ? v : v << 8 | (bytes == 3 ? t->counter[n].low : 0);
	t->counter[n].count = value ? value : 0x10000;
	t->counter[n].from = n == 1 ? rises(o, now(o)) : now(o);
	t->ticked = n == 2 ? 0 : t->ticked;
}

static uint8_t midiIn(struct Msx* o, uint8_t port) {
	struct MsxTurbo* const t = &o->t;
	turboTimer(o);
	switch (port) {
	case 0xE9:
		// Ready for another byte, all sent, and the timer's tick on DSR
		return (uint8_t) ((now(o) + MIDI_BYTE >= t->sent ? 0x01 : 0) | (now(o) >= t->sent ? 0x04 : 0) | (t->tick ? 0x80 : 0));
	case 0xEC: case 0xED: case 0xEE:
		return counterIn(o, port & 3);
	default:
		return port == 0xE8 ? 0 : 0xFF;
	}
}

static void midiOut(struct Msx* o, uint8_t port, uint8_t v) {
	struct MsxTurbo* const t = &o->t;
	turboTimer(o);
	switch (port) {
	case 0xE8:
		if (t->serial & 1) {
			uint64_t const from = now(o) > t->sent ? now(o) : t->sent;
			msxMidiOut(o, (int32_t) (from - t->base), v);
			t->sent = from + MIDI_BYTE > now(o) + 2 * MIDI_BYTE ? now(o) + 2 * MIDI_BYTE : from + MIDI_BYTE;
		}
		break;
	case 0xE9:
		if (t->serialNext) {
			t->serialNext = 0;  // (its mode: only MIDI's own is of use)
		} else if (v & 0x40) {
			t->serial = 0;
			t->serialNext = 1;
		} else {
			t->serial = v;
		}
		break;
	case 0xEA: case 0xEB:
		t->tick = 0;
		break;
	case 0xEF: {
		unsigned const n = v >> 6;
		if (n == 3) {
			// The 8254's read-back: only its latching of counts
			for (unsigned i = 0; i < 3 && !(v & 0x20); i++) {
				if (v & 2u << i && !t->counter[i].latched) {
					uint8_t const kept[2] = { t->counter[i].bytes, t->counter[i].second };
					t->counter[i].bytes = 1, t->counter[i].second = 0;
					uint8_t const low = counterIn(o, i);
					t->counter[i].bytes = 2;
					t->counter[i].latch = (uint16_t) (counterIn(o, i) << 8 | low);
					t->counter[i].bytes = kept[0], t->counter[i].second = kept[1];
					t->counter[i].latched = 1;
				}
			}
		} else if (!(v & 0x30)) {
			midiOut(o, 0xEF, (uint8_t) (0xD0 | 2u << n));
		} else {
			t->counter[n].bytes = v >> 4 & 3;
			t->counter[n].mode = v >> 1 & 7;
			t->counter[n].second = t->counter[n].latched = 0;
			t->counter[n].count = 0;
			t->ticked = n == 2 ? 0 : t->ticked;
		}
		break;
	}
	default:
		counterOut(o, port & 3, v);
		break;
	}
	// (It may tick, or interrupt, sooner than was looked for)
	int32_t const due = turboIrq(o) ? o->m.clock : turboTimerDue(o);
	o->runUntil = due < o->runUntil ? due : o->runUntil;
}

int32_t turboPcmDue(const struct Msx* o) {
	return o->t.due ? (int32_t) (o->t.due - o->t.base) : INT32_MAX;
}

void turboPcmTurn(struct Msx* o) {
	o->t.heard = o->t.level;
	o->t.due = 0;
}

// --- The R800

static inline void step(struct MsxTurbo* t, uint32_t cycles) {
	uint32_t const halves = cycles * 3 + t->half;
	msx->m.clock += (int32_t) (halves >> 1);
	t->half = halves & 1;
	t->cycles += cycles;
}

// When something ready at a time can next start on the slower bus, in cycles from now
static inline uint32_t untilBus(const struct MsxTurbo* t, uint32_t ready) {
	uint32_t const start = (int32_t) (ready - t->cycles) > 0 ? ready : t->cycles;
	return start + (start & 1) - t->cycles;
}

static inline uint32_t accessCycles(uint16_t address, bool fresh) {
	unsigned const bus = msx->bus[address >> 13];
	if (__builtin_expect(bus == BUS_DRAM, 1)) {
		return 1u + fresh;
	}
	if (bus == BUS_ROM) {
		return ROM_CYCLES;
	}
	struct MsxTurbo* const t = &msx->t;
	uint32_t const wait = untilBus(t, t->busFree);
	t->busFree = t->cycles + wait + SLOT_BUSY;
	return wait + SLOT_CYCLES;
}

static uint32_t portCycles(uint8_t port) {
	struct MsxTurbo* const t = &msx->t;
	bool const vdp = port >= 0x98 && port <= 0x9B;
	uint32_t const wait = untilBus(t, vdp && (int32_t) (t->vdpFree - t->busFree) > 0 ? t->vdpFree : t->busFree);
	if (vdp) {
		t->vdpFree = t->cycles + wait + VDP_CYCLES;
	}
	t->busFree = t->cycles + wait + PORT_BUSY;
	return wait + PORT_CYCLES;
}

// The DRAM's refresh starts with the slower bus, and takes longer with the program in a cartridge, whose last access
// it waits for
static uint32_t refreshCycles(uint16_t pc) {
	const struct MsxTurbo* const t = &msx->t;
	return msx->bus[pc >> 13] == BUS_SLOT ? untilBus(t, t->busFree) + 28 : untilBus(t, t->cycles) + 25;
}

#define z80 (msx->t.cpu)
#define r800 (msx->t.r800)
#define Z80_R800
#define Z80_STEP(n) step(&msx->t, n)
#define Z80_READ(address) cpuRead(msx, (uint16_t) (address))
#define Z80_FETCH(address) msxBusRead(msx, (uint16_t) (address))
#define Z80_WRITE(address, data) cpuWrite(msx, (uint16_t) (address), (uint8_t) (data))
#define Z80_IN(address) cpuIn(msx, (uint8_t) (address))
#define Z80_OUT(address, data) cpuOut(msx, (uint8_t) (address), (uint8_t) (data))
#define R800_ACCESS(address, fresh) accessCycles(address, fresh)
#define R800_IO(address) portCycles((uint8_t) (address))
#define R800_REFRESHES(pc) refreshCycles(pc)
#include "z80.inc"

void turboRun(struct Msx* o) {
	struct MsxTurbo* const t = &o->t;
	msx = o;
	while (t->fast && o->m.clock <= o->runUntil) {
		bool const irq = o->m.irq || otherIrq(o);
		if (irq) {
			(void) z80Irq(unitVector(o));
		}
		if (t->cpu.halt && (!irq || !t->cpu.iff1)) {
			// Halted until an interrupt: all the way there at once
			int32_t const left = o->runUntil + 1 - o->m.clock;
			uint32_t const n = left > 0 ? (uint32_t) (left * 2 + 2) / 3 : 1;
			step(t, n);
			t->cpu.ir.byte.lo = (uint8_t) ((t->cpu.ir.byte.lo & 0x80) | ((t->cpu.ir.byte.lo + n) & 0x7F));
			t->cpu.ei = 0;
			continue;
		}
		debugInstruction(o);
		z80Instruction();
	}
}

void turboPauseKey(struct Msx* o) {
	uint8_t* const p = &o->t.pause;
	if (o->pauseKey && !(*p & PAUSE_DOWN)) {
		*p ^= PAUSE_ON;
	}
	*p = (uint8_t) ((*p & ~PAUSE_DOWN) | (o->pauseKey ? PAUSE_DOWN : 0));
}

// The key holds the Z80's WAIT pin, when it's let. The R800 goes on, for its BIOS to see to it
bool turboWaits(const struct Msx* o) {
	return !o->t.fast && (o->t.pause & PAUSE_ON) && (o->t.pause & PAUSE_Z80_WAITS);
}

void turboFrame(struct Msx* o, int32_t frame) {
	struct MsxTurbo* const t = &o->t;
	t->base += (uint64_t) (int64_t) frame;
	// (The cycles come round in ten minutes)
	t->busFree = (int32_t) (t->busFree - t->cycles) > 0 ? t->busFree : t->cycles;
	t->vdpFree = (int32_t) (t->vdpFree - t->cycles) > 0 ? t->vdpFree : t->cycles;
}

// --- Loading, power and states

bool msxSetTurbo(struct Msx* o, const uint8_t* firmware, size_t size) {
	if (!firmware || (size != 0x400000 && size != 0x80000) || firmware[ROM_BIOS + 0x2D] != 3 || memcmp(firmware + ROM_DISK, "AB", 2) ||
		memcmp(firmware + ROM_MUSIC + 0x18, "APRLOPLL", 8)) {
		return false;
	}
	uint8_t* const copy = malloc(size);
	if (!copy || !msx2SetBios(o, firmware + ROM_BIOS, 0x8000, firmware + ROM_SUB, 0x4000) ||
		!msxSetMusicRom(o, firmware + ROM_MUSIC, 0x4000)) {
		free(copy);
		return false;
	}
	memcpy(copy, firmware, size);
	free(o->firmware);
	o->firmware = copy;
	o->firmwareSize = size;
	o->plus = o->turbo = true;
	o->disk = true;
	o->diskKind = MSX_DISK_TURBO;
	turboDiskDrives(o);
	return true;
}

// The open BIOS's: an MSX2's with what a turbo R has besides, and the drive's ROM for its controller
bool msxSetOpenTurbo(struct Msx* o) {
	uint8_t* const rom = malloc(0x80000);
	if (!rom) {
		return false;
	}
	memset(rom, 0xFF, 0x80000);
	msx2SetOpenBios(o, true, true);
	memcpy(rom + ROM_BIOS, o->bios, sizeof(o->bios));
	memcpy(rom + ROM_SUB, o->subBios, 0x4000);
	msxOpenTurbo(rom + ROM_BIOS, rom + ROM_DISK, rom + ROM_SUB);
	msxSetMusicRom(o, NULL, 0);
	memcpy(rom + ROM_MUSIC, o->musicRom, 0x4000);
	if (!o->hasKanjiBasic) {
		msxSetOpenKanjiBasic(o);
	}
	memcpy(rom + ROM_KANJI, o->kanjiBasic, sizeof(o->kanjiBasic));
	bool const good = msxSetTurbo(o, rom, 0x80000);
	o->open = good;
	free(rom);
	return good;
}

void turboReset(struct Msx* o) {
	struct MsxTurbo* const t = &o->t;
	msx = o;
	z80Reset();
	(void) z80Nmi;
	r800Power();
	t->fast = 0;
	memset(t->reg, 0, sizeof(t->reg));
	t->reg[6] = CPU_Z80 | CPU_ROM;
	t->index = t->pause = t->subslots = 0;
	t->busFree = t->vdpFree = t->cycles;
	t->pcm = 0;
	t->level = t->heard = 0x80;
	t->due = 0;
	t->motors = t->control = t->diskBank = t->changed = 0;
	upd765Reset(&t->fdc);
	motor(o);
	memset(t->counter, 0, sizeof(t->counter));
	t->ticked = t->sent = 0;
	t->serial = t->tick = 0;
	t->serialNext = 1;
	memset(t->bank, 0, sizeof(t->bank));
	t->bank9 = t->bankControl = 0;
}

void turboPower(struct Msx* o) {
	static uint8_t kept[TURBO_SRAM];
	memcpy(kept, o->t.sram, TURBO_SRAM);
	memset(&o->t, 0, sizeof(o->t));
	memcpy(o->t.sram, kept, TURBO_SRAM);
	msx = o;
	z80Power(MOSFET_CMOS);
}

void turboLoaded(struct Msx* o, int32_t frame) {
	struct MsxTurbo* const t = &o->t;
	msx = o;
	z80Loaded();
	r800Loaded();
	t->fast = !(t->reg[6] & CPU_Z80);
	t->half &= 1;
	if (t->busFree - t->cycles > PORT_BUSY + 1) {
		t->busFree = t->cycles;
	}
	if (t->vdpFree - t->cycles > VDP_CYCLES + 1) {
		t->vdpFree = t->cycles;
	}
	// (Hundreds of years, and nothing that sums or multiplies can go past 64 bits)
	uint64_t const most = UINT64_C(1) << 58;
	t->base = t->base < most ? t->base : 0;
	t->timer = t->timer <= t->base + (uint64_t) frame ? t->timer : 0;
	if (t->due && (t->due < t->base || t->due > t->base + (uint64_t) frame + 2 * 7500)) {
		t->due = 0;
	}
	for (int i = 0; i < 3; i++) {
		if (t->counter[i].count > 0x10000 || t->counter[i].from > t->base + (uint64_t) frame) {
			t->counter[i].count = 0;
			t->counter[i].from = 0;
		}
		t->counter[i].bytes &= 3;
		t->counter[i].mode &= 7;
	}
	t->ticked = rises(o, t->base > 0 ? t->base : 0) < t->ticked ? rises(o, t->base) : t->ticked;
	t->sent = t->sent > t->base + (uint64_t) frame + 2 * MIDI_BYTE ? 0 : t->sent;
	t->diskBank &= 3;
	t->changed &= 3;
	for (int i = 0; i < 8; i++) {
		t->bank[i] &= 0x1FF;
	}
	upd765Loaded(&t->fdc, &o->turboDrives);
	motor(o);
}
