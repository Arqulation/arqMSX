/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */

// Headless runner: msxrun <bios.rom> <game.rom, or - for none> <frames> [picture.ppm] [sound.raw]
// Runs a cartridge for a number of frames and prints a line about it: its CRC-32, its kind, the CRC-32s of
// the last picture, of every picture and of the sound, how many different pictures there were in the last
// 300 frames, how many colours are in the last one, and the Z80's PC. It writes the last picture as a PPM
// and the sound as raw 16-bit stereo. In the environment:
//   LOGO=file       what the BIOS has at 8000, when that's another file
//   PAL=1           a 50 Hz machine
//   SUB=file        an MSX2 with this sub-ROM
//   PLUS=1          that MSX2 an MSX2+ (whose BIOS and sub-ROM the two files should be)
//   MSX2=1          an MSX2 with the BIOS built in
//   RAMPART=n       the part of slot 3 that MSX2's RAM is in: 0, 2 or 3
//   CART2=file      a cartridge in slot 2
//   ARABIC=file     an Arabic MSX's second ROM (-: the open one), in slot 1, with the game in slot 2
//   DISKROM=file    a floppy drive, by its interface's ROM
//   DISK=file       the disk in it
//   TAPE=file       a cassette, started at BASIC's prompt; REALTAPE=1 plays it as long as it is
//   SOUND=1         Konami's sound cartridge, in slot 1 without another there, else 2
//   PAC=file        the FM-PAC, by its ROM, in slot 2; what it saved is told of at the end
//   MUSIC=file      MSX-MUSIC, by its ROM, or the one built in for "-"
//   CTRL=n          holds Ctrl until n frames after the first sector's read (else only for the disks known to need it)
//   TYPE=n          the cartridge's kind (cart.h) rather than the one found
//   PLAY=1          plays: from frame 300 on, now and then a direction, a trigger or a key, on joystick 1
//                   and the cursor keys and space alike, and 1 and Return. PLAY=n does so n - 1 frames later
//   AHEAD=n         this BIOS starts what's on a disk n frames sooner than one it's compared with: plays as much sooner
//   ANSWERS=1       tries each of the pad's buttons as it goes, and tells which did something
//   ANSWERS=2       looks too for a key that gets a game waiting at a menu to answer the pad, or Q, A, O and P
//   BOTH=1          the pad is joystick 2 too, for ANSWERS
//   GAME=crc        the pad is as the core has it for the game with this CRC-32, for ANSWERS
//   DEVICE=n        what's in port 1: 1 a mouse, 2 a dial. INPUT moves it: "frame mouse x y", so far every frame from
//                   then on, or "frame dial n"
//   INPUT=file      lines "frame joy hex" or "frame key n held" from which joystick 1's lines (MSX_UP...)
//                   or a key (enum MsxKey) change
//   FRAMES=1        a line a frame: its number, and its picture's and sound's CRC-32
//   DUMP=1          the registers, slots, VDP and stack at the end, for an MSX2
//   STILLS=1        what stayed on the screen for 20 frames, each picture's CRC-32 and when it was first there
//   AFTER=n         ends n frames after a tape was last listened to, if that's sooner
//   SHOTS=n         keeps every nth picture too, as picture.ppm.<frame>
//   TOOFAST=1       what comes too soon for an MSX's video chip goes wrong
//   TYPED=file      what's in it is typed, from frame 500 or TYPEAT on, a line at a time as each is taken
//   PRINTED=file    keeps what goes to the printer
//   TEXT=1          the screen's letters at the end, on screens 0 and 1
//   LATE=n          holds the processor for n clocks of the crystal after frame 10: another moment for all that depends on one
//   ERRS=1          BASIC's errors as they come: the frame, the number and the line
//   ERRDUMP=n       at BASIC's error n what the processor sees and a turbo R's memory go to stderr, and that's the end
//   STATES=1        saves and loads a state every 60 frames, through a machine filled with other bytes
#include "msx/msx.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <zlib.h>

// A file, or what's in a .gz
static uint8_t* readFile(const char* path, size_t* size) {
	gzFile const f = gzopen(path, "rb");
	size_t room = 1 << 16, length = 0;
	uint8_t* data = f ? malloc(room) : NULL;
	while (data) {
		int const got = gzread(f, data + length, (unsigned) (room - length));
		if (got <= 0) {
			break;
		}
		length += (size_t) got;
		if (length == room) {
			uint8_t* const more = realloc(data, room *= 2);
			if (!more) {
				free(data);
			}
			data = more;
		}
	}
	if (f) {
		gzclose(f);
	}
	*size = length;
	return data;
}

// The hooks of BASIC that a program's own routines are in: HOOKS=1 lists them
static uint8_t hooks[115];
static void noteHooks(const struct Msx* o) {
	uint8_t now[115];
	int used = 0;
	for (unsigned i = 0; i < 115; i++) {
		unsigned const at = 0xFD9A + i * 5;
		now[i] = o->msx2 ? o->m2.ram[(o->m2.segment[3] * 0x4000u + (at & 0x3FFF)) % MSX2_RAM] : o->m.ram[MSX_RAM_AT(at)];
		used += now[i] != 0xC9;
	}
	for (unsigned i = 0; used < 40 && i < 115; i++) {
		if (now[i] != 0xC9) {
			hooks[i] = now[i];
		}
	}
}

