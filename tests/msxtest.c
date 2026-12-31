/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */

// msxtest: the machine's own parts, on programs made here, no ROMs needed: the clocks instructions take
// with the opcode wait (Zilog's counts and one for each opcode byte fetched), the interrupt's, the slots,
// the 8255, the keyboard and joysticks, each mapper's banks, and save states filled with random bytes.
#include "../src/msx/msx.c"
#include "../debug/z80dis.h"

#include <stdio.h>
#include <stdlib.h>

static struct Msx o;
static int failures;
#define CHECK(x) do { if (!(x)) { printf("line %d: %s\n", __LINE__, #x); failures++; } } while (0)

static uint8_t bios[0x8000] = { 0xF3 };

static void fresh(void) {
	msxUnload(&o);
	memset(&o, 0, sizeof(o));
	msxSetBios(&o, bios, sizeof(bios), NULL, 0);
	msxPower(&o);
	msxPortWrite(&o, 0xAB, 0x82);
	msxPortWrite(&o, 0xA8, 0xFF);  // RAM everywhere
	o.m.clock = 0;
}

// The clocks an instruction takes, in the Z80's
static int timed(const uint8_t* code, size_t size) {
	fresh();
	memcpy(o.m.ram + MSX_RAM_AT(0x100), code, size);
	o.m.cpu.pc = 0x100;
	o.m.cpu.sp = 0xF000;
	o.m.cpu.hl.word = o.m.cpu.ix.word = o.m.cpu.iy.word = 0x2000;
	o.m.cpu.bc.word = 2, o.m.cpu.de.word = 0x3000;
	z80Instruction();
	return o.m.clock / MSX_CPU;
}
#define TIMED(clocks, ...) CHECK(timed((const uint8_t[]) { __VA_ARGS__ }, sizeof((const uint8_t[]) { __VA_ARGS__ })) == (clocks))

static void timing(void) {
	TIMED(5, 0x00);                    // NOP
	TIMED(8, 0x7E);                    // LD A,(HL)
	TIMED(8, 0x3E, 1);                 // LD A,n
	TIMED(11, 0x21, 0, 0);             // LD HL,nn
	TIMED(14, 0x3A, 0, 0);             // LD A,(nn)
	TIMED(12, 0xC5);                   // PUSH BC
	TIMED(18, 0xCD, 0, 2);             // CALL nn
	TIMED(11, 0xC9);                   // RET
	TIMED(12, 0xE5);                   // PUSH HL
	TIMED(12, 0xDB, 0x90);             // IN A,(n)
	TIMED(12, 0xD3, 0x90);             // OUT (n),A
	TIMED(14, 0xED, 0x79);             // OUT (C),A
	TIMED(23, 0xED, 0xB0);             // LDIR, going round
	TIMED(10, 0xCB, 0x00);             // RLC B
	TIMED(17, 0xCB, 0x06);             // RLC (HL)
	TIMED(21, 0xDD, 0x7E, 1);          // LD A,(IX+1)
	TIMED(22, 0xDD, 0xCB, 1, 0x46);    // BIT 0,(IX+1)
	TIMED(25, 0xDD, 0xCB, 1, 0xC6);    // SET 0,(IX+1)
	TIMED(12, 0xDD, 0x23);             // INC IX
	TIMED(13, 0x18, 0);                // JR
	TIMED(10, 0xED, 0x44);             // NEG
	// The interrupt in mode 1: 13 clocks and the acknowledge's wait
	fresh();
	o.m.cpu.iff1 = o.m.cpu.iff2 = 1, o.m.cpu.im = 1, o.m.cpu.sp = 0xF000, o.m.cpu.pc = 0x100;
	o.m.ram[MSX_RAM_AT(0x38)] = 0xC9;
	o.m.vdp.irqFrame.pending = o.m.vdp.irqFrame.enable = 1;
	o.m.irq = 1;
	CHECK(z80Irq(0xFF) && o.m.cpu.pc == 0x38 && o.m.clock / MSX_CPU == 13);
	// A frame of nothing but NOPs, its clocks and the VDP's together: 59,736 of the Z80's at 60 Hz, 71,364 at 50
	for (int pal = 0; pal < 2; pal++) {
		fresh();
		o.pal = pal;
		o.m.cpu.pc = 0;
		msxReset(&o);
		int32_t const frame = frameClocks(&o);
		CHECK(frame / MSX_CPU == (pal ? 71364 : 59736));
		for (int i = 0; i < 3; i++) {
			msxRunFrame(&o);
			CHECK(o.m.clock >= 0 && o.m.clock < 30 * MSX_CPU && o.m.vdpClock == 0);
		}
	}
	// Halted with interrupts on: the VDP's wakes it at line 192, and one a frame comes
	fresh();
	static const uint8_t wait[] = { 0x3E, 0xE0, 0xD3, 0x99, 0x3E, 0x81, 0xD3, 0x99, 0xED, 0x56, 0xFB, 0x76, 0x18, 0xFD };
	static const uint8_t handler[] = { 0xF5, 0xDB, 0x99, 0x3A, 0, 0x40, 0x3C, 0x32, 0, 0x40, 0xF1, 0xFB, 0xC9 };
	memcpy(o.m.ram + MSX_RAM_AT(0x100), wait, sizeof(wait));
	memcpy(o.m.ram + MSX_RAM_AT(0x38), handler, sizeof(handler));
	o.m.cpu.pc = 0x100, o.m.cpu.sp = 0xF000;
	for (int i = 0; i < 10; i++) {
		msxRunFrame(&o);
	}
	CHECK(o.m.ram[MSX_RAM_AT(0x4000)] == 10);
}

static void ports(void) {
	fresh();
	// Each page from its own slot, as port A says
	o.m.ram[MSX_RAM_AT(0x0000)] = 0x11, o.m.ram[MSX_RAM_AT(0x4000)] = 0x22, o.m.ram[MSX_RAM_AT(0x8000)] = 0x33, o.m.ram[MSX_RAM_AT(0xC000)] = 0x44;
	msxPortWrite(&o, 0xA8, 0xF0);
	CHECK(msxPortRead(&o, 0xA8) == 0xF0);
	CHECK(msxBusRead(&o, 0) == 0xF3 && msxBusRead(&o, 0x4000) == 0 && msxBusRead(&o, 0x8000) == 0x33 && msxBusRead(&o, 0xC000) == 0x44);
	msxBusWrite(&o, 0, 0x55);
	msxPortWrite(&o, 0xA8, 0xFF);
	CHECK(msxBusRead(&o, 0) == 0x11);
	msxPortWrite(&o, 0xA8, 0xF4);
	CHECK(msxBusRead(&o, 0x4000) == 0xFF);  // no cartridge
	// Port C's bits one at a time, and the keyboard's row from it
	msxPortWrite(&o, 0xAA, 0x50);
	msxPortWrite(&o, 0xAB, 0x0F);
	CHECK(msxPortRead(&o, 0xAA) == 0xD0);
	msxPortWrite(&o, 0xAB, 0x0E);
	CHECK(msxPortRead(&o, 0xAA) == 0x50);
	o.keys[MSX_KEY_SPACE >> 3] = 1u << (MSX_KEY_SPACE & 7);
	msxPortWrite(&o, 0xAA, 0x58);
	CHECK(msxPortRead(&o, 0xA9) == 0xFE);
	msxPortWrite(&o, 0xAA, 0x57);
	CHECK(msxPortRead(&o, 0xA9) == 0xFF);
	// The joysticks through the PSG: the one port B chooses, with its pin 8 low
	o.joystick[0] = MSX_UP | MSX_TRIGGER_A, o.joystick[1] = MSX_LEFT;
	msxPortWrite(&o, 0xA0, 7), msxPortWrite(&o, 0xA1, 0x80);
	msxPortWrite(&o, 0xA0, 15), msxPortWrite(&o, 0xA1, 0x0F);
	msxPortWrite(&o, 0xA0, 14);
	CHECK((msxPortRead(&o, 0xA2) & 0x3F) == (0x3F & ~(MSX_UP | MSX_TRIGGER_A)));
	msxPortWrite(&o, 0xA0, 15), msxPortWrite(&o, 0xA1, 0x4F);
	msxPortWrite(&o, 0xA0, 14);
	CHECK((msxPortRead(&o, 0xA2) & 0x3F) == (0x3F & ~MSX_LEFT));
	msxPortWrite(&o, 0xA0, 15), msxPortWrite(&o, 0xA1, 0x6F);
	msxPortWrite(&o, 0xA0, 14);
	CHECK((msxPortRead(&o, 0xA2) & 0x3F) == 0x3F);
	// Whichever way register 7 has the ports
	msxPortWrite(&o, 0xA0, 15), msxPortWrite(&o, 0xA1, 0x0F);
	msxPortWrite(&o, 0xA0, 14), msxPortWrite(&o, 0xA1, 0);
	for (int way = 0; way < 4; way++) {
		msxPortWrite(&o, 0xA0, 7), msxPortWrite(&o, 0xA1, (uint8_t) (way << 6 | 0x3F));
		CHECK(msxPortRead(&o, 0xA2) == (way << 6 | 0x3F));
		msxPortWrite(&o, 0xA0, 14);
		CHECK((msxPortRead(&o, 0xA2) & 0x3F) == (0x3F & ~(MSX_UP | MSX_TRIGGER_A)));
		msxPortWrite(&o, 0xA0, 15);
		CHECK(msxPortRead(&o, 0xA2) == 0x0F);
	}
	msxPortWrite(&o, 0xA0, 7), msxPortWrite(&o, 0xA1, 0x80);
}

// A ROM whose every 8 KB says its number, in slot 1, seen in all four pages
static uint8_t rom[0x200000];
static void insert(enum CartType type, size_t size) {
	for (size_t i = 0; i < size; i++) {
		rom[i] = (uint8_t) (i >> 13);
	}
	fresh();
	CHECK(msxInsert(&o, 0, rom, size, type));
	cartReset(&o.cart[0], &o.m.cart[0]);
	msxPortWrite(&o, 0xA8, 0x55);
}
#define AT(address) msxBusRead(&o, address)
#define SET(address, v) msxBusWrite(&o, address, v)

static void mappers(void) {
	insert(CART_ASCII8, 0x40000);
	SET(0x6000, 3), SET(0x6800, 4), SET(0x7000, 5), SET(0x7FFF, 38);
	CHECK(AT(0x4000) == 3 && AT(0x7FFF) == 4 && AT(0x8000) == 5 && AT(0xBFFF) == 6 && AT(0xC000) == 0xFF && AT(0) == 0xFF);
	insert(CART_ASCII16, 0x40000);
	SET(0x6000, 3), SET(0x77FF, 4), SET(0x6800, 9);
	CHECK(AT(0x4000) == 6 && AT(0x6000) == 7 && AT(0x8000) == 8 && AT(0xA000) == 9);
	insert(CART_ASCII16X, 0x100000);
	SET(0x6000, 3), SET(0x7000, 4);
	CHECK(AT(0x4000) == 6 && AT(0x6000) == 7 && AT(0x8000) == 8 && AT(0xA000) == 9);
	SET(0xB000, 5), SET(0x5000, 9);  // (from any page, but not without A13)
	CHECK(AT(0x4000) == 6 && AT(0x8000) == 10);
	insert(CART_ASCII8_SRAM, 0x20000);
	SET(0x7000, 0x10), SET(0x8123, 0x5A);
	CHECK(AT(0x8123) == 0x5A && o.m.cart[0].sram[0x123] == 0x5A);
	SET(0x7000, 2), SET(0x8123, 1);
	CHECK(AT(0x8123) == 2 && o.m.cart[0].sram[0x123] == 0x5A);
	insert(CART_ASCII16_SRAM, 0x20000);
	SET(0x7000, 0x08), SET(0x8123, 0x5A);
	CHECK(AT(0x8123) == 0x5A && AT(0xB923) == 0x5A);
	SET(0x7000, 1);
	CHECK(AT(0x8123) == 2);
	insert(CART_KONAMI, 0x20000);
	CHECK(AT(0x4000) == 0 && AT(0x6000) == 1 && AT(0x8000) == 2 && AT(0xA000) == 3);
	SET(0x4000, 7), SET(0x6000, 8), SET(0x8000, 9), SET(0xA000, 10);
	CHECK(AT(0x4000) == 0 && AT(0x6000) == 8 && AT(0x8000) == 9 && AT(0xA000) == 10);
	insert(CART_KONAMI_SCC, 0x20000);
	SET(0x5000, 4), SET(0x7000, 5), SET(0x9000, 6), SET(0xB000, 7), SET(0x6000, 1);
	CHECK(AT(0x4000) == 4 && AT(0x6000) == 5 && AT(0x8000) == 6 && AT(0xA000) == 7 && AT(0x9800) == 6);
	SET(0x9000, 0x3F), SET(0x9805, 0x77);
	CHECK(AT(0x8000) == 15 && AT(0x9805) == 0x77 && AT(0x9F05) == 0x77 && AT(0x9880) == 0xFF);
	// The SCC heard: a square on its first channel
	for (int i = 0; i < 32; i++) {
		SET(0x9800 + i, i < 16 ? 0x7F : 0x80);
	}
	SET(0x9880, 100), SET(0x988A, 15), SET(0x988F, 1);
	o.m.cpu.pc = 0xC000, o.m.cpu.halt = 1;
	msxRunFrame(&o);
	int most = 0;
	for (int i = 0; i < o.soundFrames; i++) {
		most = o.samples[i * 2] > most ? o.samples[i * 2] : most;
	}
	CHECK(most > 1000 && o.soundFrames >= 746 && o.soundFrames <= 747);
	insert(CART_PLAIN, 0x8000);
	o.cart[0].start = 1;
	msxMapMemory(&o);
	CHECK(AT(0x4000) == 0 && AT(0xA000) == 3 && AT(0) == 0xFF && AT(0xC000) == 0xFF);
	o.cart[0].repeats = true;
	msxMapMemory(&o);
	CHECK(AT(0) == 0 && AT(0x8000) == 0 && AT(0xE000) == 3);
	// A board named after the header (by MSXgl) is that one, whatever the rest would say
	static const struct { char tag[9]; enum CartType type; } named[] = {
		{ "ROM_ASC8", CART_ASCII8 }, { "ROM_AS16", CART_ASCII16 }, { "ROM_KON4", CART_KONAMI },
		{ "ROM_KON5", CART_KONAMI_SCC }, { "ASCII16X", CART_ASCII16X },
	};
	for (size_t i = 0; i < sizeof(named) / sizeof(*named); i++) {
		memset(rom, 0, 0x20000);
		memcpy(rom, "AB", 2);
		memcpy(rom + 0x10, named[i].tag, 8);
		fresh();
		CHECK(msxInsert(&o, 0, rom, 0x20000, CART_NONE) && o.cart[0].type == named[i].type);
	}
	// The name says nothing of RAM to save in, but a program that puts the first bank past its ROM at 8000 has it
	static const uint8_t saves[] = { 0x3E, 1, 0x32, 0, 0x68, 0x3E, 2, 0x32, 0, 0x78, 0x3E, 0x10, 0x32, 0, 0x70 };
	memset(rom, 0, 0x20000);
	memcpy(rom, "AB", 2);
	memcpy(rom + 0x10, "ROM_ASC8", 8);
	memcpy(rom + 0x18, saves, sizeof(saves));
	fresh();
	CHECK(msxInsert(&o, 0, rom, 0x20000, CART_NONE) && o.cart[0].type == CART_ASCII8_SRAM && o.cart[0].sramSize == 0x2000);
}

