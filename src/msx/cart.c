/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#include "cart.h"

#include "crc32.h"
#include <stdlib.h>
#include <string.h>

#define SCC_NAME(x) sccChip##x
#include "scc.inc"

// The cartridges known by their CRC-32: the kind, and the page a plain one starts at or the size of a RAM
// in 2 KB, with REPEATS for a ROM that's there more than once and
// FOR_MSX2 for one of the MSX2's. Made by tools/carts.py from MAME's software lists (CC0).
struct Known {
	uint32_t crc;
	uint8_t type, arg;
};
enum { REPEATS = 0x80, FOR_MSX2 = 0x40 };
static const struct Known known[] = {
#include "carts.inc"
};

static const char* const typeNames[CART_TYPES] = {
	"none", "plain", "ascii8", "ascii16", "ascii8_sram", "ascii16_sram", "konami", "konami_scc", "konami_sram", "konami_dac",
	"fixed15", "bank4045", "halves", "bank8000", "bank8000_2", "bank0000", "multi_25", "multi_80", "multi_90", "multi_126", "write_once",
	"swapped", "scrambled", "fmpac", "ascii16x", "flash_scc", "ide", "sound", "office", "fm_unit", "rs232c",
};

const char* cartTypeName(enum CartType type) {
	return type < CART_TYPES ? typeNames[type] : "?";
}

// flags: the write-once kind's banks already set (bits 0-3), the swapped and scrambled kinds' other reading
// (bit 0); the FM-PAC's register at 7FF6; the sound cartridge's mode register; the office board's first bank of 2 KB (its
// second is in dac)
enum { FLAG_OTHER = 1 };

// --- What an unknown one is

static unsigned word(const uint8_t* p) {
	return p[0] | (unsigned) p[1] << 8;
}

// The page a ROM without a mapper starts at. The BIOS looks for "AB" at 4000 and 8000 and calls the address
// after it, so a ROM up to 16 KB belongs where its own start address is; BASIC programs (no start address, a
// pointer to the text at offset 8) are at 8000. One that starts under 4000 is a whole slot's first page,
// for a machine without a BIOS or a cartridge that takes over. A larger one starts at 4000 unless its "AB"
// is 16 KB in, with a start address that says that part is at 4000.
static uint8_t plainStart(const uint8_t* rom, size_t size) {
	if (size > 0xC000) {
		return 0;
	}
	bool const first = rom[0] == 'A' && rom[1] == 'B', second = size > 0x4000 && rom[0x4000] == 'A' && rom[0x4001] == 'B';
	if (!first && !second) {
		return 0;
	}
	const uint8_t* const header = first ? rom : rom + 0x4000;
	unsigned const init = word(header + 2), statement = word(header + 4), text = word(header + 8);
	unsigned const at = init ? init : statement ? statement : text;
	if (!first) {
		return (at & 0xC000) == 0x8000 && size <= 0x8000 ? 1 : 0;
	}
	if (at && at < 0x4000) {
		return 0;
	}
	return size <= 0x4000 && (at & 0xC000) == 0x8000 ? 2 : 1;
}

