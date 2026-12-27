/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#ifndef ARQMSX_MSX_H
#define ARQMSX_MSX_H

#include "ay8910.h"
#include "cart.h"
#include "opl.h"
#include "ymf278b.h"
#include "opll.h"
#include "opm.h"
#include "r800.h"
#include "rp5c01.h"
#include "tape.h"
#include "tms9918.h"
#include "upd765.h"
#include "v9938.h"
#include "v9990.h"
#include "wd179x.h"
#include "z80.h"
#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// The MSX: a Z80 at 3.58 MHz with one wait on every opcode fetch, a TMS9918A or TMS9929A with 16 KB of its
// own, an AY-3-8910 that also reads the joysticks, an 8255 for the slots, the keyboard and the key click,
// and four slots of 64 KB to put in each quarter of the Z80's memory. After ASCII's MSX Technical Data
// Book.
//
// Time is counted in clocks of the VDP's 10.738635 MHz crystal: the Z80 runs at a third of it, the PSG's
// steps take 48 (8 of its own clocks, at a sixth), and a line 684.
//
// The MSX2 has a V9938 with 128 KB of its own in the TMS9918's place (which counts twice as fast), slot 3
// expanded into four, a mapper that puts any 16 KB of its RAM in any quarter, a second BIOS and a clock.
enum { MSX_CPU = 3, MSX_PSG_STEP = 48, MSX_LINE = 684 };
#define MSX_CRYSTAL (315000000.0 / 88.0 * 3.0)
// The PSG's steps in a sample, 44,744 samples a second
enum { MSX_SAMPLE_STEPS = 5 };
// The picture: a line's 284 dots, and the 192 lines with 24 of border above and below
enum { MSX_WIDTH = TMS9918_DOTS, MSX_BORDER = 24, MSX_HEIGHT = 192 + 2 * MSX_BORDER };
// The MSX2's: the same lines (212 of them the display's, or 192), and dots half as wide
enum { MSX2_WIDTH = V9938_DOTS };
enum { MSX_SOUND_MAX = MSX_LINE * TMS9918_LINES_PAL / (MSX_PSG_STEP * MSX_SAMPLE_STEPS) + 8 };

// A joystick's lines, as they're given to the machine; held is 1
enum { MSX_UP = 0x01, MSX_DOWN = 0x02, MSX_LEFT = 0x04, MSX_RIGHT = 0x08, MSX_TRIGGER_A = 0x10, MSX_TRIGGER_B = 0x20 };
enum MsxDevice { MSX_JOYSTICK, MSX_MOUSE, MSX_DIAL, MSX_GUNSTICK, MSX_LASER };
enum { MSX_DIAL_LEAST = 110, MSX_DIAL_MOST = 380 };  // how far the dial turns

