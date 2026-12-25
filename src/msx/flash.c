/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */

// The flash chip some cartridges have for their ROM, which a game can erase and write parts of to save in: AMD's
// AM29F040B behind Konami's SCC banks, and the 8 MB S29GL064S on the ASCII16-X board. By their data sheets' command
// tables. What a real one takes milliseconds over is done at once, so a program that waits for it finds it ready.
#include <string.h>
#include "cart.h"

// The parts written to are kept beside the ROM, 64 KB each: first which part of the chip each is (from 1, 0 for none)
enum { PART = 0x10000 };
enum FlashMode { FLASH_READS, FLASH_ID, FLASH_CFI };
enum FlashStep { STEP_NONE, STEP_55, STEP_COMMAND, STEP_BYTE, STEP_ERASE_AA, STEP_ERASE_55, STEP_ERASE, STEP_COUNT, STEP_BUFFER, STEP_CONFIRM };

static bool wide(const struct Cart* c) {
	return c->type == CART_ASCII16X;
}

static uint32_t chipSize(const struct Cart* c) {
	return wide(c) ? 0x800000 : c->size;
}

unsigned flashParts(enum CartType type) {
	return type == CART_ASCII16X ? 8 : type == CART_FLASH_SCC ? 1 : 0;
}

static int partOf(const struct Cart* c, uint32_t offset) {
	unsigned const wanted = (offset >> 16) + 1;
	for (unsigned i = 0; i < flashParts(c->type); i++) {
		if (c->flash[i] == wanted) {
			return (int) i;
		}
	}
	return -1;
}

const uint8_t* flashBlock(const struct Cart* c, const struct CartState* s, uint32_t offset) {
	static uint8_t erased[0x2000];
	if (s->flashMode) {
		return NULL;
	}
	offset &= chipSize(c) - 1;
	int const part = partOf(c, offset);
	if (part >= 0) {
		return c->flash + FLASH_HEADER + (unsigned) part * PART + (offset & (PART - 1) & ~0x1FFFu);
	}
	if (offset >= c->size) {
		memset(erased, 0xFF, sizeof(erased));
		return erased;
	}
	return c->rom + (offset & ~0x1FFFu);
}

uint8_t flashRead(const struct Cart* c, const struct CartState* s, uint32_t offset) {
	if (!s->flashMode) {
		return flashBlock(c, s, offset)[offset & 0x1FFF];
	}
	unsigned const at = wide(c) ? offset >> 1 & 0x7F : offset & 0xFF;
	if (s->flashMode == FLASH_ID) {
		if (!wide(c)) {
			return at == 0 ? 0x01 : at == 1 ? 0xA4 : 0;
		}
		return at == 0 ? 0x01 : at == 1 ? 0x7E : at == 14 ? 0x10 : 0;
	}
	// The common flash interface: what it is, its size and its two regions, of 8 KB and 64 KB sectors
	static const uint8_t cfi[0x40] = { [0x10] = 'Q', 'R', 'Y', 2, 0, 0x40, [0x1B] = 0x27, 0x36, [0x27] = 0x17, 2, 0, 8, 0, 2, 7, 0, 0x20, 0, 0x7E, 0, 0, 1 };
	return at < sizeof(cfi) ? cfi[at] : 0;
}

// The part an address is in, to be written to; NULL when the board keeps it from that, or no more can be kept
static uint8_t* writable(const struct Cart* c, uint32_t offset, bool* changed) {
	if (!wide(c) && offset >> 16 != (c->size >> 16) - 1) {
		return NULL;  // (only the last is on the games' boards)
	}
	int part = partOf(c, offset);
	for (unsigned i = 0; part < 0 && i < flashParts(c->type); i++) {
		if (!c->flash[i]) {
			uint8_t* const data = c->flash + FLASH_HEADER + i * PART;
			uint32_t const from = offset & ~(uint32_t) (PART - 1);
			memset(data, 0xFF, PART);
			if (from < c->size) {
				memcpy(data, c->rom + from, c->size - from < PART ? c->size - from : PART);
			}
			c->flash[i] = (uint8_t) ((offset >> 16) + 1);
			part = (int) i;
			*changed = true;
		}
	}
	return part < 0 ? NULL : c->flash + FLASH_HEADER + (unsigned) part * PART;
}

static void program(const struct Cart* c, uint32_t offset, uint8_t data, bool* changed) {
	uint8_t* const part = writable(c, offset, changed);
	if (part) {
		part[offset & (PART - 1)] &= data;  // (only erasing sets a bit)
	}
}

static void erase(const struct Cart* c, uint32_t offset, bool* changed) {
	uint8_t* const part = writable(c, offset, changed);
	if (part) {
		bool const small = wide(c) && offset < PART;
		memset(part + (small ? offset & 0xE000 : 0), 0xFF, small ? 0x2000 : PART);
	}
}

bool flashWrite(const struct Cart* c, struct CartState* s, uint32_t offset, uint8_t data) {
	offset &= chipSize(c) - 1;
	unsigned const at = (wide(c) ? offset >> 1 : offset) & 0x7FF;
	uint8_t const step = s->flashStep, mode = s->flashMode;
	bool changed = false;
	s->flashStep = STEP_NONE;
	switch (step) {
	case STEP_NONE:
		if (data == 0xF0) {
			s->flashMode = FLASH_READS;
		} else if (at == 0x555 && data == 0xAA) {
			s->flashStep = STEP_55;
		} else if (wide(c) && (at & 0xFF) == 0x55 && data == 0x98) {
			s->flashMode = FLASH_CFI;
		}
		break;
	case STEP_55:
		s->flashStep = at == 0x2AA && data == 0x55 ? STEP_COMMAND : STEP_NONE;
		break;
	case STEP_COMMAND:
		if (data == 0xF0) {
			s->flashMode = FLASH_READS;
		} else if (mode) {
			break;  // (nothing else until it reads again)
		} else if (wide(c) && data == 0x25) {
			s->flashStep = STEP_COUNT;
		} else if (at == 0x555) {
			s->flashStep = data == 0xA0 ? STEP_BYTE : data == 0x80 ? STEP_ERASE_AA : STEP_NONE;
			s->flashMode = data == 0x90 ? FLASH_ID : FLASH_READS;
		}
		break;
	case STEP_BYTE:
		program(c, offset, data, &changed);
		break;
	case STEP_ERASE_AA:
		s->flashStep = at == 0x555 && data == 0xAA ? STEP_ERASE_55 : STEP_NONE;
		break;
	case STEP_ERASE_55:
		s->flashStep = at == 0x2AA && data == 0x55 ? STEP_ERASE : STEP_NONE;
		break;
	case STEP_ERASE:
		if (data == 0x30) {
			erase(c, offset, &changed);
		}
		break;  // (all of the chip, 10, would take the game with it: no game does)
	case STEP_COUNT:
		s->flashLeft = data;
		s->flashStep = STEP_BUFFER;
		break;
	case STEP_BUFFER:
		program(c, offset, data, &changed);
		s->flashStep = s->flashLeft-- ? STEP_BUFFER : STEP_CONFIRM;
		break;
	default:
		break;
	}
	return changed || s->flashMode != mode;
}

void flashLoaded(struct CartState* s) {
	s->flashStep = s->flashStep > STEP_CONFIRM ? STEP_NONE : s->flashStep;
	s->flashMode = s->flashMode > FLASH_CFI ? FLASH_READS : s->flashMode;
}