// A mapper is told by the addresses the program writes its banks to: every "LD (nnnn),A" in the ROM counts
// for the kinds that have a register there. The count is over the whole ROM, once, so it's bounded; data
// that looks like the instruction is spread over all addresses and falls out.
enum CartType cartGuess(const uint8_t* rom, size_t size, uint8_t* start) {
	*start = 0;
	// 48 KB with its header first is a board of 8 KB banks when it sets two of the SCC's registers
	if (size == 0xC000 && rom[0] == 'A' && rom[1] == 'B') {
		unsigned set = 0;
		for (size_t i = 0; i + 2 < size; i++) {
			if (rom[i] == 0x32) {
				unsigned const to = word(rom + i + 1);
				set |= to == 0x5000 ? 1 : to == 0x7000 ? 2 : 0;
			}
		}
		if (set == 3) {
			return CART_KONAMI_SCC;
		}
	}
	if (size <= 0x10000 && (size < 0x10000 || (rom[0x4000] == 'A' && rom[0x4001] == 'B') || rom[0] != 'A' || rom[1] != 'B')) {
		*start = plainStart(rom, size);
		return CART_PLAIN;
	}
	// A board whose fixed bank is its sixteenth has the header there and none at the start
	if (size > 0x40000 && (rom[0] != 'A' || rom[1] != 'B') && rom[0x3C000] == 'A' && rom[0x3C001] == 'B') {
		return CART_FIXED15;
	}
	unsigned konami = 0, scc = 0, ascii8 = 0, ascii16 = 0, own8 = 0, sccOnly = 0;
	for (size_t i = 0; i + 2 < size; i++) {
		if (rom[i] != 0x32) {
			continue;
		}
		switch (word(rom + i + 1)) {
		case 0x5000:
			scc++, sccOnly |= 1;
			break;
		case 0x9000:
			scc++, sccOnly |= 2;
			break;
		case 0xB000:
			scc++, sccOnly |= 4;
			break;
		case 0x8000: case 0xA000:  // (its bank at 4000 is fixed)
			konami++;
			break;
		case 0x6000:
			konami++, ascii8++, ascii16++;
			break;
		case 0x6800: case 0x7800: case 0x67FF: case 0x6FFF: case 0x7FFF:
			ascii8++, own8++;
			break;
		case 0x7000:
			scc++, ascii8++, ascii16++;
			break;
		case 0x77FF:
			ascii8++, ascii16++;
			break;
		default:
			break;
		}
	}
	// One register of the SCC's alone is chance: it has four, and a program needs at least two
	if (!(sccOnly & (sccOnly - 1))) {
		scc = 0;
	}
	// The registers ASCII's two kinds share say 16 KB banks when no other is used (or one, by chance, among
	// many); none found at all is
	// most often a program that reaches ASCII's 8 KB banks through pointers
	unsigned most = ascii16;
	enum CartType type = most ? CART_ASCII16 : CART_ASCII8;
	if (ascii8 > most && (own8 > 1 || own8 * 4 > most)) {
		most = ascii8, type = CART_ASCII8;
	}
	if (type == CART_ASCII8 && most) {
		// The first bank past the ROM's, put at 8000 or A000 by name, is RAM on the board
		unsigned const past = (unsigned) (size / 0x2000);
		for (size_t i = 0; past < 0x100 && i + 4 < size; i++) {
			if (rom[i] == 0x3E && rom[i + 1] == past && rom[i + 2] == 0x32 && !rom[i + 3] && (rom[i + 4] == 0x70 || rom[i + 4] == 0x78)) {
				type = CART_ASCII8_SRAM;
				break;
			}
		}
	}
	if (konami > most) {
		most = konami, type = CART_KONAMI;
	}
	if (scc > most) {
		type = CART_KONAMI_SCC;
	}
	return type;
}

// --- Loading

static uint8_t exchange(uint8_t v, const uint8_t from[8]) {
	uint8_t out = 0;
	for (int i = 0; i < 8; i++) {
		out = (uint8_t) (out << 1 | (v >> from[i] & 1));
	}
	return out;
}

static bool sizeFits(enum CartType type, uint32_t size) {
	switch (type) {
	case CART_PLAIN: return size <= 0x10000;
	case CART_SWAPPED: case CART_KONAMI_DAC: return size == 0x8000;
	case CART_KONAMI_SRAM: return size == 0x20000;
	case CART_FIXED15: return size == 0x80000;
	case CART_BANK4045: case CART_BANK8000_2: case CART_FMPAC: return size == 0x10000;
	case CART_ASCII8: case CART_ASCII8_SRAM: case CART_KONAMI: case CART_KONAMI_SCC: case CART_SCRAMBLED:
	case CART_WRITE_ONCE: case CART_MULTI_25: case CART_MULTI_80: return size >= 0x8000 && size <= 256 * 0x2000;
	case CART_ASCII16X: return size >= 0x8000 && size <= CART_ROM_MAX;
	case CART_FLASH_SCC: return size == 0x80000;
	case CART_IDE: return size == 0x10000 || size == 0x20000;
	case CART_OFFICE: return size == 0x100000;
	case CART_UNIT: return size == 0x4000 || size == 0x8000;
	case CART_SERIAL: return size == 0x2000 || size == 0x4000;
	default: return size >= 0x8000 && size <= 256 * 0x4000;
	}
}

// What a ROM built with MSXgl says it is, when its author has it say so: eight letters after the header
static enum CartType tagged(const uint8_t* tag) {
	static const char* const names[] = { "ROM_ASC8", "ROM_AS16", "ROM_KON4", "ROM_KON5", "ASCII16X" };
	static const uint8_t types[] = { CART_ASCII8, CART_ASCII16, CART_KONAMI, CART_KONAMI_SCC, CART_ASCII16X };
	for (size_t i = 0; i < sizeof(types); i++) {
		if (!memcmp(tag, names[i], 8)) {
			return (enum CartType) types[i];
		}
	}
	return CART_NONE;
}

