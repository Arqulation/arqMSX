/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#include "machine.h"

#include <string.h>

// The MSX's RS-232C interface, on a cartridge: an 8251 at ports 80 and 81 for the bytes, an 8253 at 84 to 87 whose first
// two counters are its speeds and whose third is a timer, the lines and the interrupt's mask at 82, and a ROM with BASIC's
// and the BIOS's calls. After ASCII's MSX Technical Data Book (1.4.4 and 4.1) and Intel's data sheets. Of its interrupts
// it has the one that every interface must, a byte having come.
//
// What's at the other end is the frontend's: bytes to give are put in serialIn, and the ones sent are in serialOut.

// Clocks of the 8253's crystal, 1.8432 MHz, as the machine's: 945/88 MHz over it
#define CLOCKS(n) ((int64_t) (n) * 65625 / 11264)

enum { SEND_ON = 0x01, RECEIVE_ON = 0x04, ERRORS_OFF = 0x10, REQUEST = 0x20, RESETS = 0x40 };  // the 8251's command
enum { READY = 0x01, HAS_COME = 0x02, EMPTY = 0x04, OVERRUN = 0x10, SET_READY = 0x80 };        // and its status

static int64_t now(const struct Msx* o) {
	return o->s.base + o->m.clock;
}

static void serialIrq(struct MsxSerial* s) {
	s->irq = s->come && (s->command & RECEIVE_ON) && !(s->mask & 1);
}

void serialPower(struct Msx* o) {
	memset(&o->s, 0, sizeof(o->s));
	o->s.mask = 0xFF;
	o->serialInAt = o->serialInCount = o->serialOutCount = 0;
}

void serialLoaded(struct Msx* o) {
	struct MsxSerial* const s = &o->s;
	s->sync = s->sync > 2 ? 0 : s->sync;
	s->command = s->command & (uint8_t) ~RESETS;
	for (int n = 0; n < 3; n++) {
		s->counter[n].count = s->counter[n].count > 0x10000 ? 0 : s->counter[n].count;
		s->counter[n].bytes &= 3, s->counter[n].mode &= 7;
	}
	// (Times that no machine could have come to would have it wait for ever, or go round without end)
	bool const wild = s->base < 0 || s->base > INT64_MAX / 4;
	s->base = wild ? 0 : s->base;
	s->sentAt = wild || s->sentAt < 0 || s->sentAt > s->base + INT32_MAX ? 0 : s->sentAt;
	s->comesAt = wild || s->comesAt < 0 || s->comesAt > s->base + INT32_MAX ? 0 : s->comesAt;
	for (int n = 0; n < 3; n++) {
		s->counter[n].from = wild || s->counter[n].from < 0 || s->counter[n].from > s->base + INT32_MAX ? 0 : s->counter[n].from;
	}
	serialIrq(s);
}

// The clocks a byte takes one way (0 receiving, 1 sending), 0 while no speed is set
static int64_t byteClocks(const struct MsxSerial* s, int way) {
	static const uint8_t factors[4] = { 0, 1, 16, 64 };
	unsigned const factor = factors[s->mode & 3];  // (0: synchronous, which isn't here)
	unsigned const halves = 2 * (1 + 5 + (s->mode >> 2 & 3) + (s->mode >> 4 & 1)) + (s->mode >> 6 ? (s->mode >> 6) + 1u : 2u);
	int64_t const clocks = CLOCKS((uint64_t) s->counter[way].count * factor * halves) / 2;
	return clocks;
}

static uint8_t bitsOf(const struct MsxSerial* s) {
	return (uint8_t) (0xFF >> (3 - (s->mode >> 2 & 3)));
}

static void serialTo(struct Msx* o) {
	struct MsxSerial* const s = &o->s;
	int64_t const at = now(o);
	int64_t const out = byteClocks(s, 1), in = byteClocks(s, 0);
	if (s->sentAt && at >= s->sentAt) {
		// The next one follows at once if it was waiting
		int64_t const from = s->sentAt;
		s->sentAt = 0;
		if (s->full && (s->command & SEND_ON) && out) {
			s->full = 0;
			s->sentAt = from + out;
			if (o->serialOutCount < MSX_SERIAL) {
				o->serialOut[o->serialOutCount++] = s->data & bitsOf(s);
			}
		}
	}
	if (!s->sentAt && s->full && (s->command & SEND_ON) && out) {
		s->full = 0;
		s->sentAt = at + out;
		if (o->serialOutCount < MSX_SERIAL) {
			o->serialOut[o->serialOutCount++] = s->data & bitsOf(s);
		}
	}
	if (s->comesAt && at >= s->comesAt) {
		s->overrun |= s->come;
		s->come = 1;
		s->received = s->coming;
		s->comesAt = 0;
	}
	// The other end waits while RTS is off
	if (!s->comesAt && in && (s->command & (RECEIVE_ON | REQUEST)) == (RECEIVE_ON | REQUEST) && o->serialInAt < o->serialInCount) {
		s->coming = o->serialIn[o->serialInAt++] & bitsOf(s);
		s->comesAt = at + in;
	}
	serialIrq(s);
}

int32_t serialDue(struct Msx* o) {
	serialTo(o);
	const struct MsxSerial* const s = &o->s;
	int64_t next = s->comesAt ? s->comesAt : INT64_MAX;
	next = s->sentAt && s->sentAt < next ? s->sentAt : next;
	return next == INT64_MAX || next - s->base > INT32_MAX ? INT32_MAX : (int32_t) (next - s->base);
}

