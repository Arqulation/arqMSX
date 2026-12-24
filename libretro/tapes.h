/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#ifndef ARQMSX_TAPES_H
#define ARQMSX_TAPES_H

// A game's cassettes: the image it's given, or every one of an .m3u playlist's or an archive's, a side each; the
// frontend's disk control to change them; and which is in, for the save states.

#include "libretro.h"
#include "tape.h"

enum { TAPES_MOST = 40 };

// Opens the game's tapes, puts the first in with insert (which starts it over) and offers disk control when there are
// more. False when it's not on tape.
bool tapesOpen(retro_environment_t environment, const struct retro_game_info* game, void (*insert)(struct ArqTape* tape));
void tapesClose(void);
unsigned tapesCount(void);
// The first one's image's CRC-32, 0 without one
uint32_t tapesCrc(void);

// A byte of a save state: the tape that's in. Load it before the machine's part, which has a place on it.
uint8_t tapesSave(void);
bool tapesLoad(uint8_t in);

#endif