bool cartLoad(struct Cart* c, const uint8_t* rom, size_t size, enum CartType type) {
	cartUnload(c);
	if (!size || size > CART_ROM_MAX || type == CART_SOUND || type >= CART_TYPES) {
		return false;
	}
	c->crc = arqCrc32(rom, size);
	// A few bytes past a whole block are what a dumper left behind
	if (size > 0x2000 && (size & 0x1FFF) && (size & 0x1FFF) < 0x80) {
		size &= ~(size_t) 0x1FFF;
	}
	uint32_t whole = 0x2000;
	while (whole < size) {
		whole *= 2;
	}
	// (A 48 KB one stays 48 KB: it's three pages)
	bool const pages = size > 0x8000 && size <= 0xC000;
	c->rom = malloc(whole);
	if (!c->rom) {
		return false;
	}
	memset(c->rom, 0xFF, whole);
	memcpy(c->rom, rom, size);
	// One under 8 KB repeats, its unused address lines not looked at
	for (size_t i = size; size < 0x2000 && i < 0x2000; i++) {
		c->rom[i] = rom[i % size];
	}
	c->size = whole;
	c->fileSize = pages ? 0xC000 : whole;
	c->usesDisk = false;
	for (size_t i = 0; i + 2 < size; i++) {
		c->usesDisk |= (rom[i] == 0xCD || rom[i] == 0xC3) && rom[i + 1] == 0x7D && rom[i + 2] == 0xF3;
	}
	c->usesDisk &= c->crc != 0x89E6D5F3;  // (a drawing program that can, but with a drive there stops as it starts)
	c->type = CART_NONE;
	for (size_t low = 0, high = sizeof(known) / sizeof(*known); low < high;) {
		size_t const middle = (low + high) / 2;
		if (known[middle].crc == c->crc) {
			c->type = (enum CartType) known[middle].type;
			bool const plain = c->type == CART_PLAIN;
			c->start = plain ? known[middle].arg & 3 : 0;
			c->repeats = known[middle].arg & REPEATS;
			c->psg = c->type == CART_FLASH_SCC && (known[middle].arg & 1);
			c->sramSize = plain || c->type == CART_FLASH_SCC ? 0 : (known[middle].arg & (FOR_MSX2 - 1)) * 0x800u;
			c->msx2 = known[middle].arg & FOR_MSX2;
			c->known = true;
			break;
		}
		if (known[middle].crc < c->crc) {
			low = middle + 1;
		} else {
			high = middle;
		}
	}
	if (!c->known) {
		// The BIOS's byte at 2D says which MSX this is, and a program with something for a later one reads it. One for
		// an MSX2 calls its second ROM (through 015F), or writes the palette and the registers by the V9938's own two
		// ports: a single OUT to one of them is chance.
		unsigned palette = 0, registers = 0;
		c->msx2 = false;
		for (size_t i = 0; i + 2 < size; i++) {
			c->msx2 |= rom[i] == 0x3A && rom[i + 1] == 0x2D && !rom[i + 2];
			c->msx2 |= rom[i] == 0xCD && rom[i + 1] == 0x5F && rom[i + 2] == 1;
			palette += rom[i] == 0xD3 && rom[i + 1] == 0x9A;
			registers += rom[i] == 0xD3 && rom[i + 1] == 0x9B;
		}
		c->msx2 |= palette + registers > 1;
	}
	if (type != CART_NONE && type != c->type) {
		c->type = type;
		c->known = c->repeats = false;
		c->start = type == CART_PLAIN ? plainStart(c->rom, c->fileSize) : 0;
		c->sramSize = 0;
	} else if (c->type == CART_NONE && size == 0x10000 && !memcmp(rom + 0x18, "PAC2OPLL", 8)) {
		c->type = CART_FMPAC;  // (what programs look for too)
	} else if (c->type == CART_NONE && (size == 0x4000 || size == 0x8000) && !memcmp(rom + 0x80, "MCHFM0", 6)) {
		c->type = CART_UNIT;  // (the same)
	} else if (c->type == CART_NONE && size > 0x18 && tagged(rom + 0x10) != CART_NONE) {
		c->type = tagged(rom + 0x10);  // (ASCII16-X's makers ask for theirs there)
		if (c->type == CART_ASCII8 && cartGuess(c->rom, c->fileSize, &c->start) == CART_ASCII8_SRAM) {
			c->type = CART_ASCII8_SRAM;  // (the name doesn't say that the board has RAM to save in)
		}
	} else if (c->type == CART_NONE) {
		c->type = cartGuess(c->rom, c->fileSize, &c->start);
		// One page that starts below its header's 4000 is there in both, its A14 not looked at
		c->repeats = c->type == CART_PLAIN && c->fileSize <= 0x4000 && rom[0] == 'A' && rom[1] == 'B' && word(rom + 2) && word(rom + 2) < 0x4000;
	}
	if (c->type == CART_PLAIN && c->fileSize == 0x10000) {
		c->start = 0;
	}
	bool const keeps = c->type == CART_ASCII8_SRAM || c->type == CART_ASCII16_SRAM || c->type == CART_KONAMI_SRAM ||
		c->type == CART_FMPAC || c->type == CART_OFFICE;
	if (!keeps) {
		c->sramSize = 0;
	} else if (!c->sramSize || c->sramSize > CART_SRAM_MAX) {
		c->sramSize = c->type == CART_ASCII16_SRAM ? 0x800 : c->type == CART_OFFICE ? 0x4000 : 0x2000;
	}
	if (!sizeFits(c->type, c->size)) {
		cartUnload(c);
		return false;
	}
	if (c->type == CART_OFFICE) {
		c->msx2 = c->usesDisk = true;
	}
	if (c->type == CART_IDE) {
		c->msx2 = true, c->usesDisk = false;
	}
	if (flashParts(c->type) || c->type == CART_IDE) {
		c->flashSize = c->type == CART_IDE ? (uint32_t) ideSize() : FLASH_HEADER + flashParts(c->type) * 0x10000;
		c->flash = calloc(1, c->flashSize);
		if (!c->flash) {
			cartUnload(c);
			return false;
		}
	}
	if (c->type == CART_SWAPPED || c->type == CART_SCRAMBLED) {
		static const uint8_t swapped[8] = { 7, 6, 5, 4, 3, 1, 0, 2 }, scrambled[8] = { 6, 2, 4, 0, 1, 5, 7, 3 };
		c->scrambled = malloc(whole);
		if (!c->scrambled) {
			cartUnload(c);
			return false;
		}
		for (uint32_t i = 0; i < whole; i++) {
			c->scrambled[i] = c->type == CART_SWAPPED ? exchange(c->rom[i], swapped) : exchange(c->rom[i], scrambled) ^ 0x4D;
		}
	}
	return true;
}