// Every kind of cartridge at every size it takes, its state and the machine's filled with random bytes,
// loaded and run on: built with the sanitizers, a read outside anything stops it
static void states(void) {
	// (the FM-PAC's has its music too, and a flash chip's what's written to it)
	uint8_t* const state = malloc(msxStateSize(&o) + sizeof(struct MsxMusic) + FLASH_HEADER + flashParts(CART_ASCII16X) * 0x10000 + ideSize());
	uint32_t seed = 1;
	for (int type = CART_PLAIN; type < CART_SOUND; type++) {
		for (size_t size = 0x2000; size <= sizeof(rom); size *= 2) {
			fresh();
			if (!msxInsert(&o, 0, rom, size, (enum CartType) type)) {
				continue;
			}
			for (int round = 0; round < 4; round++) {
				msxSaveState(&o, state);
				for (size_t i = 16; i < msxStateSize(&o); i++) {
					seed ^= seed << 13, seed ^= seed >> 17, seed ^= seed << 5;
					state[i] = (uint8_t) seed;
				}
				CHECK(msxLoadState(&o, state, msxStateSize(&o)));
				msxPortWrite(&o, 0xA8, 0x55);
				for (unsigned a = 0; a < 0x10000; a += 7) {
					SET((uint16_t) (a * 13), (uint8_t) a);
					AT((uint16_t) a);
				}
				msxRunFrame(&o);
				msxRunFrame(&o);
			}
		}
	}
	free(state);
}

// The BIOS that's built in: it starts a cartridge, which says so in RAM
static void builtIn(void) {
	static const uint8_t cart[0x2000] = { 'A', 'B', 0x10, 0x40, [0x10] = 0x3E, 0x5A, 0x32, 0x00, 0xE0, 0x18, 0xFE };
	msxUnload(&o);
	memset(&o, 0, sizeof(o));
	msxSetOpenBios(&o, false);
	CHECK(msxInsert(&o, 0, cart, sizeof(cart), CART_PLAIN));
	o.cart[0].start = 1;
	msxPower(&o);
	for (int i = 0; i < 400 && o.m.ram[MSX_RAM_AT(0xE000)] != 0x5A; i++) {
		msxRunFrame(&o);
	}
	CHECK(o.m.ram[MSX_RAM_AT(0xE000)] == 0x5A);
}

// The MSX2's: it starts a cartridge on it, which writes the video RAM through the V9938; the mapper,
// the expanded slot and the clock
static void msx2(void) {
	static const uint8_t cart[0x2000] = { 'A', 'B', 0x10, 0x40, [0x10] = 0x3E, 0x5A, 0x32, 0x00, 0xE0, 0x18, 0xFE };
	msxUnload(&o);
	memset(&o, 0, sizeof(o));
	msx2SetOpenBios(&o, false, false);
	CHECK(msxInsert(&o, 0, cart, sizeof(cart), CART_PLAIN));
	o.cart[0].start = 1;
	msxPower(&o);
	int frames = 0;
	while (frames++ < 400 && o.m2.ram[(o.m2.segment[3] * 0x4000 + 0x2000) % MSX2_RAM] != 0x5A) {
		msxRunFrame(&o);
		CHECK(o.m2.vdp.line == 0 && o.m2.vdp.clock < 150);  // (an instruction past it at most)
	}
	CHECK(frames < 400);
	// A state loaded and saved again is the same, also after a program changes to 50 Hz
	o.m2.vdp.reg[9] |= 2;
	msxRunFrame(&o);
	uint8_t* const before = malloc(msxStateSize(&o));
	uint8_t* const after = malloc(msxStateSize(&o));
	size_t const size = msxStateSize(&o);
	msxSaveState(&o, before);
	CHECK(msxLoadState(&o, before, size));
	msxSaveState(&o, after);
	CHECK(!memcmp(before, after, size));
	free(before), free(after);
	o.m2.vdp.reg[9] &= (uint8_t) ~2;
	msxRunFrame(&o);
	msxPortWrite(&o, 0xA8, 0xFF);
	msxBusWrite(&o, 0xFFFF, 0);
	CHECK(msxBusRead(&o, 0xFFFF) == 0xFF);
	for (int i = 0; i < MSX2_RAM / 0x4000; i++) {
		msxPortWrite(&o, 0xFE, (uint8_t) i);
		msxBusWrite(&o, 0x8123, (uint8_t) (i + 1));
	}
	for (int i = 0; i < MSX2_RAM / 0x4000; i++) {
		msxPortWrite(&o, 0xFD, (uint8_t) i);
		CHECK(msxBusRead(&o, 0x4123) == i + 1 && o.m2.ram[i * 0x4000 + 0x123] == i + 1);
	}
	CHECK(msxPortRead(&o, 0xFD) == 0xFF);
	msxBusWrite(&o, 0xFFFF, 0x01);
	CHECK(msxBusRead(&o, 0xFFFF) == 0xFE && msxBusRead(&o, 0) == o.subBios[0] && msxBusRead(&o, 0x1234) == o.subBios[0x1234]);
	msxBusWrite(&o, 0xFFFF, 0x04);
	CHECK(msxBusRead(&o, 0x4123) == 0xFF);
	// The board whose bank any write to 0000 sets
	static uint8_t big[0x20000];
	for (size_t i = 0; i < sizeof(big); i++) {
		big[i] = (uint8_t) (i >> 14);
	}
	CHECK(msxInsert(&o, 0, big, sizeof(big), CART_BANK0000));
	msxReset(&o);
	msxPortWrite(&o, 0xA8, 0xD4);
	msxBusWrite(&o, 0, 5);
	CHECK(msxBusRead(&o, 0x8000) == 5 && msxBusRead(&o, 0xBFFF) == 5 && msxBusRead(&o, 0x4000) == 0xFF);
	msxPortWrite(&o, 0xA8, 0xD3);
	msxBusWrite(&o, 0, 3);
	CHECK(msxBusRead(&o, 0x8000) == 3 && msxBusRead(&o, 0) == 3);
	msxUnload(&o);
	CHECK(msxInsert(&o, 0, cart, sizeof(cart), CART_PLAIN));
	// A cheat's write, seen by the CPU: an MSX's RAM
	msxPortWrite(&o, 0xA8, 0xFC);
	msxPoke(&o, -1, 0xC123, 0x5A);
	CHECK(msxBusRead(&o, 0xC123) == 0x5A);
	// A leap year's end of February, and the year's
	struct Rp5c01 c = { 0 };
	rp5c01Set(&c, 2024, 2, 28, 3, 23, 59, 59);
	c.left = 10;
	rp5c01Run(&c, 10, 100);
	CHECK(c.block[0][7] == 9 && c.block[0][8] == 2 && c.block[0][9] == 2 && c.block[0][0] == 0 && c.block[0][5] == 0 && c.block[0][6] == 4);
	rp5c01Set(&c, 2099, 12, 31, 4, 23, 59, 59);
	rp5c01Run(&c, 100, 100);
	CHECK(c.block[0][7] == 1 && c.block[0][9] == 1 && c.block[0][11] == 0 && c.block[0][12] == 2);
	// States filled with random bytes
	uint8_t* const state = malloc(msxStateSize(&o));
	uint32_t seed = 9;
	for (int round = 0; round < 60; round++) {
		msxSaveState(&o, state);
		for (size_t i = 16; i < msxStateSize(&o); i++) {
			seed ^= seed << 13, seed ^= seed >> 17, seed ^= seed << 5;
			state[i] = (uint8_t) seed;
		}
		CHECK(msxLoadState(&o, state, msxStateSize(&o)));
		for (int i = 0; i < 5; i++) {
			msxRunFrame(&o);
		}
	}
	free(state);
}

// MSX-MUSIC: its ROM's slot, a note on its chip that stops with the switch or the machine without it, its
// states, and random ones
// An MSX2+'s Kanji BASIC, in the second and third quarters of the part of slot 3 with the sub-ROM; an MSX2 has none
static void kanjiBasic(void) {
	static uint8_t rom[0x8000];
	for (int i = 0; i < 0x8000; i++) {
		rom[i] = (uint8_t) (i ^ i >> 8);
	}
	fresh();
	msx2SetOpenBios(&o, false, false);
	CHECK(!msxSetKanjiBasic(&o, rom, sizeof(rom)) && !o.hasKanjiBasic);
	rom[0] = 'A', rom[1] = 'B';
	CHECK(!msxSetKanjiBasic(&o, rom, 0x4000));
	CHECK(msxSetKanjiBasic(&o, rom, sizeof(rom)));
	for (int plus = 0; plus < 2; plus++) {
		o.plus = plus;
		msxPower(&o);
		msxPortWrite(&o, 0xAB, 0x82);
		msxPortWrite(&o, 0xA8, 0xFF);
		msxBusWrite(&o, 0xFFFF, 0x15);
		CHECK(msxBusRead(&o, 0x0000) == o.subBios[0]);
		static const uint16_t places[] = { 0x4000, 0x5FFF, 0x6000, 0x7FFF, 0x8000, 0xA123, 0xBFFF };
		for (int i = 0; i < 7; i++) {
			msxBusWrite(&o, places[i], 0x12);
			CHECK(msxBusRead(&o, places[i]) == (plus ? rom[places[i] - 0x4000] : 0xFF));
		}
	}
	o.plus = false;
	msxSetKanjiBasic(&o, NULL, 0);
	CHECK(!o.hasKanjiBasic);
	msxSetOpenKanjiBasic(&o);
	CHECK(o.hasKanjiBasic && o.kanjiBasic[0] == 'A' && o.kanjiBasic[1] == 'B');
	msxSetKanjiBasic(&o, NULL, 0);
}

static void music(void) {
	static uint8_t rom[0x4000];
	CHECK(!msxSetMusicRom(&o, rom, sizeof(rom)));
	memcpy(rom + 0x18, "APRLOPLL", 8);
	static int32_t loudest[4];
	static int16_t after[MSX_SOUND_MAX * 2];
	for (int kind = 0; kind < 4; kind++) {  // played, muted, without the chip, an MSX
		fresh();
		if (kind < 3) {
			msx2SetOpenBios(&o, false, false);
		}
		CHECK(msxSetMusicRom(&o, rom, sizeof(rom)));
		o.music = kind != 2;
		o.muted = kind == 1 ? MSX_MUTE_MUSIC : 0;
		msxPower(&o);
		msxPortWrite(&o, 0xAB, 0x82);
		msxPortWrite(&o, 0xA8, 0xFC);
		if (kind < 3) {
			msxBusWrite(&o, 0xFFFF, 0x0C);
			CHECK(msxBusRead(&o, 0x401C) == (kind == 2 ? 0xFF : 'O') && msxBusRead(&o, 0x8000) != 'A');
		}
		static const uint8_t note[][2] = { { 0x30, 0x10 }, { 0x10, 0x80 }, { 0x20, 0x19 } };
		for (int i = 0; i < 3; i++) {
			msxPortWrite(&o, 0x7C, note[i][0]);
			msxPortWrite(&o, 0x7D, note[i][1]);
		}
		o.m.cpu.halt = 1, o.m.cpu.iff1 = 0;
		for (int i = 0; i < 20; i++) {
			msxRunFrame(&o);
		}
		for (int i = 0; i < o.soundFrames * 2; i++) {
			loudest[kind] = abs(o.samples[i]) > loudest[kind] ? abs(o.samples[i]) : loudest[kind];
		}
		uint8_t* const state = malloc(msxStateSize(&o));
		msxSaveState(&o, state);
		msxRunFrame(&o);
		memcpy(after, o.samples, sizeof(after));
		CHECK(msxLoadState(&o, state, msxStateSize(&o)));
		msxRunFrame(&o);
		CHECK(!memcmp(after, o.samples, (size_t) o.soundFrames * 4));
		uint32_t seed = 99;
		for (int round = 0; round < 20 && !kind; round++) {
			for (size_t i = 16; i < msxStateSize(&o); i++) {
				seed ^= seed << 13, seed ^= seed >> 17, seed ^= seed << 5;
				state[i] = (uint8_t) seed;
			}
			CHECK(msxLoadState(&o, state, msxStateSize(&o)));
			msxRunFrame(&o);
		}
		free(state);
	}
	CHECK(loudest[0] > 1000 && loudest[0] < 8000 && loudest[1] < 50 && loudest[2] < 50 && loudest[3] < 50);
	o.music = false;
	o.muted = 0;
}

