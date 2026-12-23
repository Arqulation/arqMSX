/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#include "machine.h"

#include <string.h>

// MSX-AUDIO: Yamaha's Y8950 on ports C0 (its address, and its status) and C1, with all the memory it can have. The
// cartridges had it with less, and a ROM of BASIC commands, which games leave alone; that isn't here.

#define OPL_NAME(x) audioOpl##x
#define OPL_MEMORY(y) (((struct MsxAudio*) (y))->memory)
#define OPL_MEMORY_SIZE MSX_AUDIO_RAM
#include "opl.inc"

// It makes a sample every 72 of the Z80's clocks
enum { AUDIO_CLOCKS = 72 * MSX_CPU };

_Static_assert(offsetof(struct MsxAudio, chip) == 0, "its memory is found from the chip");

void audioPower(struct Msx* o) {
	memset(&o->a, 0, sizeof(o->a));
	audioOplPower(&o->a.chip);
	o->a.left = AUDIO_CLOCKS;
}

void audioLoaded(struct Msx* o) {
	struct MsxAudio* const a = &o->a;
	audioOplLoaded(&a->chip);
	a->left = a->left < 1 || a->left > AUDIO_CLOCKS ? AUDIO_CLOCKS : a->left;
	a->output = a->output < -32768 || a->output > 32767 ? 0 : a->output;
	a->used = a->used != 0;
}

int32_t audioRun(struct MsxAudio* a, int32_t clocks) {
	int64_t area = 0;
	while (clocks) {
		int32_t const run = clocks < a->left ? clocks : a->left;
		area += (int64_t) a->output * run;
		clocks -= run;
		if (!(a->left -= run)) {
			a->left = AUDIO_CLOCKS;
			a->output = audioOplClock(&a->chip);
		}
	}
	return (int32_t) (area / MSX_PSG_STEP);
}

int32_t audioDue(struct Msx* o) {
	struct MsxAudio* const a = &o->a;
	if (!a->used) {
		return INT32_MAX;
	}
	int64_t due = 0;
	for (int i = 0; i < 2; i++) {
		// (The sound goes by the PSG's steps: the first that has the sample)
		due = o->m.soundClock + a->left + (int64_t) (audioOplQuiet(&a->chip) - 1) * AUDIO_CLOCKS + MSX_PSG_STEP - 1;
		if (due > o->m.clock) {
			break;
		}
		msxSoundTo(o, o->m.clock);
	}
	return due < INT32_MAX ? (int32_t) due : INT32_MAX;
}

uint8_t audioIn(struct Msx* o, uint8_t port) {
	if (o->a.used) {
		msxSoundTo(o, o->m.clock);
	}
	return port & 1 ? audioOplRead(&o->a.chip) : audioOplStatus(&o->a.chip);
}

void audioOut(struct Msx* o, uint8_t port, uint8_t v) {
	msxSoundTo(o, o->m.clock);
	if (!(port & 1)) {
		audioOplAddress(&o->a.chip, v);
		return;
	}
	o->a.used = 1;
	audioOplWrite(&o->a.chip, v);
	// (It may interrupt sooner than was looked for)
	int32_t const due = audioIrq(o) ? o->m.clock : audioDue(o);
	o->runUntil = due < o->runUntil ? due : o->runUntil;
}

bool msxWantsAudio(uint32_t crc) {
	static const uint32_t known[] = {
#include "audio.inc"
	};
	for (size_t i = 0; i < sizeof(known) / sizeof(*known); i++) {
		if (known[i] == crc) {
			return true;
		}
	}
	return false;
}