// The keyboard's matrix: a key is its row times 8 and its bit (the international layout's legends)
enum MsxKey {
	MSX_KEY_0, MSX_KEY_1, MSX_KEY_2, MSX_KEY_3, MSX_KEY_4, MSX_KEY_5, MSX_KEY_6, MSX_KEY_7,
	MSX_KEY_8, MSX_KEY_9, MSX_KEY_MINUS, MSX_KEY_EQUALS, MSX_KEY_BACKSLASH, MSX_KEY_LEFT_BRACKET, MSX_KEY_RIGHT_BRACKET, MSX_KEY_SEMICOLON,
	MSX_KEY_QUOTE, MSX_KEY_BACKQUOTE, MSX_KEY_COMMA, MSX_KEY_PERIOD, MSX_KEY_SLASH, MSX_KEY_DEAD, MSX_KEY_A, MSX_KEY_B,
	MSX_KEY_C, MSX_KEY_D, MSX_KEY_E, MSX_KEY_F, MSX_KEY_G, MSX_KEY_H, MSX_KEY_I, MSX_KEY_J,
	MSX_KEY_K, MSX_KEY_L, MSX_KEY_M, MSX_KEY_N, MSX_KEY_O, MSX_KEY_P, MSX_KEY_Q, MSX_KEY_R,
	MSX_KEY_S, MSX_KEY_T, MSX_KEY_U, MSX_KEY_V, MSX_KEY_W, MSX_KEY_X, MSX_KEY_Y, MSX_KEY_Z,
	MSX_KEY_SHIFT, MSX_KEY_CTRL, MSX_KEY_GRAPH, MSX_KEY_CAPS, MSX_KEY_CODE, MSX_KEY_F1, MSX_KEY_F2, MSX_KEY_F3,
	MSX_KEY_F4, MSX_KEY_F5, MSX_KEY_ESC, MSX_KEY_TAB, MSX_KEY_STOP, MSX_KEY_BACKSPACE, MSX_KEY_SELECT, MSX_KEY_RETURN,
	MSX_KEY_SPACE, MSX_KEY_HOME, MSX_KEY_INSERT, MSX_KEY_DELETE, MSX_KEY_LEFT, MSX_KEY_UP, MSX_KEY_DOWN, MSX_KEY_RIGHT,
	MSX_KEY_PAD_MULTIPLY, MSX_KEY_PAD_PLUS, MSX_KEY_PAD_DIVIDE, MSX_KEY_PAD_0, MSX_KEY_PAD_1, MSX_KEY_PAD_2, MSX_KEY_PAD_3, MSX_KEY_PAD_4,
	MSX_KEY_PAD_5, MSX_KEY_PAD_6, MSX_KEY_PAD_7, MSX_KEY_PAD_8, MSX_KEY_PAD_9, MSX_KEY_PAD_MINUS, MSX_KEY_PAD_COMMA, MSX_KEY_PAD_PERIOD,
	MSX_KEYS,
};
enum { MSX_KEY_ROWS = MSX_KEYS / 8 };

// What the sound switches leave out
enum { MSX_MUTE_A = 1, MSX_MUTE_B = 2, MSX_MUTE_C = 4, MSX_MUTE_CLICK = 8, MSX_MUTE_CART = 16, MSX_MUTE_MUSIC = 32, MSX_MUTE_PCM = 64, MSX_MUTE_AUDIO = 128,
	MSX_MUTE_MOON = 256 };

// What's saved: everything but the ROMs
// A mouse's or a dial's part of a joystick port. When pin 8 last changed; the moves still to be told, the two being
// told and which half of them; the dial's count as it goes, and the bits left of the last
struct MsxPort {
	int32_t changed;
	int16_t moveX, moveY;
	uint16_t count, shift;
	uint8_t x, y, step, counting;
};

// Where an address's byte is in an MSX's RAM: the last 16 KB first, as an MSX2's BIOS lays its RAM out, so that
// achievements and cheats find a game's variables at the same places on both
#define MSX_RAM_AT(address) ((address) ^ 0xC000)

struct MsxMachine {
	struct Z80 cpu;
	struct Tms9918 vdp;
	struct Tms9918Access vdpAccess;  // (an MSX2 has no use for it)
	struct Ay8910 psg, cartPsg;  // the machine's, and the one on a cartridge
	// The Z80's, the VDP's and the PSG's times in this frame, and the frames since power
	int32_t clock, vdpClock, soundClock;
	uint32_t frame;
	uint8_t irq;
	// The 8255's three ports as last written (A the slots, C the keyboard's row, the lights and the click)
	// and its control word
	uint8_t portA, portC, control;
	// The sample being added up: its sum and the steps in it; and the high-pass filter's last input and output
	int32_t sampleSum, sampleSteps;
	int32_t filterIn, filterOut;
	int32_t sideSum, sideIn, sideOut;  // the same for what the right has more of than the middle, and the left less
	uint8_t ram[0x10000];         // an address is at MSX_RAM_AT
	struct CartState cart[2];
	struct MsxPort port[2];
	uint16_t dial;  // where it's turned to
	uint8_t printed, strobe;  // the printer port's byte and its strobe (0 for low), as last written
};

