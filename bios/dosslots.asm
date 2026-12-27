; arqMSX's open BIOS: what MSX-DOS has in page 0 instead of the main ROM: its slot routines, and the interrupt, which goes
; there. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; It's at RES, which depends on how many drives there are, so build.sh makes it for both
	include "work.asm"
INRAM	equ 1
	include "diskwork.asm"
lowrd	equ 3Bh			; (dosub in diskboot.asm)
lowwr	equ 46h
	org RES
; The interrupt is what's first: there are programs that have their stack below where 38h jumps to
dosint:	push af
	push hl
	push de
	ld hl,0
	add hl,sp
	ld a,h
	cp 0C0h
	jr nc,di1
	ld sp,RES		; (page 0 is about to go, and a hook may put its ROM in page 1 or 2)
di1:	push hl
	in a,(SLTSEL)
	push af
	and 0FCh
	ld h,a
	ld a,(EXPTBL)
	and 3
	or h
	out (SLTSEL),a
	call 38h
	di
	pop af
	out (SLTSEL),a
	pop hl
	ld sp,hl
	pop de
	pop hl
	pop af
	ei
	ret
	include "slots.asm"
; What slotsub.asm is for the ROMs. The register is that of the slot that's in page 3: when it's the same one, nothing has
; to go, and page 0, which has the rest of this, may be what changes
subrd:	ld b,a
	xor d
	and 0C0h
	ld a,b
	jp nz,lowrd
	ld a,(0FFFFh)
	cpl
	ld b,a
	ret
subwr:	ld a,h
	xor d
	and 0C0h
	jp nz,lowwr
	ld a,l
	ld (0FFFFh),a
	ret
	ds RES+DOSLEN-$
; Where page 0 jumps to
	db 0Ch
	dw rdslt
	db 14h
	dw wrslt
	db 1Ch
	dw calslt
	db 24h
	dw enaslt
	db 30h
	dw callf
	db 38h
	dw dosint
	db 0
