; arqMSX's open BIOS: Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Waits as long as a real one takes more: A is the screen, or 9 or 10 for CLRSPR
pace:
	ld hl,paces
	ld c,a
	ld b,0
	add hl,bc
	ld b,(hl)
	if MSX2=0
	inc b
	dec b
	ret z
	endif
pace1:	cp (hl)
	dec c
	jr nz,pace1
	djnz pace1
	ret
	if MSX2
paces:	db 234,228,22,27,14,28,31,25,22,7,6
	else
paces:	db 129,132,0,2,0,0,0,0,0,3
	endif

	low

; The tables in use, from those at HL
usetabs:
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld (NAMBAS),de
	inc hl
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld (CGPBAS),de
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld (ATRBAS),de
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld (PATBAS),de
	ret

	if MSX2
; Screens 0 to 7 have 16 colors
fourbits:
	push af
	ld hl,FORCLR
	ld a,0Fh
	and (hl)
	ld (hl),a
	inc hl			; BAKCLR
	ld a,0Fh
	and (hl)
	ld (hl),a
	pop af
	ret
	endif
