/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#include "machine.h"

#include <string.h>

// The cassette: its sound comes in at bit 7 of the PSG's port A while the motor (bit 4 of the 8255's port C, low for
// on) turns. With fastTape, the BIOS's routines have the tape brought to them: the one that waits for a block's header
// tone finds the next block's about to come, and the one for a byte gets it at once. A program that listens for
// itself hears the pulses, and the tape waits for it when it doesn't.

// The tape's clocks are of 3.5 MHz. What's left of a header tone for the BIOS: it starts the motor and waits before it
// listens, and then counts 1,111 of its waves
enum { TAPE_TONE = 8000 };
// A byte's 11 bits at 1200 baud, which a program has to see to the one before
#define TAPE_BYTE ((int32_t) (MSX_CRYSTAL * 11 / 1200))
// The Z80's clocks that giving one takes here. Any number would do, but some loaders have a moment when the VDP's interrupt
// stops them, on a real MSX too, and with this one none of the tapes to hand is at it then
enum { TAPE_GIVEN = 200 };
// The line where the Z80 goes on when a file is in
enum { TAPE_STOP = 12 };
// The reads of the port in a frame that mean a program is listening to the tape: a joystick is looked at far less
enum { TAPE_READS = 150 };

// BASIC's own memory (MSX Technical Data Book): where keys pressed go, where the next goes and is taken from, and the
// line being run, FFFF for none; the line typed, and the screen mode
enum { KEYBUF = 0xFBF0, KEYBUF_END = 0xFC18, PUTPNT = 0xF3F8, GETPNT = 0xF3FA, CURLIN = 0xF41C, LINE = 0xF41F, SCRMOD = 0xFCAF };

static inline bool motorOn(const struct Msx* o) {
	return !(o->m.portC & 0x10) && !o->c.ended;
}

// With fastTape it also waits while no program listens: some leave the motor on and ask for the tape to be stopped by
// hand, and what comes next would go by unheard
static inline bool turns(const struct Msx* o) {
	return motorOn(o) && (!o->fastTape || o->c.busy >= TAPE_READS || o->c.reads >= TAPE_READS);
}

void tapeTo(struct Msx* o, int32_t clock) {
	struct MsxTape* const c = &o->c;
	int32_t gone = clock - c->clock;
	c->clock = clock;
	if (!turns(o)) {
		return;
	}
	while (gone >= c->left) {
		gone -= c->left;
		uint32_t length;
		if (arqTapeNext(o->tape, &c->at, false, &length, &c->level) != ARQ_TAPE_PULSE) {
			c->ended = 1;
			c->left = 1;
			return;
		}
		c->left = (int32_t) (length * (uint64_t) MSX_CRYSTAL / ARQ_TAPE_HZ);
		c->left = c->left ? c->left : 1;
	}
	c->left -= gone;
}

uint8_t tapeLevel(struct Msx* o) {
	tapeTo(o, o->m.clock);
	o->c.reads += o->c.reads < UINT16_MAX;
	return o->c.level;
}

// Whether nothing is left on the tape, not even part of a byte
static bool allGiven(const struct Msx* o) {
	const struct ArqTapeAt* const at = &o->c.at;
	if (at->block < o->tape->count && at->byte < o->tape->blocks[at->block].size) {
		return false;
	}
	return arqTapePlays(o->tape, at->block + 1) == o->tape->count;
}