static void writePicture(const struct Msx* o, const char* path) {
	FILE* f = fopen(path, "wb");
	if (!f) {
		return;
	}
	int const width = o->msx2 ? MSX2_WIDTH : MSX_WIDTH;
	fprintf(f, "P6\n%d %d\n255\n", width, MSX_HEIGHT);
	for (int i = 0; i < width * MSX_HEIGHT; i++) {
		uint32_t c = msxColors[o->picture[o->msx2 ? 0 : i] & 15];
		if (o->msx2) {
			unsigned const d = o->picture2[i];
			c = (d >> 10) * 255 / 31 << 16 | (d >> 5 & 31) * 255 / 31 << 8 | (d & 31) * 255 / 31;
		}
		uint8_t const rgb[3] = { (uint8_t) (c >> 16), (uint8_t) (c >> 8), (uint8_t) c };
		fwrite(rgb, 1, 3, f);
	}
	fclose(f);
}

static struct Msx msx;

static int countColours(void) {
	static uint8_t seen[0x8000];
	int count = 0;
	memset(seen, 0, sizeof(seen));
	for (int i = 0; i < (msx.msx2 ? MSX2_WIDTH : MSX_WIDTH) * MSX_HEIGHT; i++) {
		unsigned const c = msx.msx2 ? msx.picture2[i] & 0x7FFF : msx.picture[i];
		count += !seen[c];
		seen[c] = 1;
	}
	return count;
}

static void key(int k, bool held) {
	if (held) {
		msx.keys[k >> 3] |= (uint8_t) (1u << (k & 7));
	} else {
		msx.keys[k >> 3] &= (uint8_t) ~(1u << (k & 7));
	}
}

// A second and a half's round, over and over: each thing held a while, then let go
static void play(int frame) {
	static const uint8_t held[] = { MSX_TRIGGER_A, 0, 0x80, MSX_RIGHT, MSX_RIGHT | MSX_TRIGGER_A, MSX_UP, 0x40, MSX_LEFT, MSX_DOWN | MSX_TRIGGER_B, 0 };
	memset(msx.keys, 0, sizeof(msx.keys));
	msx.joystick[0] = 0;
	if (frame < 300) {
		return;
	}
	unsigned const now = (unsigned) (frame - 300);
	uint8_t const what = now % 15 < 9 ? held[now / 15 % sizeof(held)] : 0;
	msx.joystick[0] = what & 0x3F;
	key(MSX_KEY_UP, what & MSX_UP), key(MSX_KEY_DOWN, what & MSX_DOWN), key(MSX_KEY_LEFT, what & MSX_LEFT);
	key(MSX_KEY_RIGHT, what & MSX_RIGHT), key(MSX_KEY_SPACE, what & MSX_TRIGGER_A);
	key(MSX_KEY_1, what & 0x80), key(MSX_KEY_RETURN, what & 0x40);
}

// Whether a game answers the pad as the core has it by default. Every so often each of its buttons is tried from the same
// moment, and what's on the screen after is compared with nothing pressed; then one that did something is pressed.
// A direction answers when it and its opposite don't look the same. When none has, every key is tried, to see which
// the game wants.
static struct {
	const char* name;
	uint8_t joystick;
	int key;
} pad[] = {
	{ "up", MSX_UP, MSX_KEY_UP }, { "down", MSX_DOWN, MSX_KEY_DOWN }, { "left", MSX_LEFT, MSX_KEY_LEFT }, { "right", MSX_RIGHT, MSX_KEY_RIGHT },
	{ "A", MSX_TRIGGER_A, MSX_KEY_SPACE }, { "B", MSX_TRIGGER_B, -1 }, { "start", 0, MSX_KEY_F1 }, { "X", 0, MSX_KEY_RETURN },
	{ "Y", 0, MSX_KEY_M }, { "L", 0, MSX_KEY_1 }, { "R", 0, MSX_KEY_2 }, { "L2", 0, MSX_KEY_3 }, { "R2", 0, MSX_KEY_N },
	{ "L3", 0, MSX_KEY_ESC }, { "R3", 0, MSX_KEY_F5 },
};
enum { PAD = sizeof(pad) / sizeof(*pad), TRIED_EVERY = 75, TRIED_HELD = 10, TRIED_AFTER = 14 };
static struct {
	int tries, answered[PAD], vertical, horizontal, keyTries, keys[MSX_KEYS], next, held;
	bool exploring, letters, second;
	uint8_t* state;
	struct ArqDisk* disk;
	uint8_t* changes;
	size_t changesSize;
} answers;

static void hold(int button) {
	memset(msx.keys, 0, sizeof(msx.keys));
	msx.joystick[0] = msx.joystick[1] = 0;
	if (button >= 0) {
		msx.joystick[0] = pad[button].joystick;
		msx.joystick[1] = answers.second ? pad[button].joystick : 0;
		if (pad[button].key >= 0) {
			key(pad[button].key, true);
		}
		if (button < 4 && answers.letters) {
			static const int letters[4] = { MSX_KEY_Q, MSX_KEY_A, MSX_KEY_O, MSX_KEY_P };
			key(letters[button], true);
		}
	}
}

