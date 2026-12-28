; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; PAINT on screens 5 to 8 and an MSX2+'s 10 to 12: the sub-ROM looks for where the points change, for BASIC in the main ROM
PBORD	equ PARM1+50		; (as in bscreen.asm)
PCOL	equ PARM1+51
; From where the graphics cursor is, HL gets how many points to the right are like the first, DE at
; most, and NZ when they're free: neither the border's colour nor the paint's. The cursor's behind them
spanbig: push bc
	call is10
	jp nz,xbspan
; Screen 10, whose colours can't be searched for
	ld b,e			; (256 as 0)
	ld c,e
	call at10
	call both10
	in a,(VDPDAT)
	and 0F8h
	cp d
	jr z,sq3
	cp e
	jr z,sq3
	jr sq2
sq1:	in a,(VDPDAT)
	and 0F8h
	cp d
	jr z,sq2b
	cp e
	jr z,sq2b
sq2:	djnz sq1
sq2b:	ld d,1
	jr sq5
sq4:	in a,(VDPDAT)
	and 0F8h
	cp d
	jr z,sq3
	cp e
	jr nz,sq3b
sq3:	djnz sq4
sq3b:	ld d,0
sq5:	ld a,c			; how many there were less how many are left
	sub b
	ld l,a
	ld h,0
	jr nz,sq6
	inc h
sq6:	push hl
	ld bc,(CLOC)
	add hl,bc
	ld (CLOC),hl
	pop hl
	ld a,d
	or a
	pop bc
	ret
; The border and the paint as the bytes they are
both10:	ld a,(PBORD)
	call bits10
	or 8
	ld d,a
	ld a,(PCOL)
	call bits10
	or 8
	ld e,a
	ret
; And HL how many are free to the left of it
spanlbig:
	call is10
	jr z,sl10
	ld b,4
	call xnearest		; (the furthest right of the two)
	ex de,hl
	ld hl,(CLOC)
	or a
	sbc hl,de
	ret
sl10:	push bc
	ld hl,0
sl12:	ld a,d
	or e
	jr z,sl11
	push hl
	ld hl,(CLOC)
	dec hl
	ld (CLOC),hl
	call at10
	call free10
	pop hl
	jr z,sl11
	inc hl
	dec de
	jr sl12
sl11:	pop bc
	ret
at10:	push de
	push bc
	call at10b
	pop bc
	pop de
	ret
at10b:	ld a,(CMASK)
	ld h,a
	ld a,(CLOC)
	ld l,a
	jp setrd
; Z when the next one isn't, and 0
free10:	in a,(VDPDAT)
	bit 3,a
	jr z,fr1
	rrca
	rrca
	rrca
	rrca
	and 0Fh
	ld c,a
	ld a,(PBORD)
	cp c
	jr z,fr2
	ld a,(PCOL)
	cp c
	jr z,fr2
fr1:	ld a,1
	or a
	ret
fr2:	xor a
	ret
; Z when the point where the cursor is isn't
xfree:	push hl
	call readbig
	ld hl,PBORD
	cp (hl)
	jr z,xf1
	inc hl
	cp (hl)
xf1:	pop hl
	ret
xbspan:	push de
	ld hl,(CLOC)
	push hl
	call xfree
	push af
	jr z,xbb
	ld b,0
	call xnearest
	jr xbe
xbb:	ld b,2			; as far as it's this colour, then if the next is one of them too
	call xsearch
	ld (CLOC),hl
	ex de,hl
	call wideh
	rst 20h
	ex de,hl
	jr z,xbe
	call xfree
	jr z,xbb
xbe:	pop af
	pop de			; where it was
	push af
	or a
	sbc hl,de
	ex de,hl
	pop af
	ex (sp),hl		; HL the most
	push af
	rst 20h
	jr nc,xbf
	ld e,l
	ld d,h
xbf:	pop af
	pop hl
	push af
	add hl,de
	ld (CLOC),hl
	ex de,hl
	pop af
	pop bc
	ret
; The nearest point that's the border's colour or the paint's, B 0 to the right, 4 to the left: HL its x, on the left 1 more
xnearest:
	ld a,(PBORD)
	call xsearch
	push hl
	ld hl,(PBORD)		; (and PCOL)
	ld a,h
	cp l
	pop hl
	ret z
	push hl
	call xsearch
	pop de
	rst 20h			; C when HL is less
	ld a,b
	jr nc,xn1
	xor 4
xn1:	or a
	ret nz
	ex de,hl
	ret
; Colour A, or with B 2 one that isn't that
xsearch:
	push bc
	ld (BLK+12),a
	push bc
	call pointat
	pop bc
	ld a,b
	ld (BLK+13),a
	ld a,60h
	ld (BLK+14),a
	ld hl,BLK
	call command
	call cmdwait
	ld a,2
	call vdpsta
	pop bc
	and 10h
	jr z,xs11
	ld a,8
	call vdpsta
	ld l,a
	ld a,9
	call vdpsta
	and 1
	ld h,a
	jr xs12
xs11:	bit 2,b
	jp z,wideh
	ld hl,-1
xs12:	bit 2,b
	ret z
	inc hl
	ret