// And the MSX2's own, saved after it
enum { MSX2_RAM = 0x40000 };  // (as the larger machines had: a few disks need more than 128 KB)
struct Msx2Machine {
	struct V9938 vdp;
	struct Rp5c01 rtc;
	uint8_t subslots, segment[4];  // slot 3's register at FFFF, and the RAM's 16 KB in each quarter
	uint8_t started;                // the MSX2+'s port F4, which its BIOS marks a warm start by
	uint8_t devices;                // port F5, which lets an MSX2+'s own devices answer: bits 0 and 1 the Kanji ROM's halves
	uint32_t kanjiAt[2];            // where each half of that is read next
	uint8_t ram[MSX2_RAM];
};

// And the MSX turbo R's own, Panasonic's FS-A1GT's: the R800 beside the Z80, of which one runs at a time; ASCII's
// S1990 that switches them; its timer; the PCM; 512 KB of RAM in place of the MSX2's; and a TC8566AF for the drive.
enum { TURBO_RAM = 0x80000, TURBO_SRAM = 0x8000 };
enum { MSX_MIDI = 256 };  // (31,250 bits a second is 63 bytes in 1/50 s; more than this many are lost)

struct MsxTurbo {
	struct Z80 cpu;
	struct R800 r800;
	uint8_t fast;            // the R800 is the one running
	uint8_t half;            // the half of a clock it's ahead (its cycles are one and a half)
	uint32_t cycles;         // those it's had, and when the slots' bus and the VDP are ready again
	uint32_t busFree, vdpFree;
	uint8_t index, reg[16];  // the S1990's registers
	uint8_t pause;           // port A7: the lights and whether the Z80 waits as written, and the key's
	uint8_t subslots;        // slot 0's register at FFFF
	uint64_t base, timer;    // the clocks before this frame, and when the timer was cleared
	// The PCM: its control, the level written, the one heard, when that changes to it (0: it has) and the
	// tick the level was written in
	uint8_t pcm, level, heard;
	uint64_t due, written;
	// The drive: the controller, its two control registers, the ROM's bank and the disks changed since asked
	struct Upd765 fdc;
	uint8_t motors, control, diskBank, changed;
	uint16_t bank[8];        // the firmware's 8 KB banks, their ninth bits and what of them can be read
	uint8_t bank9, bankControl;
	// The MIDI's 8254: each counter's mode, which of its bytes are read and written and whether the second is next
	// (bit 0 writing, 1 reading), its count, and when it was last loaded; what a read was latched to
	struct {
		uint8_t mode, bytes, second, low, latched;
		uint16_t latch;
		uint32_t count;      // 1 to 65536, 0 until it's loaded
		uint64_t from;
	} counter[3];
	uint64_t ticked;         // its timer's last tick that was seen to
	uint64_t sent;           // when the last byte given to the 8251 has gone out
	uint8_t serial, serialNext, tick;  // that one's command, whether its mode is next, and the timer's tick, until cleared
	uint8_t sram[TURBO_SRAM];
	uint8_t ram[TURBO_RAM];
};

// How far the drive's head goes
enum { MSX_CYLINDERS = 82, MSX_CTRL_FRAMES = 120 };

// A floppy drive's interface, saved after those when there is one: its WD2793, the clock that has got to (and
// the 945ths of a nanosecond over), and its two registers, the side and the drive with its motor
struct MsxDisk {
	struct Wd179x fdc;
	int32_t clock, rest;
	uint8_t side, control;
	uint16_t busy;  // the nanoseconds until a TC8566AF is ready for the next byte of a command or its result
	uint8_t read;  // frames since the first sector was asked for after power or reset, up to MSX_CTRL_FRAMES
};

// MSX-MUSIC, an MSX2's own or an FM-PAC's in its place, saved before the drive: its YM2413, the clocks until its next sample and the one it's giving.
// It's left still until a program first writes to it
struct MsxMusic {
	struct Opll chip;
	int32_t left, output;
	uint8_t used;
};

// MSX-AUDIO, the same way, saved after that: its Y8950 and the memory that has for its ADPCM
enum { MSX_AUDIO_RAM = 1 << 18 };
struct MsxAudio {
	struct Opl chip;
	int32_t left, output;
	uint8_t used;
	uint8_t memory[MSX_AUDIO_RAM];
};

