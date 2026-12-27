; arqMSX's open BIOS: CALLF. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Its own file for dosslots.asm: every call of MSX-DOS goes through it, so there it's higher up
callf:
	ex (sp),hl
	push af
	push de
	ld a,(hl)
	push af
	pop iy
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	push de
	pop ix
	pop de
	pop af
	ex (sp),hl
	jp calslt
	part
