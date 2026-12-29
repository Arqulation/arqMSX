/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#ifndef ARQMSX_MACHINE_H
#define ARQMSX_MACHINE_H

#include "msx.h"

// What msx.c and turbo.c have of each other

uint8_t msxReadSlow(struct Msx*, uint16_t address);
void msxWriteSlow(struct Msx*, uint16_t address, uint8_t v);
uint8_t msxPortRead(struct Msx*, uint8_t port);
void msxPortWrite(struct Msx*, uint8_t port, uint8_t v);
void msxMapMemory(struct Msx*);
void msxSoundTo(struct Msx*, int32_t clock);

static inline uint8_t msxBusRead(struct Msx* o, uint16_t address) {
	const uint8_t* const from = o->readFrom[address >> 13];
	return __builtin_expect(from != NULL && address != 0xFFFF, 1) ? from[address & 0x1FFF] : msxReadSlow(o, address);
}

static inline void msxBusWrite(struct Msx* o, uint16_t address, uint8_t v) {
	uint8_t* const to = o->writeTo[address >> 13];
	if (__builtin_expect(to != NULL && (uint16_t) (address + 1) > 1, 1)) {
		to[address & 0x1FFF] = v;
	} else {
		msxWriteSlow(o, address, v);
	}
}

// What the processors do on the bus. The debugger (debug/msxdebug.c), and only it, is built with MSX_DEBUG and told
// of each access, and before each instruction
#ifdef MSX_DEBUG
enum { DEBUG_READ, DEBUG_WRITE, DEBUG_IN, DEBUG_OUT };
void debugInstruction(struct Msx*);
void debugAccess(struct Msx*, int what, uint16_t address, uint8_t v);
#else
#define debugInstruction(o) ((void) 0)
#define debugAccess(o, what, address, v) ((void) 0)
#endif

static inline uint8_t cpuRead(struct Msx* o, uint16_t address) {
	uint8_t const v = msxBusRead(o, address);
	debugAccess(o, DEBUG_READ, address, v);
	return v;
}

static inline void cpuWrite(struct Msx* o, uint16_t address, uint8_t v) {
	debugAccess(o, DEBUG_WRITE, address, v);
	msxBusWrite(o, address, v);
}

static inline uint8_t cpuIn(struct Msx* o, uint8_t port) {
	uint8_t const v = msxPortRead(o, port);
	debugAccess(o, DEBUG_IN, port, v);
	return v;
}

static inline void cpuOut(struct Msx* o, uint8_t port, uint8_t v) {
	debugAccess(o, DEBUG_OUT, port, v);
	msxPortWrite(o, port, v);
}

void turboPower(struct Msx*);
void turboReset(struct Msx*);
void turboLoaded(struct Msx*, int32_t frame);
// The R800 until runUntil, or it's switched off
void turboRun(struct Msx*);
bool msxLight(struct Msx* o);
void msxMidiOut(struct Msx* o, int32_t clock, uint8_t byte);
// The MIDI's timer: its next tick as a clock of this frame, for runUntil; those there have been; and its interrupt
int32_t turboTimerDue(const struct Msx*);
void turboTimer(struct Msx*);
static inline bool turboIrq(const struct Msx* o) {
	return o->t.tick && (o->t.serial & 0x02);  // (the 8251's DTR lets it through)
}
// The frame is over, so long
void turboFrame(struct Msx*, int32_t frame);
// At each frame's start; and whether the pause key is holding the Z80.
void turboPauseKey(struct Msx*);
bool turboWaits(const struct Msx*);
// A block of the memory in slot 0 or 3, and what isn't simply memory there: false for slots 1 and 2
void turboMap(struct Msx*, unsigned block);
bool turboRead(struct Msx*, uint16_t address, uint8_t* v);
bool turboWrite(struct Msx*, uint16_t address, uint8_t v);
bool turboIn(struct Msx*, uint8_t port, uint8_t* v);
bool turboOut(struct Msx*, uint8_t port, uint8_t v);
void turboDiskDrives(struct Msx*);
void msxOpenTurbo(uint8_t* bios, uint8_t* disk, uint8_t* sub);
void turboDiskRun(struct Msx*, uint32_t time);
// The same controller at Panasonic's registers (turbo.c), 0 to 3 from 7FF8
uint8_t panasonicDiskRead(struct Msx*, int n);
void panasonicDiskWrite(struct Msx*, int n, uint8_t v);
void panasonicDiskReset(struct Msx*);
void panasonicDiskLoaded(struct Msx*);
// The PCM: when its level next changes, as a clock of this frame (past the frame for not), and that done
int32_t turboPcmDue(const struct Msx*);
void turboPcmTurn(struct Msx*);


