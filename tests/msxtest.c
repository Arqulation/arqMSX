/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */

// msxtest: the machine's own parts, on programs made here, no ROMs needed: the clocks instructions take
// with the opcode wait (Zilog's counts and one for each opcode byte fetched), the interrupt's, the slots,
// the 8255, the keyboard and joysticks, each mapper's banks, and save states filled with random bytes.
#include "../src/msx/msx.c"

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
	portWrite(&o, 0xAB, 0x82);
	portWrite(&o, 0xA8, 0xFF);  // RAM everywhere
	o.m.clock = 0;
}

// The clocks an instruction takes, in the Z80's
static int timed(const uint8_t* code, size_t size) {
	fresh();
	memcpy(o.m.ram + 0x100, code, size);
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
	o.m.ram[0x38] = 0xC9;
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
	memcpy(o.m.ram + 0x100, wait, sizeof(wait));
	memcpy(o.m.ram + 0x38, handler, sizeof(handler));
	o.m.cpu.pc = 0x100, o.m.cpu.sp = 0xF000;
	for (int i = 0; i < 10; i++) {
		msxRunFrame(&o);
	}
	CHECK(o.m.ram[0x4000] == 10);
}

static void ports(void) {
	fresh();
	// Each page from its own slot, as port A says
	o.m.ram[0x0000] = 0x11, o.m.ram[0x4000] = 0x22, o.m.ram[0x8000] = 0x33, o.m.ram[0xC000] = 0x44;
	portWrite(&o, 0xA8, 0xF0);
	CHECK(portRead(&o, 0xA8) == 0xF0);
	CHECK(busRead(&o, 0) == 0xF3 && busRead(&o, 0x4000) == 0 && busRead(&o, 0x8000) == 0x33 && busRead(&o, 0xC000) == 0x44);
	busWrite(&o, 0, 0x55);
	portWrite(&o, 0xA8, 0xFF);
	CHECK(busRead(&o, 0) == 0x11);
	portWrite(&o, 0xA8, 0xF4);
	CHECK(busRead(&o, 0x4000) == 0xFF);  // no cartridge
	// Port C's bits one at a time, and the keyboard's row from it
	portWrite(&o, 0xAA, 0x50);
	portWrite(&o, 0xAB, 0x0F);
	CHECK(portRead(&o, 0xAA) == 0xD0);
	portWrite(&o, 0xAB, 0x0E);
	CHECK(portRead(&o, 0xAA) == 0x50);
	o.keys[MSX_KEY_SPACE >> 3] = 1u << (MSX_KEY_SPACE & 7);
	portWrite(&o, 0xAA, 0x58);
	CHECK(portRead(&o, 0xA9) == 0xFE);
	portWrite(&o, 0xAA, 0x57);
	CHECK(portRead(&o, 0xA9) == 0xFF);
	// The joysticks through the PSG: the one port B chooses, with its pin 8 low
	o.joystick[0] = MSX_UP | MSX_TRIGGER_A, o.joystick[1] = MSX_LEFT;
	portWrite(&o, 0xA0, 7), portWrite(&o, 0xA1, 0x80);
	portWrite(&o, 0xA0, 15), portWrite(&o, 0xA1, 0x0F);
	portWrite(&o, 0xA0, 14);
	CHECK((portRead(&o, 0xA2) & 0x3F) == (0x3F & ~(MSX_UP | MSX_TRIGGER_A)));
	portWrite(&o, 0xA0, 15), portWrite(&o, 0xA1, 0x4F);
	portWrite(&o, 0xA0, 14);
	CHECK((portRead(&o, 0xA2) & 0x3F) == (0x3F & ~MSX_LEFT));
	portWrite(&o, 0xA0, 15), portWrite(&o, 0xA1, 0x6F);
	portWrite(&o, 0xA0, 14);
	CHECK((portRead(&o, 0xA2) & 0x3F) == 0x3F);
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
	portWrite(&o, 0xA8, 0x55);
}
#define AT(address) busRead(&o, address)
#define SET(address, v) busWrite(&o, address, v)

static void mappers(void) {
	insert(CART_ASCII8, 0x40000);
	SET(0x6000, 3), SET(0x6800, 4), SET(0x7000, 5), SET(0x7FFF, 38);
	CHECK(AT(0x4000) == 3 && AT(0x7FFF) == 4 && AT(0x8000) == 5 && AT(0xBFFF) == 6 && AT(0xC000) == 0xFF && AT(0) == 0xFF);
	insert(CART_ASCII16, 0x40000);
	SET(0x6000, 3), SET(0x77FF, 4), SET(0x6800, 9);
	CHECK(AT(0x4000) == 6 && AT(0x6000) == 7 && AT(0x8000) == 8 && AT(0xA000) == 9);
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
	mapMemory(&o);
	CHECK(AT(0x4000) == 0 && AT(0xA000) == 3 && AT(0) == 0xFF && AT(0xC000) == 0xFF);
	o.cart[0].repeats = true;
	mapMemory(&o);
	CHECK(AT(0) == 0 && AT(0x8000) == 0 && AT(0xE000) == 3);
}