// Moonsound, the same way, saved after that: its YMF278B, how much of its next sample has gone by (moon.c), and its RAM
enum { MSX_MOON_ROM = 1 << 21, MSX_MOON_RAM = 1 << 20 };
struct MsxMoon {
	struct Ymf278b chip;
	int64_t part;
	int32_t output[2];
	uint8_t used;
	uint8_t ram[MSX_MOON_RAM];
};

// The Graphics9000, saved after that: its V9990, the clock it has got to, and whether a program has used it (gfx.c)
struct MsxGfx {
	struct V9990 chip;
	int32_t clock;
	uint8_t used;
};

// Yamaha's FM unit, saved after that with one in a slot: its OPM, and how many clocks that is ahead of the sound, up to a
// step; its YM2148's vectors, control and the byte it has to send, with the time left of the one before (unit.c)
struct MsxUnit {
	struct Opm chip;
	int16_t output[2];
	int32_t ahead, left;
	uint8_t vector, otherVector, control, data;
	uint8_t full, ready, irq, used;  // (ready: it's the YM2148 that interrupts)
};

// An RS-232C interface, saved after that with one in a slot (serial.c): the frame's start in clocks since power; when the byte
// being sent has gone and the one coming is there (0: none); its 8251, the byte waiting there to be sent and the one that
// has come; its 8253, whose counters are as the turbo R's; and the mask of its interrupt
enum { MSX_SERIAL = 4096 };  // (more than goes either way in a frame)
struct MsxSerial {
	int64_t base, sentAt, comesAt;
	uint8_t moded, sync, mode, command;  // whether its mode is set, and the synchronizing characters still to come
	uint8_t data, full, received, coming, come, overrun, mask, irq;
	struct {
		int64_t from;
		uint32_t count;
		uint16_t latch;
		uint8_t mode, bytes, latched, readHigh, writeHigh, low;
	} counter[3];
};

// The cassette, saved after that: where it is, the clock it has got to and those until its next pulse; what it gives;
// the times it was listened to in this frame and the last; and the frames BASIC has waited for a command
struct MsxTape {
	struct ArqTapeAt at;
	int32_t clock, left;
	uint8_t level, ended, waited;
	uint16_t reads, busy;
};

// The floppy interfaces. Three with a WD2793: Philips's, which Sony and others have too, its registers at 7FF8;
// National's, at 7FB8; and Microsol's, on ports D0 to D4. And two with the turbo R's TC8566AF, struct MsxTurbo's: its
// own, and that of Panasonic's later MSX2s and MSX2+s, at 7FF8, whose states have the controller after the rest
enum MsxDiskKind { MSX_DISK_PHILIPS, MSX_DISK_NATIONAL, MSX_DISK_MICROSOL, MSX_DISK_TURBO, MSX_DISK_PANASONIC };

// What can be in the printer port: a printer, which takes each byte at once, or the Simpl, 8 bits as a sound's level
enum { MSX_NO_PRINTER, MSX_PRINTER, MSX_SIMPL };
enum { MSX_PAPER = 8192 };  // (more than either processor can send in a frame)

// The parts of the sound that can be louder or to a side
enum { MSX_MIX_A, MSX_MIX_B, MSX_MIX_C, MSX_MIX_MUSIC, MSX_MIX_AUDIO, MSX_MIX_CART, MSX_MIX_MOON, MSX_MIX };