void cartUnload(struct Cart* c) {
	free(c->rom);
	free(c->scrambled);
	free(c->flash);
	memset(c, 0, sizeof(*c));
}

void cartReset(const struct Cart* c, struct CartState* s) {
	static const uint8_t counted[4] = { 0, 1, 2, 3 };
	memset(s->bank, 0, sizeof(s->bank));
	s->flags = 0;
	s->dac = 0x80;
	s->flashStep = s->flashMode = 0;
	if (c->type == CART_IDE) {
		ideReset(c);
	}
	sccChipPower(&s->scc);
	switch (c->type) {
	case CART_KONAMI: case CART_KONAMI_SCC: case CART_MULTI_80: case CART_WRITE_ONCE: case CART_SOUND: case CART_FLASH_SCC:
		memcpy(s->bank, counted, 4);
		break;
	case CART_KONAMI_SRAM:
		s->bank[1] = 1, s->bank[2] = 2, s->bank[3] = 3;
		break;
	case CART_BANK4045: case CART_MULTI_126:
		s->bank[1] = 1;
		break;
	case CART_MULTI_25:
		memset(s->bank, 0xFF, 4);
		break;
	default:
		break;
	}
}

void cartLoaded(const struct Cart* c, struct CartState* s) {
	if (c->type == CART_FMPAC) {
		s->bank[0] &= 3, s->flags &= 0x11;
	}
	flashLoaded(s);
	if (c->type == CART_IDE) {
		ideLoaded(c);
	}
	sccChipLoaded(&s->scc);
}

int32_t cartSccRun(struct CartState* s, uint32_t clocks) {
	return sccChipRun(&s->scc, clocks);
}

// --- The memory

// The sound cartridge's RAM in an 8 KB block, and whether it's written to: by the mode register all of it is, or
// the first two blocks by a bit each, and the third with the SCC-I's own layout. Written to, it has no banks to
// choose there and no sound chip.
static uint8_t* soundRam(const struct Cart* c, const struct CartState* s, unsigned n) {
	return c->ram + (s->bank[n] & 15) * 0x2000u;
}