static uLong pictureNow(void) {
	return msx.msx2 ? crc32(0, (const Bytef*) msx.picture2, sizeof(msx.picture2)) : crc32(0, msx.picture, MSX_WIDTH * MSX_HEIGHT);
}

// The picture after a button, or a key after them, was held
static uLong tried(int what) {
	for (int i = 0; i < TRIED_HELD + TRIED_AFTER; i++) {
		hold(i < TRIED_HELD && what < PAD ? what : -1);
		if (i < TRIED_HELD && what >= PAD) {
			key(what - PAD, true);
		}
		msxRunFrame(&msx);
	}
	hold(-1);
	uLong const picture = pictureNow();
	if (answers.disk) {
		(void) arqDiskChangesLoad(answers.disk, answers.changes, answers.changesSize);
	}
	(void) msxLoadState(&msx, answers.state, msxStateSize(&msx));
	return picture;
}

// --- Looking for the key a menu waits for

// Runs on from where the machine is, holding a key first (-1: none)
static void pressed(int k, int frames) {
	for (int i = 0; i < frames; i++) {
		hold(-1);
		if (i < TRIED_HELD && k >= 0) {
			key(k, true);
		}
		msxRunFrame(&msx);
	}
	hold(-1);
}

// The keys of a layout, up, down, left and right: whether each pair does two different things here, 0 to 2. It leaves
// the machine elsewhere.
static int pairs(const uint8_t* here, const int* layout) {
	uLong seen[4];
	for (int i = 0; i < 4; i++) {
		(void) msxLoadState(&msx, here, msxStateSize(&msx));
		for (int f = 0; f < TRIED_HELD + TRIED_AFTER; f++) {
			hold(f < TRIED_HELD && layout[i] < PAD ? layout[i] : -1);
			if (f < TRIED_HELD && layout[i] >= PAD) {
				key(layout[i] - PAD, true);
			}
			msxRunFrame(&msx);
		}
		hold(-1);
		seen[i] = pictureNow();
	}
	return (seen[0] != seen[1]) + (seen[2] != seen[3]);
}

static void explore(int frame) {
	// (the last is letters few games move with: where they differ too, something is being typed)
	static const int layouts[3][4] = { { 0, 1, 2, 3 }, { PAD + MSX_KEY_Q, PAD + MSX_KEY_A, PAD + MSX_KEY_O, PAD + MSX_KEY_P },
		{ PAD + MSX_KEY_G, PAD + MSX_KEY_V, PAD + MSX_KEY_U, PAD + MSX_KEY_H } };
	static const int then[] = { -1, MSX_KEY_0, MSX_KEY_SPACE };
	enum { MOST = 16 };
	uint8_t* const here = malloc(msxStateSize(&msx));
	uLong looks[MOST];
	int first[MOST] = { -1 }, count = 1;
	looks[0] = tried(-1);
	for (int k = 0; k < MSX_KEYS && count < MOST; k++) {
		uLong const look = tried(PAD + k);
		int i = 0;
		while (i < count && looks[i] != look) {
			i++;
		}
		if (i == count) {
			looks[count] = look, first[count++] = k;
		}
	}
	for (int i = 0; i < count; i++) {
		int least[2] = { 1, 1 };  // (0 or Space after it is told only if it does more)
		for (int t = 0; t < 3; t++) {
			int score[3] = { 0, 0, 0 };
			(void) msxLoadState(&msx, answers.state, msxStateSize(&msx));
			pressed(first[i], 60);
			pressed(then[t], 60);
			for (int later = 0; later < 3; later++) {
				pressed(-1, 60);
				msxSaveState(&msx, here);
				for (int l = 0; l < 3; l++) {
					score[l] += pairs(here, layouts[l]);
				}
				(void) msxLoadState(&msx, here, msxStateSize(&msx));
			}
			if (score[0] > least[0] || score[1] > least[1]) {
				least[0] = score[0] > least[0] ? score[0] : least[0], least[1] = score[1] > least[1] ? score[1] : least[1];
				printf("  at %d key %d then %d: pad %d qaop %d other %d\n", frame, first[i], then[t], score[0], score[1], score[2]);
			}
		}
	}
	free(here);
	if (answers.disk) {
		(void) arqDiskChangesLoad(answers.disk, answers.changes, answers.changesSize);
	}
	(void) msxLoadState(&msx, answers.state, msxStateSize(&msx));
}

static void tryPad(int frame) {
	int const since = frame % TRIED_EVERY;
	if (since) {
		hold(since <= TRIED_HELD ? answers.held : -1);
		return;
	}
	msxSaveState(&msx, answers.state);
	if (answers.disk && !arqDiskChangesSave(answers.disk, answers.changes, answers.changesSize)) {
		return;
	}
	uLong const nothing = tried(-1);
	uLong seen[PAD];
	int acted[PAD], count = 0;
	for (int i = 0; i < PAD; i++) {
		seen[i] = tried(i);
		if (seen[i] != nothing) {
			answers.answered[i]++;
			acted[count++] = i;
		}
	}
	answers.vertical += seen[0] != seen[1];
	answers.horizontal += seen[2] != seen[3];
	if (++answers.tries % 6 == 0 && answers.vertical + answers.horizontal < 3) {
		answers.keyTries++;
		for (int i = 0; i < MSX_KEYS; i++) {
			answers.keys[i] += tried(PAD + i) != nothing;
		}
	}
	if (answers.exploring && answers.tries % 10 == 2 && answers.vertical + answers.horizontal < 3) {
		explore(frame);
	}
	answers.next++;
	answers.held = count ? acted[answers.next % count] : 4 + answers.next % (PAD - 4);
	if (getenv("GAME") && answers.next % 5 == 0) {
		answers.held = 6;  // (Start, which may take a while to show)
	}
	hold(answers.held);
}