// MSX-AUDIO (audio.c): so many clocks of it, what it gave added up over them; when it's to be looked at next for its
// interrupt, as a clock of this frame; and that
void audioPower(struct Msx*);
void audioLoaded(struct Msx*);
int32_t audioRun(struct MsxAudio*, int32_t clocks);
int32_t audioDue(struct Msx*);
uint8_t audioIn(struct Msx*, uint8_t port);
void audioOut(struct Msx*, uint8_t port, uint8_t v);
static inline bool audioIrq(const struct Msx* o) {
	return o->audio && (o->a.chip.status & 0x78);
}

// Moonsound (moon.c), the same way, with its two sides
void moonPower(struct Msx*);
void moonLoaded(struct Msx*);
void moonRun(struct Msx*, int32_t clocks, int32_t areas[2]);
int32_t moonDue(struct Msx*);
uint8_t moonIn(struct Msx*, uint8_t port);
void moonOut(struct Msx*, uint8_t port, uint8_t v);
static inline bool moonIrq(const struct Msx* o) {
	return o->moon && ymf278bIrq(&o->o.chip);
}
// Its ports
static inline bool moonPort(const struct Msx* o, uint8_t port) {
	return o->moon && ((port & 0xFC) == 0xC4 || (port & 0xFE) == 0x7E);
}

// Yamaha's FM unit (unit.c), the same way, its sound from a clock of the frame on, in the PSG's steps. Its registers are in
// memory; and what it answers an interrupt with
void unitPower(struct Msx*);
void unitLoaded(struct Msx*);
void unitRun(struct Msx*, int32_t from, int32_t steps, int32_t areas[2]);
int32_t unitDue(struct Msx*);
bool unitRead(struct Msx*, uint16_t address, uint8_t* v);
void unitWrite(struct Msx*, uint16_t address, uint8_t v);
static inline uint8_t unitVector(const struct Msx* o) {
	return !msxHasUnit(o) ? 0xFF : o->u.ready ? o->u.vector : o->u.otherVector;
}

// The RS-232C interface (serial.c), at ports 80 to 87: when it's to be looked at next, its ports, and the frame over
void serialPower(struct Msx*);
void serialLoaded(struct Msx*);
int32_t serialDue(struct Msx*);
uint8_t serialIn(struct Msx*, uint8_t port);
void serialOut(struct Msx*, uint8_t port, uint8_t v);
void serialFrame(struct Msx*, int32_t frame);

// The Graphics9000 (gfx.c), the same way: up to a clock of this frame, and when it's to be looked at next
void gfxPower(struct Msx*);
void gfxLoaded(struct Msx*, int32_t frame);
enum { GFX_PICTURES = 2 * V9990_WIDTH * V9990_HEIGHT * (int) sizeof(uint16_t) };
void gfxSavePictures(const struct Msx*, uint8_t* out);
void gfxLoadPictures(struct Msx*, const uint8_t* in);
void gfxRunTo(struct Msx*, int32_t clock);
int32_t gfxDue(const struct Msx*);
uint8_t gfxIn(struct Msx*, uint8_t port);
void gfxOut(struct Msx*, uint8_t port, uint8_t v);
static inline bool gfxIrq(const struct Msx* o) {
	return o->gfx && v9990Irq(&o->g.chip);
}
static inline bool gfxPort(const struct Msx* o, uint8_t port) {
	return o->gfx && (port & 0xF0) == 0x60;
}

// The cassette (tape.c), all only with one in: up to a clock of this frame; what it gives the port now; the processor at
// one of the BIOS's two routines; the frame over; and at the start, stopped
void tapeTo(struct Msx*, int32_t clock);
int32_t tapeStop(const struct Msx*);
uint8_t tapeLevel(struct Msx*);
void tapeRoutine(struct Msx*);
void tapeFrame(struct Msx*, int32_t frame);
void tapePower(struct Msx*);
void tapeLoaded(struct Msx*, int32_t frame);
// Whether the command that loads it is still to be typed
enum {
	TAPE_TYPE_AFTER = 20,  // frames BASIC has waited for one
	TAPE_TYPED,            // it has been. MsxTape's waited goes on from here when a program loads another:
	TAPE_NEXT,             // and the frames since the last of it was read
	TAPE_PROMPT = 100      // and those BASIC has waited since
};
static inline bool tapeToStart(const struct Msx* o) {
	return o->startTape && o->c.waited <= TAPE_TYPE_AFTER;
}

// The mouse and the dial in the joystick ports (port.c): port B written, what they give, and the frame over
void portPower(struct Msx*);
void portLoaded(struct Msx*, int32_t frame);
void portFrame(struct Msx*, int32_t frame);
void portWrite(struct Msx*, uint8_t before, uint8_t now);
uint8_t portLines(struct Msx*, int n);

// The interrupts beside the VDP's
static inline bool otherIrq(const struct Msx* o) {
	return (o->turbo && turboIrq(o)) || audioIrq(o) || moonIrq(o) || gfxIrq(o) || o->u.irq || o->s.irq;
}

#endif