// The FM-PAC: its banks, the key to its RAM, its chip by the ports and by its own addresses, on each machine,
// with the battery's memory kept over power and an MSX2's own ROM gone
static void fmPac(void) {
	static uint8_t pac[0x10000];
	for (size_t i = 0; i < sizeof(pac); i++) {
		pac[i] = (uint8_t) (i >> 14);
	}
	memcpy(pac + 0x18, "PAC2OPLL", 8);
	for (int kind = 0; kind < 2; kind++) {
		fresh();
		if (kind) {
			msx2SetOpenBios(&o, false, false);
		}
		CHECK(msxSetMusicRom(&o, NULL, 0));
		CHECK(msxInsert(&o, 1, pac, sizeof(pac), CART_NONE) && o.cart[1].type == CART_FMPAC && o.cart[1].sramSize == 0x2000);
		CHECK(msxHasFmPac(&o));
		msxPower(&o);
		msxPortWrite(&o, 0xAB, 0x82);
		if (kind) {
			msxPortWrite(&o, 0xA8, 0xFC);
			msxBusWrite(&o, 0xFFFF, 0x0C);
			CHECK(msxBusRead(&o, 0x4018) == 0xFF);
		}
		msxPortWrite(&o, 0xA8, 0xE8);
		CHECK(msxBusRead(&o, 0x4018) == 'P' && msxBusRead(&o, 0x7000) == 0 && msxBusRead(&o, 0x8000) == 0xFF);
		msxBusWrite(&o, 0x7FF7, 0x82);
		CHECK(msxBusRead(&o, 0x4000) == 2 && msxBusRead(&o, 0x7FF5) == 2 && msxBusRead(&o, 0x7FF7) == 2);
		msxBusWrite(&o, 0x4000, 0x77);
		msxBusWrite(&o, 0x5FFE, 0x4D);
		CHECK(msxBusRead(&o, 0x4000) == 2);
		msxBusWrite(&o, 0x5FFF, 0x69);
		msxBusWrite(&o, 0x4000, 0x5A), msxBusWrite(&o, 0x5FFD, 0xA5);
		CHECK(msxBusRead(&o, 0x4000) == 0x5A && msxBusRead(&o, 0x5FFD) == 0xA5 && msxBusRead(&o, 0x6000) == 0xFF && msxBusRead(&o, 0x5FFE) == 0x4D);
		msxBusWrite(&o, 0x5FFF, 0);
		CHECK(msxBusRead(&o, 0x4000) == 2 && o.m.cart[1].sram[0] == 0x5A);
		// The ports only once they're let through; its own addresses always
		msxPortWrite(&o, 0x7C, 0x30), msxPortWrite(&o, 0x7D, 0x10);
		CHECK(!o.f.used);
		msxBusWrite(&o, 0x7FF4, 0x30), msxBusWrite(&o, 0x7FF5, 0x10);
		CHECK(o.f.used);
		o.f.used = 0;
		msxBusWrite(&o, 0x7FF6, 0xFF);
		CHECK(msxBusRead(&o, 0x7FF6) == 0x11);
		msxPortWrite(&o, 0x7C, 0x30), msxPortWrite(&o, 0x7D, 0x10);
		CHECK(o.f.used);
		uint8_t* const state = malloc(msxStateSize(&o));
		msxSaveState(&o, state);
		o.f.used = 0;
		msxBusWrite(&o, 0x7FF7, 1);
		CHECK(msxLoadState(&o, state, msxStateSize(&o)) && o.f.used && msxBusRead(&o, 0x4000) == 2);
		free(state);
		msxPower(&o);
		CHECK(o.m.cart[1].sram[0] == 0x5A && o.m.cart[1].sram[0x1FFD] == 0xA5 && !o.m.cart[1].flags && !o.f.used);
	}
	msxUnload(&o);
	o.music = false;
}

// The sound cartridge: its RAM read only until the mode register says, its banks, the SCC-I's two layouts, states
// Moonsound: what it says it is, a voice of each half heard on its side, its RAM, muted and without the chip, its timer, and states
static void moon(void) {
	static uint8_t rom[MSX_MOON_ROM];
	rom[0] = 0, rom[1] = 0, rom[2] = 0x20, rom[5] = 0xFF, rom[6] = 0xC0, rom[8] = 0xF0, rom[10] = 0x0F;  // wave 0: 64 samples of 8 bits
	for (int i = 0; i < 64; i++) {
		rom[0x20 + i] = i < 32 ? 0x60 : 0xA0;
	}
	for (int kind = 0; kind < 4; kind++) {  // the wave half, the FM half, muted, none
		fresh();
		o.moon = kind != 3, o.moonRom = rom;
		o.muted = kind == 2 ? MSX_MUTE_MOON : 0;
		msxPower(&o);
		msxPortWrite(&o, 0xC6, 5), msxPortWrite(&o, 0xC7, 3);
		CHECK(kind == 3 ? msxPortRead(&o, 0xC4) == 0xFF : (msxPortRead(&o, 0xC4) & 0xFE) == 2);
		static const uint8_t ram[][2] = { { 2, 0x13 }, { 3, 0x20 }, { 4, 0 }, { 5, 0 }, { 6, 0x5A }, { 3, 0x20 }, { 4, 0 }, { 5, 0 } };
		for (int i = 0; i < 8; i++) {
			msxPortWrite(&o, 0x7E, ram[i][0]), msxPortWrite(&o, 0x7F, ram[i][1]);
		}
		msxPortWrite(&o, 0x7E, 6);
		CHECK(msxPortRead(&o, 0x7F) == (kind == 3 ? 0xFF : 0x5A));
		// (The last register is where it's heard: the right half here, and in the FM half's the left)
		static const uint8_t wave[][2] = { { 2, 0x10 }, { 0xF9, 0 }, { 0x20, 0 }, { 0x08, 0 }, { 0x38, 0x10 }, { 0x50, 1 }, { 0x68, 0x87 } };
		static const uint8_t note[][2] = { { 0x20, 0x21 }, { 0x40, 0x3F }, { 0x60, 0xF0 }, { 0x80, 0x0F }, { 0x23, 0x21 }, { 0x43, 0 }, { 0x63, 0xF0 },
			{ 0x83, 0x0F }, { 0xC0, 0x10 }, { 0xA0, 0x41 }, { 0xB0, 0x32 } };
		o.m.cpu.halt = 1, o.m.cpu.iff1 = 0;
		for (int i = 0; i < (kind == 1 ? 11 : 7); i++) {
			msxPortWrite(&o, kind == 1 ? 0xC4 : 0x7E, kind == 1 ? note[i][0] : wave[i][0]);
			msxPortWrite(&o, kind == 1 ? 0xC5 : 0x7F, kind == 1 ? note[i][1] : wave[i][1]);
		}
		int loud[2] = { 0, 0 };
		uint8_t* const state = malloc(msxStateSize(&o));
		int16_t kept[MSX_SOUND_MAX * 2];
		for (int i = 0; i < 20; i++) {
			if (i == 18) {
				msxSaveState(&o, state);
			}
			msxRunFrame(&o);
			for (int k = 0; k < o.soundFrames * 2; k++) {
				loud[k & 1] = o.samples[k] > loud[k & 1] ? o.samples[k] : loud[k & 1];
			}
			memcpy(kept, o.samples, sizeof(kept));
		}
		CHECK(loud[0] > 200 ? kind == 1 && loud[0] > 5 * loud[1] : kind != 1);
		CHECK(loud[1] > 200 ? kind == 0 && loud[1] > 5 * loud[0] : kind != 0);
		CHECK(msxLoadState(&o, state, msxStateSize(&o)));
		msxRunFrame(&o), msxRunFrame(&o);
		CHECK(!memcmp(kept, o.samples, (size_t) o.soundFrames * 4));
		state[7] ^= 0x80;
		CHECK(!msxLoadState(&o, state, msxStateSize(&o)));
		free(state);
		// Its first timer, 100 steps of 80.8 microseconds: 8 ms, half a frame
		msxPortWrite(&o, 0xC4, 2), msxPortWrite(&o, 0xC5, 156), msxPortWrite(&o, 0xC4, 4), msxPortWrite(&o, 0xC5, 1);
		CHECK(kind == 3 || !(msxPortRead(&o, 0xC4) & 0x80));
		msxRunFrame(&o);
		CHECK(kind == 3 || (msxPortRead(&o, 0xC4) & 0xE0) == 0xC0);
	}
	o.moon = false, o.moonRom = NULL, o.muted = 0;
}

// The office board: its banks, the small ones, its RAM in the first page and what's left of it with the banks elsewhere
static void office(void) {
	static uint8_t rom[0x100000];
	for (unsigned i = 0; i < sizeof(rom); i++) {
		rom[i] = (uint8_t) (i < 0x80000 ? i >> 13 : i >> 11);
	}
	fresh();
	CHECK(msxInsert(&o, 0, rom, sizeof(rom), CART_OFFICE) && o.cart[0].sramSize == 0x4000);
	msxPower(&o);
	msxPortWrite(&o, 0xA8, 0xD5);  // (slot 1 up to BFFF)
	CHECK(msxBusRead(&o, 0x4000) == 0 && msxBusRead(&o, 0) == 0xFF);
	static const uint16_t at[] = { 0x4FFF, 0x6FFF, 0x8FFF, 0xAFFF };
	for (unsigned i = 0; i < 4; i++) {
		msxBusWrite(&o, at[i], (uint8_t) (5 + i));
	}
	for (unsigned i = 0; i < 4; i++) {
		CHECK(msxBusRead(&o, (uint16_t) (0x4000 + i * 0x2000)) == 5 + i && msxBusRead(&o, (uint16_t) (0x5FFF + i * 0x2000)) == 5 + i);
	}
	msxBusWrite(&o, 0x77FF, 0x21), msxBusWrite(&o, 0x7FFF, 0x9A);
	CHECK(msxBusRead(&o, 0x7000) == 6);
	msxBusWrite(&o, 0xAFFF, 0x88);
	CHECK(msxBusRead(&o, 0x6000) == 6 && msxBusRead(&o, 0x7000) == 0x21 && msxBusRead(&o, 0x77FF) == 0x21 && msxBusRead(&o, 0x7800) == 0x9A && msxBusRead(&o, 0xA000) == 8);
	msxBusWrite(&o, 0x1234, 0x55);
	CHECK(msxBusRead(&o, 0x1234) == 0xFF);
	msxBusWrite(&o, 0x4FFF, 0x85);
	msxBusWrite(&o, 0x1234, 0x55), msxBusWrite(&o, 0x3FFF, 0x66);
	CHECK(msxBusRead(&o, 0x1234) == 0x55 && msxBusRead(&o, 0x3FFF) == 0x66 && msxBusRead(&o, 0x4000) == 5);
	msxPower(&o);
	CHECK(msxBusRead(&o, 0x1234) != 0x55);
	msxPortWrite(&o, 0xA8, 0xD5), msxBusWrite(&o, 0x4FFF, 0x80);
	CHECK(msxBusRead(&o, 0x1234) == 0x55);
	cartUnload(&o.cart[0]);
}

// The RS-232C interface: its ROM, the speed of bytes both ways, its interrupt and mask, a byte lost, its timer, and states
static void serial(void) {
	static uint8_t rom[0x4000] = { 'A', 'B', [0x3FFF] = 7 };
	fresh();
	CHECK(msxPortRead(&o, 0x81) == 0xFF && msxPortRead(&o, 0x82) == 0xFF);
	CHECK(msxInsert(&o, 1, rom, sizeof(rom), CART_SERIAL) && msxHasSerial(&o));
	msxPower(&o);
	msxPortWrite(&o, 0xA8, 0xFA);
	CHECK(msxBusRead(&o, 0x4000) == 'A' && msxBusRead(&o, 0x7FFF) == 7 && msxBusRead(&o, 0) == 0xFF);
	CHECK(msxPortRead(&o, 0x82) == 0x3F);
	o.serialCarrier = true;
	CHECK(msxPortRead(&o, 0x82) == 0x3E);
	// 1200 bits a second both ways, reset from whatever it was in, 8 bits, no parity, one stop bit
	static const uint8_t setup[][2] = { { 0x87, 0x16 }, { 0x84, 96 }, { 0x87, 0x76 }, { 0x85, 96 }, { 0x85, 0 }, { 0x81, 0 }, { 0x81, 0 }, { 0x81, 0 }, { 0x81, 0x40 },
		{ 0x81, 0x4E }, { 0x81, 0x27 } };
	for (unsigned i = 0; i < sizeof(setup) / sizeof(*setup); i++) {
		msxPortWrite(&o, setup[i][0], setup[i][1]);
	}
	CHECK(msxSerialReady(&o) && msxPortRead(&o, 0x81) == 0x85);
	o.m.cpu.halt = 1, o.m.cpu.iff1 = 0;
	msxRunFrame(&o);
	// 120 bytes a second: two a frame, and what's written while one goes waits
	msxPortWrite(&o, 0x80, 'a');
	CHECK(msxPortRead(&o, 0x81) == 0x81);
	msxPortWrite(&o, 0x80, 'b');
	CHECK(msxPortRead(&o, 0x81) == 0x80);
	int sent = (int) o.serialOutCount;
	CHECK(sent == 1 && o.serialOut[0] == 'a');
	msxRunFrame(&o);
	CHECK(o.serialOutCount == 1 && o.serialOut[0] == 'b' && (msxPortRead(&o, 0x81) & 1));
	for (int i = 0; i < 60; i++) {
		o.serialIn[o.serialInCount++] = (uint8_t) (i + 1);
	}
	msxPortWrite(&o, 0x82, 0xFE);
	int got = 0;
	uint8_t* const state = malloc(msxStateSize(&o));
	for (int i = 0; i < 30; i++) {
		CHECK(!o.s.irq);
		int32_t const at = o.m.clock;
		msxRunFrame(&o);
		CHECK(o.s.irq && at >= 0);
		got = msxPortRead(&o, 0x80);
		CHECK(!o.s.irq);
		if (i == 10) {
			msxSaveState(&o, state);
			struct MsxSerial const kept = o.s;
			memset(&o.s, 0x55, sizeof(o.s));
			CHECK(msxLoadState(&o, state, msxStateSize(&o)) && !memcmp(&kept, &o.s, sizeof(kept)));
		}
	}
	free(state);
	// (Read once a frame of two bytes, half of them were lost, and it says so)
	CHECK(got >= 58 && got <= 60 && (msxPortRead(&o, 0x81) & 0x10));
	msxPortWrite(&o, 0x81, 0x37);
	CHECK(!(msxPortRead(&o, 0x81) & 0x10));
	// With RTS off, or masked, nothing
	msxPortWrite(&o, 0x81, 0x07);
	o.serialInAt = 0, o.serialInCount = 5;
	msxRunFrame(&o), msxRunFrame(&o);
	CHECK(o.serialInCount == 5 && !(msxPortRead(&o, 0x81) & 2));
	msxPortWrite(&o, 0x82, 0xFF), msxPortWrite(&o, 0x81, 0x27);
	msxRunFrame(&o);
	CHECK(!o.s.irq && (msxPortRead(&o, 0x81) & 2));
	// The timer: 10 ms from being set, and its count read
	msxPortWrite(&o, 0x87, 0xB0), msxPortWrite(&o, 0x86, 0), msxPortWrite(&o, 0x86, 0x48);
	CHECK(!(msxPortRead(&o, 0x82) & 0x40));
	o.m.clock += (int32_t) (MSX_CRYSTAL / 200);
	msxPortWrite(&o, 0x87, 0x80);
	int count = msxPortRead(&o, 0x86);
	count |= msxPortRead(&o, 0x86) << 8;
	CHECK(count > 0x2380 && count < 0x2480 && !(msxPortRead(&o, 0x82) & 0x40));
	o.m.clock += (int32_t) (MSX_CRYSTAL / 190);
	CHECK(msxPortRead(&o, 0x82) & 0x40);
	msxUnload(&o);
}

