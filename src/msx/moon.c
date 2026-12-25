/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#include "machine.h"

#include <string.h>

// The Moonsound cartridge: Yamaha's YMF278B (OPL4) on ports C4 to C7 (its FM half) and 7E and 7F (its waves), with Yamaha's
// ROM of 2 MB of instruments and a RAM after it for a program's own. It has a crystal of its own, and gives two sides.

// It makes 44,100 samples a second, and this machine's clock is 945 MHz / 88: times are kept in parts of a sample of which
// a clock is EACH and a sample ALL
enum { EACH = 44100 * 88, ALL = 945000000 };

static struct Ymf278bMemory memoryOf(struct Msx* o) {
	return (struct Ymf278bMemory) { o->moonRom, o->moonRom ? MSX_MOON_ROM : 0, o->o.ram, MSX_MOON_ROM, MSX_MOON_RAM, NULL };
}

// The chip's own clock, from its last sample
static int64_t chipNow(const struct Msx* o) {
	return o->o.part * YMF278B_SAMPLE / ALL;
}

void moonPower(struct Msx* o) {
	memset(&o->o, 0, sizeof(o->o));
	ymf278bPower(&o->o.chip);
}

void moonLoaded(struct Msx* o) {
	struct MsxMoon* const a = &o->o;
	ymf278bLoaded(&a->chip);
	a->part = a->part < 0 || a->part >= ALL ? 0 : a->part;
	for (int i = 0; i < 2; i++) {
		a->output[i] = a->output[i] < -32768 || a->output[i] > 32767 ? 0 : a->output[i];
	}
	a->used = a->used != 0;
}

void moonRun(struct Msx* o, int32_t clocks, int32_t areas[2]) {
	struct MsxMoon* const a = &o->o;
	struct Ymf278bMemory const memory = memoryOf(o);
	int64_t area[2] = { 0, 0 };
	while (clocks) {
		int32_t const left = (int32_t) ((ALL - a->part + EACH - 1) / EACH), run = clocks < left ? clocks : left;
		area[0] += (int64_t) a->output[0] * run, area[1] += (int64_t) a->output[1] * run;
		clocks -= run;
		a->part += (int64_t) run * EACH;
		if (a->part >= ALL) {
			a->part -= ALL;
			ymf278bTimers(&a->chip, YMF278B_SAMPLE);
			ymf278bSample(&a->chip, &memory, a->output, false);
			ymf278bFrame(&a->chip, YMF278B_SAMPLE);
		}
	}
	areas[0] = (int32_t) (area[0] / MSX_PSG_STEP), areas[1] = (int32_t) (area[1] / MSX_PSG_STEP);
}

int32_t moonDue(struct Msx* o) {
	struct MsxMoon* const a = &o->o;
	if (!a->used) {
		return INT32_MAX;
	}
	msxSoundTo(o, o->m.clock);
	ymf278bTimers(&a->chip, chipNow(o));
	int64_t const next = ymf278bNext(&a->chip);
	if (next > (int64_t) 1 << 30) {
		return INT32_MAX;
	}
	// (The sound goes by the PSG's steps: the first that has it)
	return (int32_t) (o->m.soundClock + (next * (ALL / YMF278B_SAMPLE) - a->part) / EACH + 2 * MSX_PSG_STEP);
}

uint8_t moonIn(struct Msx* o, uint8_t port) {
	struct Ymf278bMemory const memory = memoryOf(o);
	if (o->o.used) {
		msxSoundTo(o, o->m.clock);
		ymf278bTimers(&o->o.chip, chipNow(o));
	}
	return ymf278bRead(&o->o.chip, &memory, port < 0x80 ? 4 | (port & 1) : port & 3, chipNow(o));
}

void moonOut(struct Msx* o, uint8_t port, uint8_t v) {
	struct Ymf278bMemory const memory = memoryOf(o);
	msxSoundTo(o, o->m.clock);
	o->o.used = 1;
	ymf278bTimers(&o->o.chip, chipNow(o));
	ymf278bWrite(&o->o.chip, &memory, port < 0x80 ? 4 | (port & 1) : port & 3, v, chipNow(o));
	// (It may interrupt sooner than was looked for)
	int32_t const due = moonIrq(o) ? o->m.clock : moonDue(o);
	o->runUntil = due < o->runUntil ? due : o->runUntil;
}

bool msxWantsMoon(uint32_t crc) {
	// Games that need it or have music for it, by their first disk
	static const uint32_t known[] = { 0xBD967A12, 0xBB0DFD7A, 0xA318CFCD, 0x604EFDB7, 0xA3DBFBD4, 0x5DB656CD };
	for (size_t i = 0; i < sizeof(known) / sizeof(*known); i++) {
		if (known[i] == crc) {
			return true;
		}
	}
	return false;
}
