/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */

// Sunrise's ATA-IDE cartridge with a hard disk on it: its ROM in banks of 16 KB at 4000, chosen by the upper bits of
// what's written to 4104, bit 7 the lowest; with bit 0 of that, the disk's 16-bit data register at 7C00 to 7DFF, a
// word's low byte first, and its other registers at 7E00 to 7EFF. The disk answers by the ATA standard's commands, and
// at once. Its image is only read: the sectors written are kept here, in the saves and the states, up to IDE_KEPT.
#include <string.h>
#include "cart.h"

enum { IDE_KEPT = 4096, IDE_SECTOR = 512 };
enum { IDE_ERROR = 0x01, IDE_REQUEST = 0x08, IDE_READY = 0x50 };  // (ready, and its heads on the track)
enum { IDE_ABORTED = 0x04, IDE_NOT_FOUND = 0x10, IDE_BAD = 0x40 };
enum IdeWay { IDE_IDLE, IDE_IN, IDE_OUT };

struct Ide {
	uint32_t used, where[IDE_KEPT];  // the sectors written, each kept in the same place of data
	uint32_t sector, left;           // the command's next, and how many it has to go
	uint16_t at, word;               // in the buffer; and the word whose other half is still to come
	uint8_t regs[8];                 // as written: features, count, sector, cylinder (2), device and head
	uint8_t error, status, way, spare;
	uint8_t buffer[IDE_SECTOR];
	uint8_t data[IDE_KEPT][IDE_SECTOR];
};

size_t ideSize(void) {
	return sizeof(struct Ide);
}

static struct Ide* ideOf(const struct Cart* c) {
	return (struct Ide*) (void*) c->flash;
}

static int kept(const struct Ide* d, uint32_t sector) {
	// (The save may be anything's)
	for (uint32_t i = 0; i < d->used && i < IDE_KEPT; i++) {
		if (d->where[i] == sector) {
			return (int) i;
		}
	}
	return -1;
}

static void end(struct Ide* d, uint8_t error) {
	d->way = IDE_IDLE;
	d->error = error;
	d->status = (uint8_t) (IDE_READY | (error ? IDE_ERROR : 0));
}

// The next sector of a read into the buffer
static void fetch(const struct Cart* c, struct Ide* d) {
	int const place = kept(d, d->sector);
	if (d->sector >= c->diskSectors) {
		end(d, IDE_NOT_FOUND);
	} else if (place >= 0) {
		memcpy(d->buffer, d->data[place], IDE_SECTOR);
	} else if (!c->diskRead(d->sector, d->buffer)) {
		end(d, IDE_BAD);
	}
}

static bool store(const struct Cart* c, struct Ide* d) {
	int place = kept(d, d->sector);
	if (d->sector >= c->diskSectors) {
		end(d, IDE_NOT_FOUND);
		return false;
	}
	if (place < 0) {
		if (d->used >= IDE_KEPT) {
			end(d, IDE_BAD);  // there's no more room to keep them
			return false;
		}
		place = (int) d->used++;
		d->where[place] = d->sector;
	}
	memcpy(d->data[place], d->buffer, IDE_SECTOR);
	return true;
}

static void put16(uint8_t* at, unsigned word, uint32_t v) {
	at[2 * word] = (uint8_t) v, at[2 * word + 1] = (uint8_t) (v >> 8);
}

static void text(uint8_t* at, unsigned word, unsigned words, const char* s) {
	for (unsigned i = 0; i < 2 * words; i++) {
		at[2 * word + (i ^ 1)] = (uint8_t) (*s ? *s++ : ' ');
	}
}

static void identify(const struct Cart* c, struct Ide* d) {
	uint8_t* const b = d->buffer;
	uint32_t const all = c->diskSectors, cylinders = all / (16 * 63) > 16383 ? 16383 : all / (16 * 63);
	memset(b, 0, IDE_SECTOR);
	put16(b, 0, 0x0040);
	put16(b, 1, cylinders), put16(b, 3, 16), put16(b, 6, 63);
	text(b, 10, 10, "1"), text(b, 23, 4, "1.0"), text(b, 27, 20, "ARQMSX HARD DISK");
	put16(b, 47, 1), put16(b, 49, 0x0200), put16(b, 53, 1);
	put16(b, 54, cylinders), put16(b, 55, 16), put16(b, 56, 63);
	put16(b, 57, cylinders * 16 * 63), put16(b, 58, cylinders * 16 * 63 >> 16);
	put16(b, 60, all), put16(b, 61, all >> 16);
}