// Yamaha's FM unit: its ROM in both pages, a voice on the side it's sent to, a timer's interrupt and MIDI's by their vectors,
// a byte each 320 microseconds, states, and nothing of it without the cartridge
static void unit(void) {
	static uint8_t rom[0x8000];
	memcpy(rom + 0x80, "MCHFM0", 6);
	rom[0] = 1, rom[0x4000] = 2;
	for (int kind = 0; kind < 3; kind++) {  // 16 KB, 32 KB, none
		fresh();
		CHECK(kind == 2 || (msxInsert(&o, 1, rom, kind ? 0x8000 : 0x4000, CART_NONE) && o.cart[1].type == CART_UNIT));
		msxPower(&o);
		// The RAM in the upper half, and slot 2 in the lower
		msxPortWrite(&o, 0xA8, 0xFA);
		CHECK(msxBusRead(&o, 0) == (kind == 2 ? 0xFF : 1) && msxBusRead(&o, 0x4000) == (kind == 2 ? 0xFF : kind ? 2 : 1));
		CHECK(msxBusRead(&o, 0x3FF1) == (kind == 2 ? 0xFF : 0) && msxBusRead(&o, 0x7FF2) == 0xFF && msxBusRead(&o, 0x3FF6) == (kind == 2 ? 0xFF : 1));
		static const uint8_t note[][2] = { { 0x20, 0x47 }, { 0x28, 0x4A }, { 0x40, 1 }, { 0x48, 1 }, { 0x50, 1 }, { 0x58, 1 }, { 0x60, 127 }, { 0x68, 127 }, { 0x70, 127 },
			{ 0x78, 0 }, { 0x98, 31 }, { 0xF8, 15 }, { 0x08, 0x40 } };
		for (int i = 0; i < 13; i++) {
			msxBusWrite(&o, 0x3FF0, note[i][0]), msxBusWrite(&o, 0x3FF1, note[i][1]);
		}
		o.m.cpu.halt = 1, o.m.cpu.iff1 = 0;
		int loud[2] = { 0, 0 };
		uint8_t* const state = malloc(msxStateSize(&o));
		int16_t kept[MSX_SOUND_MAX * 2];
		for (int i = 0; i < 10; i++) {
			if (i == 8) {
				msxSaveState(&o, state);
			}
			msxRunFrame(&o);
			for (int k = 0; k < o.soundFrames * 2; k++) {
				loud[k & 1] = o.samples[k] > loud[k & 1] ? o.samples[k] : loud[k & 1];
			}
			memcpy(kept, o.samples, sizeof(kept));
		}
		CHECK(kind == 2 ? loud[0] < 50 : loud[0] > 200 && loud[0] > 5 * loud[1]);
		CHECK(msxLoadState(&o, state, msxStateSize(&o)));
		msxRunFrame(&o), msxRunFrame(&o);
		CHECK(!memcmp(kept, o.samples, (size_t) o.soundFrames * 4));
		free(state);
		// A program at C000 that waits, and two routines that count: by the vectors at C100 (MIDI's) and C102 (the timer's)
		static const uint8_t main[] = { 0xFB, 0x76, 0x18, 0xFC };
		static const uint8_t midi[] = { 0xF5, 0x3A, 0x00, 0xC3, 0x32, 0xF5, 0x3F, 0x3C, 0x32, 0x00, 0xC3, 0xF1, 0xFB, 0xC9 };
		static const uint8_t timer[] = { 0xF5, 0x3E, 0x14, 0x32, 0xF0, 0x3F, 0x3E, 0x15, 0x32, 0xF1, 0x3F, 0x3A, 0x01, 0xC3, 0x3C, 0x32, 0x01, 0xC3, 0xF1, 0xFB, 0xC9 };
		for (unsigned i = 0; i < sizeof(main); i++) {
			msxBusWrite(&o, (uint16_t) (0xC000 + i), main[i]);
		}
		for (unsigned i = 0; i < sizeof(midi); i++) {
			msxBusWrite(&o, (uint16_t) (0xC200 + i), midi[i]);
		}
		for (unsigned i = 0; i < sizeof(timer); i++) {
			msxBusWrite(&o, (uint16_t) (0xC280 + i), timer[i]);
		}
		static const uint8_t vectors[] = { 0x00, 0xC2, 0x80, 0xC2 };
		for (unsigned i = 0; i < 4; i++) {
			msxBusWrite(&o, (uint16_t) (0xC100 + i), vectors[i]);
		}
		msxBusWrite(&o, 0xC300, 0), msxBusWrite(&o, 0xC301, 0);
		o.m.cpu.halt = 0, o.m.cpu.pc = 0xC000, o.m.cpu.sp = 0xF000, o.m.cpu.im = 2, o.m.cpu.ir.byte.hi = 0xC1;
		msxBusWrite(&o, 0x3FF3, 0x00), msxBusWrite(&o, 0x3FF4, 0x02);
		// Timer A: 64 of its samples, 1.144 ms
		msxBusWrite(&o, 0x3FF0, 0x10), msxBusWrite(&o, 0x3FF1, 240), msxBusWrite(&o, 0x3FF0, 0x14), msxBusWrite(&o, 0x3FF1, 0x15);
		msxRunFrame(&o);
		msxBusWrite(&o, 0xC301, 0);
		msxRunFrame(&o);
		CHECK(kind == 2 ? !msxPeek(&o, 0xC301) : msxPeek(&o, 0xC301) == 14 || msxPeek(&o, 0xC301) == 15);
		CHECK(!msxPeek(&o, 0xC300) && !o.midiCount);
		msxBusWrite(&o, 0x3FF6, 0x03);
		msxRunFrame(&o);
		msxRunFrame(&o);
		CHECK(kind == 2 ? !o.midiCount : o.midiCount == 52 || o.midiCount == 53);
		for (unsigned i = 1; i < o.midiCount; i++) {
			int32_t const apart = o.midi[i].clock - o.midi[i - 1].clock;
			CHECK(o.midi[i].byte == (uint8_t) (o.midi[i - 1].byte + 1) && apart >= 3433 && apart <= 3439);
		}
	}
	cartUnload(&o.cart[1]);
}

// A state taken as a frame ends, with an instruction at the video chip then: the next picture is whole
static void rowInState(void) {
	static uint16_t was[MSX2_WIDTH * MSX_HEIGHT];
	int late = 0;
	for (int two = 0; two < 2; two++) {
		fresh();
		if (two) {
			msx2SetOpenBios(&o, false, false);
			msxPower(&o);
		}
		static const uint8_t set[][2] = { { 0, 0x00 }, { 1, 0x40 }, { 7, 0xF4 } };
		for (int i = 0; i < 3; i++) {
			msxPortWrite(&o, 0x99, set[i][1]), msxPortWrite(&o, 0x99, 0x80 | set[i][0]);
		}
		// OUT (99),A twice, some NOPs, and again
		static const uint8_t code[] = { 0xF3, 0xD3, 0x99, 0xD3, 0x99, 0x00, 0x18, 0xF9 };
		msxPortWrite(&o, 0xA8, 0xFF);
		for (size_t i = 0; i < sizeof(code); i++) {
			msxBusWrite(&o, (uint16_t) (0xC000 + i), code[i]);
		}
		o.m.cpu.pc = 0xC000, o.m.cpu.halt = 0, o.m.cpu.af.byte.hi = 0;
		uint8_t* const state = malloc(msxStateSize(&o));
		for (int i = 0; i < 120; i++) {
			o.m.clock += i % 7;
			msxRunFrame(&o);
			late += o.m.vdpClock > 0;
			msxSaveState(&o, state);
			msxRunFrame(&o);
			void* const picture = two ? (void*) o.picture2 : (void*) o.picture;
			size_t const size = two ? sizeof(was) : MSX_WIDTH * MSX_HEIGHT;
			memcpy(was, picture, size);
			memset(picture, 9, size);
			CHECK(msxLoadState(&o, state, msxStateSize(&o)));
			msxRunFrame(&o);
			CHECK(!memcmp(was, picture, size));
		}
		free(state);
	}
	CHECK(late > 10);
}

// The printer port: nothing there, a printer that's sent two letters, and the Simpl's level heard
static void printer(void) {
	for (uint8_t kind = 0; kind < 3; kind++) {
		fresh();
		o.printer = kind;
		msxPower(&o);
		o.paperCount = 0;
		CHECK((msxPortRead(&o, 0x90) & 2) == (kind == MSX_PRINTER ? 0 : 2));
		for (int i = 0; i < 2; i++) {
			msxPortWrite(&o, 0x91, (uint8_t) ('A' + i)), msxPortWrite(&o, 0x90, 1), msxPortWrite(&o, 0x90, 0), msxPortWrite(&o, 0x90, 0), msxPortWrite(&o, 0x90, 1);
		}
		CHECK(kind == MSX_PRINTER ? o.paperCount == 2 && o.paper[0] == 'A' && o.paper[1] == 'B' : !o.paperCount);
		int32_t const before = o.m.sampleSum;
		msxPortWrite(&o, 0x91, 0xFF);
		o.m.clock += MSX_PSG_STEP;
		msxSoundTo(&o, o.m.clock);
		CHECK((o.m.sampleSum - before > 1000) == (kind == MSX_SIMPL));
		msxRunFrame(&o);
		CHECK(!o.paperCount);
	}
	o.printer = MSX_NO_PRINTER;
}

// The Graphics9000: there or not, a picture of its own, its interrupt taken by the Z80, and states
static void gfx(void) {
	for (int kind = 0; kind < 2; kind++) {
		fresh();
		o.gfx = kind;
		msxPower(&o);
		static const uint8_t set[][2] = { { 6, 0x82 }, { 8, 0x82 }, { 9, 1 }, { 15, 5 }, { 14, 20 } };
		for (int i = 0; i < 5; i++) {
			msxPortWrite(&o, 0x64, set[i][0]), msxPortWrite(&o, 0x63, set[i][1]);
		}
		msxPortWrite(&o, 0x64, 8);
		CHECK(msxPortRead(&o, 0x63) == (kind ? 0x82 : 0xFF));
		for (int i = 0; i < 3; i++) {
			msxPortWrite(&o, 0x61, (uint8_t) (10 + i));  // color 5
		}
		msxPortWrite(&o, 0x64, 0);
		for (int i = 0; i < 3; i++) {
			msxPortWrite(&o, 0x63, 0);
		}
		msxPortWrite(&o, 0x60, 5);
		// EI, and a wait; at 38 its flag is read, cleared and counted
		static const uint8_t code[] = { 0xED, 0x56, 0x31, 0x00, 0xF0, 0xFB, 0x18, 0xFE };
		static const uint8_t took[] = { 0xDB, 0x66, 0xD3, 0x66, 0x21, 0x00, 0xE0, 0x34, 0xDB, 0x99, 0xFB, 0xC9 };
		msxPortWrite(&o, 0xA8, 0xFF);
		for (size_t i = 0; i < sizeof(code); i++) {
			msxBusWrite(&o, (uint16_t) (0xC000 + i), code[i]);
		}
		for (size_t i = 0; i < sizeof(took); i++) {
			msxBusWrite(&o, (uint16_t) (0x38 + i), took[i]);
		}
		msxBusWrite(&o, 0xE000, 0);
		o.m.cpu.pc = 0xC000, o.m.cpu.halt = 0;
		msxRunFrame(&o);
		uint8_t const first = msxPeek(&o, 0xE000);
		msxPortWrite(&o, 0x64, 7), msxPortWrite(&o, 0x63, 0x40);  // one more line for each picture, so out of step
		for (int i = 0; i < 10; i++) {
			msxRunFrame(&o);
		}
		CHECK((uint8_t) (msxPeek(&o, 0xE000) - first) == (kind ? 10 : 0));
		CHECK(!kind || (o.g.chip.shown && o.g.chip.shownWidth == 256 && o.g.chip.shownHeight == 212 && o.picture9[0] == (10 << 10 | 11 << 5 | 12)));
		uint8_t* const state = malloc(msxStateSize(&o));
		msxSaveState(&o, state);
		static uint16_t shown[V9990_WIDTH * 212];
		msxRunFrame(&o), memcpy(shown, o.picture9, sizeof(shown)), msxRunFrame(&o);
		struct MsxGfx* const was = malloc(sizeof(*was));
		memcpy(was, &o.g, sizeof(*was));
		memset(o.drawn9, 0x55, sizeof(o.drawn9)), memset(o.picture9, 0x55, sizeof(o.picture9));
		CHECK(msxLoadState(&o, state, msxStateSize(&o)));
		msxRunFrame(&o);
		for (int y = 0; kind && y < 212; y++) {
			CHECK(!memcmp(shown + y * V9990_WIDTH, o.picture9 + y * V9990_WIDTH, 512));
		}
		msxRunFrame(&o);
		CHECK(!memcmp(was, &o.g, sizeof(*was)));
		state[7] ^= 8;
		CHECK(!msxLoadState(&o, state, msxStateSize(&o)));
		free(state), free(was);
	}
	o.gfx = false;
}

// MSX-AUDIO: a voice heard, muted and without the chip; its timer; and its states
static void audio(void) {
	static int32_t loudest[3];
	for (int kind = 0; kind < 3; kind++) {
		fresh();
		o.audio = kind != 2;
		o.muted = kind == 1 ? MSX_MUTE_AUDIO : 0;
		msxPower(&o);
		CHECK(msxPortRead(&o, 0xC0) == (kind == 2 ? 0xFF : 0x06));
		CHECK(msxPortRead(&o, 0x04) == (kind == 2 ? 0xFF : 0x02));
		static const uint8_t note[][2] = { { 0x20, 0x21 }, { 0x40, 0x3F }, { 0x60, 0xF0 }, { 0x80, 0x0F }, { 0x23, 0x21 },
			{ 0x43, 0 }, { 0x63, 0xF0 }, { 0x83, 0x0F }, { 0xA0, 0x41 }, { 0xB0, 0x32 } };
		for (int i = 0; i < 10; i++) {
			msxPortWrite(&o, 0xC0, note[i][0]);
			msxPortWrite(&o, 0xC1, note[i][1]);
		}
		o.m.cpu.halt = 1, o.m.cpu.iff1 = 0;
		for (int i = 0; i < 20; i++) {
			msxRunFrame(&o);
		}
		for (int i = 0; i < o.soundFrames * 2; i++) {
			loudest[kind] = o.samples[i] > loudest[kind] ? o.samples[i] : loudest[kind];
		}
	}
	CHECK(loudest[0] > 1000 && loudest[1] < 100 && loudest[2] < 100);
	fresh();
	o.audio = true;
	msxPower(&o);
	// Timer 1, 4 samples: its interrupt is taken when it comes, wherever the frame is
	static const uint8_t timer[][2] = { { 0x02, 0xFF }, { 0x04, 0x80 }, { 0x04, 0x01 } };
	for (int i = 0; i < 3; i++) {
		msxPortWrite(&o, 0xC0, timer[i][0]);
		msxPortWrite(&o, 0xC1, timer[i][1]);
	}
	CHECK(!audioIrq(&o) && audioDue(&o) > o.m.clock + 3 * 216 && audioDue(&o) < o.m.clock + 4 * 216 + 2 * MSX_PSG_STEP);
	o.m.clock = audioDue(&o);
	CHECK(msxPortRead(&o, 0xC0) == 0xC6 && audioIrq(&o));
	o.m.cpu.halt = 1, o.m.cpu.iff1 = 0;
	msxRunFrame(&o);
	size_t const size = msxStateSize(&o);
	uint8_t *const first = malloc(size), *const second = malloc(size);
	msxSaveState(&o, first);
	msxRunFrame(&o);
	msxSaveState(&o, second);
	memset(&o.a, 0xA5, sizeof(o.a));
	CHECK(msxLoadState(&o, first, size));
	msxRunFrame(&o);
	msxSaveState(&o, first);
	CHECK(!memcmp(first, second, size));
	o.audio = false;
	CHECK(!msxLoadState(&o, second, size));
	free(first), free(second);
}

