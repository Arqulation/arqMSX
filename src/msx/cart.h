/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#ifndef ARQMSX_CART_H
#define ARQMSX_CART_H

#include "scc.h"
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// The cartridges: a ROM, and the chips that choose which parts of it (or of a RAM on a battery) the Z80
// sees. Memory is dealt with in blocks of 8 KB, eight to the 64 KB a slot has.
//
// How each kind works is from the hardware as it's commonly described, with MAME's bus/msx/cart
// (BSD-3-Clause, Wilbert Pol) read for how the rarer ones behave, never for code.
enum CartType {
	CART_NONE,
	CART_PLAIN,           // no mapper: start is the page (16 KB) it begins at
	CART_ASCII8, CART_ASCII16,
	CART_ASCII8_SRAM, CART_ASCII16_SRAM,
	CART_KONAMI, CART_KONAMI_SCC,
	CART_KONAMI_SRAM,     // the first bank fixed, 4 KB halves of a RAM in the others
	CART_KONAMI_DAC,      // plain, with an 8-bit DAC at 4000
	CART_FIXED15,         // bank 15 at 4000, one 16 KB bank at 8000 chosen at 7000-7FFF
	CART_BANK4045,      // one 16 KB bank at 8000 chosen at 4045
	CART_HALVES,            // halves of 32 KB banks, chosen at 6000 and 7000
	CART_BANK8000,        // one 16 KB bank at 8000 chosen at 8000
	CART_BANK8000_2,      // the same, the bank in bits 2-1
	CART_BANK0000,        // one 16 KB bank at 8000, chosen by any write to 0000, whichever slot is there
	CART_MULTI_25, CART_MULTI_80, CART_MULTI_90, CART_MULTI_126,
	CART_WRITE_ONCE,      // ASCII's 8 KB banks, each set once until 9000 is written
	CART_SWAPPED,         // plain, three data lines exchanged when bit 2 of a write says so
	CART_SCRAMBLED,       // 8 KB banks, its data lines scrambled once its program has started
	CART_FMPAC,           // the FM-PAC: MSX-MUSIC, 16 KB banks of ROM and the 8 KB games are saved in
	CART_ASCII16X,        // ASCII's 16 KB banks up to 4096 of them, on a flash chip that games save in (flash.c)
	CART_FLASH_SCC,       // Konami's with the SCC on a flash chip, whose last 64 KB its game saves in
	CART_IDE,             // Sunrise's ATA-IDE cartridge, with a hard disk on it (ide.c)
	CART_SOUND,           // no ROM: Konami's sound cartridge, 128 KB of RAM and the SCC-I
	CART_OFFICE,         // Sony's and HAL's for Japanese writing: 8 KB banks, two more of 2 KB, and 16 KB on a battery at 0000
	CART_UNIT,            // Yamaha's FM Sound Synthesizer Unit, SFG-01 or SFG-05: its ROM at 0000, 16 KB of it in both pages (unit.c)
	CART_SERIAL,          // an RS-232C interface's, 16 KB or less at 4000 (serial.c). Only by being told
	CART_TYPES,
};

enum { CART_SOUND_RAM = 0x20000, CART_SRAM_MAX = 0x8000, CART_ROM_MAX = 0x800000 };

// What's saved
struct CartState {
	uint8_t bank[4];
	uint8_t flags;   // what a kind keeps beside its banks (cart.c)
	uint8_t dac;
	uint8_t flashStep, flashMode, flashLeft;  // where the flash chip is in a command, and what it reads as
	struct Scc scc;
	uint8_t sram[CART_SRAM_MAX];
};

struct Cart {
	enum CartType type;
	uint8_t start;
	bool repeats;        // a plain one that shows all over its slot, its upper address lines not looked at
	bool known;          // found in the table, not guessed
	bool msx2;           // one for the MSX2, or (guessed) one with an MSX2's instructions in it
	bool psg;            // a PSG of its own on it, at ports 10 to 12
	bool usesDisk;       // it calls the disk system, at F37D
	uint32_t crc;        // of the file as it came
	uint8_t* ram;        // CART_SOUND's, the machine's to keep
	uint8_t* rom;        // size bytes, a power of two; past the file it's FF
	uint8_t* scrambled;  // CART_SWAPPED's and CART_SCRAMBLED's other reading of it
	uint32_t size, fileSize;
	uint32_t sramSize;
	uint8_t* flash;      // what's been written to the flash chip, or the hard disk and its state: flashSize bytes
	uint32_t flashSize;
	uint32_t diskSectors;  // the hard disk's image: its size, and what reads one of its sectors (NULL with none)
	bool (*diskRead)(uint32_t sector, uint8_t* to);
};

// What a cartridge on a flash chip keeps: FLASH_HEADER bytes, then its parts of 64 KB
enum { FLASH_HEADER = 16 };
unsigned flashParts(enum CartType type);
// An address of the chip's: the 8 KB it's in, NULL while the chip isn't simply read; a byte; and one written, true if
// what the blocks read from may have changed
const uint8_t* flashBlock(const struct Cart*, const struct CartState*, uint32_t offset);
uint8_t flashRead(const struct Cart*, const struct CartState*, uint32_t offset);
bool flashWrite(const struct Cart*, struct CartState*, uint32_t offset, uint8_t data);
void flashLoaded(struct CartState*);
// The hard disk
size_t ideSize(void);
void ideReset(const struct Cart*);
void ideLoaded(const struct Cart*);
uint8_t ideRead(const struct Cart*, uint16_t address);
void ideWrite(const struct Cart*, uint16_t address, uint8_t v);

// Copies the ROM and finds what kind it is, unless type says (CART_NONE: find it). False for one that's
// empty, too large or of a size its kind can't have.
bool cartLoad(struct Cart*, const uint8_t* rom, size_t size, enum CartType type);
void cartUnload(struct Cart*);
void cartReset(const struct Cart*, struct CartState*);
void cartLoaded(const struct Cart*, struct CartState*);
// What a ROM that isn't in the table looks like (*start: the page a plain one begins at)
enum CartType cartGuess(const uint8_t* rom, size_t size, uint8_t* start);
const char* cartTypeName(enum CartType);

// Where block (0-7) reads from, NULL when it isn't simply memory: cartRead then
const uint8_t* cartBlock(const struct Cart*, const struct CartState*, unsigned block);
uint8_t cartRead(const struct Cart*, struct CartState*, uint16_t address);
// True if what the blocks read from may have changed
bool cartWrite(const struct Cart*, struct CartState*, uint16_t address, uint8_t data);
// A write to an I/O port, the same way
bool cartOut(const struct Cart*, struct CartState*, uint8_t port, uint8_t data);
static inline bool cartHasScc(const struct Cart* c) {
	return c->type == CART_KONAMI_SCC || c->type == CART_SOUND || c->type == CART_FLASH_SCC;
}
// Whether an address is the SCC's now: the machine brings the sound up to date before it's used
static inline bool cartSccAt(const struct Cart* c, const struct CartState* s, uint16_t address) {
	if (c->type == CART_SOUND) {
		return s->flags & 0x20 ? address >= 0xB800 && address < 0xBFFE && (s->bank[3] & 0x80) :
			(address & 0xF800) == 0x9800 && (s->bank[2] & 0x3F) == 0x3F;
	}
	return (c->type == CART_KONAMI_SCC || c->type == CART_FLASH_SCC) && (address & 0xF800) == 0x9800 && (s->bank[2] & 0x3F) == 0x3F;
}
// The SCC run on: the sum of its output
int32_t cartSccRun(struct CartState*, uint32_t clocks);

#endif