struct Msx {
	// First what every access of the processor uses, where ARM reaches it in one instruction
	// What each 8 KB of the Z80's memory reads from and writes to, NULL where it isn't simply memory;
	// made again from the slots and the cartridges' banks whenever they change
	const uint8_t* readFrom[8];
	uint8_t* writeTo[8];
	int32_t runUntil;  // the clock the processor runs to before anything else is looked at
	// The clocks in a cycle of the Z80's: MSX_CPU, less faster while no tape turns, whose loaders count them. With faster
	// 1 it's at 5.37 MHz, as some MSX2+s could be, and with 2 at 10.74
	int32_t z80Clocks;
	uint8_t faster;
	struct MsxMachine m;
	struct Msx2Machine m2;
	struct MsxTurbo t;
	struct MsxMusic f;
	struct MsxAudio a;
	struct MsxTape c;
	struct MsxUnit u;
	struct MsxSerial s;
	struct MsxDisk d;
	// MSX-MUSIC's ROM, in slot 3: an MSX2 has it, with music set
	uint8_t musicRom[0x4000];
	// An MSX2+'s Kanji BASIC, after its sub-ROM in slot 3, if it's given
	uint8_t kanjiBasic[0x8000];
	bool hasKanjiBasic;
	bool music;
	bool audio;  // MSX-AUDIO is there
	bool moon;   // and Moonsound, with its ROM, its owner's, NULL without it
	const uint8_t* moonRom;
	bool gfx;    // and the Graphics9000
	// The tape in the recorder, its owner's (msxSetTape). Its bytes are to come at once, and it's to be started at BASIC
	struct ArqTape* tape;
	bool tooFast;  // a byte written to or read from an MSX's video chip too soon after another goes wrong, as it does in one
	bool allSprites;  // a line's sprites past the 4 or 8 the video chip shows are drawn too
	bool fastTape, startTape;
	uint16_t tapeOn, tapeIn;  // the BIOS's routines for a header tone and a byte
	uint8_t soundRam[CART_SOUND_RAM];  // the sound cartridge's, saved with it there
	// The interface's ROM, in slot 3 on an MSX2 and slot 2 on an MSX; and the disks in its drives,
	// which are whoever put them there's
	uint8_t diskRom[0x4000];
	bool disk;
	enum MsxDiskKind diskKind;
	struct Wd179xDrives drives;
	struct Upd765Drives turboDrives;  // the TC8566AF's
	// Ctrl is held down from power on until this many frames after the first sector is read, 0 for not at all: the
	// disk system then keeps no memory for a second drive. Some games need that (msxWantsCtrl) and others stop
	// without the second drive.
	uint8_t holdCtrl;
	uint8_t bios[0xC000], subBios[0x4000];
	bool cbios;       // its BIOS is C-BIOS: there's no BASIC
	bool open;        // or it's our own
	bool ramInSlot2;  // an MSX's RAM is there, as some makers had it, and not in slot 3 (with no cartridge in 2; a drive is in 3 then)
	uint8_t ramPart;  // which part of slot 3 an MSX2's RAM is in: 0, or 2 as in Philips's, or 3 as in a few
	bool msx2, plus;  // an MSX2 or later, and the MSX2+ among them, with a V9958
	bool turbo;       // and the turbo R among those
	uint8_t* firmware;  // its ROMs, as its 4 MB have them, or the first 512 KB of that
	size_t firmwareSize;
	const uint8_t* kanji;  // the Kanji ROM, 128 or 256 KB, its owner's; NULL without one
	size_t kanjiSize;
	// 50 Hz: which VDP an MSX has; and for an MSX2 what its BIOS sets, and then what the VDP is set to
	bool pal;
	int date[7];  // the MSX2's clock at power on: the year, month, day, weekday, hour, minute and second
	struct Cart cart[2];
	// What's in each joystick port. The mouse's and the dial's buttons are joystick's triggers; msxMouse and msxDial
	// move them
	uint8_t device[2];
	// Where the two light guns point, in the picture's dots and lines (an MSX's), gunX -1 off it. The trigger is
	// joystick's A. The Gunstick is in both ports, as games differ in which they look at
	int16_t gunX, gunY;
	uint8_t joystick[2];
	uint8_t keys[MSX_KEY_ROWS];  // held is 1
	bool arabic;                 // cart[1] is an Arabic MSX's ROM, and is in slot 1 with the game in slot 2
	// What the last frame sent out by MIDI, and when in it, in its clocks, and how many of those it was; not part of a state
	struct { int32_t clock; uint8_t byte; } midi[MSX_MIDI];
	unsigned midiCount;
	int32_t frameClocks;
	// What's in the printer port, and what the last frame printed; that isn't part of a state either
	uint8_t printer;
	uint8_t paper[MSX_PAPER];
	unsigned paperCount;
	// What's to come in by RS-232C and what the last frame sent, and whether there's a carrier; not part of a state
	uint8_t serialIn[MSX_SERIAL], serialOut[MSX_SERIAL];
	unsigned serialInAt, serialInCount, serialOutCount;
	bool serialCarrier;
	bool pauseKey;               // the turbo R's, which isn't among them: each press stops it or lets it go on
	uint16_t muted;
	// How loud each part of the sound is, in 256ths more or less than it is on the computer, and where: -256 the left, 0 the
	// middle, 256 the right. The computers themselves give one sound for both sides
	struct { int16_t gain, side; } mix[MSX_MIX];
	uint8_t bus[8];  // and what the R800 waits for there (turbo.c)
	// The lines drawn (colours 0-15), the last of them for those not shown; and the frame's sound
	uint8_t picture[MSX_WIDTH * (MSX_HEIGHT + 1)];
	uint16_t picture2[MSX2_WIDTH * MSX_HEIGHT];  // the MSX2's, 5 bits each of red, green and blue
	int16_t samples[MSX_SOUND_MAX * 2];
	int soundFrames;
	// Last the big memories that few programs use
	struct MsxMoon o;
	struct MsxGfx g;
	// The Graphics9000's last whole picture, of g.chip's shownWidth by shownHeight, the same way; and the one being drawn
	uint16_t picture9[V9990_WIDTH * V9990_HEIGHT], drawn9[V9990_WIDTH * V9990_HEIGHT];
};