// A cassette: its pulses at the PSG while the motor turns, the BIOS's routines served at once, and its states
static void tape(void) {
	static const uint8_t image[] = { 0x1F, 0xA6, 0xDE, 0xBA, 0xCC, 0x13, 0x7D, 0x74, 0xA5, 0x5A, 0xFF,
		0x1F, 0xA6, 0xDE, 0xBA, 0xCC, 0x13, 0x7D, 0x74, 0x42 };
	struct ArqTape* const t = arqTapeOpen(image, sizeof(image));
	fresh();
	msxSetTape(&o, t);
	msxPower(&o);
	msxPortWrite(&o, 0xAB, 0x82);
	msxPortWrite(&o, 0xAA, 0x50);
	msxPortWrite(&o, 0xA0, 14);
	// Stopped, it stays; turning, half waves of 2400 Hz, 2237 clocks each
	int edges[2] = { 0, 0 };
	for (int on = 0; on < 2; on++) {
		msxPortWrite(&o, 0xAA, on ? 0x40 : 0x50);
		uint8_t last = msxPortRead(&o, 0xA2) & 0x80;
		for (int i = 0; i < 1000; i++) {
			o.m.clock += 100;
			uint8_t const now = msxPortRead(&o, 0xA2) & 0x80;
			edges[on] += now != last;
			last = now;
		}
	}
	CHECK(edges[0] == 0 && edges[1] >= 44 && edges[1] <= 45);
	// The BIOS's own routines, called with 1234 to come back to
	o.fastTape = true;
	static const int wanted[] = { -1, 0xA5, 0x5A, 0xFF, -2, -1, 0x42, -3 };  // (-1 the header tone, -2 nothing there, -3 past the end)
	for (int i = 0; i < 8; i++) {
		o.m.cpu.sp = 0xE000;
		msxPortWrite(&o, 0xA8, 0xFC);
		msxBusWrite(&o, 0xE000, 0x34), msxBusWrite(&o, 0xE001, 0x12);
		uint16_t const from = o.m.cpu.pc = wanted[i] == -1 ? o.tapeOn : o.tapeIn;
		o.m.cpu.cf = wanted[i] != -3;
		tapeRoutine(&o);
		if (wanted[i] == -3) {
			CHECK(o.m.cpu.pc == 0x1234 && o.m.cpu.sp == 0xE002 && o.m.cpu.cf);
		} else if (wanted[i] < 0) {
			CHECK(o.m.cpu.pc == from);
		} else {
			CHECK(o.m.cpu.pc == 0x1234 && o.m.cpu.sp == 0xE002 && o.m.cpu.af.byte.hi == wanted[i] && !o.m.cpu.cf);
		}
	}
	// What's typed at BASIC's prompt: a BLOAD file's own name, if a player could type it
	static const char* const names[][2] = { { "pss   ", "BLOAD\"CAS:pss\",R\r" }, { "OH NO!", "BLOAD\"CAS:OH NO!\",R\r" },
		{ "ping\x81i", "BLOAD\"CAS:\",R\r" }, { "a\"b   ", "BLOAD\"CAS:\",R\r" }, { "      ", "BLOAD\"CAS:\",R\r" } };
	for (int i = 0; i < 5; i++) {
		uint8_t file[24];
		memcpy(file, image, 8), memset(file + 8, 0xD0, 10), memcpy(file + 18, names[i][0], 6);
		struct ArqTape* const named = arqTapeOpen(file, sizeof(file));
		msxSetTape(&o, named);
		o.startTape = true;
		o.c.waited = 20;
		static const uint8_t pointers[] = { 0x10, 0xFC, 0x10, 0xFC };  // (so near the buffer's end that it goes round)
		for (int k = 0; k < 4; k++) {
			msxBusWrite(&o, (uint16_t) (0xF3F8 + k), pointers[k]);
		}
		msxBusWrite(&o, 0xF41C, 0xFF), msxBusWrite(&o, 0xF41D, 0xFF);
		tapeFrame(&o, 0);
		char typed[40] = "";
		int length = 0;
		for (uint16_t at = 0xFC10, end = (uint16_t) (msxPeek(&o, 0xF3F8) | msxPeek(&o, 0xF3F9) << 8); at != end && length < 39;) {
			typed[length++] = (char) msxPeek(&o, at);
			at = at == 0xFC17 ? 0xFBF0 : (uint16_t) (at + 1);
		}
		CHECK(!strcmp(typed, names[i][1]));
		msxSetTape(&o, t);
		arqTapeClose(named);
	}
	// RUN, once BASIC waits after a program that loaded another with CLOAD; not if that was started some other way, nor
	// after a CLOAD the player typed
	uint8_t saved[24];
	memcpy(saved, image, 8), memset(saved + 8, 0xD3, 10), memcpy(saved + 18, "next  ", 6);
	struct ArqTape* const next = arqTapeOpen(saved, sizeof(saved));
	msxSetTape(&o, next);
	for (int i = 0; i < 3; i++) {
		o.c.waited = TAPE_TYPED;
		o.c.at = (struct ArqTapeAt) { 0 };
		static const uint8_t pointers[] = { 0xF0, 0xFB, 0xF0, 0xFB };
		for (int k = 0; k < 4; k++) {
			msxBusWrite(&o, (uint16_t) (0xF3F8 + k), pointers[k]);
		}
		msxPortWrite(&o, 0xAA, 0x40);
		for (int frame = 0; frame < 300; frame++) {
			// (A program's line 10 reads for 50 frames, and in the second it goes on)
			bool const line = i == 1 || (i == 0 && frame < 55);
			msxBusWrite(&o, 0xF41C, line ? 10 : 0xFF), msxBusWrite(&o, 0xF41D, line ? 0 : 0xFF);
			o.c.reads = frame < 50 ? 1000 : 0;
			tapeFrame(&o, 0);
		}
		CHECK(msxPeek(&o, 0xF3F8) == (i ? 0xF0 : 0xF4) && o.c.waited == TAPE_TYPED);
		CHECK(i || (msxPeek(&o, 0xFBF0) == 'R' && msxPeek(&o, 0xFBF3) == '\r'));
	}
	msxSetTape(&o, t);
	arqTapeClose(next);
	o.c.waited = 0;
	// No key gets there before the command that loads it
	o.keys[0] = 1;
	o.startTape = true;
	CHECK(msxPortRead(&o, 0xA9) == 0xFF);
	o.c.waited = 100;
	CHECK(msxPortRead(&o, 0xA9) == 0xFE);
	o.keys[0] = 0, o.startTape = false;
	// The RAM in slot 2, as some makers had it, and nothing in 3
	size_t const size = msxStateSize(&o);
	uint8_t *const first = malloc(size), *const second = malloc(size);
	msxSaveState(&o, second);
	o.ramInSlot2 = true;
	msxPower(&o);
	for (int slot = 0; slot < 4; slot++) {
		msxPortWrite(&o, 0xA8, (uint8_t) (slot * 0x55));
		static const uint16_t places[] = { 0, 0x4000, 0xC000, 0xFFFF };
		for (int i = 0; i < 4; i++) {
			uint8_t const was = msxBusRead(&o, places[i]);
			msxBusWrite(&o, places[i], (uint8_t) ~was);
			CHECK(msxBusRead(&o, places[i]) == (slot == 2 ? (uint8_t) ~was : was));
			CHECK(slot != 3 || was == 0xFF);
		}
	}
	CHECK(!msxLoadState(&o, second, size));  // (another machine's state)
	o.ramInSlot2 = false;
	msxPower(&o);
	CHECK(msxLoadState(&o, second, size));
	msxSetTape(&o, t);
	o.m.cpu.halt = 1, o.m.cpu.iff1 = 0;
	msxRunFrame(&o);
	msxSaveState(&o, first);
	msxRunFrame(&o);
	msxSaveState(&o, second);
	memset(&o.c, 0xA5, sizeof(o.c));
	CHECK(msxLoadState(&o, first, size));
	msxRunFrame(&o);
	msxSaveState(&o, first);
	CHECK(!memcmp(first, second, size));
	msxSetTape(&o, NULL);
	CHECK(!msxLoadState(&o, second, size));
	free(first), free(second);
	arqTapeClose(t);
}

static void soundCart(void) {
	fresh();
	msx2SetOpenBios(&o, false, false);
	msxSoundCart(&o, 1);
	msxPower(&o);
	msxPortWrite(&o, 0xAB, 0x82);
	msxPortWrite(&o, 0xA8, 0xE8);  // slot 2 in the second quarter and the third
	msxBusWrite(&o, 0x4000, 0x55);
	CHECK(msxBusRead(&o, 0x4000) == 0);
	msxBusWrite(&o, 0xBFFE, 0x10);
	msxBusWrite(&o, 0x4000, 0x55), msxBusWrite(&o, 0x5000, 0x66), msxBusWrite(&o, 0x9800, 0x77);
	msxBusWrite(&o, 0xBFFE, 0);
	CHECK(msxBusRead(&o, 0x4000) == 0x55 && msxBusRead(&o, 0x5000) == 0x66 && msxBusRead(&o, 0x9800) == 0x77);
	msxBusWrite(&o, 0x5000, 9);
	msxBusWrite(&o, 0xB000, 0);
	CHECK(!msxBusRead(&o, 0x4000) && msxBusRead(&o, 0xA000) == 0x55);
	msxBusWrite(&o, 0x9000, 0x3F);
	msxBusWrite(&o, 0x9860, 0x21);
	CHECK(msxBusRead(&o, 0x98A0) == 0x21 && o.m.cart[1].scc.wave[4][0] == 0x21);
	msxBusWrite(&o, 0xBFFE, 0x20);
	CHECK(msxBusRead(&o, 0x98A0) == 0 && msxBusRead(&o, 0xB860) == 0);
	msxBusWrite(&o, 0xB000, 0x80);
	msxBusWrite(&o, 0xB880, 0x44);
	CHECK(msxBusRead(&o, 0xB880) == 0x44 && msxBusRead(&o, 0xB860) == 0x21);
	uint8_t* const state = malloc(msxStateSize(&o));
	msxSaveState(&o, state);
	msxBusWrite(&o, 0xBFFE, 0x10), msxBusWrite(&o, 0xA000, 0x99);
	CHECK(msxLoadState(&o, state, msxStateSize(&o)) && msxBusRead(&o, 0xA000) == 0x55 && msxBusRead(&o, 0xB880) == 0x44);
	free(state);
	msxSoundCart(&o, -1);
}