static bool soundWrites(const struct CartState* s, unsigned n) {
	return (s->flags & 0x10) || (n < 2 && (s->flags >> n & 1)) || (n == 2 && (s->flags & 0x24) == 0x24);
}

// The FM-PAC's RAM is in its first 8 KB's place while 5FFE and 5FFF have these written to them (banks 1 and 2 here)
static bool pacRam(const struct CartState* s) {
	return s->bank[1] == 0x4D && s->bank[2] == 0x69;
}

static const uint8_t* rom8(const struct Cart* c, unsigned bank) {
	return c->rom + ((bank * 0x2000u) & (c->size - 1));
}

static unsigned ideBank(const struct CartState* s) {
	return (s->bank[0] >> 7 & 1) | (s->bank[0] >> 5 & 2) | (s->bank[0] >> 3 & 4);
}

static const uint8_t* rom16(const struct Cart* c, unsigned bank, unsigned block) {
	return c->rom + ((bank * 0x4000u + (block & 1) * 0x2000u) & (c->size - 1));
}

// The bit of a bank number that asks for the RAM of the ASCII kinds: the first above the ROM's banks
// On ASCII's 8 KB board any bank past the ROM's is the RAM: one ROM of 64 banks has its RAM by bit 7
static unsigned sramPast(const struct Cart* c) {
	return ~((c->size << c->repeats) / 0x2000 - 1);
}

static unsigned sramBit(const struct Cart* c, unsigned bankSize) {
	return (c->size << c->repeats) / bankSize;
}

const uint8_t* cartBlock(const struct Cart* c, const struct CartState* s, unsigned block) {
	bool const middle = block >= 2 && block < 6;  // 4000-BFFF
	unsigned const n = block - 2;                 // the 8 KB bank there
	switch (c->type) {
	case CART_PLAIN: {
		unsigned const at = c->start * 2u;
		if (c->repeats) {
			return c->rom + block * 0x2000 % c->fileSize;
		}
		return block >= at && (block - at) * 0x2000 < c->fileSize ? c->rom + (block - at) * 0x2000 : NULL;
	}
	case CART_KONAMI_DAC:
		return middle ? c->rom + n * 0x2000 : NULL;
	case CART_ASCII8: case CART_WRITE_ONCE: case CART_MULTI_25: case CART_MULTI_80:
		if (c->type == CART_MULTI_25 && !block) {
			return rom8(c, c->size / 0x2000 - 1);
		}
		return middle ? rom8(c, s->bank[n]) : NULL;
	case CART_ASCII8_SRAM:
		if (middle && n >= 2 && (s->bank[n] & sramPast(c))) {
			return s->sram + ((s->bank[n] * 0x2000u) & (c->sramSize - 1));
		}
		return middle ? rom8(c, s->bank[n]) : NULL;
	case CART_ASCII16:
		return middle ? rom16(c, s->bank[n >> 1], block) : NULL;
	case CART_ASCII16_SRAM:
		if (block >= 4 && (s->bank[1] & sramBit(c, 0x4000))) {
			return NULL;
		}
		return middle ? rom16(c, s->bank[n >> 1], block) : NULL;
	case CART_ASCII16X: {
		// Each bank shows again two pages on: A15 isn't looked at
		unsigned const page = ~block >> 1 & 1;
		return flashBlock(c, s, (uint32_t) (s->bank[page] | s->bank[2 + page] << 8) << 14 | (block & 1u) << 13);
	}
	case CART_IDE:
		return block != 2 && (block != 3 || (s->bank[0] & 1)) ? NULL : rom16(c, ideBank(s), block);
	case CART_FLASH_SCC:
		return !middle || (block == 4 && (s->bank[2] & 0x3F) == 0x3F) ? NULL : flashBlock(c, s, s->bank[n] * 0x2000u);
	case CART_KONAMI:
		// The banks show again in the other two pages, A14 and A15 not both looked at
		return rom8(c, s->bank[block < 2 ? block : middle ? n : block - 4]);
	case CART_KONAMI_SCC:
		if (block == 4 && (s->bank[2] & 0x3F) == 0x3F) {
			return NULL;
		}
		return rom8(c, s->bank[block < 2 ? block + 2 : middle ? n : block - 6]);
	case CART_KONAMI_SRAM:
		if (!middle || (n && (s->bank[n] & 0x10))) {
			return NULL;
		}
		return rom8(c, n ? s->bank[n] & 15u : 0);
	case CART_FIXED15:
		return !middle ? NULL : rom16(c, n < 2 ? 15 : s->bank[1], block);
	case CART_BANK0000:
		return n - 2u < 2 ? rom16(c, s->bank[1], block) : NULL;
	case CART_BANK4045: case CART_BANK8000: case CART_BANK8000_2:
		return !middle ? NULL : rom16(c, n < 2 ? 0 : s->bank[1], block);
	case CART_MULTI_126:
		return !middle ? NULL : rom16(c, s->bank[n >> 1], block);
	case CART_HALVES:
		return !middle ? NULL : rom16(c, s->bank[n >> 1] * 2u + (n >> 1), block);
	case CART_MULTI_90: {
		// Bit 7: a 32 KB pair rather than one bank twice; bit 6 with it: the bank's halves exchanged at 8000
		if (!middle) {
			return NULL;
		}
		unsigned bank = s->bank[0];
		if ((bank & 0xC0) == 0x80) {
			bank &= 0xFE;
		}
		if (n < 2) {
			return rom16(c, bank, block);
		}
		return rom16(c, bank + (bank >> 7), (bank & 0xC0) == 0xC0 ? block ^ 1 : block);
	}
	case CART_SWAPPED:
		return !middle ? NULL : (s->flags & FLAG_OTHER ? c->scrambled : c->rom) + n * 0x2000;
	case CART_SCRAMBLED:
		return !middle || !(s->flags & FLAG_OTHER) ? NULL : c->scrambled + ((s->bank[n] * 0x2000u) & (c->size - 1));
	case CART_OFFICE:
		// The first bank's bit 7 puts the RAM in the first page, and the last's has the small banks in 7000-7FFF
		if (block < 2) {
			return s->bank[0] & 0x80 ? s->sram + block * 0x2000 : NULL;
		}
		return !middle || (block == 3 && (s->bank[3] & 0x80)) ? NULL : rom8(c, s->bank[n] & 0x7F);
	case CART_UNIT:  // (the 8 KB with the registers in are read the slow way)
		return block == 0 || block == 2 ? c->rom + ((block * 0x2000u) & (c->size - 1)) : NULL;
	case CART_SERIAL:
		return block == 2 || block == 3 ? c->rom + (((block & 1) * 0x2000u) & (c->size - 1)) : NULL;
	case CART_FMPAC:  // (these too)
		return block != 2 || pacRam(s) ? NULL : rom16(c, s->bank[0], block);
	case CART_SOUND:
		return !middle || (n >= 2 && cartSccAt(c, s, (uint16_t) (block * 0x2000 + 0x1800))) ? NULL : soundRam(c, s, n);
	default:
		return NULL;
	}
}

