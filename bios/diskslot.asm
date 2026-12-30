; arqMSX's open BIOS: the slot of page 1 for the disks' code in memory. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; It's among MSX-DOS's hooks at first, and with MSX-DOS's slot routines once that's there: programs use the hooks then
; Slot A in page 1. MSX-DOS's slot routines may be gone: there are programs that fill the memory they're in. So it's done
; here when it can be, which it can when the slot isn't expanded, or it's in the same primary one as the memory
rslot:	push bc
	push hl
	ld b,a
	ld a,i
	push af
	di
	in a,(SLTSEL)
	ld c,a
	rlca
	rlca
	xor b
	and 3
	ld l,a
	ld a,b
	add a,a
	jr nc,rsl2
	inc l
	dec l
	jr nz,rsl4
	ld a,b
	and 0Ch
	ld l,a
	ld a,(0FFFFh)
; (the rest is in diskslo2.asm: among the hooks, one that programs use is between them)