// The floppy drive's interface: its slot on both machines, its registers, a sector read and one written, Ctrl
// held until then, and states filled with random bytes
static void drive(void) {
	static uint8_t rom[0x4000] = { 'A', 'B' }, image[737280];
	static const uint8_t uses[] = { 0x3A, 0xFD, 0x7F, 0x21, 0xFF, 0x7F };
	static const uint8_t boot[30] = { 0xEB, 0xFE, 0x90, 'T', 'E', 'S', 'T', ' ', ' ', ' ', ' ', 0, 2, 2, 1, 0, 2, 112, 0, 0xA0, 5, 0xF9, 3, 0, 9, 0, 2, 0, 0, 0 };
	for (size_t i = 0; i < sizeof(image); i++) {
		image[i] = (uint8_t) (i * 7 + (i >> 9));
	}
	memcpy(image, boot, sizeof(boot));
	struct ArqDisk* const disk = arqDiskOpen(image, sizeof(image));
	CHECK(disk && !msxSetDiskRom(&o, rom, sizeof(rom)));
	memcpy(rom + 0x100, uses, sizeof(uses));
	CHECK(!msxSetDiskRom(&o, rom, 0x2000));
	for (int kind = 0; kind < 2; kind++) {
		fresh();
		if (kind) {
			msx2SetOpenBios(&o, false, false);
		}
		CHECK(msxSetDiskRom(&o, rom, sizeof(rom)));
		msxSetDisk(&o, disk, false);
		o.holdCtrl = MSX_CTRL_FRAMES;
		msxPower(&o);
		msxPortWrite(&o, 0xAB, 0x82);
		msxPortWrite(&o, 0xA8, kind ? 0xFC : 0xE8);  // the drive in the second quarter and the third, RAM in the last
		if (kind) {
			msxBusWrite(&o, 0xFFFF, 0x28);
		}
		CHECK(msxBusRead(&o, 0x4000) == 'A' && msxBusRead(&o, 0x7FF0) == 0 && msxBusRead(&o, 0x8000) == 0xFF);
		msxPortWrite(&o, 0xAA, 6);
		CHECK(msxPortRead(&o, 0xA9) == 0xFD);
		o.m.clock += 2000000;
		diskRunTo(&o, o.m.clock);
		msxBusWrite(&o, 0x7FFC, 1);
		msxBusWrite(&o, 0x7FFD, 0x80);
		CHECK(msxBusRead(&o, 0xBFFC) == 0xFF && msxBusRead(&o, 0x7FFD) == 0xF8);
		o.m.clock += 5000000;
		msxBusRead(&o, 0x7FF8);
		CHECK(msxBusRead(&o, 0x7FFF) == 0xFF);
		msxBusWrite(&o, 0x7FFA, 4);
		msxBusWrite(&o, 0x7FF8, 0x80);
		CHECK(msxPortRead(&o, 0xA9) == 0xFD);
		o.d.read = MSX_CTRL_FRAMES;
		CHECK(msxPortRead(&o, 0xA9) == 0xFF);
		int got = 0;
		for (int i = 0; i < 200000 && msxBusRead(&o, 0xBFFF) & 0x40; i++) {
			o.m.clock += 60;
			if (!(msxBusRead(&o, 0x7FFF) & 0x80)) {
				CHECK(msxBusRead(&o, 0x7FFB) == image[12 * 512 + got]);
				got++;
			}
		}
		CHECK(got == 512 && msxBusRead(&o, 0xBFF8) == 0 && msxBusRead(&o, 0x7FFF) == 0xFF);
		size_t const size = msxStateSize(&o);
		uint8_t* const state = malloc(size);
		CHECK(size == sizeof(o.m) + sizeof(o.d) + 16 + (kind ? sizeof(o.m2) + MSX2_WIDTH * 2 : MSX_WIDTH));
		for (int i = 0; state && i < 300; i++) {
			msxSaveState(&o, state);
			for (size_t k = 16; k < size; k++) {
				state[k] = rand() & 1 ? (uint8_t) rand() : state[k];
			}
			CHECK(msxLoadState(&o, state, size));
			CHECK(frameClocks(&o) <= MSX_LINE * 640);
			msxRunFrame(&o);
		}
		free(state);
	}
	// National's and Microsol's: a sector of the second side by their own registers, and none with no drive chosen
	for (int kind = MSX_DISK_NATIONAL; kind <= MSX_DISK_MICROSOL; kind++) {
		static const uint8_t national[] = { 0x3A, 0xBC, 0x7F }, microsol[] = { 0xDB, 0xD0, 0xD3, 0xD4 };
		bool const ports = kind == MSX_DISK_MICROSOL;
		memset(rom + 0x100, 0, sizeof(uses));
		memcpy(rom + 0x100, ports ? microsol : national, ports ? sizeof(microsol) : sizeof(national));
		fresh();
		CHECK(msxSetDiskRom(&o, rom, sizeof(rom)) && o.diskKind == (enum MsxDiskKind) kind);
		msxSetDisk(&o, disk, false);
		msxPower(&o);
		msxPortWrite(&o, 0xAB, 0x82);
		msxPortWrite(&o, 0xA8, 0xE8);
#define FD(n) (ports ? msxPortRead(&o, (uint8_t) (0xD0 + (n))) : msxBusRead(&o, (uint16_t) (0x7FB8 + (n))))
#define FD_PUT(n, v) (ports ? msxPortWrite(&o, (uint8_t) (0xD0 + (n)), v) : msxBusWrite(&o, (uint16_t) (0xBFB8 + (n)), v))
		CHECK(msxBusRead(&o, 0x4000) == 'A' && msxBusRead(&o, 0x7FF8) == 0);
		FD_PUT(4, ports ? 0x31 : 0x0D);
		o.m.clock += 7000000;
		diskRunTo(&o, o.m.clock);
		FD(0);
		CHECK(FD(4) == 0x7F && o.d.side == 1 && o.d.fdc.drive == 0);
		FD_PUT(2, 3);
		FD_PUT(0, 0x8A);
		int got = 0;
		for (int i = 0; i < 200000 && !(FD(4) & 0x80); i++) {
			o.m.clock += 60;
			if (!(FD(4) & 0x40)) {
				CHECK(FD(3) == image[11 * 512 + got]);
				got++;
			}
		}
		CHECK(got == 512 && FD(4) == 0xFF && FD(0) == 0 && FD(4) == 0x7F);
		FD_PUT(4, 0);
		CHECK(o.d.fdc.drive == WD179X_NO_DRIVE);
	}
	// Panasonic's: the same sector by the TC8566AF, and states made up over it
	static const uint8_t panasonic[] = { 0x32, 0xF9, 0x7F, 0x3A, 0xFA, 0x7F };
	memset(rom + 0x100, 0, sizeof(uses));
	memcpy(rom + 0x100, panasonic, sizeof(panasonic));
	fresh();
	CHECK(msxSetDiskRom(&o, rom, sizeof(rom)) && o.diskKind == MSX_DISK_PANASONIC);
	msxSetDisk(&o, disk, false);
	msxPower(&o);
	msxPortWrite(&o, 0xAB, 0x82);
	msxPortWrite(&o, 0xA8, 0xE8);
	CHECK(msxBusRead(&o, 0x4000) == 'A' && msxBusRead(&o, 0x7FF8) == 0xFF && msxBusRead(&o, 0x7FFA) == 0x80);
	msxBusWrite(&o, 0x7FF8, 0x14);
	for (int i = 0; i < 400; i++) {
		o.m.clock += 20000;
		diskRunTo(&o, o.m.clock);
	}
	static const uint8_t readSector[] = { 0x46, 0x04, 0, 1, 3, 2, 3, 0x50, 0xFF };
	for (size_t i = 0; i < sizeof(readSector); i++) {
		o.m.clock += 1000;
		CHECK((msxBusRead(&o, 0x7FFA) & 0xC0) == 0x80);
		msxBusWrite(&o, 0xBFFB, readSector[i]);
		CHECK(!(msxBusRead(&o, 0x7FFA) & 0x80));  // (not ready for the next at once)
	}
	int had = 0;
	for (int i = 0; i < 400000 && (msxBusRead(&o, 0x7FFA) & 0xE0) != 0xC0; i++) {
		o.m.clock += 60;
		if ((msxBusRead(&o, 0x7FFA) & 0xE0) == 0xE0) {
			CHECK(had < 512 && msxBusRead(&o, 0x7FFB) == image[11 * 512 + had]);
			had++;
		}
	}
	CHECK(had == 512);
	size_t const length = msxStateSize(&o);
	uint8_t* const made = malloc(length);
	CHECK(made && length == sizeof(o.m) + sizeof(o.d) + 16 + sizeof(o.t.fdc) + 2 + (o.msx2 ? MSX2_WIDTH * 2 : MSX_WIDTH));
	msxSaveState(&o, made);
	struct Upd765 const before = o.t.fdc;
	memset(&o.t.fdc, 0x55, sizeof(o.t.fdc));
	CHECK(msxLoadState(&o, made, length) && !memcmp(&before, &o.t.fdc, sizeof(before)));
	for (int i = 0; made && i < 300; i++) {
		msxSaveState(&o, made);
		for (size_t k = 16; k < length; k++) {
			made[k] = rand() & 1 ? (uint8_t) rand() : made[k];
		}
		CHECK(msxLoadState(&o, made, length));
		msxRunFrame(&o);
	}
	free(made);
	msxSetDisk(&o, NULL, false);
	arqDiskClose(disk);
	msxSetDiskRom(&o, NULL, 0);
}

// The turbo R on a made-up firmware: its slots, the switch between its processors, its timer, PCM and drive
static void turbo(void) {
	uint8_t* const rom = malloc(0x80000);
	memset(rom, 0xFF, 0x80000);
	memset(rom + 0x50000, 0, 0x100);
	rom[0x5002D] = 3;
	// The Z80 starts the R800, which starts from 0 as well: it finds the byte at C000 and goes elsewhere
	static const uint8_t program[] = {
		0x3E, 0xF0, 0xD3, 0xA8,        // ld a,F0h: out (A8h),a   (the RAM in the upper half)
		0x21, 0x00, 0xC0, 0x34,        // ld hl,C000h: inc (hl)
		0x7E, 0xFE, 0x02, 0x28, 0x0B,  // ld a,(hl): cp 2: jr z,18h
		0x3E, 0x06, 0xD3, 0xE4,        // ld a,6: out (E4h),a
		0x3E, 0x40, 0xD3, 0xE5,        // ld a,40h: out (E5h),a   (the R800, the ROMs still ROM)
		0x34, 0x18, 0xFE,              // inc (hl): jr $
		0x18, 0xFE,                    // jr $
	};
	memcpy(rom + 0x50000, program, sizeof(program));
	memcpy(rom + 0x60000, "AB", 2), rom[0x64000] = 0x64;
	rom[0x70000] = 0x70, rom[0x74000] = 0x74, rom[0x48000] = 0x48;
	memcpy(rom + 0x7C018, "APRLOPLL", 8);
	CHECK(!msxSetTurbo(&o, rom, 0x7FFFF) && msxSetTurbo(&o, rom, 0x80000));
	msxPower(&o);
	msxRunFrame(&o);
	CHECK(o.t.fast && o.t.ram[0] == 2 && o.t.cpu.pc >= 0x18 && o.t.cpu.pc <= 0x1A);
	CHECK(o.m.cpu.pc == 0x15);
	// Its states go on as it does
	size_t const size = msxStateSize(&o);
	uint8_t* const a = malloc(size);
	uint8_t* const b = malloc(size);
	msxSaveState(&o, a);
	msxRunFrame(&o);
	msxSaveState(&o, b);
	CHECK(msxLoadState(&o, a, size));
	msxRunFrame(&o);
	msxSaveState(&o, a);
	CHECK(!memcmp(a, b, size));
	free(a), free(b);
	// The pause key: each press turns it over, and it holds the Z80 alone, if it's let
	msxPortWrite(&o, 0xA7, 0x83);
	CHECK(msxPortRead(&o, 0xA7) == 0);
	o.pauseKey = true;
	msxRunFrame(&o), msxRunFrame(&o);
	CHECK(msxPortRead(&o, 0xA7) == 1);
	uint32_t const ran = o.t.cycles;
	msxRunFrame(&o);
	CHECK(o.t.cycles != ran);
	o.t.fast = 0;
	uint8_t const r = o.m.cpu.ir.byte.lo;
	msxRunFrame(&o);
	CHECK(o.m.cpu.ir.byte.lo == r);
	o.pauseKey = false;
	msxPortWrite(&o, 0xA7, 0);
	msxRunFrame(&o);
	CHECK(o.m.cpu.ir.byte.lo != r && msxPortRead(&o, 0xA7) == 1);
	o.pauseKey = true;
	msxRunFrame(&o);
	CHECK(msxPortRead(&o, 0xA7) == 0);
	o.pauseKey = false, o.t.fast = 1;
	// The slots, and the ROMs' places taken by the end of the RAM, which can't be written then
	msxPortWrite(&o, 0xA8, 0xF0);
	msxBusWrite(&o, 0xFFFF, 0);
	msxPortWrite(&o, 0xFE, 0x1C);
	msxBusWrite(&o, 0x8001, 0x99);
	CHECK(msxBusRead(&o, 0) == 0x3E && msxBusRead(&o, 0x8001) == 0x99 && msxPortRead(&o, 0xFE) == 0xFC);
	msxPortWrite(&o, 0xE4, 6);
	msxPortWrite(&o, 0xE5, 0);
	CHECK(msxBusRead(&o, 1) == 0x99);
	msxBusWrite(&o, 0x8001, 0x11);
	CHECK(msxBusRead(&o, 0x8001) == 0x99);
	msxPortWrite(&o, 0xE5, 0x60);
	CHECK(!o.t.fast && msxBusRead(&o, 1) == 0xF0);
	msxPortWrite(&o, 0xA8, 0xFF);
	msxBusWrite(&o, 0xFFFF, 0x05);
	CHECK(msxBusRead(&o, 0) == 0x70 && msxBusRead(&o, 0x4000) == 0x74 && msxBusRead(&o, 0xFFFF) == 0xFA);
	msxPortWrite(&o, 0xA8, 0);
	msxBusWrite(&o, 0xFFFF, 0x0C);
	CHECK(msxBusRead(&o, 0x4000) == 0x48 && msxBusRead(&o, 0xFFFF) == 0xF3);
	msxBusWrite(&o, 0xFFFF, 0);
	// The timer, 28 of the R800's cycles to a count
	msxPortWrite(&o, 0xE6, 0);
	o.m.clock += 42 * 0x123 + 41;
	CHECK(msxPortRead(&o, 0xE6) == 0x23 && msxPortRead(&o, 0xE7) == 1);
	// The MIDI: nothing comes, what's sent takes its time, and the timer's ticks interrupt when DTR lets them
	CHECK(msxPortRead(&o, 0xE9) == 0x05);
	msxPortWrite(&o, 0xE9, 0x4E), msxPortWrite(&o, 0xE9, 0x01);
	o.midiCount = 0;
	msxPortWrite(&o, 0xE8, 0x90);
	CHECK(msxPortRead(&o, 0xE9) == 0x01);
	msxPortWrite(&o, 0xE8, 0x40);
	CHECK(msxPortRead(&o, 0xE9) == 0x00);
	CHECK(o.midiCount == 2 && o.midi[0].byte == 0x90 && o.midi[1].byte == 0x40 && o.midi[1].clock - o.midi[0].clock == 3436);
	o.m.clock += 2 * 3436;
	CHECK(msxPortRead(&o, 0xE9) == 0x05);
	msxPortWrite(&o, 0xEF, 0xB4);
	msxPortWrite(&o, 0xEE, 0x20), msxPortWrite(&o, 0xEE, 0x4E);  // 20000: every 5 ms
	CHECK(turboTimerDue(&o) == o.m.clock + 53694 && !turboIrq(&o));
	o.m.clock += 53693;
	CHECK(msxPortRead(&o, 0xE9) == 0x05);
	o.m.clock += 1;
	CHECK(msxPortRead(&o, 0xE9) == 0x85 && !turboIrq(&o));
	msxPortWrite(&o, 0xE9, 0x03);
	CHECK(turboIrq(&o));
	msxPortWrite(&o, 0xEA, 0);
	CHECK(!turboIrq(&o) && msxPortRead(&o, 0xE9) == 0x05);
	o.m.clock += 26847;
	msxPortWrite(&o, 0xEF, 0x80);
	int const half = msxPortRead(&o, 0xEE);
	CHECK((half | msxPortRead(&o, 0xEE) << 8) == 10000);
	msxPortWrite(&o, 0xE9, 0), msxPortWrite(&o, 0xEF, 0xB4);
	// The PCM: heard from the counter's next tick, or at once
	msxPortWrite(&o, 0xA5, 2);
	msxPortWrite(&o, 0xA4, 0xC0);
	CHECK(o.t.heard == 0x80 && !msxPortRead(&o, 0xA4));
	o.m.clock += 700;
	msxSoundTo(&o, o.m.clock);
	CHECK(o.t.heard == 0xC0 && msxPortRead(&o, 0xA4) == 1 && msxPortRead(&o, 0xA5) == 2);
	msxPortWrite(&o, 0xA5, 3);
	msxPortWrite(&o, 0xA4, 0x40);
	CHECK(o.t.heard == 0x40 && msxPortRead(&o, 0xA5) == 0x83);
	// The Kanji ROM's 32 bytes come round again, once port F5 lets it
	uint8_t* const kanji = malloc(0x40000);
	for (int i = 0; i < 0x40000; i++) {
		kanji[i] = (uint8_t) (i ^ i >> 8 ^ i >> 16);
	}
	o.kanji = kanji, o.kanjiSize = 0x40000;
	msxPortWrite(&o, 0xDA, 5), msxPortWrite(&o, 0xDB, 9);
	CHECK(msxPortRead(&o, 0xDB) == 0xFF);
	msxPortWrite(&o, 0xF5, 2);
	int const from = 0x20000 + (9 << 11) + (5 << 5);
	CHECK(msxPortRead(&o, 0xDB) == kanji[from]);
	for (int i = 1; i < 32; i++) {
		CHECK(msxPortRead(&o, 0xDB) == kanji[from + i]);
	}
	CHECK(msxPortRead(&o, 0xDB) == kanji[from] && msxPortRead(&o, 0xD9) == 0xFF);
	o.kanji = NULL, o.kanjiSize = 0;
	free(kanji);
	// The drive: its ROM's banks, and a sector read by the controller with its end told by the control register
	static uint8_t image[737280];
	for (size_t i = 0; i < sizeof(image); i++) {
		image[i] = (uint8_t) (i * 7 + (i >> 9));
	}
	struct ArqDisk* const disk = arqDiskOpen(image, sizeof(image));
	msxSetDisk(&o, disk, false);
	msxPortWrite(&o, 0xA8, 0xFC);
	msxBusWrite(&o, 0xFFFF, 0x08);
	CHECK(msxBusRead(&o, 0x4000) == 'A');
	msxBusWrite(&o, 0x7FF0, 1);
	CHECK(msxBusRead(&o, 0x4000) == 0x64);
	CHECK(msxBusRead(&o, 0x7FF1) == 0x23 && msxBusRead(&o, 0x7FF1) == 0x33);
	msxBusWrite(&o, 0x7FF2, 0x14);
	o.m.clock += 9000000;
#define COMMAND(...) do { static const uint8_t c[] = { __VA_ARGS__ }; \
	for (size_t i = 0; i < sizeof(c); i++) { \
		for (int k = 0; k < 1000 && (msxBusRead(&o, 0x7FF4) & 0xC0) != 0x80; k++) { o.m.clock += 500; } \
		msxBusWrite(&o, 0x7FF5, c[i]); \
	} } while (0)
	COMMAND(3, 0xDF, 3);
	COMMAND(7, 0);
	o.m.clock += 9000000;
	COMMAND(8);
	CHECK(msxBusRead(&o, 0x7FF5) == 0x20 && msxBusRead(&o, 0x7FF5) == 0);
	COMMAND(0x46, 4, 0, 1, 3, 2, 9, 0x50, 0xFF);
	int got = 0;
	for (int i = 0; i < 200000 && got < 512; i++) {
		o.m.clock += 60;
		if (msxBusRead(&o, 0x7FF4) & 0x80) {
			CHECK(msxBusRead(&o, 0x7FF5) == image[11 * 512 + got]);
			got++;
		}
	}
	msxBusWrite(&o, 0xFFFF, 0x28);
	msxBusWrite(&o, 0xBFF3, 3), msxBusWrite(&o, 0xBFF3, 2);  // (they're in the next quarter too)
	for (int i = 0; i < 20000 && (msxBusRead(&o, 0x7FF4) & 0xC0) != 0xC0; i++) {
		o.m.clock += 60;
	}
	CHECK(got == 512 && (msxBusRead(&o, 0x7FF5) & 0xC0) == 0);
	msxSetDisk(&o, NULL, false);
	arqDiskClose(disk);
	free(rom);
}