double msxFps(bool pal);
double msxSoundHz(void);
// The colours 0 to 15 as 0xRRGGBB
extern const uint32_t msxColors[16];

// The BIOS, 32 KB, and C-BIOS's logo (16 KB, NULL without it), which it has at 8000
bool msxSetBios(struct Msx*, const uint8_t* bios, size_t size, const uint8_t* logo, size_t logoSize);
// C-BIOS, the free one built in: it runs cartridges but has no BASIC
void msxSetCbios(struct Msx* o);
// Our own, from bios/. Some games look in it for whether the machine is a Japanese one
void msxSetOpenBios(struct Msx* o, bool japanese);
// The same for an MSX2, or an MSX2+ with plus set after, whose sub-ROM is another 16 KB. Each of the four
// makes the machine that kind.
bool msx2SetBios(struct Msx*, const uint8_t* bios, size_t size, const uint8_t* sub, size_t subSize);
void msx2SetCbios(struct Msx* o);
void msx2SetOpenBios(struct Msx* o, bool japanese);
// The MSX turbo R, by its firmware: all 4 MB, or 512 KB with only the machine's own ROMs where that has them (its
// BIOS at 50000, sub-ROM at 70000 and Kanji driver after it, disk system at 60000, MSX-MUSIC at 7C000 and the option
// ROM at 48000). It brings its floppy drive and MSX-MUSIC.
bool msxSetTurbo(struct Msx*, const uint8_t* firmware, size_t size);
// The ROM with an MSX2+'s Kanji BASIC (CALL KANJI), 32 KB; NULL takes it away. False when it isn't one
bool msxSetKanjiBasic(struct Msx*, const uint8_t* rom, size_t size);
// MSX-MUSIC for an MSX2, by its ROM (16 KB), or C-BIOS's own for NULL. music in struct Msx takes it away.
bool msxSetMusicRom(struct Msx*, const uint8_t* rom, size_t size);
// A floppy drive, by its interface's ROM, which says which kind it is. NULL takes it away. An MSX has it in slot 2's place. False when the ROM is another kind's.
bool msxSetDiskRom(struct Msx*, const uint8_t* rom, size_t size);
// Our own, which has no BASIC in it either
bool msxSetOpenDiskRom(struct Msx*);
// The disk in the drive, NULL for none: from then on the machine reads and writes it. The caller keeps what's
// written in its states (arqDiskChangesSave), and puts it back before msxLoadState.
void msxSetDisk(struct Msx*, struct ArqDisk* disk, bool protect);
// A cassette, at its start, NULL for none. The turbo R has nowhere for one.
void msxSetTape(struct Msx*, struct ArqTape* tape);
// Whether a program is listening to it, for a frontend that would run faster then
bool msxTapeRuns(const struct Msx*);
// Whether a game is one to start with Ctrl held, by its first disk's arqDiskCrc
bool msxWantsCtrl(uint32_t crc);
// Or one that needs a turbo R
bool msxWantsArabic(uint32_t crc);  // (a cartridge's)
bool msxWantsTurbo(uint32_t crc);
// Or an MSX2+
bool msxWantsPlus(uint32_t crc);
// Or Panasonic's floppy interface
bool msxWantsPanasonic(uint32_t crc);
// Or Microsol's
bool msxWantsMicrosol(uint32_t crc);
// Or an international BIOS, though its name says Japan
bool msxWantsJapanese(uint32_t crc);  // (a cartridge's)
bool msxWantsInternational(uint32_t crc);
// Or Konami's sound cartridge
bool msxWantsSoundCart(uint32_t crc);
// Or MSX-AUDIO: its first disk's, or its cartridge's
bool msxWantsAudio(uint32_t crc);
bool msxWantsMoon(uint32_t crc);  // Moonsound
bool msxWantsGfx(uint32_t crc);  // the Graphics9000
// Whether a tape's program, a disk's or a cartridge looks for the RAM in slot 2 (ramInSlot2), by the image's CRC-32
bool msxWantsSlot2(uint32_t crc);
// Whether one wants more than 64 KB, which an MSX2 has
bool msxTapeWantsMsx2(uint32_t crc);
// An RS-232C interface is in a slot (a cartridge inserted as CART_SERIAL); and whether its program is ready to talk (DTR)
bool msxHasSerial(const struct Msx*);
bool msxSerialReady(const struct Msx*);
// Whether an MSX cartridge's RetroAchievements set was made on an MSX2 and looks for its BIOS's variables; the game
// itself runs on either
bool msxCartSetWantsMsx2(uint32_t crc);

