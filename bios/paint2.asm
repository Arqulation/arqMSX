; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; PAINT on screens 5 to 8 and an MSX2+'s 10 to 12: the sub-ROM looks for where the points change, for BASIC in the main ROM
PBORD	equ PARM1+50		; (as in bscreen.asm)
PCOL	equ PARM1+51
PX	equ PARM1+52
PRUN	equ PARM1+54
	include "paintrow.asm"
PTOP	equ PARM1+56		; the places still to do, x and y each, are kept above the variables
PTOX	equ PARM1+68		; where the line before the last that was painted started and ended, and which it was
PTOE	equ PARM1+70
PTOY	equ PARM1+72
PNOW	equ PARM1+73		; and the last one
; All of it, from BC and DE. Carry when there's no memory left
paintall:
	ld a,e
	ld (CMASK),a
	ld a,(SCRMOD)
	cp 6
	jr nz,pa1
	ld hl,(PBORD)		; (its points have two bits)
	ld a,h
	and 3
	ld h,a
	ld a,l
	and 3
	ld l,a
	ld (PBORD),hl
pa1:	ld a,255		; (no line's been painted yet)
	ld (PTOY),a
	ld (PNOW+4),a
	ld hl,0
	ld (PKNOWN),hl
	ld hl,(STREND)
	ld (PTOP),hl
	call ppush
	ret c
pa2:	ld hl,(PTOP)
	ld de,(STREND)
	rst 20h
	ret z			; (no carry)
	dec hl
	ld a,(hl)
	ld (CMASK),a
	dec hl
	ld b,(hl)
	dec hl
	ld c,(hl)
	ld (PTOP),hl
	ld hl,PKNOWN+4
	cp (hl)
	jr nz,pa3
	ld hl,(PKNOWN+2)
	or a
	sbc hl,bc
	jr z,pa4
pa3:	ld hl,0
	ld (PKNOWN),hl
pa4:	ld h,b
	ld l,c
	call prow
	ld hl,0
	ld (PKNOWN),hl
	jp z,pa2
	ld hl,PNOW
	ld de,PTOX
	ld bc,5
	ldir
	ld hl,(PX)
	ld (PNOW),hl
	ld (CLOC),hl
	ld de,(PRUN)
	add hl,de
	ld (PNOW+2),hl
	ld a,(CMASK)
	ld (PNOW+4),a
	ex de,hl
	call nsetbig
	ld a,(PNOW+4)
	or a
	jr z,pa5
	dec a
	call pside
	ret c
pa5:
	ld a,(PNOW+4)
	inc a
	cp 212
	call c,pside
	ret c
	in a,(PORTC)		; Ctrl and Stop end it
	and 0F0h
	or 7
	out (PORTC),a
	in a,(KEYCOL)
	and 10h
	jp nz,pa2
	in a,(PORTC)
	and 0F0h
	or 6
	out (PORTC),a
	in a,(KEYCOL)
	and 2
	jp nz,pa2
	ret
; Line A, beside the one that was just painted: where there's something to do. Carry when there's no memory left
pside:	ld (CMASK),a
	ld bc,(PX)
	ld de,(PRUN)
	ld hl,PTOY		; the line this one was painted from has nothing where it's painted itself
	cp (hl)
	jr nz,pd2
	ld hl,(PTOX)
	or a
	sbc hl,bc
	jr z,pd1
	jr nc,pd2
pd1:	ld h,b
	ld l,c
	add hl,de
	push de
	ex de,hl
	ld hl,(PTOE)
	or a
	sbc hl,de
	pop de
	ret nc
pd2:	push de
	ld h,b
	ld l,c
	call pspan
	call nz,ppush
	pop de
	ret c
	ex de,hl
	or a
	sbc hl,de
	ret z
	ex de,hl
	add hl,bc
	ld b,h
	ld c,l
	jr pd2
; BC and the line are one to do later. HL stays
ppush:	push hl
	ld (PKNOWN+2),bc
	ld hl,(PTOP)
	ld (hl),c
	inc hl
	ld (hl),b
	inc hl
	ld a,(CMASK)
	ld (hl),a
	ld (PKNOWN+4),a
	inc hl
	ld (PTOP),hl
	push bc
	ld bc,100
	add hl,bc
	pop bc
	sbc hl,sp
	pop hl
	ccf
	ret
pwide	equ wideh
pread:	ld (CLOC),hl
	call is10
	jp nz,readbig
	push bc			; (screen 10, whose colours can't be looked for either)
	call at10
	in a,(VDPDAT)
	call col10
	pop bc
	ret
; The colour, or 255 for a point that has none
col10:	bit 3,a
	ld c,255
	jr z,co1
	rrca
	rrca
	rrca
	rrca
	and 0Fh
	ld c,a
co1:	ld a,c
	ret
pfind:	ld (CLOC),hl
	push de
	push af
	call is10
	jr z,pq1
	pop af
	call xsearch
	pop de
	ret
pq1:	pop af
	ld e,a
	bit 2,b
	jr nz,pq4
	call at10
pq2:	ld a,h
	or a
	jr nz,pq3		; (there are 256)
	in a,(VDPDAT)
	call col10
	sub e
	jr z,pq2b
	ld a,2
pq2b:	cp b
	jr z,pq3
	inc hl
	jr pq2
pq3:	pop de
	ret
pq4:	call pread
	cp e
	jr z,pq5
	ld a,h
	or l
	jr z,pq3
	dec hl
	jr pq4
pq5:	inc hl
	jr pq3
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
