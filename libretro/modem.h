/* Copyright (c) 2026 Magnominus
 *
 * SPDX-License-Identifier: GPL-2.0-or-later */
#ifndef ARQMSX_MODEM_H
#define ARQMSX_MODEM_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

// A modem with Hayes's commands on a serial port, whose telephone line is the network: ATD and a host's name, with
// :port when it isn't Telnet's 23, calls it. Nothing can call in.

// A byte from the computer
void modemSend(uint8_t byte);
// What the modem has for it, up to room bytes
size_t modemReceive(uint8_t* to, size_t room);
// Once a frame, of so many a second: whether the computer is ready (DTR), which hangs up when it no longer is
void modemFrame(double fps, bool ready);
bool modemCarrier(void);
// Hangs up and forgets its settings
void modemReset(void);

#endif
