; arqMSX's open BIOS: writing in another slot. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; It's on its own for dosslots.asm, which has it below the rest
wrslt:
	di
	push de
	call slbits
	bit 7,b
	jr nz,wrsub
	call newreg
	pop bc
	ld e,c
	if INRAM			; (the rest of it isn't by its side there)
	jp wrpri
	else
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
	endif
	part
wrsub:
	if MSX2
	if INSUB+INRAM
	else
	call isown
	jr nz,wrsub1
	ld c,b
	res 7,c
	pop de
	jp own
wrsub1:
	endif
	endif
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
