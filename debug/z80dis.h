/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#ifndef ARQMSX_Z80DIS_H
#define ARQMSX_Z80DIS_H

#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

// A Z80 instruction as text, the undocumented ones and the R800's two that multiply too, by the fields of its
// opcode: the upper two bits, the middle three and the lower three (Zilog's Z80 CPU User Manual). Four bytes are
// enough for any. Returns how many it has.

static const char* const disConditions[8] = { "nz", "z", "nc", "c", "po", "pe", "p", "m" };
static const char* const disSums[8] = { "add a,", "adc a,", "sub ", "sbc a,", "and ", "xor ", "or ", "cp " };
static const char* const disShifts[8] = { "rlc", "rrc", "rl", "rr", "sla", "sra", "sll", "srl" };

// One of the eight registers. With an index register's prefix (1 for IX, 2 for IY) 6 is what's at it and d, and 4 and 5
// are its halves
static const char* disR(char out[12], unsigned n, unsigned index, int d) {
	static const char* const names[8] = { "b", "c", "d", "e", "h", "l", "(hl)", "a" };
	if (!index || n < 4 || n == 7) {
		return names[n];
	}
	if (n == 6) {
		snprintf(out, 12, "(i%c%c%02Xh)", "xy"[index - 1], d < 0 ? '-' : '+', (unsigned) (d < 0 ? -d : d) & 0xFF);
	} else {
		snprintf(out, 12, "i%c%c", "xy"[index - 1], n == 4 ? 'h' : 'l');
	}
	return out;
}

