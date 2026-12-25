/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#include "machine.h"

#include <string.h>

// The Graphics9000 cartridge: Yamaha's V9990 on ports 60 to 6F, with 512 KB and a picture of its own beside the MSX's.
// Its clock is twice this machine's. It's left behind until its ports are used or its interrupt is due, and does nothing
// until a program first uses it: then it's as if it had been on from the frame's start, so that its picture ends in it.

void gfxPower(struct Msx* o) {
	v9990Power(&o->g.chip);
	o->g.clock = 0, o->g.used = 0;
	memset(o->picture9, 0, sizeof(o->picture9));
	memset(o->drawn9, 0, sizeof(o->drawn9));
}

void gfxLoaded(struct Msx* o, int32_t frame) {
	v9990Loaded(&o->g.chip);
	o->g.used = o->g.used != 0;
	o->g.clock = o->g.clock < -frame || o->g.clock > frame ? 0 : o->g.clock;
}

// Its picture isn't in step with the computer's, so a state comes in the midst of one: that and the last one, their rows
// one after another, and nothing after them
void gfxSavePictures(const struct Msx* o, uint8_t* out) {
	size_t const row = o->g.chip.shownWidth * sizeof(uint16_t), all = row * o->g.chip.shownHeight;
	for (size_t y = 0; y < o->g.chip.shownHeight; y++) {
		memcpy(out + y * row, o->drawn9 + y * V9990_WIDTH, row);
		memcpy(out + all + y * row, o->picture9 + y * V9990_WIDTH, row);
	}
	memset(out + 2 * all, 0, GFX_PICTURES - 2 * all);
}

void gfxLoadPictures(struct Msx* o, const uint8_t* in) {
	size_t const row = o->g.chip.shownWidth * sizeof(uint16_t), all = row * o->g.chip.shownHeight;
	for (size_t y = 0; y < o->g.chip.shownHeight; y++) {
		memcpy(o->drawn9 + y * V9990_WIDTH, in + y * row, row);
		memcpy(o->picture9 + y * V9990_WIDTH, in + all + y * row, row);
	}
}

void gfxRunTo(struct Msx* o, int32_t clock) {
	struct V9990* const v = &o->g.chip;
	if (!o->g.used || clock <= o->g.clock) {
		return;
	}
	int32_t left = 2 * (clock - o->g.clock);
	o->g.clock = clock;
	while (left) {
		bool const showing = v->line < v->high;
		int32_t const edge = v9990ToEdge(v), run = edge < 1 ? 1 : left < edge ? left : edge;
		v9990Run(v, o->drawn9, run);
		left -= run;
		if (showing && v->line >= v->high) {
			for (unsigned y = 0; y < v->shownHeight; y++) {
				memcpy(o->picture9 + y * V9990_WIDTH, o->drawn9 + y * V9990_WIDTH, v->shownWidth * sizeof(uint16_t));
			}
		}
	}
}

int32_t gfxDue(const struct Msx* o) {
	if (!o->g.used) {
		return INT32_MAX;
	}
	int32_t const quiet = v9990Quiet(&o->g.chip);
	return quiet > 1 << 28 ? INT32_MAX : o->g.clock + (quiet + 1) / 2;
}

static void upToNow(struct Msx* o) {
	o->g.used = 1;
	gfxRunTo(o, o->m.clock);
}

uint8_t gfxIn(struct Msx* o, uint8_t port) {
	upToNow(o);
	return v9990Read(&o->g.chip, port);
}

void gfxOut(struct Msx* o, uint8_t port, uint8_t v) {
	upToNow(o);
	v9990Write(&o->g.chip, port, v);
	// (It may interrupt sooner than was looked for)
	int32_t const due = gfxIrq(o) ? o->m.clock : gfxDue(o);
	o->runUntil = due < o->runUntil ? due : o->runUntil;
}

bool msxWantsGfx(uint32_t crc) {
	// Programs that show their picture on it, by their cartridge or first disk
	static const uint32_t known[] = { 0x7605E4F3, 0x891A4929, 0xA318CFCD, 0xEFB52D03, 0x97669E0A, 0xA2B184CA, 0xB4F02616, 0xBA443CE9, 0xD4179B09, 0xB26BCC6C };
	for (size_t i = 0; i < sizeof(known) / sizeof(*known); i++) {
		if (known[i] == crc) {
			return true;
		}
	}
	return false;
}
