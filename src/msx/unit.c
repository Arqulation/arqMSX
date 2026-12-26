/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#include "machine.h"

#include <string.h>

// Yamaha's FM Sound Synthesizer Unit, the SFG-01 and the SFG-05, for its music programs: a YM2151 (OPM) and a YM2148, a
// serial port for MIDI and a port for a music keyboard. Its registers are at 3FF0 to 3FF6 of each page: the OPM's address
// and data, whose status both read as; the keyboard, none here; the YM2148's two vectors; and its data and its control.
//
// The YM2148 as the units' own ROMs use it, with MAME's ym2148 (BSD-3-Clause, Wilbert Pol) read for its bits. Control: bit
// 0 lets it send, 1 has it interrupt while it's ready for a byte, 7 resets it. Status: bit 0 ready, 1 a byte has come,
// which none does. It answers every interrupt the Z80 takes in mode 2, with the first vector for its own and the second
// for any other, the video chip's too: the SFG-05's ROM has one routine for that and the OPM's.
//
// The SFG-05 came with a YM2164 (OPP) or, in an SFG-01 made into one, a YM2151. Of what's different on the YM2164 its ROM
// shows one thing: it gives timer B half the count that the ROM for a YM2151 does, so it's twice as slow there.

static bool unitIsOpp(const struct Msx* o) {
	static const uint32_t known[] = { 0x2425C279, 0x9D5E20C9 };
	uint32_t const crc = o->cart[o->cart[1].type == CART_UNIT].crc;
	return crc == known[0] || crc == known[1];
}

#define OPM_NAME(x) unitOpm##x
#include "opm.inc"

// A byte by MIDI, 10 bits at 31,250 a second, in elevenths of the chips' clock (315/88 MHz)
enum { BYTE_LEFT = 12600 };
enum { SENDS = 0x01, READY_IRQ = 0x02, RESETS = 0x80 };

static void unitIrq(struct MsxUnit* u) {
	u->ready = !u->full && (u->control & READY_IRQ);
	u->irq = u->ready || (u->chip.status & 3);
}

void unitPower(struct Msx* o) {
	memset(&o->u, 0, sizeof(o->u));
	unitOpmPower(&o->u.chip);
	o->u.vector = o->u.otherVector = 0xFF;
}

void unitLoaded(struct Msx* o) {
	struct MsxUnit* const u = &o->u;
	unitOpmLoaded(&u->chip);
	u->ahead = u->ahead < 0 || u->ahead > MSX_PSG_STEP / MSX_CPU ? 0 : u->ahead;
	u->left = u->left < 0 || u->left > BYTE_LEFT ? 0 : u->left;
	u->full = u->full != 0;
	u->used = u->used != 0;
	unitIrq(u);
}

// So many of the chips' clocks, up to a sample, from a clock of this frame
static void pass(struct Msx* o, int32_t clocks, int32_t from) {
	struct MsxUnit* const u = &o->u;
	unitOpmRun(&u->chip, (uint32_t) clocks, u->output);
	int32_t left = clocks * 11;
	while (u->left && left >= u->left) {
		left -= u->left;
		u->left = 0;
		if (u->full && (u->control & SENDS)) {
			int32_t const at = from + (clocks - left / 11) * MSX_CPU;
			msxMidiOut(o, at > 0 ? at : 0, u->data);
			u->full = 0;
			u->left = BYTE_LEFT;
		}
	}
	u->left -= u->left ? left : 0;
	unitIrq(u);
}

void unitRun(struct Msx* o, int32_t from, int32_t steps, int32_t areas[2]) {
	struct MsxUnit* const u = &o->u;
	int32_t clocks = steps * (MSX_PSG_STEP / MSX_CPU);
	areas[0] = areas[1] = 0;
	while (clocks) {
		int32_t const sample = 64 - u->chip.part, most = u->ahead ? u->ahead : sample, run = clocks < most ? clocks : most;
		areas[0] += u->output[0] * run, areas[1] += u->output[1] * run;
		if (u->ahead) {
			u->ahead -= run;
		} else {
			pass(o, run, from);
		}
		clocks -= run;
		from += run * MSX_CPU;
	}
	areas[0] /= MSX_PSG_STEP / MSX_CPU, areas[1] /= MSX_PSG_STEP / MSX_CPU;
}

