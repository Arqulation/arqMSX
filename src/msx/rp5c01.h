/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#ifndef ARQMSX_RP5C01_H
#define ARQMSX_RP5C01_H

#include <stdint.h>
#include <string.h>

// Ricoh's RP5C01, the MSX2's clock and its 26 nibbles of battery RAM for the BASIC's settings: four blocks of
// thirteen 4-bit registers, the time in the first and the 12 or 24 hour choice and leap years in the
// second, and three registers all blocks share. The time is the machine's own, set when it's switched on.
struct Rp5c01 {
	uint8_t address, mode;        // the mode's low two bits choose the block; 8 lets the time run
	uint8_t block[4][13];
	int32_t left;                 // the machine's clocks until the next second
};

// Each register's bits, in the time's block and the alarm's
static const uint8_t rp5c01Bits[2][13] = {
	{ 15, 7, 15, 7, 15, 3, 7, 15, 3, 15, 1, 15, 15 },
	{ 0, 0, 15, 7, 15, 3, 7, 15, 3, 0, 1, 3, 0 },
};

static inline void rp5c01Set(struct Rp5c01* c, int year, int month, int day, int weekday, int hour, int minute, int second) {
	int const years = (year - 1980) % 100;
	int const pairs[] = { second, minute, hour };
	for (int i = 0; i < 3; i++) {
		c->block[0][i * 2] = (uint8_t) (pairs[i] % 10);
		c->block[0][i * 2 + 1] = (uint8_t) (pairs[i] / 10);
	}
	c->block[0][6] = (uint8_t) weekday;
	c->block[0][7] = (uint8_t) (day % 10), c->block[0][8] = (uint8_t) (day / 10);
	c->block[0][9] = (uint8_t) (month % 10), c->block[0][10] = (uint8_t) (month / 10);
	c->block[0][11] = (uint8_t) (years % 10), c->block[0][12] = (uint8_t) (years / 10);
	c->block[1][10] = 1;  // 24 hours
	c->block[1][11] = (uint8_t) (year % 4);
	c->mode = 8;
}

// A pair of digits up by one, back to first past last: whether it went round
static inline int rp5c01Carry(uint8_t* pair, int first, int last) {
	int const v = pair[0] + pair[1] * 10 + 1;
	int const now = v > last ? first : v;
	pair[0] = (uint8_t) (now % 10), pair[1] = (uint8_t) (now / 10);
	return v > last;
}

static inline void rp5c01Second(struct Rp5c01* c) {
	uint8_t* const t = c->block[0];
	if (!rp5c01Carry(t, 0, 59) || !rp5c01Carry(t + 2, 0, 59)) {
		return;
	}
	if (c->block[1][10] & 1) {
		if (!rp5c01Carry(t + 4, 0, 23)) {
			return;
		}
	} else {
		// 12 hours: 0 to 11, and 2 in the tens' digit for the afternoon
		int const afternoon = t[5] >> 1 & 1;
		t[5] &= 1;
		int const round = rp5c01Carry(t + 4, 0, 11), late = afternoon ^ round;
		t[5] |= (uint8_t) (late << 1);
		if (!round || late) {
			return;
		}
	}
	static const uint8_t days[13] = { 31, 31, 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 };
	int const month = t[9] + t[10] * 10;
	t[6] = (uint8_t) (t[6] >= 6 ? 0 : t[6] + 1);
	if (!rp5c01Carry(t + 7, 1, days[month > 12 ? 0 : month] + (month == 2 && !(c->block[1][11] & 3)))) {
		return;
	}
	if (!rp5c01Carry(t + 9, 1, 12)) {
		return;
	}
	rp5c01Carry(t + 11, 0, 99);
	c->block[1][11] = (c->block[1][11] + 1) & 3;
}

static inline void rp5c01Run(struct Rp5c01* c, int32_t clocks, int32_t second) {
	c->left -= clocks;
	while (c->left <= 0) {
		c->left += second;
		if (c->mode & 8) {
			rp5c01Second(c);
		}
	}
}

static inline uint8_t rp5c01Read(const struct Rp5c01* c) {
	return 0xF0 | (c->address < 13 ? c->block[c->mode & 3][c->address] : c->address == 13 ? c->mode : 15);
}

static inline void rp5c01Write(struct Rp5c01* c, uint8_t v) {
	v &= 15;
	if (c->address < 13) {
		unsigned const block = c->mode & 3;
		c->block[block][c->address] = block < 2 ? v & rp5c01Bits[block][c->address] : v;
	} else if (c->address == 13) {
		c->mode = v;
	} else if (c->address == 15 && v & 1) {
		memset(c->block[1] + 2, 0, 7);  // the alarm cleared
	}
}

static inline void rp5c01Loaded(struct Rp5c01* c, int32_t second) {
	c->address &= 15, c->mode &= 15;
	for (int b = 0; b < 4; b++) {
		for (int r = 0; r < 13; r++) {
			c->block[b][r] &= b < 2 ? rp5c01Bits[b][r] : 15;
		}
	}
	c->left = c->left < 1 || c->left > second ? second : c->left;
}

#endif
