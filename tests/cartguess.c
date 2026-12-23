/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */

// cartguess <game.rom>...: how often the guess for a cartridge that isn't in the table (cartGuess) agrees
// with the table, over the ones that are. Prints each it gets wrong, by CRC-32, and the totals.
#include "msx/cart.h"

#include <stdio.h>
#include <stdlib.h>

int main(int argc, char** argv) {
	int right = 0, wrong = 0, unknown = 0;
	for (int i = 1; i < argc; i++) {
		static uint8_t rom[CART_ROM_MAX];
		FILE* const f = fopen(argv[i], "rb");
		size_t const size = f ? fread(rom, 1, sizeof(rom), f) : 0;
		if (f) {
			fclose(f);
		}
		static struct Cart c;
		if (!cartLoad(&c, rom, size, CART_NONE)) {
			printf("%s: refused\n", argv[i]);
			wrong++;
			continue;
		}
		uint8_t start = 0;
		enum CartType const guess = cartGuess(c.rom, c.fileSize, &start);
		if (!c.known) {
			printf("%08x unknown: %s %u, %uK\n", c.crc, cartTypeName(guess), start, c.fileSize >> 10);
			unknown++;
		} else if (guess != c.type || start != c.start) {
			printf("%08x %s %u, guessed %s %u, %uK\n", c.crc, cartTypeName(c.type), c.start, cartTypeName(guess), start, c.fileSize >> 10);
			wrong++;
		} else {
			right++;
		}
		cartUnload(&c);
	}
	printf("%d right, %d wrong, %d not in the table\n", right, wrong, unknown);
	return 0;
}
