; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; This is where the first one has it too: a game has half of the call to it as its own for a moment, and an interrupt then
; goes to 008Fh, which does no harm, for the 00h
; Every frame: the motor stops when it's had nothing to do for four seconds. A disk can't have been changed within two
tick:	push af
	ld hl,FRESH
	ld a,(hl)
	or a
	jr z,tk1
	dec (hl)
tk1:	inc hl
	ld a,(hl)
	or a
	jr z,tk2
	dec (hl)
tk2:	ld hl,MOTOR
	ld a,(hl)
	or a
	jr z,tk3
	dec (hl)
	call z,motoroff
tk3:	pop af
	jp OLDTIM
