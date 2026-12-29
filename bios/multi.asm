; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Screen 3. (Apart from video.asm, as it wouldn't fit before the main ROM's next fixed address)
MLTSUB	equ MSX2*(1-INSUB)
	if MLTSUB
inimlt:	push ix
	ld ix,0E1h
	jp subrom
	else
inimlt:
	call disscr
	ld a,3
	ld (SCRMOD),a
	if MSX2
	call setmlt
	endif
	if MSX2
	ld hl,MLTNAM
	call usetabs
	else
	ld hl,MLTNAM+6
	call usespr
	endif
	ld hl,(MLTNAM)
	call setwrt
	ld de,0600h		; six times four rows of the same 32 names
im1:	ld c,4
im2:	ld a,e
	ld b,32
im3:	out (VDPDAT),a
	inc a
	nop
	djnz im3
	dec c
	jr nz,im2
	ld e,a
	dec d
	jr nz,im1
	call clsmlt
	call hidespr
	call chgclr
	call setmlt
	jp shown
	endif
	if MSX2
	part
setmlt:
	ld de,0008h
	call setmode
	ld hl,MLTNAM
	ld de,tabshift
	ld c,2
	call onetab
	inc hl			; (the colours' stays)
	inc hl
	inc c
	inc de
	jp st1
	endif