static int z80Disassemble(const uint8_t b[4], uint16_t pc, char* out, size_t room) {
	static const char* const indexes[3] = { "hl", "ix", "iy" };
	unsigned const index = b[0] == 0xDD ? 1 : b[0] == 0xFD ? 2 : 0;
	const char* const hl = indexes[index];
	int at = index ? 1 : 0;
	uint8_t const op = b[at++];
	char one[12], two[12];
	unsigned const x = op >> 6, y = op >> 3 & 7, z = op & 7, p = y >> 1;
	const char* const pairs[4] = { "bc", "de", hl, "sp" };
#define SAY(...) snprintf(out, room, __VA_ARGS__)
	if (index && (op == 0xDD || op == 0xED || op == 0xFD)) {
		SAY("db %02Xh", b[0]);  // (a prefix the next one takes over from)
		return 1;
	}
	if (op == 0xCB) {
		int const d = index ? (int8_t) b[at++] : 0;
		uint8_t const code = b[at++];
		unsigned const what = code >> 6, bit = code >> 3 & 7, r = code & 7;
		const char* const place = disR(one, index ? 6 : r, index, d);
		char copy[8] = "";
		if (index && r != 6 && what != 1) {
			snprintf(copy, sizeof(copy), ",%s", disR(two, r, 0, 0));  // (the result goes there too)
		}
		if (!what) {
			SAY("%s %s%s", disShifts[bit], place, copy);
		} else {
			SAY("%s %u,%s%s", what == 1 ? "bit" : what == 2 ? "res" : "set", bit, place, copy);
		}
		return at;
	}
	if (op == 0xED) {
		uint8_t const code = b[at++];
		unsigned const word = b[2] | (unsigned) b[3] << 8, q = code >> 3 & 7, r = code & 7;
		if (code >= 0xA0 && code < 0xC0 && r < 4 && q >= 4) {
			static const char* const blocks[4] = { "ld", "cp", "in", "ot" };
			static const char* const ways[4] = { "i", "d", "ir", "dr" };
			SAY("%s%s", r == 3 && q < 6 ? "out" : blocks[r], ways[q & 3]);
			return 2;
		}
		if ((code & 0xC7) == 0xC1) {
			SAY("mulub a,%s", disR(one, q, 0, 0));
			return 2;
		}
		if ((code & 0xCF) == 0xC3) {
			SAY("muluw hl,%s", pairs[q >> 1]);
			return 2;
		}
		if (code >> 6 != 1) {
			SAY("db EDh,%02Xh", code);
			return 2;
		}
		static const char* const last[8] = { "ld i,a", "ld r,a", "ld a,i", "ld a,r", "rrd", "rld", "nop*", "nop*" };
		static const char modes[8] = { '0', '0', '1', '2', '0', '0', '1', '2' };
		switch (r) {
		case 0: q == 6 ? SAY("in f,(c)") : SAY("in %s,(c)", disR(one, q, 0, 0)); return 2;
		case 1: q == 6 ? SAY("out (c),0") : SAY("out (c),%s", disR(one, q, 0, 0)); return 2;
		case 2: SAY("%s hl,%s", q & 1 ? "adc" : "sbc", pairs[q >> 1]); return 2;
		case 3: q & 1 ? SAY("ld %s,(%04Xh)", pairs[q >> 1], word) : SAY("ld (%04Xh),%s", word, pairs[q >> 1]); return 4;
		case 4: SAY("neg"); return 2;
		case 5: SAY(q == 1 ? "reti" : "retn"); return 2;
		case 6: SAY("im %c", modes[q]); return 2;
		default: SAY("%s", last[q]); return 2;
		}
	}
	// (Its displacement, for the instructions that have one, comes before their other byte)
	bool const memory = index && ((x == 0 && y == 6 && z >= 4 && z <= 6) || (x == 1 && op != 0x76 && (y == 6 || z == 6)) || (x == 2 && z == 6));
	int const d = memory ? (int8_t) b[at++] : 0;
	uint8_t const byte = b[at];
	unsigned const word = byte | (at < 3 ? (unsigned) b[at + 1] << 8 : 0);
	uint16_t const near = (uint16_t) (pc + at + 1 + (int8_t) byte);
	if (x == 1) {
		if (op == 0x76) {
			SAY("halt");
			return at;
		}
		// (With the memory in it, H and L are themselves)
		SAY("ld %s,%s", disR(one, y, memory && y != 6 ? 0 : index, d), disR(two, z, memory && z != 6 ? 0 : index, d));
		return at;
	}
	if (x == 2) {
		SAY("%s%s", disSums[y], disR(one, z, index, d));
		return at;
	}
	if (x == 0) {
		static const char* const last[8] = { "rlca", "rrca", "rla", "rra", "daa", "cpl", "scf", "ccf" };
		switch (z) {
		case 0:
			if (y < 2) {
				SAY(y ? "ex af,af'" : "nop");
				return at;
			}
			y < 4 ? SAY("%s %04Xh", y == 2 ? "djnz" : "jr", near) : SAY("jr %s,%04Xh", disConditions[y - 4], near);
			return at + 1;
		case 1:
			if (y & 1) {
				SAY("add %s,%s", hl, pairs[p]);
				return at;
			}
			SAY("ld %s,%04Xh", pairs[p], word);
			return at + 2;
		case 2:
			if (y < 4) {
				y & 1 ? SAY("ld a,(%s)", pairs[p]) : SAY("ld (%s),a", pairs[p]);
				return at;
			}
			y == 4 ? SAY("ld (%04Xh),%s", word, hl) : y == 5 ? SAY("ld %s,(%04Xh)", hl, word) :
				y == 6 ? SAY("ld (%04Xh),a", word) : SAY("ld a,(%04Xh)", word);
			return at + 2;
		case 3: SAY("%s %s", y & 1 ? "dec" : "inc", pairs[p]); return at;
		case 4: case 5: SAY("%s %s", z == 5 ? "dec" : "inc", disR(one, y, index, d)); return at;
		case 6: SAY("ld %s,%02Xh", disR(one, y, index, d), byte); return at + 1;
		default: SAY("%s", last[y]); return at;
		}
	}
	const char* const stacked[4] = { "bc", "de", hl, "af" };
	switch (z) {
	case 0: SAY("ret %s", disConditions[y]); return at;
	case 1:
		if (!(y & 1)) {
			SAY("pop %s", stacked[p]);
		} else {
			p == 0 ? SAY("ret") : p == 1 ? SAY("exx") : p == 2 ? SAY("jp (%s)", hl) : SAY("ld sp,%s", hl);
		}
		return at;
	case 2: SAY("jp %s,%04Xh", disConditions[y], word); return at + 2;
	case 3:
		switch (y) {
		case 0: SAY("jp %04Xh", word); return at + 2;
		case 2: SAY("out (%02Xh),a", byte); return at + 1;
		case 3: SAY("in a,(%02Xh)", byte); return at + 1;
		case 4: SAY("ex (sp),%s", hl); return at;
		case 5: SAY("ex de,hl"); return at;
		default: SAY(y == 6 ? "di" : "ei"); return at;
		}
	case 4: SAY("call %s,%04Xh", disConditions[y], word); return at + 2;
	case 5:
		if (y & 1) {
			SAY("call %04Xh", word);
			return at + 2;
		}
		SAY("push %s", stacked[p]);
		return at;
	case 6: SAY("%s%02Xh", disSums[y], byte); return at + 1;
	default: SAY("rst %02Xh", y * 8); return at;
	}
#undef SAY
}

#endif
