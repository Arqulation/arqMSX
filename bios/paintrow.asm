; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; What PAINT looks for in a line, on all screens but 2 and 4. The sub-ROM has this for screens 5 to 12, and BASIC's third part for
; screen 3, each with its own pread (A the colour of point HL), pfind (HL the first point from there on that has colour A; with B 2 the
; first that hasn't; with B 4 the one behind the first to the left that has) and pwide (HL how many points a line has).
; Only the border's colour ends it. What has the paint's already is passed, but a line that has it all isn't gone on from
PWEND	equ PARM1+59
PKNOWN	equ PARM1+63		; where the next one ends, when it has something to paint, or 0, and its x and y
; All around point HL that isn't the border's: PX has the first and PRUN how many. NZ when there's something to paint
prow:	push hl
	ld hl,(PKNOWN)
	ld a,h
	or l
	jr z,prow1
	ld (PWEND),hl
	pop hl
	call pfirst
	scf
	jr prow2
prow1:	pop hl
	call pnotb
	ret z
	push hl
	ld b,0
	ld a,(PBORD)
	call pfind
	ld (PWEND),hl
	pop hl
	call pfirst
	ld b,2
	ld a,(PCOL)
	call pfind
	ld de,(PWEND)
	or a
	sbc hl,de
prow2:	push af
	ld de,(PX)
	ld hl,(PWEND)
	or a
	sbc hl,de
	ld (PRUN),hl
	pop af
	sbc a,a
	ret
pfirst:	ld b,4
	ld a,(PBORD)
	call pfind
	ld (PX),hl
	ret
; NZ when point HL isn't the border's
pnotb:	call pread
	ld e,a
	ld a,(PBORD)
	cp e
	ret
; From point HL on, of DE at most, HL gets how many are the border's or aren't, like the first. NZ when PAINT has to go there: they
; aren't, and one hasn't the paint's colour or they go on outside of these
pspan:	push bc
	push hl
	ld hl,0
	ld (PKNOWN),hl
	pop hl
	push hl
	add hl,de
	ld (PWEND),hl
	pop hl
	push hl
	ld b,2
	ld a,(PCOL)
	call pfind
	ld de,(PWEND)
	rst 20h
	jr nc,ps4
	ld b,h
	ld c,l
	pop hl
	push hl
	push bc
	ld b,0
	ld a,(PBORD)
	call pfind
	pop bc
	pop de
	push de
	rst 20h
	jr z,ps6		; it's the border's itself
	ld (PKNOWN),hl
	call pless
	ld h,b
	ld l,c
	ld de,(PWEND)
	rst 20h
	jr c,ps5
	ld hl,0
	ld (PKNOWN),hl
ps4:	ld hl,(PBORD)		; (and PCOL)
	ld a,h
	cp l
	jr z,ps7
	pop hl
	push hl
	ld a,h
	or l
	jr z,ps4b
	dec hl
	call pnotb
	jr nz,ps5
ps4b:	call pwide
	ld de,(PWEND)
	rst 20h
	jr z,ps7
	ex de,hl
	call pnotb
	jr z,ps7
ps5:	ld a,1
	jr ps8
ps6:	ld b,2
	ld a,(PBORD)
	call pfind
	call pless
ps7:	xor a
ps8:	pop de
	ld hl,(PWEND)
	or a
	sbc hl,de
	pop bc
	or a
	ret
; PWEND is HL when that's less
pless:	ld de,(PWEND)
	rst 20h
	ret nc
	ld (PWEND),hl
	ret
