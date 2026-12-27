; arqMSX's open BIOS: the part of slots.asm that's another for MSX-DOS (diskboot.asm)
; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

; The secondary slot register of the slot that has page 3 with A in the slot register becomes B, and L with H in it. This
; can't be in page 3
subrd:	out (SLTSEL),a
	ld a,(0FFFFh)
	cpl
	ld b,a
	ld a,d
	out (SLTSEL),a
	ret
	part
subwr:	ld a,h
	out (SLTSEL),a
	ld a,l
	ld (0FFFFh),a
	ld a,d
	out (SLTSEL),a
	ret