// The chips brought to the processor's clock, which the sound is up to a step behind
static void unitTo(struct Msx* o) {
	struct MsxUnit* const u = &o->u;
	msxSoundTo(o, o->m.clock);
	int32_t const now = (o->m.clock - o->m.soundClock) / MSX_CPU;
	if (now > u->ahead) {
		pass(o, now - u->ahead, o->m.soundClock + u->ahead * MSX_CPU);
		u->ahead = now;
	}
}

int32_t unitDue(struct Msx* o) {
	struct MsxUnit* const u = &o->u;
	if (!u->used) {
		return INT32_MAX;
	}
	unitTo(o);
	uint32_t next = unitOpmNextIrq(&u->chip);
	if (u->full && (u->control & (SENDS | READY_IRQ)) == (SENDS | READY_IRQ) && (uint32_t) (u->left + 10) / 11 < next) {
		next = (uint32_t) (u->left + 10) / 11;
	}
	return next > 1 << 28 || !next ? INT32_MAX : o->m.soundClock + (u->ahead + (int32_t) next) * MSX_CPU;
}

static void soon(struct Msx* o) {
	int32_t const due = o->u.irq ? o->m.clock : unitDue(o);
	o->runUntil = due < o->runUntil ? due : o->runUntil;
}

bool unitRead(struct Msx* o, uint16_t address, uint8_t* v) {
	unsigned const n = (address & 0x3FFF) - 0x3FF0;
	if (n > 6) {
		return false;
	}
	if (o->u.used) {
		unitTo(o);
	}
	*v = n < 2 ? unitOpmStatus(&o->u.chip, 0) : n == 6 ? !o->u.full : n == 5 ? 0 : 0xFF;
	return true;
}

void unitWrite(struct Msx* o, uint16_t address, uint8_t v) {
	struct MsxUnit* const u = &o->u;
	unsigned const n = (address & 0x3FFF) - 0x3FF0;
	if (n > 6) {
		return;
	}
	unitTo(o);
	u->used = 1;
	switch (n) {
	case 0:
		unitOpmAddress(&u->chip, v);
		return;
	case 1:
		unitOpmWrite(&u->chip, u->chip.address == 0x12 && unitIsOpp(o) ? (uint8_t) (v & 0x80 ? v << 1 : 0) : v);
		break;
	case 3:
		u->vector = v;
		return;
	case 4:
		u->otherVector = v;
		return;
	case 5:
		u->data = v;
		u->full = 1;
		break;
	case 6:
		u->control = v;
		if (v & RESETS) {
			u->full = 0;
			u->left = 0;
		}
		break;
	default:
		return;
	}
	if (u->full && !u->left && (u->control & SENDS)) {
		// Nothing's being sent: it goes at once
		msxMidiOut(o, o->m.clock, u->data);
		u->full = 0;
		u->left = BYTE_LEFT;
	}
	unitIrq(u);
	soon(o);
}

bool msxWantsUnit(uint32_t crc) {
	// Yamaha's programs for it, and a few others'
	static const uint32_t known[] = {
		0x8C13CCEA, 0x2CBFE03E, 0x70B36F17, 0x570C1150, 0x51F7DDD1, 0x5412D5DC, 0x3755CA3D, 0x3DFA2059,
		0x170AFEAD, 0xD23E4CCB, 0x61125C14, 0xF9BB212C, 0x6F2E48AB, 0xECEE5307, 0x91DAF424, 0x29877DB7,
		0xC9EF7B59, 0xDDF22F14, 0x5B99AC67, 0x7C7356E7,
	};
	for (size_t i = 0; i < sizeof(known) / sizeof(*known); i++) {
		if (known[i] == crc) {
			return true;
		}
	}
	return false;
}
