/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */

// What's in the joystick ports beside a joystick: the mouse, and the dial sold with a few games. Both are worked by
// the port's pins 8 and 6, which the PSG's port B drives.
#include "machine.h"

enum {
	MOUSE_FORGETS = (int) (MSX_CRYSTAL * 3 / 1000),  // pin 8 still for 3 ms, and it begins again with X
	DIAL_HZ = 96200,  // what the dial's counter runs at, for as long as its resistance has it
	NEVER = -(1 << 30),
};

void portPower(struct Msx* o) {
	for (int n = 0; n < 2; n++) {
		o->m.port[n] = (struct MsxPort) { .changed = NEVER, .step = 3 };
	}
	o->m.dial = (MSX_DIAL_LEAST + MSX_DIAL_MOST) / 2;
}

void portLoaded(struct Msx* o, int32_t frame) {
	for (int n = 0; n < 2; n++) {
		struct MsxPort* const p = &o->m.port[n];
		p->changed = p->changed < NEVER || p->changed > frame ? NEVER : p->changed;
		p->step &= 3;
		p->shift &= 0x1FF, p->count &= 0x1FF;
		p->counting = p->counting != 0;
	}
	msxDial(o, 0);
}

void portFrame(struct Msx* o, int32_t frame) {
	for (int n = 0; n < 2; n++) {
		struct MsxPort* const p = &o->m.port[n];
		p->changed = p->changed < NEVER + frame ? NEVER : p->changed - frame;
	}
}

void msxMouse(struct Msx* o, int port, int x, int y) {
	struct MsxPort* const p = &o->m.port[port];
	int const most = 1024, sumX = p->moveX + x, sumY = p->moveY + y;
	p->moveX = (int16_t) (sumX > most ? most : sumX < -most ? -most : sumX);
	p->moveY = (int16_t) (sumY > most ? most : sumY < -most ? -most : sumY);
}

void msxDial(struct Msx* o, int by) {
	int const to = o->m.dial + by;
	o->m.dial = (uint16_t) (to < MSX_DIAL_LEAST ? MSX_DIAL_LEAST : to > MSX_DIAL_MOST ? MSX_DIAL_MOST : to);
}

// As much of a move as a byte holds, the rest being kept for the next time
static uint8_t taken(int16_t* move) {
	int const v = *move > 127 ? 127 : *move < -127 ? -127 : *move;
	*move = (int16_t) (*move - v);
	return (uint8_t) -v;  // (it counts the other way: the BIOS turns it round)
}

// The dial's count is there to be shifted out once its counter has stopped
static void dialTo(struct Msx* o, int n) {
	struct MsxPort* const p = &o->m.port[n];
	if (p->counting && o->m.clock - p->changed >= (int32_t) (p->count * (int64_t) MSX_CRYSTAL / DIAL_HZ)) {
		p->shift = p->count;
		p->counting = 0;
	}
}

void portWrite(struct Msx* o, uint8_t before, uint8_t now) {
	int32_t const clock = o->m.clock;
	for (int n = 0; n < 2; n++) {
		struct MsxPort* const p = &o->m.port[n];
		uint8_t const eight = (uint8_t) (0x10 << n), six = (uint8_t) (1 << (2 * n)), changed = before ^ now;
		if (o->device[n] == MSX_MOUSE && (changed & eight)) {
			p->step = clock - p->changed > MOUSE_FORGETS ? 0 : (p->step + 1) & 3;
			p->changed = clock;
			if (!p->step) {
				p->x = taken(&p->moveX);
				p->y = taken(&p->moveY);
			}
		} else if (o->device[n] == MSX_DIAL) {
			if (changed & eight) {
				dialTo(o, n);
				p->counting = (now & eight) != 0;
				p->changed = clock;
				p->count = o->m.dial;
			}
			if (changed & now & six) {
				dialTo(o, n);
				p->shift = (uint16_t) (p->shift << 1 & 0x1FF);
			}
		}
	}
}

uint8_t portLines(struct Msx* o, int n) {
	struct MsxPort* const p = &o->m.port[n];
	if (o->device[n] == MSX_MOUSE) {
		uint8_t const byte = p->step & 2 ? p->y : p->x;
		return (uint8_t) ((p->step & 1 ? byte & 15 : byte >> 4) | (~o->joystick[n] & (MSX_TRIGGER_A | MSX_TRIGGER_B)));
	}
	// MHT Ingenieros's Gunstick, whose light is on pin 2 and trigger on 6, both low; and ASCII's Terminator Laser, whose
	// light is on 6, high, and trigger on 7
	if (o->device[n] == MSX_GUNSTICK) {
		return (uint8_t) (0x3F & ~(msxLight(o) ? MSX_DOWN : 0) & ~(o->joystick[n] & MSX_TRIGGER_A));
	}
	if (o->device[n] == MSX_LASER) {
		return (uint8_t) (0x0F | (msxLight(o) ? MSX_TRIGGER_A : 0) | (o->joystick[n] & MSX_TRIGGER_A ? 0 : MSX_TRIGGER_B));
	}
	dialTo(o, n);
	return (uint8_t) (0x3C | (o->joystick[n] & MSX_TRIGGER_A ? 0 : 2) | p->shift >> 8);
}
