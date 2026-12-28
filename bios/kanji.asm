; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; KNJPRT: the kanji BC, by its JIS code, where the graphics cursor is, in the colour ATRBYT and with the operation LOGOPR. A is
; 0 for all of it, 1 for its even lines and 2 for its odd ones. BC, DE and HL stay
knjprt:
	push hl
	push de
	push bc
	call kj0
	pop bc
	pop de
	pop hl
	ret
kj0:	cp 3			; (carry back when it can't be)
	ccf
	ret c
	push af
	ld a,(SCRMOD)
	cp 5
	jp c,kj8
	ld a,b
	sub 20h
	jp c,kj9
	cp 30h			; (the second set isn't an MSX2's)
	jp nc,kj9
	ld b,0
	cp 10h			; where it is in the ROM: 96 a row, and the kanji's own rows start at 1024
	jr c,kj1
	sub 10h
	ld b,4
kj1:	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	ld d,h
	ld e,l
	add hl,hl
	add hl,de
	ld a,c
	sub 20h
	jp c,kj9
	ld e,a
	ld d,b
	add hl,de
	ld a,l
	and 3Fh
	out (KANJIL),a
	add hl,hl
	add hl,hl
	ld a,h
	and 3Fh
	out (KANJIH),a
	pop af
	ld hl,-32
	add hl,sp
	ld sp,hl
	ld bc,2000h+KANJIH	; its 8 by 8 parts: two above, two below
	push hl
	inir
	pop hl
	or a
	jr nz,kj3
	ld de,0			; where the part goes: D to the right, E down
kj2:	ld bc,8
	call kjcopy
	call kjpart
	ld a,d
	xor 8
	ld d,a
	jr nz,kj2
	ld a,e
	xor 8
	ld e,a
	jr nz,kj2
	jr kj5
kj3:	dec a
	ld e,a
	ld d,0
	add hl,de
	ld e,d
kj4:	push hl			; every other line of an upper part and the one below it
	push de
	ld de,PATWRK
	call kjhalf
	ld bc,8
	add hl,bc
	call kjhalf
	pop de
	pop hl
	call kjpart
	ld bc,8
	add hl,bc
	ld a,d
	xor 8
	ld d,a
	jr nz,kj4
kj5:	ld hl,32
	add hl,sp
	ld sp,hl
	ld hl,(GRPACX)
	ld de,16
	add hl,de
	ld (GRPACX),hl
kj7:	or a
	ret
kj8:	pop bc			; (the carry stays)
	ret
kj9:	pop af
	jr kj7
kjcopy:	push de
	ld de,PATWRK
	ldir
	pop de
	ret
kjhalf:	ld b,4
kh1:	ld a,(hl)
	ld (de),a
	inc hl
	inc hl
	inc de
	djnz kh1
	ret
kjpart:	ld a,(GRPACX+1)		; (none of it when its left edge is outside)
	rlca
	ret c
	push hl
	push de
	ld c,d
	ld b,0
	ld hl,(GRPACX)
	add hl,bc
	ld b,h
	ld c,l
	ld d,0
	ld hl,(GRPACY)
	add hl,de
	ex de,hl
	call scalbig
	jr nc,kp1
	call mapbig
	ld hl,(FORCLR)		; (quickly takes the letters' colour)
	push hl
	ld a,(ATRBYT)
	ld (FORCLR),a
	call quickly
	pop hl
	ld (FORCLR),hl
kp1:	pop de
	pop hl
	ret
KANJIL	equ 0D8h
KANJIH	equ 0D9h