// The video chip with a CPU too fast for it. The loops, and what real MSXs gave (openMSX's doc/internal/
// tms99x8-too-fast-writes and vdp-status-race/msx1), are those of tests run on them: bytes wrong of 1,024 written or
// read in screen 2, and frames missed of 1,000 waited for by polling. The place a loop starts in moves the first two.
static void vdpSetup(uint16_t address, bool write, uint8_t mode) {
	msxPortWrite(&o, 0x99, 2), msxPortWrite(&o, 0x99, 0x80);
	msxPortWrite(&o, 0x99, mode), msxPortWrite(&o, 0x99, 0x81);
	msxPortWrite(&o, 0x99, (uint8_t) address), msxPortWrite(&o, 0x99, (uint8_t) (address >> 8 | (write ? 0x40 : 0)));
	o.m.clock += 1000;
}

static bool keeps;
static int wrongBytes(bool write, int gap, int last, int start, uint8_t mode, int* skipped) {
	fresh();
	o.tooFast = !keeps;
	memset(o.m.vdp.vram, 0xEE, sizeof(o.m.vdp.vram));
	for (int i = 0; !write && i < 1024; i++) {
		o.m.vdp.vram[0x1000 + i] = (uint8_t) i;
	}
	o.m.clock = MSX_LINE * 5 + start;
	vdpSetup(0x1000, write, mode);
	int wrong = 0;
	for (int i = 0; i < 1024; i++) {
		if (write) {
			msxPortWrite(&o, 0x98, (uint8_t) i);
		} else {
			wrong += msxPortRead(&o, 0x98) != (uint8_t) i;
		}
		o.m.clock += (i % 8 == 7 ? last : gap) * MSX_CPU;
	}
	for (int i = 0; write && i < 1024; i++) {
		wrong += o.m.vdp.vram[0x1000 + i] != (uint8_t) i;
	}
	*skipped = o.m.vdp.io.controlValue & 0x3FFF;
	return wrong;
}

static void tooFast(void) {
	static const struct {
		bool write;
		int gap, last, least, most;
		uint8_t mode;
	} loops[] = {
		{ true, 24, 24, 80, 200, 0x40 },   // 108 and 97 on the HX-21
		{ true, 25, 25, 70, 110, 0x40 },   // 89 and 78
		{ true, 25, 46, 55, 95, 0x40 },    // 69 and 64
		{ true, 27, 27, 0, 0, 0x40 },
		{ true, 12, 12, 0, 0, 0x00 },      // (the display off)
		{ true, 12, 12, 0, 0, 0x50 },      // (and in text)
		{ false, 25, 25, 20, 45, 0x40 },   // 26 to 32 on the HX-10D
		{ false, 26, 26, 0, 0, 0x40 },
		{ false, 23, 23, 900, 1023, 0x40 },  // 957 to 1022
		{ false, 18, 18, 960, 1023, 0x40 },
	};
	for (size_t n = 0; n < sizeof(loops) / sizeof(*loops); n++) {
		int sum = 0, at = 0;
		for (int i = 0; i < 50; i++) {
			int const wrong = wrongBytes(loops[n].write, loops[n].gap, loops[n].last, i * 137, loops[n].mode, &at);
			sum += wrong;
			// A byte lost isn't an address lost
			CHECK(!loops[n].write || at == 0x1400 || at == 0x1401);
		}
		if (getenv("SHOW")) {
			printf("%s %d T, mode %02X: %d wrong of 1024\n", loops[n].write ? "write" : "read", loops[n].gap, loops[n].mode, sum / 50);
		}
		CHECK(sum / 50 >= loops[n].least && sum / 50 <= loops[n].most);
	}
	int at;
	keeps = true;
	CHECK(!wrongBytes(true, 12, 12, 0, 0x40, &at) && at == 0x1400 && !wrongBytes(false, 12, 12, 0, 0x40, &at));
	keeps = false;
	static const int waits[][2] = { { 39, 22 }, { 49, 13 }, { 64, 19 }, { 94, 6 } };
	for (int n = 0; n < 4; n++) {
		fresh();
		int lost = 0;
		int64_t frame = 0, seen = -1;
		uint32_t random = 1;
		for (int waited = 0; waited < 1000;) {
			if (o.m.clock >= frameClocks(&o)) {
				vdpRunTo(&o, frameClocks(&o));
				o.m.clock -= frameClocks(&o), o.m.vdpClock -= frameClocks(&o);
				frame++;
			}
			if (msxPortRead(&o, 0x99) & 0x80) {
				lost += seen >= 0 && frame - seen > 1;
				seen = frame;
				waited++;
				random = random * 1103515245 + 12345;
				o.m.clock += (int32_t) (random >> 16 & 0x3FFF) * MSX_CPU;
			}
			o.m.clock += waits[n][0] * MSX_CPU;
		}
		if (getenv("SHOW")) {
			printf("a loop of %d T: %d frames missed of 1000, %d on the HX-10D\n", waits[n][0], lost, waits[n][1]);
		}
		CHECK(lost >= 1 && lost <= waits[n][1] * 2 + 8);
	}
}

static uint8_t portB(uint8_t v) {
	msxPortWrite(&o, 0xA0, 15), msxPortWrite(&o, 0xA1, v);
	msxPortWrite(&o, 0xA0, 14);
	return msxPortRead(&o, 0xA2) & 0x3F;
}

// A mouse's two moves, as pin 8 of its port asks for their halves
static unsigned mouse(uint8_t port, int32_t gap) {
	unsigned moves = 0;
	for (int i = 0; i < 4; i++) {
		o.m.clock += gap;
		moves = moves << 4 | (portB((uint8_t) (0x0F | port | (i & 1 ? 0 : port ? 0x20 : 0x10))) & 15);
	}
	return moves;
}

static void devices(void) {
	fresh();
	int32_t const slow = (int32_t) (MSX_CRYSTAL / 100), quick = 600;
	o.device[0] = MSX_MOUSE;
	portB(0x0F);
	msxMouse(&o, 0, 5, -3);
	o.m.clock += slow;
	CHECK(mouse(0, quick) == 0xFB03);  // (5 right and 3 up, the other way)
	o.m.clock += slow;
	CHECK(mouse(0, quick) == 0);
	// A long move is told in parts
	msxMouse(&o, 0, 200, 0);
	o.m.clock += slow;
	CHECK(mouse(0, quick) == 0x8100);
	o.m.clock += slow;
	CHECK(mouse(0, quick) == (unsigned) (uint8_t) -73 << 8);
	// Left half read, it begins again; read without a rest, it goes on to the next
	msxMouse(&o, 0, 1, 1);
	o.m.clock += slow;
	CHECK((portB(0x1F) & 15) == 15);
	o.m.clock += slow;
	CHECK((portB(0x0F) & 15) == 0);
	o.joystick[0] = MSX_TRIGGER_B;
	CHECK((portB(0x0F) & 0x30) == 0x10);
	// And in the other port, whose lines are its own
	o.joystick[0] = 0, o.device[0] = MSX_JOYSTICK, o.device[1] = MSX_MOUSE;
	portB(0x4F);
	msxMouse(&o, 1, -1, 2);
	o.m.clock += slow;
	CHECK(mouse(0x40, quick) == 0x01FE);
	// The dial: counted while pin 8 is high, then shifted out by pin 6, its highest bit first
	o.device[1] = MSX_JOYSTICK, o.device[0] = MSX_DIAL, o.m.dial = 0x155;
	portB(0x0E);
	portB(0x1E);
	o.m.clock += (int32_t) (MSX_CRYSTAL / 1000);
	CHECK(!(portB(0x1E) & 1));
	o.m.clock += (int32_t) (MSX_CRYSTAL / 200);
	unsigned count = 0;
	for (int i = 0; i < 9; i++) {
		count = count << 1 | (portB(0x1E) & 1);
		portB(0x1F);
	}
	CHECK(count == 0x155);
	CHECK(portB(0x1E) & 2);
	o.joystick[0] = MSX_TRIGGER_A;
	CHECK(!(portB(0x1E) & 2));
}

// Ten sprites of 8 dots side by side on lines 51 to 58, one overlapping another: how many of their dots are drawn, and the
// chip's status
static int spriteDots(bool v9938, uint8_t mode0, uint8_t mode1, uint32_t attributes, uint32_t colors, bool all, uint8_t* status) {
	static const uint8_t cart[0x2000] = { 'A', 'B' };
	msxUnload(&o);
	memset(&o, 0, sizeof(o));
	v9938 ? msx2SetOpenBios(&o, false, false) : msxSetBios(&o, bios, sizeof(bios), NULL, 0);
	CHECK(msxInsert(&o, 0, cart, sizeof(cart), CART_PLAIN));
	msxPower(&o);
	o.allSprites = all;
	uint8_t* const vram = v9938 ? o.m2.vdp.vram : o.m.vdp.vram;
	memset(vram, 0, 0x4000);
	#define REG(r, v) (msxPortWrite(&o, 0x99, (uint8_t) (v)), msxPortWrite(&o, 0x99, 0x80 | (r)))
	REG(0, mode0), REG(1, mode1), REG(7, 1);
	REG(2, 6), REG(3, 0x80), REG(4, 0), REG(5, attributes >> 7), REG(6, 0x1800 >> 11);
	memset(vram + 0x1800, 0xFF, 8);
	for (unsigned i = 0; i < 10; i++) {
		uint8_t const sprite[4] = { 50, (uint8_t) (i == 9 ? 64 : i * 16), 0, 15 };
		memcpy(vram + attributes + i * 4, sprite, 4);
		memset(vram + colors + i * 16, 15, 16);
	}
	vram[attributes + 40] = colors ? 216 : 208;
	o.m.cpu.pc = 0x100, o.m.cpu.iff1 = 0;
	uint8_t const loop[] = { 0x18, 0xFE };
	msxPortWrite(&o, 0xAB, 0x82), msxPortWrite(&o, 0xA8, 0xFF);
	for (unsigned i = 0; i < 2; i++) {
		msxBusWrite(&o, (uint16_t) (0xC100 + i), loop[i]);
	}
	o.m.cpu.pc = 0xC100;
	msxPortRead(&o, 0x99);
	msxRunFrame(&o), msxRunFrame(&o);
	*status = msxPortRead(&o, 0x99);
	int dots = 0;
	for (int i = 0; !v9938 && i < MSX_WIDTH * MSX_HEIGHT; i++) {
		dots += o.picture[i] == 15;
	}
	for (int i = 0; v9938 && i < MSX2_WIDTH * MSX_HEIGHT; i++) {
		dots += o.picture2[i] == 0x7FFF;
	}
	return v9938 ? dots / 2 : dots;
}

static void allSprites(void) {
	uint8_t chip, more;
	CHECK(spriteDots(false, 0, 0x40, 0x1B00, 0, false, &chip) == 4 * 64);
	CHECK(spriteDots(false, 0, 0x40, 0x1B00, 0, true, &more) == 9 * 64);
	CHECK(chip == more && (chip & 0x7F) == 0x44);
	CHECK(spriteDots(true, 0, 0x40, 0x1B00, 0, false, &chip) == 4 * 64);
	CHECK(spriteDots(true, 0, 0x40, 0x1B00, 0, true, &more) == 9 * 64);
	CHECK(chip == more && (chip & 0x7F) == 0x44);
}