// Writes to the RAM at an address, for a cheat: an MSX2's in one of its 16 KB, or in what's in the address's quarter (-1)
void msxPoke(struct Msx* o, int segment, uint16_t address, uint8_t v);

// The part of slot 3 that a disk's program looks for an MSX2's RAM in (ramPart), by its CRC-32, and whether it
// needs an MSX instead
int msxRamPartFor(uint32_t crc);
bool msxDiskWantsMsx(uint32_t crc);
// What a game needs of the pad that others don't, by the same CRC-32s
struct MsxPad {
	uint32_t crc;
	int8_t start;  // the key it waits for to begin or to take the joystick, -1 for none
	bool letters;  // whether it moves with Q, A, O and P and not with the joystick or the cursor keys
	bool second;   // whether the only joystick it takes is the second port's
};
struct MsxPad msxPadFor(uint32_t crc);
// And what it needs in joystick port 1, an enum MsxDevice
int msxDeviceFor(uint32_t crc);
// Moves the mouse, right and down
void msxMouse(struct Msx*, int port, int x, int y);
// Turns the dial, to the right
void msxDial(struct Msx*, int by);
// A cartridge in slot 1 or 2 (0 or 1)
bool msxInsert(struct Msx*, int slot, const uint8_t* rom, size_t size, enum CartType type);
// Whether an FM-PAC is in a slot: it's MSX-MUSIC for any of the machines, and an MSX2's own is then taken away. It's
// put in with msxInsert (CART_FMPAC).
bool msxHasFmPac(const struct Msx*);
// Whether Yamaha's FM unit is, put in the same way (CART_UNIT), and the programs that need it
bool msxHasUnit(const struct Msx*);
bool msxWantsUnit(uint32_t crc);
// Konami's sound cartridge in slot 1 or 2 (0 or 1), in place of what's there, or in neither (-1): some games on
// disk play on its SCC-I. An MSX's floppy drive keeps slot 2.
void msxSoundCart(struct Msx*, int slot);
void msxUnload(struct Msx*);  // (the cartridges, and the turbo R's firmware)
void msxPower(struct Msx*);
void msxReset(struct Msx*);
void msxRunFrame(struct Msx*);
// What the Z80 would read, where it's simply memory (FF elsewhere)
uint8_t msxPeek(const struct Msx*, uint16_t address);
size_t msxStateSize(const struct Msx*);
void msxSaveState(const struct Msx*, uint8_t* out);
bool msxLoadState(struct Msx*, const uint8_t* in, size_t size);

#endif
