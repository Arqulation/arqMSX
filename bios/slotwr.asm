; arqMSX's open BIOS: writing in another slot, and CALLF. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; They're on their own for dosslots.asm, which has them below the rest
wrslt:
	di
	push de
	call slbits
	bit 7,b
	jr nz,wrsub
	call newreg
	pop bc
	ld e,c
	jr wrpri
wrpri:
	ld b,a
	ld a,h
	cp 40h
	ld a,b
	jp c,WRPRIM
	out (SLTSEL),a
	ld (hl),e
	ld a,d
	out (SLTSEL),a
	ret
	part
wrsub:
	push hl
	call subset
	ex (sp),hl
	call newreg
	pop bc
	ex (sp),hl
	ld e,l
	ex (sp),hl
	push bc
	call wrpri
	ex (sp),hl
	call subput
	pop hl
	pop de
	ret
	part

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