// Each part of the sound, to its side and louder; and the CPU faster
static void mix(void) {
	fresh();
	static const uint8_t setup[] = { 7, 0x3E, 0, 100, 1, 0, 8, 15 };  // channel A, a tone
	for (int part = 0; part < 4; part++) {
		msxPower(&o);
		o.mix[MSX_MIX_A].side = (int16_t) (part == 1 ? -256 : part == 2 ? 256 : 0);
		o.mix[MSX_MIX_A].gain = part == 3 ? -256 : 0;
		for (size_t i = 0; i < sizeof(setup); i += 2) {
			msxPortWrite(&o, 0xA0, setup[i]), msxPortWrite(&o, 0xA1, setup[i + 1]);
		}
		msxRunFrame(&o), msxRunFrame(&o);
		int left = 0, right = 0;
		for (int i = 0; i < o.soundFrames; i++) {
			left += abs(o.samples[i * 2]) > 1000, right += abs(o.samples[i * 2 + 1]) > 1000;
		}
		CHECK((left > 0) == (part < 2) && (right > 0) == (part == 0 || part == 2));
	}
	static const uint8_t count[] = { 0x23, 0x18, 0xFD };  // INC HL, JR back: 20 clocks
	int counts[3];
	for (int faster = 0; faster < 3; faster++) {
		fresh();
		memcpy(o.m.ram + MSX_RAM_AT(0xC000), count, sizeof(count));
		o.m.cpu.pc = 0xC000, o.m.cpu.hl.word = 0, o.m.cpu.iff1 = 0, o.faster = (uint8_t) faster;
		msxRunFrame(&o);
		counts[faster] = o.m.cpu.hl.word;
	}
	CHECK(abs(counts[1] * 2 - counts[0] * 3) < 6 && abs(counts[2] - counts[0] * 3) < 6);
}

// A flash cartridge: erased and written as its data sheet says, kept in a state, and its ROM as it was
static void flash(void) {
	static struct CartState s;
	static uint8_t state[0x200000];
	for (int kind = 0; kind < 2; kind++) {
		bool const wide = !kind;
		fresh();
		for (size_t i = 0; i < 0x80000; i++) {
			rom[i] = (uint8_t) (i >> 13 ^ i);
		}
		CHECK(msxInsert(&o, 0, rom, 0x80000, wide ? CART_ASCII16X : CART_FLASH_SCC));
		struct Cart* const c = &o.cart[0];
		cartReset(c, &s);
		uint16_t const one = wide ? 0x4AAA : 0x4555, two = wide ? 0x4555 : 0x42AA, page = wide ? 0x6000 : 0x5000;
		#define FLASH(a, v) cartWrite(c, &s, (uint16_t) (a), (uint8_t) (v))
		#define READ(a) (cartBlock(c, &s, (a) >> 13) ? cartBlock(c, &s, (a) >> 13)[(a) & 0x1FFF] : cartRead(c, &s, (uint16_t) (a)))
		FLASH(page, 0);
		FLASH(one, 0xAA), FLASH(two, 0x55), FLASH(one, 0x90);
		CHECK(READ(0x4000) == 1 && READ(wide ? 0x4002 : 0x4001) == (wide ? 0x7E : 0xA4));
		FLASH(0x4000, 0xF0);
		CHECK(READ(0x4005) == 5);
		uint8_t const last = wide ? 0x1C : 0x38;  // the bank the last 64 KB begin with
		FLASH(one, 0xAA), FLASH(two, 0x55), FLASH(one, 0x80), FLASH(one, 0xAA), FLASH(two, 0x55);
		FLASH(page, last), FLASH(0x4000, 0x30);
		// (the bank's register is in the chip's address space too, so its write ended the command)
		FLASH(one, 0xAA), FLASH(two, 0x55), FLASH(one, 0x80), FLASH(one, 0xAA), FLASH(two, 0x55), FLASH(0x4000, 0x30);
		CHECK(READ(0x4005) == 0xFF && READ(0x5FFF) == 0xFF);
		FLASH(one, 0xAA), FLASH(two, 0x55), FLASH(one, 0xA0), FLASH(0x4005, 0x5A);
		FLASH(one, 0xAA), FLASH(two, 0x55), FLASH(one, 0xA0), FLASH(0x4005, 0xF3);
		CHECK(READ(0x4005) == 0x52 && READ(0x4006) == 0xFF);
		if (wide) {
			FLASH(one, 0xAA), FLASH(two, 0x55), FLASH(0x4000, 0x25), FLASH(0x4000, 2);
			FLASH(0x4010, 1), FLASH(0x4011, 2), FLASH(0x4012, 3), FLASH(0x4000, 0x29);
			CHECK(READ(0x4010) == 1 && READ(0x4011) == 2 && READ(0x4012) == 3 && READ(0x4013) == 0xFF);
		}
		CHECK(rom[0x70005] == c->rom[0x70005]);
		FLASH(page, 0);
		CHECK(READ(0x4005) == 5);
		CHECK(msxStateSize(&o) <= sizeof(state));
		msxSaveState(&o, state);
		c->flash[FLASH_HEADER + 5] = 0;
		CHECK(msxLoadState(&o, state, msxStateSize(&o)) && c->flash[FLASH_HEADER + 5] == 0x52);
	}
}

// The hard disk: what it says it is, sectors read, written and read back, one past its end, and a state
static bool hardSector(uint32_t sector, uint8_t* to) {
	memset(to, (int) (sector * 3 + 1), 512);
	return true;
}

static void hard(void) {
	static struct CartState s;
	static uint8_t state[0x400000];
	fresh();
	memset(rom, 0, 0x10000), rom[0] = 'A', rom[1] = 'B', rom[0xC000] = 7;
	CHECK(msxInsert(&o, 0, rom, 0x10000, CART_IDE));
	struct Cart* const c = &o.cart[0];
	c->diskSectors = 1000, c->diskRead = hardSector;
	cartReset(c, &s);
	#define TASK(n, lba, v) (cartWrite(c, &s, 0x7E02, n), cartWrite(c, &s, 0x7E03, (uint8_t) (lba)), \
		cartWrite(c, &s, 0x7E04, (uint8_t) ((lba) >> 8)), cartWrite(c, &s, 0x7E05, 0), cartWrite(c, &s, 0x7E06, 0xE0), cartWrite(c, &s, 0x7E07, v))
	#define STATUS cartRead(c, &s, 0x7E07)
	CHECK(cartBlock(c, &s, 2)[0] == 'A' && cartBlock(c, &s, 3) && !cartBlock(c, &s, 4));
	cartWrite(c, &s, 0x4104, 0xC1);
	CHECK(cartBlock(c, &s, 2)[0] == 7 && !cartBlock(c, &s, 3) && STATUS == 0x50);
	uint8_t got[1024];
	TASK(1, 0, 0xEC);
	for (int i = 0; i < 512; i++) {
		got[i] = cartRead(c, &s, (uint16_t) (0x7C00 + i));
	}
	CHECK(got[120] == (1000 & 255) && got[121] == 1000 >> 8 && got[54] == 'R' && got[55] == 'A' && STATUS == 0x50);
	TASK(2, 300, 0x20);
	CHECK(STATUS == 0x58);
	for (int i = 0; i < 1024; i++) {
		got[i] = cartRead(c, &s, (uint16_t) (0x7C00 + (i & 511)));
	}
	CHECK(got[0] == (uint8_t) 901 && got[511] == (uint8_t) 901 && got[512] == (uint8_t) 904 && STATUS == 0x50);
	TASK(1, 301, 0x30);
	for (int i = 0; i < 512; i++) {
		cartWrite(c, &s, (uint16_t) (0x7C00 + i), (uint8_t) (i * 5));
	}
	CHECK(STATUS == 0x50);
	size_t const size = msxStateSize(&o);
	CHECK(size <= sizeof(state));
	msxSaveState(&o, state);
	memset(c->flash, 0, c->flashSize);
	CHECK(msxLoadState(&o, state, size));
	TASK(1, 301, 0x20);
	for (int i = 0; i < 512; i++) {
		got[i] = cartRead(c, &s, (uint16_t) (0x7C00 + i));
	}
	CHECK(got[1] == 5 && got[511] == (uint8_t) (511 * 5) && STATUS == 0x50);
	TASK(1, 1000, 0x20);
	CHECK(STATUS == 0x51 && cartRead(c, &s, 0x7E01) == 0x10);
	cartWrite(c, &s, 0x7E06, 0xF0);
	CHECK(!STATUS);
}

// A light gun over a white square on black: it sees it once the beam has passed, and for 26 lines
static void gun(void) {
	fresh();
	o.device[0] = MSX_GUNSTICK;
	o.gunX = 100, o.gunY = 100;
	memset(o.picture, 1, sizeof(o.picture));
	for (int y = 98; y < 103; y++) {
		memset(o.picture + y * MSX_WIDTH + 98, 15, 5);
	}
	int seen = 0;
	for (int line = 0; line < 150; line++) {
		o.m.vdp.io.vcounter = (uint16_t) line, o.m.vdp.stage = 3, o.m.vdpClock = o.m.clock + 1;
		seen += msxLight(&o);
	}
	CHECK(seen == 5 + 25);
	o.gunX = 150;
	o.m.vdp.io.vcounter = 85;
	CHECK(!msxLight(&o));
	o.gunX = -1;
	CHECK(!msxLight(&o));
}

// The debugger's disassembler: each instruction as long as the processor has it, and some of them as text
static void disassembler(void) {
	static const uint8_t prefixes[7][2] = { { 0 }, { 0xCB }, { 0xED }, { 0xDD }, { 0xFD }, { 0xDD, 0xCB }, { 0xFD, 0xCB } };
	char text[64];
	for (int kind = 0; kind < 7; kind++) {
		for (int code = 0; code < 256; code++) {
			uint8_t b[4] = { 0 };
			int at = 0;
			for (int i = 0; i < 2 && prefixes[kind][i]; i++) {
				b[at++] = prefixes[kind][i];
			}
			b[kind >= 5 ? 3 : at] = (uint8_t) code;
			int const size = z80Disassemble(b, 0x100, text, sizeof(text));
			bool const prefix = kind < 5 && (kind == 0 || kind > 2) && (code == 0xCB || code == 0xDD || code == 0xED || code == 0xFD);
			if (prefix || !strncmp(text, "jp", 2) || !strncmp(text, "call", 4) || !strncmp(text, "r", 1) || !strncmp(text, "mul", 3)) {
				if (prefix || strncmp(text, "r", 1) || !strncmp(text, "ret", 3) || !strncmp(text, "rst", 3)) {
					continue;  // (it goes elsewhere, or isn't a Z80's)
				}
			}
			fresh();
			memcpy(o.m.ram + MSX_RAM_AT(0x100), b, 4);
			o.m.cpu.pc = 0x100, o.m.cpu.sp = 0xE000;
			o.m.cpu.hl.word = o.m.cpu.ix.word = o.m.cpu.iy.word = 0x2000, o.m.cpu.de.word = 0x3000;
			o.m.cpu.bc.word = text[0] == 'i' || text[0] == 'o' ? 0x0100 : 1;
			z80Instruction();
			if (o.m.cpu.pc - 0x100 != size) {
				printf("%02X %02X %02X %02X: %s is %d long, not %d\n", b[0], b[1], b[2], b[3], text, o.m.cpu.pc - 0x100, size);
				failures++;
			}
		}
	}
	static const struct { uint8_t b[4]; const char* text; } known[] = {
		{ { 0x3E, 0x12 }, "ld a,12h" }, { { 0x21, 0x34, 0x12 }, "ld hl,1234h" }, { { 0x18, 0xFE }, "jr 0100h" }, { { 0x20, 0x02 }, "jr nz,0104h" },
		{ { 0xDD, 0x36, 0xFF, 0x12 }, "ld (ix-01h),12h" }, { { 0xFD, 0x66, 0x05 }, "ld h,(iy+05h)" }, { { 0xDD, 0x26, 0x12 }, "ld ixh,12h" },
		{ { 0xDD, 0x75, 0x01 }, "ld (ix+01h),l" }, { { 0xDD, 0x7C }, "ld a,ixh" }, { { 0xDD, 0xE9 }, "jp (ix)" }, { { 0xDD, 0xEB }, "ex de,hl" },
		{ { 0xDD, 0xCB, 0x02, 0x46 }, "bit 0,(ix+02h)" }, { { 0xFD, 0xCB, 0x02, 0xC0 }, "set 0,(iy+02h),b" }, { { 0xCB, 0x37 }, "sll a" },
		{ { 0xED, 0xB0 }, "ldir" }, { { 0xED, 0xA3 }, "outi" }, { { 0xED, 0xBB }, "otdr" }, { { 0xED, 0xAA }, "ind" }, { { 0xED, 0xB1 }, "cpir" },
		{ { 0xED, 0x5B, 0x34, 0x12 }, "ld de,(1234h)" }, { { 0xED, 0x73, 0x34, 0x12 }, "ld (1234h),sp" }, { { 0xED, 0x5E }, "im 2" },
		{ { 0xED, 0x4D }, "reti" }, { { 0xED, 0x79 }, "out (c),a" }, { { 0xED, 0x57 }, "ld a,i" }, { { 0xD3, 0x98 }, "out (98h),a" },
		{ { 0xED, 0xC1 }, "mulub a,b" }, { { 0xED, 0xC3 }, "muluw hl,bc" }, { { 0xF5 }, "push af" }, { { 0x08 }, "ex af,af'" }, { { 0xFE, 0x0D }, "cp 0Dh" },
	};
	for (unsigned i = 0; i < sizeof(known) / sizeof(*known); i++) {
		z80Disassemble(known[i].b, 0x100, text, sizeof(text));
		if (strcmp(text, known[i].text)) {
			printf("%s, not %s\n", text, known[i].text);
			failures++;
		}
	}
}

int main(void) {
	devices();
	builtIn();
	tooFast();
	allSprites();
	mix();
	flash();
	hard();
	gun();
	msx2();
	disassembler();
	timing();
	ports();
	mappers();
	states();
	kanjiBasic();
	music();
	fmPac();
	moon();
	unit();
	serial();
	office();
	gfx();
	printer();
	rowInState();
	audio();
	tape();
	soundCart();
	drive();
	turbo();
	msxUnload(&o);
	printf(failures ? "%d failures\n" : "msxtest: all passed\n", failures);
	return failures != 0;
}