// Where in the flash chip an address is by the banks
static uint32_t flashAt(const struct Cart* c, const struct CartState* s, uint16_t address) {
	if (c->type == CART_FLASH_SCC) {
		return s->bank[(address >> 13) - 2] * 0x2000u + (address & 0x1FFF);
	}
	unsigned const page = ~address >> 14 & 1;
	return (uint32_t) (s->bank[page] | s->bank[2 + page] << 8) << 14 | (address & 0x3FFF);
}

uint8_t cartRead(const struct Cart* c, struct CartState* s, uint16_t address) {
	switch (c->type) {
	case CART_KONAMI_SCC:
		if ((address & 0xE000) == 0x8000) {
			return cartSccAt(c, s, address) ? sccChipRead(&s->scc, address) : rom8(c, s->bank[2])[address & 0x1FFF];
		}
		return 0xFF;
	case CART_OFFICE:
		// (What's left: 6000-7FFF with the small banks in, from the ROM's second half)
		return address >> 13 != 3 ? 0xFF : address < 0x7000 ? rom8(c, s->bank[1] & 0x7F)[address & 0x1FFF] :
			c->rom[0x80000 | (address < 0x7800 ? s->flags : s->dac) * 0x800u | (address & 0x7FF)];
	case CART_UNIT:
		return address < 0x8000 ? c->rom[address & (c->size - 1)] : 0xFF;
	case CART_IDE:
		return address < 0x4000 || address >= 0x8000 ? 0xFF : address >= 0x7C00 && address < 0x7F00 && (s->bank[0] & 1) ? ideRead(c, address) :
			rom16(c, ideBank(s), address >> 13)[address & 0x1FFF];
	case CART_ASCII16X:
		return flashRead(c, s, flashAt(c, s, address));
	case CART_FLASH_SCC:
		return address < 0x4000 || address >= 0xC000 ? 0xFF : cartSccAt(c, s, address) ? sccChipRead(&s->scc, address) :
			flashRead(c, s, flashAt(c, s, address));
	case CART_SOUND:
		if (address < 0x4000 || address >= 0xC000) {
			return 0xFF;
		}
		return cartSccAt(c, s, address) ? sccChipReadI(&s->scc, address, s->flags & 0x20) :
			soundRam(c, s, (address >> 13) - 2u)[address & 0x1FFF];
	case CART_FMPAC:
		if ((address & 0xC000) != 0x4000) {
			return 0xFF;
		}
		if (address >= 0x7FF6 && address < 0x7FF8) {
			return address & 1 ? s->bank[0] : s->flags;
		}
		if (!pacRam(s)) {
			return rom16(c, s->bank[0], address >> 13)[address & 0x1FFF];
		}
		return address >= 0x6000 ? 0xFF : address >= 0x5FFE ? s->bank[1 + (address & 1)] : s->sram[address & 0x1FFF];
	case CART_ASCII16_SRAM:
		// 2 KB (or 8) over and over
		return (address & 0xC000) == 0x8000 ? s->sram[address & (c->sramSize - 1)] : 0xFF;
	case CART_KONAMI_SRAM: {
		unsigned const n = (address >> 13) - 2u;
		return n >= 1 && n < 4 && (s->bank[n] & 0x10) ? s->sram[(address & 0xFFF) | (s->bank[n] & 0x20) << 7] : 0xFF;
	}
	case CART_SCRAMBLED:
		if (address < 0x4000 || address >= 0xC000 || (s->flags & FLAG_OTHER)) {
			return 0xFF;
		}
		// Its ROM is read as it stands until its program starts
		if (address == word(c->rom + 2)) {
			s->flags |= FLAG_OTHER;
		}
		return c->rom[(address - 0x4000) & (c->size - 1)];
	default:
		return 0xFF;
	}
}