static void tellAnswers(void) {
	printf("  answers: %d tries, vertical %d, horizontal %d;", answers.tries, answers.vertical, answers.horizontal);
	for (int i = 0; i < PAD; i++) {
		printf(" %s %d", pad[i].name, answers.answered[i]);
	}
	printf("; %d tries of the keys:", answers.keyTries);
	for (int i = 0; i < MSX_KEYS; i++) {
		if (answers.keys[i]) {
			printf(" %d:%d", i, answers.keys[i]);
		}
	}
	printf("\n");
}

// DISKOUT=FILE: the disk's sectors as they are at the end, 80 tracks of two sides and nine
static void sectorsOut(struct ArqDisk* disk, const char* name) {
	static uint8_t out[80][2][9][512];
	for (unsigned c = 0; c < 80; ++c) {
		for (unsigned h = 0; h < 2; ++h) {
			const struct ArqDiskTrack* t = arqDiskTrack(disk, c, h);
			uint32_t last = 0;
			unsigned marks = 0, bits = 0, at = 0, sector = 0;
			for (uint32_t i = 0; i < t->count * 2; ++i) {
				uint32_t n = i % t->count;
				last = last << 1 | (t->cells[n >> 3] >> (7 - (n & 7)) & 1);
				if ((last & 0xFFFF) == 0x4489) {
					marks = 1;
					bits = at = 0;
				} else if (marks && ++bits == 16) {
					unsigned byte = 0;
					for (unsigned b = 0; b < 8; ++b) {
						byte |= (last >> (b * 2) & 1) << b;
					}
					bits = 0;
					if (!at) {
						marks = byte;
					} else if (marks == 0xFE && at == 3) {
						sector = byte;
					} else if (marks == 0xFB && at <= 512 && sector >= 1 && sector <= 9) {
						out[c][h][sector - 1][at - 1] = byte;
					}
					++at;
				}
			}
		}
	}
	FILE* f = fopen(name, "wb");
	if (f) {
		fwrite(out, 1, sizeof(out), f);
		fclose(f);
	}
}