// Every kind of cartridge at every size it takes, its state and the machine's filled with random bytes,
// loaded and run on: built with the sanitizers, a read outside anything stops it
static void states(void) {
	uint8_t* const state = malloc(msxStateSize(&o) + sizeof(struct MsxMusic));  // (the FM-PAC's has it too)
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
				portWrite(&o, 0xA8, 0x55);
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

// C-BIOS built in: it starts a cartridge, which says so in RAM
static void cbios(void) {
	static const uint8_t cart[0x2000] = { 'A', 'B', 0x10, 0x40, [0x10] = 0x3E, 0x5A, 0x32, 0x00, 0xE0, 0x18, 0xFE };
	msxUnload(&o);
	memset(&o, 0, sizeof(o));
	msxSetCbios(&o);
	CHECK(msxInsert(&o, 0, cart, sizeof(cart), CART_PLAIN));
	o.cart[0].start = 1;
	msxPower(&o);
	for (int i = 0; i < 400 && o.m.ram[0xE000] != 0x5A; i++) {
		msxRunFrame(&o);
	}
	CHECK(o.m.ram[0xE000] == 0x5A);
}

// The MSX2's own: C-BIOS starts a cartridge on it, which writes the video RAM through the V9938; the mapper,
// the expanded slot and the clock
static void msx2(void) {
	static const uint8_t cart[0x2000] = { 'A', 'B', 0x10, 0x40, [0x10] = 0x3E, 0x5A, 0x32, 0x00, 0xE0, 0x18, 0xFE };
	msxUnload(&o);
	memset(&o, 0, sizeof(o));
	msx2SetCbios(&o);
	CHECK(msxInsert(&o, 0, cart, sizeof(cart), CART_PLAIN));
	o.cart[0].start = 1;
	msxPower(&o);
	int frames = 0;
	while (frames++ < 400 && o.m2.ram[(o.m2.segment[3] * 0x4000 + 0x2000) % MSX2_RAM] != 0x5A) {
		msxRunFrame(&o);
		CHECK(o.m2.vdp.line == 0 && o.m2.vdp.clock < 150);  // (an instruction past it at most)
	}
	CHECK(frames < 400);
	portWrite(&o, 0xA8, 0xFF);
	busWrite(&o, 0xFFFF, 0);
	CHECK(busRead(&o, 0xFFFF) == 0xFF);
	for (int i = 0; i < MSX2_RAM / 0x4000; i++) {
		portWrite(&o, 0xFE, (uint8_t) i);
		busWrite(&o, 0x8123, (uint8_t) (i + 1));
	}
	for (int i = 0; i < MSX2_RAM / 0x4000; i++) {
		portWrite(&o, 0xFD, (uint8_t) i);
		CHECK(busRead(&o, 0x4123) == i + 1 && o.m2.ram[i * 0x4000 + 0x123] == i + 1);
	}
	CHECK(portRead(&o, 0xFD) == 0xFF);
	busWrite(&o, 0xFFFF, 0x01);
	CHECK(busRead(&o, 0xFFFF) == 0xFE && busRead(&o, 0) == o.subBios[0] && busRead(&o, 0x1234) == o.subBios[0x1234]);
	busWrite(&o, 0xFFFF, 0x04);
	CHECK(busRead(&o, 0x4123) == 0xFF);
	// The board whose bank any write to 0000 sets
	static uint8_t big[0x20000];
	for (size_t i = 0; i < sizeof(big); i++) {
		big[i] = (uint8_t) (i >> 14);
	}
	CHECK(msxInsert(&o, 0, big, sizeof(big), CART_BANK0000));
	msxReset(&o);
	portWrite(&o, 0xA8, 0xD4);
	busWrite(&o, 0, 5);
	CHECK(busRead(&o, 0x8000) == 5 && busRead(&o, 0xBFFF) == 5 && busRead(&o, 0x4000) == 0xFF);
	portWrite(&o, 0xA8, 0xD3);
	busWrite(&o, 0, 3);
	CHECK(busRead(&o, 0x8000) == 3 && busRead(&o, 0) == 3);
	msxUnload(&o);
	CHECK(msxInsert(&o, 0, cart, sizeof(cart), CART_PLAIN));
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
static void music(void) {
	static uint8_t rom[0x4000];
	CHECK(!msxSetMusicRom(&o, rom, sizeof(rom)));
	memcpy(rom + 0x18, "APRLOPLL", 8);
	static int32_t loudest[4];
	static int16_t after[MSX_SOUND_MAX * 2];
	for (int kind = 0; kind < 4; kind++) {  // played, muted, without the chip, an MSX
		fresh();
		if (kind < 3) {
			msx2SetCbios(&o);
		}
		CHECK(msxSetMusicRom(&o, rom, sizeof(rom)));
		o.music = kind != 2;
		o.muted = kind == 1 ? MSX_MUTE_MUSIC : 0;
		msxPower(&o);
		portWrite(&o, 0xAB, 0x82);
		portWrite(&o, 0xA8, 0xFC);
		if (kind < 3) {
			busWrite(&o, 0xFFFF, 0x0C);
			CHECK(busRead(&o, 0x401C) == (kind == 2 ? 0xFF : 'O') && busRead(&o, 0x8000) != 'A');
		}
		static const uint8_t note[][2] = { { 0x30, 0x10 }, { 0x10, 0x80 }, { 0x20, 0x19 } };
		for (int i = 0; i < 3; i++) {
			portWrite(&o, 0x7C, note[i][0]);
			portWrite(&o, 0x7D, note[i][1]);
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
			msx2SetCbios(&o);
		}
		CHECK(msxSetMusicRom(&o, NULL, 0));
		CHECK(msxInsert(&o, 1, pac, sizeof(pac), CART_NONE) && o.cart[1].type == CART_FMPAC && o.cart[1].sramSize == 0x2000);
		CHECK(msxHasFmPac(&o));
		msxPower(&o);
		portWrite(&o, 0xAB, 0x82);
		if (kind) {
			portWrite(&o, 0xA8, 0xFC);
			busWrite(&o, 0xFFFF, 0x0C);
			CHECK(busRead(&o, 0x4018) == 0xFF);
		}
		portWrite(&o, 0xA8, 0xE8);
		CHECK(busRead(&o, 0x4018) == 'P' && busRead(&o, 0x7000) == 0 && busRead(&o, 0x8000) == 0xFF);
		busWrite(&o, 0x7FF7, 0x82);
		CHECK(busRead(&o, 0x4000) == 2 && busRead(&o, 0x7FF5) == 2 && busRead(&o, 0x7FF7) == 2);
		busWrite(&o, 0x4000, 0x77);
		busWrite(&o, 0x5FFE, 0x4D);
		CHECK(busRead(&o, 0x4000) == 2);
		busWrite(&o, 0x5FFF, 0x69);
		busWrite(&o, 0x4000, 0x5A), busWrite(&o, 0x5FFD, 0xA5);
		CHECK(busRead(&o, 0x4000) == 0x5A && busRead(&o, 0x5FFD) == 0xA5 && busRead(&o, 0x6000) == 0xFF && busRead(&o, 0x5FFE) == 0x4D);
		busWrite(&o, 0x5FFF, 0);
		CHECK(busRead(&o, 0x4000) == 2 && o.m.cart[1].sram[0] == 0x5A);
		// The ports only once they're let through; its own addresses always
		portWrite(&o, 0x7C, 0x30), portWrite(&o, 0x7D, 0x10);
		CHECK(!o.f.used);
		busWrite(&o, 0x7FF4, 0x30), busWrite(&o, 0x7FF5, 0x10);
		CHECK(o.f.used);
		o.f.used = 0;
		busWrite(&o, 0x7FF6, 0xFF);
		CHECK(busRead(&o, 0x7FF6) == 0x11);
		portWrite(&o, 0x7C, 0x30), portWrite(&o, 0x7D, 0x10);
		CHECK(o.f.used);
		uint8_t* const state = malloc(msxStateSize(&o));
		msxSaveState(&o, state);
		o.f.used = 0;
		busWrite(&o, 0x7FF7, 1);
		CHECK(msxLoadState(&o, state, msxStateSize(&o)) && o.f.used && busRead(&o, 0x4000) == 2);
		free(state);
		msxPower(&o);
		CHECK(o.m.cart[1].sram[0] == 0x5A && o.m.cart[1].sram[0x1FFD] == 0xA5 && !o.m.cart[1].flags && !o.f.used);
	}
	msxUnload(&o);
	o.music = false;
}

// The sound cartridge: its RAM read only until the mode register says, its banks, the SCC-I's two layouts, states
static void soundCart(void) {
	fresh();
	msx2SetCbios(&o);
	msxSoundCart(&o, 1);
	msxPower(&o);
	portWrite(&o, 0xAB, 0x82);
	portWrite(&o, 0xA8, 0xE8);  // slot 2 in the second quarter and the third
	busWrite(&o, 0x4000, 0x55);
	CHECK(busRead(&o, 0x4000) == 0);
	busWrite(&o, 0xBFFE, 0x10);
	busWrite(&o, 0x4000, 0x55), busWrite(&o, 0x5000, 0x66), busWrite(&o, 0x9800, 0x77);
	busWrite(&o, 0xBFFE, 0);
	CHECK(busRead(&o, 0x4000) == 0x55 && busRead(&o, 0x5000) == 0x66 && busRead(&o, 0x9800) == 0x77);
	busWrite(&o, 0x5000, 9);
	busWrite(&o, 0xB000, 0);
	CHECK(!busRead(&o, 0x4000) && busRead(&o, 0xA000) == 0x55);
	busWrite(&o, 0x9000, 0x3F);
	busWrite(&o, 0x9860, 0x21);
	CHECK(busRead(&o, 0x98A0) == 0x21 && o.m.cart[1].scc.wave[4][0] == 0x21);
	busWrite(&o, 0xBFFE, 0x20);
	CHECK(busRead(&o, 0x98A0) == 0 && busRead(&o, 0xB860) == 0);
	busWrite(&o, 0xB000, 0x80);
	busWrite(&o, 0xB880, 0x44);
	CHECK(busRead(&o, 0xB880) == 0x44 && busRead(&o, 0xB860) == 0x21);
	uint8_t* const state = malloc(msxStateSize(&o));
	msxSaveState(&o, state);
	busWrite(&o, 0xBFFE, 0x10), busWrite(&o, 0xA000, 0x99);
	CHECK(msxLoadState(&o, state, msxStateSize(&o)) && busRead(&o, 0xA000) == 0x55 && busRead(&o, 0xB880) == 0x44);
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
			msx2SetCbios(&o);
		}
		CHECK(msxSetDiskRom(&o, rom, sizeof(rom)));
		msxSetDisk(&o, disk, false);
		o.holdCtrl = MSX_CTRL_FRAMES;
		msxPower(&o);
		portWrite(&o, 0xAB, 0x82);
		portWrite(&o, 0xA8, kind ? 0xFC : 0xE8);  // the drive in the second quarter and the third, RAM in the last
		if (kind) {
			busWrite(&o, 0xFFFF, 0x28);
		}
		CHECK(busRead(&o, 0x4000) == 'A' && busRead(&o, 0x7FF0) == 0 && busRead(&o, 0x8000) == 0xFF);
		portWrite(&o, 0xAA, 6);
		CHECK(portRead(&o, 0xA9) == 0xFD);
		o.m.clock += 2000000;
		diskRunTo(&o, o.m.clock);
		busWrite(&o, 0x7FFC, 1);
		busWrite(&o, 0x7FFD, 0x80);
		CHECK(busRead(&o, 0xBFFC) == 0xFF && busRead(&o, 0x7FFD) == 0xF8);
		o.m.clock += 5000000;
		busRead(&o, 0x7FF8);
		CHECK(busRead(&o, 0x7FFF) == 0xFF);
		busWrite(&o, 0x7FFA, 4);
		busWrite(&o, 0x7FF8, 0x80);
		CHECK(portRead(&o, 0xA9) == 0xFD);
		o.d.read = MSX_CTRL_FRAMES;
		CHECK(portRead(&o, 0xA9) == 0xFF);
		int got = 0;
		for (int i = 0; i < 200000 && busRead(&o, 0xBFFF) & 0x40; i++) {
			o.m.clock += 60;
			if (!(busRead(&o, 0x7FFF) & 0x80)) {
				CHECK(busRead(&o, 0x7FFB) == image[12 * 512 + got]);
				got++;
			}
		}
		CHECK(got == 512 && busRead(&o, 0xBFF8) == 0 && busRead(&o, 0x7FFF) == 0xFF);
		size_t const size = msxStateSize(&o);
		uint8_t* const state = malloc(size);
		CHECK(size == sizeof(o.m) + sizeof(o.d) + 16 + (kind ? sizeof(o.m2) : 0));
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
		portWrite(&o, 0xAB, 0x82);
		portWrite(&o, 0xA8, 0xE8);
#define FD(n) (ports ? portRead(&o, (uint8_t) (0xD0 + (n))) : busRead(&o, (uint16_t) (0x7FB8 + (n))))
#define FD_PUT(n, v) (ports ? portWrite(&o, (uint8_t) (0xD0 + (n)), v) : busWrite(&o, (uint16_t) (0xBFB8 + (n)), v))
		CHECK(busRead(&o, 0x4000) == 'A' && busRead(&o, 0x7FF8) == 0);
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
	msxSetDisk(&o, NULL, false);
	arqDiskClose(disk);
	msxSetDiskRom(&o, NULL, 0);
}

int main(void) {
	cbios();
	msx2();
	timing();
	ports();
	mappers();
	states();
	music();
	fmPac();
	soundCart();
	drive();
	msxUnload(&o);
	printf(failures ? "%d failures\n" : "msxtest: all passed\n", failures);
	return failures != 0;
}