static bool setBank(struct CartState* s, unsigned n, uint8_t v) {
	bool const changed = s->bank[n] != v;
	s->bank[n] = v;
	return changed;
}

bool cartWrite(const struct Cart* c, struct CartState* s, uint16_t address, uint8_t data) {
	unsigned const block = address >> 13;
	switch (c->type) {
	case CART_ASCII8: case CART_ASCII8_SRAM:
		if (block == 3) {
			return setBank(s, address >> 11 & 3, data);
		}
		if (c->type == CART_ASCII8_SRAM && (block == 4 || block == 5) && (s->bank[block - 2] & sramPast(c))) {
			s->sram[((s->bank[block - 2] * 0x2000u) & (c->sramSize - 1)) | (address & 0x1FFF)] = data;
		}
		return false;
	case CART_ASCII16: case CART_ASCII16_SRAM:
		// (One program's board has the two registers at 6FFF and 7FFF)
		if ((address & 0xE800) == 0x6000 || (address & 0xEFFF) == 0x6FFF) {
			return setBank(s, address >> 12 & 1, data);
		}
		if (c->type == CART_ASCII16_SRAM && (address & 0xC000) == 0x8000 && (s->bank[1] & sramBit(c, 0x4000))) {
			s->sram[address & (c->sramSize - 1)] = data;
		}
		return false;
	case CART_ASCII16X: {
		// XX1P MMMM XXXX XXXX: the page, and the bank's upper bits
		bool const flashed = flashWrite(c, s, flashAt(c, s, address), data);
		if (!(address & 0x2000)) {
			return flashed;
		}
		unsigned const page = address >> 12 & 1;
		bool const upper = setBank(s, 2 + page, address >> 8 & 15);
		return setBank(s, page, data) || upper || flashed;
	}
	case CART_IDE:
		if (address == 0x4104) {
			return setBank(s, 0, data);
		}
		if (address >= 0x7C00 && address < 0x7F00 && (s->bank[0] & 1)) {
			ideWrite(c, address, data);
		}
		return false;
	case CART_FLASH_SCC: {
		if (address < 0x4000 || address >= 0xC000) {
			return false;
		}
		if (cartSccAt(c, s, address)) {
			sccChipWrite(&s->scc, address, data);  // (the flash chip sees it too)
		}
		bool const flashed = flashWrite(c, s, flashAt(c, s, address), data);
		return ((address & 0x1800) == 0x1000 && setBank(s, block - 2, data)) || flashed;
	}
	case CART_OFFICE: {
		if (block < 2) {
			if (s->bank[0] & 0x80) {
				s->sram[address] = data;
			}
			return false;
		}
		if (block < 6 && (address & 0x1FFF) == 0x0FFF) {
			return setBank(s, block - 2, data);
		}
		if (address == 0x77FF) {
			s->flags = data;
		} else if (address == 0x7FFF) {
			s->dac = data;
		}
		return false;
	}
	case CART_FMPAC:
		// (The machine has its sound chip, at 7FF4 and 7FF5)
		if (address == 0x7FF6) {
			s->flags = data & 0x11;
			return false;
		}
		if (address == 0x7FF7) {
			return setBank(s, 0, data & 3);
		}
		if (address == 0x5FFE || address == 0x5FFF) {
			return setBank(s, 1 + (address & 1), data);
		}
		if (block == 2 && pacRam(s)) {
			s->sram[address & 0x1FFF] = data;
		}
		return false;
	case CART_SOUND: {
		if (block < 2 || block >= 6) {
			return false;
		}
		unsigned const n = block - 2;
		if (address >= 0xBFFE) {
			bool const changed = s->flags != data;
			s->flags = data;
			return changed;
		}
		if (soundWrites(s, n)) {
			soundRam(c, s, n)[address & 0x1FFF] = data;
			return false;
		}
		if (cartSccAt(c, s, address)) {
			sccChipWriteI(&s->scc, address, data, s->flags & 0x20);
			return false;
		}
		return (address & 0x1800) == 0x1000 ? setBank(s, n, data) : false;
	}
	case CART_KONAMI:
		return block >= 3 && block < 6 ? setBank(s, block - 2, data) : false;
	case CART_KONAMI_SCC:
		if (cartSccAt(c, s, address)) {
			sccChipWrite(&s->scc, address, data);
			return false;
		}
		return block >= 2 && block < 6 && (address & 0x1800) == 0x1000 ? setBank(s, block - 2, data) : false;
	case CART_KONAMI_SRAM:
		if (block >= 3 && block < 6 && !(address & 0x1000)) {
			return setBank(s, block - 2, data);
		}
		if (block == 5 && (s->bank[3] & 0x10)) {
			s->sram[(address & 0xFFF) | (s->bank[3] & 0x20) << 7] = data;
		}
		return false;
	case CART_KONAMI_DAC:
		if ((address & 0xC010) == 0x4000) {
			s->dac = data;
		}
		return false;
	case CART_FIXED15:
		// 24 banks: the last eight on a chip of their own
		return (address & 0xF000) == 0x7000 ? setBank(s, 1, data & (data & 0x10 ? 0x17 : 0x0F)) : false;
	case CART_BANK4045:
		return address == 0x4045 ? setBank(s, 1, data & 3 ? data & 3 : 1) : false;
	case CART_HALVES:
		return (address & 0xEFFF) == 0x6000 ? setBank(s, address >> 12 & 1, data) : false;
	case CART_BANK8000:
		return address == 0x8000 ? setBank(s, 1, data) : false;
	case CART_BANK8000_2:
		return address == 0x8000 ? setBank(s, 1, data >> 1 & 3) : false;
	case CART_MULTI_25:
		if (address) {
			return false;
		}
		for (int i = 0; i < 4; i++) {
			s->bank[i] = (uint8_t) (data - i);
		}
		return true;
	case CART_MULTI_80:
		return (address & 0xFFFC) == 0x4000 ? setBank(s, address & 3, data) : false;
	case CART_MULTI_126:
		return (address & 0xFFFE) == 0x4000 ? setBank(s, address & 1, data) : false;
	case CART_WRITE_ONCE:
		if (address == 0x9000) {
			s->flags = 0;
		} else if ((address & 0xE7FF) == 0x6000 && !(s->flags >> (address >> 11 & 3) & 1)) {
			s->flags |= (uint8_t) (1u << (address >> 11 & 3));
			return setBank(s, address >> 11 & 3, data);
		}
		return false;
	case CART_SWAPPED:
		if (block >= 2 && block < 6) {
			s->flags = data & 4 ? FLAG_OTHER : 0;
			return true;
		}
		return false;
	case CART_SCRAMBLED:
		return (s->flags & FLAG_OTHER) && (address & 0xF3FF) == 0x5000 ? setBank(s, address >> 10 & 3, data) : false;
	default:
		return false;
	}
}

bool cartOut(const struct Cart* c, struct CartState* s, uint8_t port, uint8_t data) {
	return c->type == CART_MULTI_90 && port == 0x77 ? setBank(s, 0, data) : false;
}