void tapeRoutine(struct Msx* o) {
	struct MsxTape* const c = &o->c;
	struct Z80* const z = &o->m.cpu;
	if (!o->fastTape || (o->m.portA & 3)) {
		return;
	}
	tapeTo(o, o->m.clock);
	if (z->pc == o->tapeOn) {
		uint32_t const block = arqTapePlays(o->tape, c->at.byte ? c->at.block + 1 : c->at.block);
		if (block < o->tape->count) {
			arqTapeCue(o->tape, &c->at, block, TAPE_TONE);
			c->ended = 0;
			c->left = 1;
		}
		return;
	}
	uint8_t byte = 0;
	bool const given = motorOn(o) && arqTapeByte(o->tape, &c->at, &byte);
	if (given) {
		c->left = TAPE_BYTE;
		c->reads = TAPE_READS;
		z->af.byte.hi = byte;
	} else if ((o->m.portC & 0x10) || !allGiven(o)) {
		return;
	}
	// (Past the tape's last byte the routine says it failed, where the BIOS's would wait for good: some copies are a few
	// bytes short, which their loaders don't look at)
	z->cf = !given;
	z->pc = (uint16_t) (msxBusRead(o, z->sp) | msxBusRead(o, (uint16_t) (z->sp + 1)) << 8);
	z->sp += 2;
	o->m.clock += TAPE_GIVEN * MSX_CPU;
}

// The Z80's wait when the motor goes off after a file, with fastTape: to a line high in the picture. Some loaders crash when the
// VDP's interrupt comes soon after, on a real MSX too, where it's a matter of luck
int32_t tapeStop(const struct Msx* o) {
	if (!o->fastTape || !turns(o)) {
		return 0;
	}
	int32_t const frame = (o->pal ? TMS9918_LINES_PAL : TMS9918_LINES_NTSC) * MSX_LINE;
	int32_t const wait = (TAPE_STOP * MSX_LINE - o->m.clock) % frame;
	return (wait + frame) % frame / MSX_CPU * MSX_CPU;
}

bool msxTapeRuns(const struct Msx* o) {
	return o->tape && motorOn(o) && o->c.busy >= TAPE_READS;
}

static uint16_t word(const struct Msx* o, uint16_t address) {
	return (uint16_t) (msxPeek(o, address) | msxPeek(o, (uint16_t) (address + 1)) << 8);
}

// The command that starts what's on the tape, by its first file's kind. A program loaded with BLOAD is asked for by its
// name, as a player would: some look for it in the line typed
static void command(const struct ArqTape* t, char to[static 24]) {
	static char const load[] = "BLOAD\"CAS:";
	*to = 0;
	for (uint32_t i = 0; i < t->count && !*to; i++) {
		const struct ArqTapeBlock* const b = &t->blocks[i];
		switch (b->id) {
		case 0xD0: {
			// (The name is the six bytes after ten of the kind)
			const uint8_t* const name = t->file + b->at + 10;
			size_t length = b->kind == ARQ_TAPE_FRAMED && b->size >= 16 ? 6 : 0;
			while (length && (name[length - 1] == ' ' || !name[length - 1])) {
				length--;
			}
			for (size_t k = 0; k < length; k++) {
				length = name[k] < ' ' || name[k] > '~' || name[k] == '"' ? 0 : length;
			}
			memcpy(to, load, sizeof(load) - 1);
			// A file that loads over the end of that much of the line, where BASIC keeps it (BLOAD one byte), is more of the
			// line, to go on with
			const struct ArqTapeBlock* const data = b + 1;
			if (i + 1 < t->count && data->kind == ARQ_TAPE_FRAMED && data->size > 6 &&
				(t->file[data->at] | t->file[data->at + 1] << 8) == LINE + (int) sizeof(load) - 6) {
				strcpy(to + sizeof(load) - 1, "\r");
				break;
			}
			memcpy(to + sizeof(load) - 1, name, length);
			strcpy(to + sizeof(load) - 1 + length, "\",R\r");
			break;
		}
		case 0xD3: strcpy(to, "CLOAD\rRUN\r"); break;
		case 0xEA: strcpy(to, "RUN\"CAS:\"\r"); break;
		default: break;
		}
	}
}

// Whether the tape is in a file BASIC saved with CSAVE
static bool inProgram(const struct Msx* o) {
	for (uint32_t i = o->c.at.block < o->tape->count ? o->c.at.block + 1 : o->tape->count; i--;) {
		const struct ArqTapeBlock* const b = &o->tape->blocks[i];
		if (b->kind == ARQ_TAPE_FRAMED && b->id) {
			return b->id == 0xD3;
		}
	}
	return false;
}