int main(int argc, char** argv) {
	if (argc < 4) {
		fprintf(stderr, "msxrun <bios.rom> <game.rom or -> <frames> [picture.ppm] [sound.raw]\n");
		return 2;
	}
	size_t size = 0, logoSize = 0;
	uint8_t* const bios = readFile(argv[1], &size);
	uint8_t* const logo = getenv("LOGO") ? readFile(getenv("LOGO"), &logoSize) : NULL;
	size_t subSize = 0;
	uint8_t* const sub = getenv("SUB") ? readFile(getenv("SUB"), &subSize) : NULL;
	if (getenv("KANJIBASIC")) {
		size_t kanjiSize = 0;
		uint8_t* const rom = readFile(getenv("KANJIBASIC"), &kanjiSize);
		if (!rom || !msxSetKanjiBasic(&msx, rom, kanjiSize)) {
			fprintf(stderr, "%s isn't Kanji BASIC\n", getenv("KANJIBASIC"));
			return 1;
		}
		free(rom);
	}
	if (getenv("TURBO")) {
		// (The first argument is then its firmware, or - for the open one)
		if (!(strcmp(argv[1], "-") ? msxSetTurbo(&msx, bios, size) : msxSetOpenTurbo(&msx))) {
			fprintf(stderr, "no turbo R firmware\n");
			return 1;
		}
	} else if (getenv("MSX2")) {
		msx2SetOpenBios(&msx, false, getenv("PLUS") != NULL);
	} else if (sub ? !msx2SetBios(&msx, bios, size, sub, subSize) : !msxSetBios(&msx, bios, size, logo, logoSize)) {
		fprintf(stderr, "no BIOS\n");
		return 1;
	}
	msx.plus |= msx.msx2 && getenv("PLUS");
	free(bios), free(logo), free(sub);
	const char* const files[2] = { argv[2], getenv("CART2") };
	for (int n = 0; n < 2; n++) {
		if (files[n] && strcmp(files[n], "-")) {
			uint8_t* const rom = readFile(files[n], &size);
			enum CartType const type = !n && getenv("TYPE") ? (enum CartType) atoi(getenv("TYPE")) : CART_NONE;
			if (!rom || !msxInsert(&msx, n, rom, size, type)) {
				printf("bad cartridge\n");
				return 1;
			}
			free(rom);
		}
	}
	if (getenv("ARABIC") && !strcmp(getenv("ARABIC"), "-")) {
		msxSetOpenArabic(&msx);
	} else if (getenv("ARABIC")) {
		uint8_t* const rom = readFile(getenv("ARABIC"), &size);
		msx.arabic = rom && msxInsert(&msx, 1, rom, size, CART_PLAIN);
		free(rom);
	}
	struct ArqDisk* disk = NULL;
	if (getenv("MUSIC")) {
		uint8_t* const rom = strcmp(getenv("MUSIC"), "-") ? readFile(getenv("MUSIC"), &size) : NULL;
		if ((strcmp(getenv("MUSIC"), "-") && !rom) || !msxSetMusicRom(&msx, rom, size)) {
			printf("bad music ROM\n");
			return 1;
		}
		free(rom);
	}
	msx.audio = getenv("AUDIO") != NULL;
	msx.tooFast = getenv("TOOFAST") != NULL;
	msx.ramInSlot2 = getenv("RAM2") != NULL;
	msx.ramPart = (uint8_t) (getenv("RAMPART") ? atoi(getenv("RAMPART")) : 0);
	if (getenv("TAPE")) {
		uint8_t* const image = readFile(getenv("TAPE"), &size);
		struct ArqTape* const tape = image ? arqTapeOpen(image, size) : NULL;
		free(image);
		if (!tape) {
			printf("bad tape\n");
			return 1;
		}
		msxSetTape(&msx, tape);
		msx.startTape = true, msx.fastTape = !getenv("REALTAPE");
	}
	if (getenv("KANJI")) {
		msx.kanji = readFile(getenv("KANJI"), &msx.kanjiSize);
	}
	msx.drives.quick = msx.turboDrives.quick = getenv("FASTDISK") != NULL;
	if (getenv("DISKROM") || msx.turbo) {
		uint8_t* const rom = msx.turbo ? NULL : readFile(getenv("DISKROM"), &size);
		if (!msx.turbo && !msxSetDiskRom(&msx, rom, size)) {
			printf("bad disk ROM\n");
			return 1;
		}
		free(rom);
		uint8_t* const image = getenv("DISK") ? readFile(getenv("DISK"), &size) : NULL;
		disk = image ? arqDiskOpen(image, size) : NULL;
		if (getenv("DISK") && !disk) {
			printf("bad disk\n");
			return 1;
		}
		free(image);
		msxSetDisk(&msx, disk, false);
		msx.holdCtrl = (uint8_t) (getenv("CTRL") ? atoi(getenv("CTRL")) : disk && msxWantsCtrl(arqDiskCrc(disk)) ? MSX_CTRL_FRAMES : 0);
	}
	if (getenv("PAC")) {
		uint8_t* const rom = readFile(getenv("PAC"), &size);
		if (!rom || !msxInsert(&msx, 1, rom, size, CART_FMPAC)) {
			fprintf(stderr, "%s isn't an FM-PAC's\n", getenv("PAC"));
			return 1;
		}
		free(rom);
	}
	msxSoundCart(&msx, !getenv("SOUND") ? -1 : msx.cart[0].type == CART_NONE ? 0 : 1);
	size_t const changesSize = disk ? arqDiskChangesMost(disk, MSX_CYLINDERS, 2) : 0;
	uint8_t* const changes = malloc(changesSize + 1);
	msx.pal = getenv("PAL") != NULL;
	int const later = getenv("PLAY") && atoi(getenv("PLAY")) > 0 ? atoi(getenv("PLAY")) - 1 : 0;
	int const ahead = getenv("AHEAD") ? atoi(getenv("AHEAD")) : 0;
	bool const playing = getenv("PLAY") != NULL, eachFrame = getenv("FRAMES") != NULL, states = getenv("STATES") != NULL;
	bool const answering = getenv("ANSWERS") != NULL;
	answers.exploring = answering && atoi(getenv("ANSWERS")) > 1;
	answers.second = getenv("BOTH") != NULL;
	if (getenv("GAME")) {
		// (the pad as the core has it for a game, by its CRC-32)
		struct MsxPad const needs = msxPadFor((uint32_t) strtoul(getenv("GAME"), NULL, 16));
		pad[6].key = needs.start >= 0 ? needs.start : pad[6].key;
		answers.letters = needs.letters, answers.second = needs.second;
	}
	answers.state = malloc(msxStateSize(&msx)), answers.disk = disk, answers.changes = changes, answers.changesSize = changesSize;
	// What's in port 1, 1 a mouse and 2 a dial
	int mouseX = 0, mouseY = 0;
	msx.device[0] = (uint8_t) (getenv("DEVICE") ? atoi(getenv("DEVICE")) : 0);
	int const shots = getenv("SHOTS") ? atoi(getenv("SHOTS")) : 0;
	FILE* const input = getenv("INPUT") ? fopen(getenv("INPUT"), "r") : NULL;
	FILE* const typed = getenv("TYPED") ? fopen(getenv("TYPED"), "r") : NULL;
	FILE* const printed = getenv("PRINTED") ? fopen(getenv("PRINTED"), "wb") : NULL;
	int const typeAt = getenv("TYPEAT") ? atoi(getenv("TYPEAT")) : 500;
	msx.printer = printed ? MSX_PRINTER : msx.printer;
	FILE* const sound = argc > 5 ? fopen(argv[5], "wb") : NULL;
	msxPower(&msx);
	uint8_t* const state = malloc(msxStateSize(&msx));
	int frames = atoi(argv[3]);
	uLong pictures = crc32(0, NULL, 0), sounds = pictures, last = 0;
	static uLong seen[300];
	int different = 0, at = -1, best = 0, bestAt = 0;
	int lastTape = 0, tapeFrames = 0;
	char line[128];
	enum { STILLS = 1024 };
	static uLong still[STILLS];
	static int stillAt[STILLS];
	int stills = 0, stays = 0;
	uLong before = 0;
	int const after = getenv("AFTER") ? atoi(getenv("AFTER")) : 0;
	int heard = 0;  // frames with the sound cartridge's SCC-I playing
	for (int frame = 0; frame < frames; frame++) {
		while (input && at <= frame) {
			if (at >= 0) {
				unsigned a = 0, b = 0;
				if (sscanf(line, "%*d joy %x", &a) == 1) {
					msx.joystick[0] = (uint8_t) a;
				} else if (sscanf(line, "%*d mouse %d %d", &mouseX, &mouseY) == 2) {
				} else if (sscanf(line, "%*d dial %u", &a) == 1) {
					msxDial(&msx, (int) a - msx.m.dial);
				} else if (sscanf(line, "%*d key %u %u", &a, &b) == 2 && a < MSX_KEYS) {
					key((int) a, b);
				}
			}
			at = fgets(line, sizeof(line), input) ? atoi(line) : frames;
		}
		msxMouse(&msx, 0, mouseX, mouseY);
		if (playing) {
			play((msx.tape ? frame - lastTape - 1 : frame) + ahead - later);  // (300 frames after the tape was last listened to)
		}
		if (answering && (msx.tape ? frame - lastTape - 1 : frame) >= 300) {
			tryPad(frame);
		} else if (answering) {
			hold(-1);
		}
		if (states && frame % 60 == 59) {
			msxSaveState(&msx, state);
			if (disk && !arqDiskChangesSave(disk, changes, changesSize)) {
				printf("disk's changes don't fit\n");
				return 1;
			}
			memset(&msx.m, 0xA5, sizeof(msx.m));
			memset(&msx.m2, 0xA5, sizeof(msx.m2));
			memset(&msx.d, 0xA5, sizeof(msx.d));
			memset(&msx.t, 0xA5, sizeof(msx.t));
			memset(&msx.f, 0xA5, sizeof(msx.f));
			memset(&msx.a, 0xA5, sizeof(msx.a));
			memset(&msx.c, 0xA5, sizeof(msx.c));
			memset(msx.soundRam, 0xA5, sizeof(msx.soundRam));
			if ((disk && !arqDiskChangesLoad(disk, changes, changesSize)) || !msxLoadState(&msx, state, msxStateSize(&msx))) {
				printf("state refused\n");
				return 1;
			}
		}
		// The keyboard's buffer is filled whenever it's empty (PUTPNT, GETPNT and KEYBUF)
		if (typed && frame >= typeAt && msxPeek(&msx, 0xF3F8) == msxPeek(&msx, 0xF3FA)) {
			uint8_t to = msxPeek(&msx, 0xF3F8);
			for (int n = 0, c = 0; n < 38 && c != '\n' && (c = fgetc(typed)) != EOF; n++) {
				msxPoke(&msx, -1, (uint16_t) ((to < 0x18 ? 0xFC00 : 0xFB00) + to), (uint8_t) (c == '\n' ? 13 : c));
				to = to == 0x17 ? 0xF0 : (uint8_t) (to + 1);
			}
			msxPoke(&msx, -1, 0xF3F8, to);
			msxPoke(&msx, -1, 0xF3F9, to < 0x18 ? 0xFC : 0xFB);
		}
		if (frame == 10 && getenv("LATE")) {
			msx.m.clock += atoi(getenv("LATE"));
		}
		msxRunFrame(&msx);
		if (getenv("ERRS")) {
			static int before;
			int const now = msxPeek(&msx, 0xF414) << 16 | msxPeek(&msx, 0xF6B4) << 8 | msxPeek(&msx, 0xF6B3);
			if (now != before) {
				printf("error %d in %d at frame %d, %d bytes free\n", now >> 16, now & 0xFFFF, frame,
					(msxPeek(&msx, 0xF674) | msxPeek(&msx, 0xF675) << 8) - (msxPeek(&msx, 0xF6C6) | msxPeek(&msx, 0xF6C7) << 8));
				before = now;
				if (getenv("ERRDUMP") && now >> 16 == atoi(getenv("ERRDUMP"))) {
					for (int i = 0; i < 0x10000; i++) {
						fputc(msxPeek(&msx, (uint16_t) i), stderr);
					}
					fwrite(msx.t.ram, 1, sizeof(msx.t.ram), stderr);
					break;
				}
			}
		}
		if (printed) {
			fwrite(msx.paper, 1, (size_t) msx.paperCount, printed);
		}
		if (msx.tape && (msx.c.waited <= 20 || msxTapeRuns(&msx))) {
			lastTape = frame;
			tapeFrames += msxTapeRuns(&msx);
		}
		const struct Scc* const scc = &msx.m.cart[0].scc;
		for (int n = 0; msx.cart[0].type == CART_SOUND && n < SCC_CHANNELS; n++) {
			bool wave = false;
			for (int i = 1; i < SCC_WAVE; i++) {
				wave |= scc->wave[n][i] != scc->wave[n][0];
			}
			if (wave && (scc->keys >> n & 1) && scc->volume[n] && scc->period[n] > 8) {
				heard++;
				break;
			}
		}
		size_t const bytes = (size_t) msx.soundFrames * 4;
		uLong const soundNow = crc32(crc32(0, NULL, 0), (const Bytef*) msx.samples, (uInt) bytes);
		sounds = crc32(sounds, (const Bytef*) msx.samples, (uInt) bytes);
		last = msx.msx2 ? crc32(crc32(0, NULL, 0), (const Bytef*) msx.picture2, sizeof(msx.picture2)) :
			crc32(crc32(0, NULL, 0), msx.picture, MSX_WIDTH * MSX_HEIGHT);
		pictures = crc32(pictures, (const Bytef*) &last, sizeof(last));
		stays = last == before ? stays + 1 : 0;
		before = last;
		if (stays == 20 && getenv("STILLS") && countColours() >= 2) {
			int i = 0;
			while (i < stills && still[i] != last) {
				i++;
			}
			if (i == stills && stills < STILLS) {
				still[stills] = last, stillAt[stills++] = frame - 20;
				if (strcmp(getenv("STILLS"), "1")) {  // (a path: their pictures too)
					char path[4096];
					snprintf(path, sizeof(path), "%s.%d", getenv("STILLS"), stills);
					writePicture(&msx, path);
				}
			}
		}
		if (getenv("HOOKS") && frame % 16 == 0) {
			noteHooks(&msx);
		}
		if (after && msx.tape && lastTape && frame - lastTape == after - 300) {
			frames = frame + 300;
		}
		if (frame % 10 == 0) {
			int const count = countColours();
			if (count > best) {
				best = count, bestAt = frame;
				if (getenv("BEST")) {
					writePicture(&msx, getenv("BEST"));
				}
			}
		}
		if (eachFrame) {
			printf("%d %08lx %08lx\n", frame, last, soundNow);
		}
		if (frame >= frames - 300) {
			int i = 0;
			while (i < different && seen[i] != last) {
				i++;
			}
			if (i == different) {
				seen[different++] = last;
			}
		}
		if (sound) {
			fwrite(msx.samples, 1, bytes, sound);
		}
		if (shots > 0 && argc > 4 && (frame + 1) % shots == 0) {
			char path[4096];
			snprintf(path, sizeof(path), "%s.%d", argv[4], frame + 1);
			writePicture(&msx, path);
		}
	}
	if (printed) {
		fclose(printed);
	}
	if (getenv("HOOKS")) {
		printf("hooks");
		for (unsigned i = 0; i < 115; i++) {
			if (hooks[i]) {
				printf(" %04X:%02X", 0xFD9A + i * 5, hooks[i]);
			}
		}
		printf("\n");
	}
	if (getenv("STILLS")) {
		printf("stills");
		for (int n = 0; n < stills; n++) {
			printf(" %08lx@%d", still[n], stillAt[n]);
		}
		printf("\n");
	}
	if (getenv("TEXT")) {
		// (the width, and where NAMBAS says the letters are)
		int const names = msxPeek(&msx, 0xF922) | msxPeek(&msx, 0xF923) << 8, mode = msxPeek(&msx, 0xFCAF);
		int const across = mode == 1 ? 32 : msxPeek(&msx, 0xF3B0) > 40 ? 80 : 40;
		const uint8_t* const video = msx.msx2 ? msx.m2.vdp.vram : msx.m.vdp.vram;
		for (int y = 0; mode < 2 && y < 24; y++) {
			for (int x = 0; x < across; x++) {
				int const c = video[names + y * across + x];
				putchar(c >= 32 && c < 127 ? c : '~');
			}
			putchar('\n');
		}
	}
	const struct Cart* const c = &msx.cart[0];
	printf("%08x %s%s start=%u size=%uK last=%08lx all=%08lx sound=%08lx moving=%d colours=%d best=%d@%d pc=%04x\n", c->crc, cartTypeName(c->type),
		c->known ? "" : "?", c->start, c->fileSize >> 10, last, pictures, sounds, different, countColours(), best, bestAt, msx.m.cpu.pc);
	if (answering) {
		tellAnswers();
	}
	if (msx.cart[0].type == CART_SOUND) {
		size_t filled = 0;
		for (size_t i = 0; i < sizeof(msx.soundRam); i++) {
			filled += msx.soundRam[i] != 0;
		}
		printf("  sound cartridge: %u bytes set, heard in %d frames, mode %02x banks %02x %02x %02x %02x\n", (unsigned) filled, heard, msx.m.cart[0].flags, msx.m.cart[0].bank[0],
			msx.m.cart[0].bank[1], msx.m.cart[0].bank[2], msx.m.cart[0].bank[3]);
	}
	if (getenv("MEMORY")) {
		// The registers, the slots, and what each processor's memory reads now, then all of the RAM (and an MSX's video RAM)
		FILE* const f = fopen(getenv("MEMORY"), "wb");
		const struct Z80* const c = msx.turbo && msx.t.fast ? &msx.t.cpu : &msx.m.cpu;
		printf("  pc %04x sp %04x af %02x bc %04x de %04x hl %04x ix %04x iy %04x iff %d halt %d, slots %02x %02x %02x segments %02x %02x %02x %02x%s\n", c->pc, c->sp,
			c->af.byte.hi, c->bc.word, c->de.word, c->hl.word, c->ix.word, c->iy.word, c->iff1, c->halt, msx.m.portA, msx.t.subslots, msx.m2.subslots,
			msx.m2.segment[0], msx.m2.segment[1], msx.m2.segment[2], msx.m2.segment[3], msx.t.fast ? ", R800" : "");
		for (int a = 0; f && a < 65536; a++) {
			fputc(msxPeek(&msx, (uint16_t) a), f);
		}
		if (f) {
			fwrite(msx.turbo ? msx.t.ram : msx.msx2 ? msx.m2.ram : msx.m.ram, 1, msx.turbo ? TURBO_RAM : msx.msx2 ? MSX2_RAM : 65536, f);
			if (!msx.msx2) {
				const struct Tms9918* const v = &msx.m.vdp;
				printf("  vdp mode %d shown %d names %02x colours %02x patterns %02x sprites %02x %02x interrupts %d, waiting %d line %d\n", v->io.videoMode, v->dac.io.displayEnable,
					v->background.io.nameTableAddress, v->background.io.colorTableAddress, v->background.io.patternTableAddress, v->sprite.io.attributeTableAddress,
					v->sprite.io.patternTableAddress, v->irqFrame.enable, v->irqFrame.pending, v->io.vcounter);
				fwrite(v->vram, 1, sizeof(v->vram), f);
			}
			fclose(f);
		}
	}
	if (getenv("DUMP") && msx.msx2) {
		// Where it's got to: the registers, the slots, the VDP and what the stack holds; then the next PCs
		const struct V9938* const v = &msx.m2.vdp;
		const struct Z80* const z = &msx.m.cpu;
		uint16_t const sp = z->sp;
		printf("  af=%04x bc=%04x de=%04x hl=%04x sp=%04x iff=%d halt=%d A8=%02x sub=%02x seg=%d,%d,%d,%d irq=%d frame=%d line=%d banks=%02x,%02x,%02x,%02x\n",
			z->af.word, z->bc.word, z->de.word, z->hl.word, sp, z->iff1, z->halt, msx.m.portA, msx.m2.subslots, msx.m2.segment[0],
			msx.m2.segment[1], msx.m2.segment[2], msx.m2.segment[3], msx.m.irq, v->frameFlag, v->lineFlag, msx.m.cart[0].bank[0],
			msx.m.cart[0].bank[1], msx.m.cart[0].bank[2], msx.m.cart[0].bank[3]);
		printf("  vdp");
		for (int i = 0; i < 24; i++) {
			printf(" %02x", v->reg[i]);
		}
		printf(" y=%d command=%02x running=%d\n  stack", v->y, v->command.code, v->command.running);
		for (int i = 0; i < (getenv("DUMP")[0] == '1' ? 16 : 64); i++) {
			printf(" %04x", msxPeek(&msx, (uint16_t) (sp + i * 2)) | msxPeek(&msx, (uint16_t) (sp + i * 2 + 1)) << 8);
		}
		printf("\n  code");
		for (int i = 0; i < 24; i++) {
			printf(" %02x", msxPeek(&msx, (uint16_t) (z->pc + i)));
		}
		printf("\n");
	}
	if (argc > 4) {
		writePicture(&msx, argv[4]);
	}
	if (sound) {
		fclose(sound);
	}
	if (input) {
		fclose(input);
	}
	if (msx.cart[1].type == CART_FMPAC) {
		int bytes = 0;
		for (int i = 0; i < 0x2000; i++) {
			bytes += msx.m.cart[1].sram[i] != 0;
		}
		printf("  FM-PAC: %d bytes kept, its chip %s\n", bytes, msx.f.used ? "used" : "not used");
	}
	if (msx.tape) {
		unsigned const line = msxPeek(&msx, 0xF41C) | (unsigned) msxPeek(&msx, 0xF41D) << 8;
		printf("  %s, last error %u in %u\n", line == 0xFFFF && !msx.m.cpu.iff1 == 0 ? "at BASIC's prompt or in machine code" : "a BASIC program runs, or none", msxPeek(&msx, 0xF414), msxPeek(&msx, 0xF6B3) | (unsigned) msxPeek(&msx, 0xF6B4) << 8);
		printf("  tape: block %u of %u, byte %u of %u, %s, %d frames of it%s\n", msx.c.at.block, msx.tape->count, msx.c.at.byte,
			msx.c.at.block < msx.tape->count ? msx.tape->blocks[msx.c.at.block].size : 0, msx.m.portC & 0x10 ? "stopped" : "turning", tapeFrames, msx.c.waited > 20 ? "" : ", never started");
	}
	if (msx.audio) {
		int sample = 0;
		for (int i = 0; i < MSX_AUDIO_RAM; i++) {
			sample += msx.a.memory[i] != 0;
		}
		printf("  MSX-AUDIO %s, %d bytes of samples, status %02x flags %02x mode %02x\n", msx.a.used ? "used" : "not used", sample, msx.a.chip.status, msx.a.chip.regs[4], msx.a.chip.regs[7]);
	}
	if (disk) {
		printf("  disk: head at %d, %s\n", msx.d.fdc.cylinder[0], arqDiskChanged(disk) ? "written to" : "not written to");
		if (getenv("DISKOUT")) {
			sectorsOut(disk, getenv("DISKOUT"));
		}
		arqDiskClose(disk);
	}
	free(changes);
	free(state);
	msxUnload(&msx);
	return 0;
}