static void begin(struct Ide* d, uint8_t way) {
	d->way = way;
	d->at = 0;
	d->error = 0;
	d->status = IDE_READY | IDE_REQUEST;
}

static void command(const struct Cart* c, struct Ide* d, uint8_t v) {
	const uint8_t* const r = d->regs;
	uint32_t const cylinder = r[4] | (uint32_t) r[5] << 8;
	d->sector = r[6] & 0x40 ? r[3] | cylinder << 8 | (r[6] & 15u) << 24 : (cylinder * 16 + (r[6] & 15)) * 63 + r[3] - 1u;
	d->left = r[2] ? r[2] : 256;
	switch (v) {
	case 0x20: case 0x21: case 0xC4:
		begin(d, IDE_IN);
		fetch(c, d);
		break;
	case 0x30: case 0x31: case 0xC5:
		begin(d, IDE_OUT);
		break;
	case 0x40: case 0x41:
		end(d, d->sector < c->diskSectors && d->left <= c->diskSectors - d->sector ? 0 : IDE_NOT_FOUND);
		break;
	case 0xEC:
		begin(d, IDE_IN);
		d->left = 1;
		identify(c, d);
		break;
	case 0x90:
		end(d, 0);
		d->error = 1;  // (passed)
		break;
	case 0x91: case 0xC6: case 0xE0: case 0xE1: case 0xE2: case 0xE3: case 0xE5: case 0xE6: case 0xE7: case 0xEF:
		end(d, 0);
		break;
	default:
		end(d, (v & 0xF0) == 0x10 || (v & 0xF0) == 0x70 ? 0 : IDE_ABORTED);
		break;
	}
}

// Past a word of the buffer: at its end, on to the next sector
static void step(const struct Cart* c, struct Ide* d) {
	d->at += 2;
	if (d->at < IDE_SECTOR) {
		return;
	}
	d->at = 0;
	if (d->way == IDE_OUT && !store(c, d)) {
		return;
	}
	d->sector++;
	if (!--d->left) {
		end(d, 0);
	} else if (d->way == IDE_IN) {
		fetch(c, d);
	}
}

void ideReset(const struct Cart* c) {
	struct Ide* const d = ideOf(c);
	static const uint8_t after[8] = { 0, 1, 1, 1, 0, 0, 0, 0 };  // (an ATA disk's signature)
	memcpy(d->regs, after, sizeof(after));
	d->at = d->word = 0;
	end(d, 0);
	d->error = 1;
}

void ideLoaded(const struct Cart* c) {
	struct Ide* const d = ideOf(c);
	d->used = d->used < IDE_KEPT ? d->used : IDE_KEPT;
	d->at &= IDE_SECTOR - 2;
	d->way = d->way > IDE_OUT ? IDE_IDLE : d->way;
	d->left = d->way && (!d->left || d->left > 256) ? 1 : d->left;
}

uint8_t ideRead(const struct Cart* c, uint16_t address) {
	struct Ide* const d = ideOf(c);
	d->at &= IDE_SECTOR - 2;  // (it comes from the save too)
	if (address < 0x7E00) {
		if (address & 1) {
			return (uint8_t) (d->word >> 8);
		}
		d->word = 0xFFFF;
		if (d->way == IDE_IN) {
			d->word = (uint16_t) (d->buffer[d->at] | d->buffer[d->at + 1] << 8);
			step(c, d);
		}
		return (uint8_t) d->word;
	}
	unsigned const n = address & 15;
	if (address >= 0x7F00) {
		return 0xFF;
	}
	if (d->regs[6] & 0x10) {
		return n == 6 ? d->regs[6] : 0;  // (there's no second one)
	}
	return n == 1 ? d->error : n == 7 || n == 14 ? d->status : n > 1 && n < 7 ? d->regs[n] : 0xFF;
}

void ideWrite(const struct Cart* c, uint16_t address, uint8_t v) {
	struct Ide* const d = ideOf(c);
	d->at &= IDE_SECTOR - 2;  // (it comes from the save too)
	if (address < 0x7E00) {
		if (!(address & 1)) {
			d->word = v;
		} else if (d->way == IDE_OUT) {
			d->buffer[d->at] = (uint8_t) d->word, d->buffer[d->at + 1] = v;
			step(c, d);
		}
		return;
	}
	unsigned const n = address & 15;
	if (address >= 0x7F00 || !n) {
		return;
	}
	if (n < 7) {
		d->regs[n] = v;
	} else if (n == 7) {
		if (!(d->regs[6] & 0x10) || v == 0x90) {
			command(c, d, v);
		}
	} else if (n == 14 && (v & 4)) {
		ideReset(c);
	}
}
