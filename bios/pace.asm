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