void serialFrame(struct Msx* o, int32_t frame) {
	serialTo(o);
	o->s.base += frame;
	// (What's left of the bytes to give is the start of the next frame's)
	unsigned const left = o->serialInCount - o->serialInAt;
	memmove(o->serialIn, o->serialIn + o->serialInAt, left);
	o->serialInAt = 0;
	o->serialInCount = left;
}

// --- The 8253

static int64_t elapsed(const struct Msx* o, int n) {
	return (now(o) - o->s.counter[n].from) * 11264 / 65625;
}

static bool counterOut(const struct Msx* o, int n) {
	uint32_t const count = o->s.counter[n].count;
	if (!count) {
		return o->s.counter[n].mode != 0;
	}
	int64_t const gone = elapsed(o, n);
	switch (o->s.counter[n].mode) {
	case 0: return gone >= count;
	case 2: case 6: return gone % count != count - 1;
	case 3: case 7: return gone % count < (count + 1) / 2;
	default: return true;
	}
}

static uint16_t counterNow(const struct Msx* o, int n) {
	uint32_t const count = o->s.counter[n].count;
	if (!count) {
		return 0;
	}
	int64_t const gone = elapsed(o, n);
	unsigned const mode = o->s.counter[n].mode & 3;
	return (uint16_t) (mode == 3 ? count - (uint32_t) (gone * 2 % count) : mode == 2 ? count - (uint32_t) (gone % count) : count - (uint64_t) gone);
}

static uint8_t counterRead(struct Msx* o, int n) {
	uint16_t const v = o->s.counter[n].latched ? o->s.counter[n].latch : counterNow(o, n);
	unsigned const bytes = o->s.counter[n].bytes;
	bool const high = bytes == 2 || (bytes == 3 && o->s.counter[n].readHigh);
	o->s.counter[n].readHigh = bytes == 3 && !high;
	o->s.counter[n].latched &= bytes == 3 && !high;
	return (uint8_t) (high ? v >> 8 : v);
}

static void counterWrite(struct Msx* o, int n, uint8_t v) {
	unsigned const bytes = o->s.counter[n].bytes;
	if (bytes == 3 && !o->s.counter[n].writeHigh) {
		o->s.counter[n].low = v;
		o->s.counter[n].writeHigh = 1;
		return;
	}
	uint16_t const count = (uint16_t) (bytes == 1 ? v : v << 8 | (bytes == 3 ? o->s.counter[n].low : 0));
	o->s.counter[n].writeHigh = 0;
	o->s.counter[n].count = count ? count : 0x10000;
	o->s.counter[n].from = now(o);
}

static void counterMode(struct Msx* o, uint8_t v) {
	int const n = v >> 6;
	if (n == 3) {
		return;
	}
	if (!(v & 0x30)) {
		o->s.counter[n].latch = o->s.counter[n].latched ? o->s.counter[n].latch : counterNow(o, n);
		o->s.counter[n].latched = 1;
		return;
	}
	o->s.counter[n].bytes = v >> 4 & 3;
	o->s.counter[n].mode = v >> 1 & 7;
	o->s.counter[n].latched = o->s.counter[n].readHigh = o->s.counter[n].writeHigh = 0;
	o->s.counter[n].count = 0;
}

// --- The ports

uint8_t serialIn(struct Msx* o, uint8_t port) {
	struct MsxSerial* const s = &o->s;
	serialTo(o);
	switch (port & 7) {
	case 0:
		s->come = 0;
		serialIrq(s);
		return s->received;
	case 1:
		// (There's always something at the other end)
		return (uint8_t) (SET_READY | (s->full ? 0 : READY) | (!s->full && !s->sentAt ? EMPTY : 0) | (s->overrun ? OVERRUN : 0) |
			(s->come && (s->command & RECEIVE_ON) ? HAS_COME : 0));
	case 2:
		// CTS is on, the telephone doesn't ring, and there's a carrier while the frontend says so
		return (uint8_t) (0x3E | (counterOut(o, 2) ? 0x40 : 0) | (o->serialCarrier ? 0 : 0x01));
	case 4: case 5: case 6:
		return counterRead(o, port & 3);
	default:
		return 0xFF;
	}
}

void serialOut(struct Msx* o, uint8_t port, uint8_t v) {
	struct MsxSerial* const s = &o->s;
	serialTo(o);
	switch (port & 7) {
	case 0:
		s->data = v;
		s->full = 1;
		break;
	case 1:
		if (!s->moded) {
			s->mode = v;
			s->moded = 1;
			s->sync = v & 3 ? 0 : v & 0x80 ? 1 : 2;
		} else if (s->sync) {
			s->sync--;
		} else if (v & RESETS) {
			s->moded = s->command = s->full = s->come = s->overrun = 0;
			s->sentAt = s->comesAt = 0;
		} else {
			s->command = v;
			s->overrun &= !(v & ERRORS_OFF);
		}
		break;
	case 2:
		s->mask = v;
		break;
	case 4: case 5: case 6:
		counterWrite(o, port & 3, v);
		break;
	case 7:
		counterMode(o, v);
		break;
	}
	int32_t const due = serialDue(o), soon = s->irq ? o->m.clock : due;
	o->runUntil = soon < o->runUntil ? soon : o->runUntil;
}

bool msxSerialReady(const struct Msx* o) {
	return o->s.command & 0x02;
}