static void type(struct Msx* o, const char* keys) {
	uint16_t at = word(o, PUTPNT);
	for (; *keys; keys++) {
		msxBusWrite(o, at, (uint8_t) *keys);
		at = at + 1 == KEYBUF_END ? KEYBUF : (uint16_t) (at + 1);
	}
	msxBusWrite(o, PUTPNT, (uint8_t) at);
	msxBusWrite(o, PUTPNT + 1, (uint8_t) (at >> 8));
}

// After the first command: a program that ends by loading another with CLOAD leaves the player at BASIC's prompt, to
// type RUN. Many put that in the keyboard's buffer themselves, so it's typed only once BASIC has waited
static void runNext(struct Msx* o, bool running, bool waits) {
	struct MsxTape* const c = &o->c;
	if (running && c->busy >= TAPE_READS && motorOn(o) && inProgram(o)) {
		c->waited = TAPE_NEXT;
	} else if (c->waited >= TAPE_PROMPT) {
		c->waited = running ? TAPE_TYPED : waits ? (uint8_t) (c->waited + 1) : TAPE_PROMPT;
		if (c->waited > TAPE_PROMPT + TAPE_TYPE_AFTER) {
			// (On a graphics screen BASIC takes the line from the picture. Return brings the text back)
			type(o, msxBusRead(o, SCRMOD) >= 2 ? "\rRUN\r" : "RUN\r");
			c->waited = TAPE_TYPED;
		}
	} else if (c->waited >= TAPE_NEXT) {
		// (It has been started some other way if BASIC runs on with no more read)
		c->waited = !running ? TAPE_PROMPT : c->waited + 1 < TAPE_PROMPT ? (uint8_t) (c->waited + 1) : TAPE_TYPED;
	}
}

void tapeFrame(struct Msx* o, int32_t frame) {
	struct MsxTape* const c = &o->c;
	tapeTo(o, frame);
	c->clock -= frame;
	c->busy = c->reads;
	c->reads = 0;
	if (!o->startTape) {
		return;
	}
	uint16_t const at = word(o, PUTPNT);
	bool const running = word(o, CURLIN) != 0xFFFF;
	bool const waits = !running && at == word(o, GETPNT) && at >= KEYBUF && at < KEYBUF_END;
	if (!tapeToStart(o)) {
		runNext(o, running, waits);
		return;
	}
	c->waited = waits ? (uint8_t) (c->waited + 1) : 0;
	if (c->waited == TAPE_TYPED) {
		char typed[24];
		command(o->tape, typed);
		type(o, typed);
	}
}

void tapePower(struct Msx* o) {
	memset(&o->c, 0, sizeof(o->c));
	o->c.left = 1;
	o->c.clock = o->m.clock;
	// (Where its BIOS has them: 00E1 and 00E4 are jumps there)
	o->tapeOn = (uint16_t) (o->bios[0xE1] == 0xC3 ? o->bios[0xE2] | o->bios[0xE3] << 8 : 0xE1);
	o->tapeIn = (uint16_t) (o->bios[0xE4] == 0xC3 ? o->bios[0xE5] | o->bios[0xE6] << 8 : 0xE4);
}

void tapeLoaded(struct Msx* o, int32_t frame) {
	struct MsxTape* const c = &o->c;
	arqTapeLoaded(o->tape, &c->at);
	c->clock = c->clock < -MSX_LINE || c->clock > frame ? o->m.clock : c->clock;
	c->left = c->left < 1 || c->left > (int32_t) MSX_CRYSTAL * 70 ? 1 : c->left;
	c->level &= 1;
	c->ended = c->ended != 0;
}

void msxSetTape(struct Msx* o, struct ArqTape* tape) {
	bool const had = o->tape;
	o->tape = tape;
	if (tape) {
		uint8_t const waited = had ? o->c.waited : 0;
		tapePower(o);
		o->c.waited = waited;
	}
}
