; arqMSX's open BIOS: BASIC's lines, boxes and circles. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
	local
; Both ends to within the screen: a corner of it when they're outside
clamped:
	ld bc,(LINEX1)
	ld de,(LINEY1)
	call JSCALXY
	call setxy1
	ld bc,(LINEX2)
	ld de,(LINEY2)
	call JSCALXY
	jp setxy2
; HL = BC less HL without its sign, carry when it had one
apart:	ld a,c
	sub l
	ld l,a
	ld a,b
	sbc a,h
	ld h,a
	ret nc
	call minushl
	scf
	ret
bigscreen:
	ld a,(SCRMOD)
	cp 5
	ret
xaline:	call clamped
aline2:	ld bc,(LINEX2)		; from the left to the right
	ld hl,(LINEX1)
	or a
	sbc hl,bc
	jr z,al1
	jr c,al1
	ld hl,(LINEX1)
	ld (LINEX1),bc
	ld (LINEX2),hl
	ld hl,(LINEY1)
	ld de,(LINEY2)
	ld (LINEY1),de
	ld (LINEY2),hl
al1:
	if MSX2
	call bigscreen
	jp nc,bigline
	endif
	ld bc,(LINEX1)
	ld de,(LINEY1)
	call JMAPXYC
	ld bc,(LINEY2)
	ld hl,(LINEY1)
	call apart
	ld ix,JDOWNC
	jr nc,al2
	ld ix,JUPC
al2:	push hl
	ld bc,(LINEX2)
	ld hl,(LINEX1)
	call apart
	pop de			; HL across, DE down
	ld a,d
	or e
	jr nz,al3
	inc hl
	jp JNSETCX
al3:	rst 20h
	jr c,al6
	call shortof
al4:	push bc			; BC points, and one down each time HL has DE taken from it too often
	push de
	push hl
	call JSETC
	pop hl
	pop de
	or a
	sbc hl,de
	jr nc,al5
	ld bc,(LINEX1)
	add hl,bc
	call jpix2
al5:	push hl
	call JRIGHTC
	pop hl
	pop bc
	dec bc
	ld a,b
	or c
	jr nz,al4
	ret
al6:	ex de,hl
	call shortof
al7:	push bc
	push de
	push hl
	call JSETC
	pop hl
	pop de
	or a
	sbc hl,de
	jr nc,al8
	ld bc,(LINEX1)
	add hl,bc
	push hl
	call JRIGHTC
	pop hl
al8:	call jpix2
	pop bc
	dec bc
	ld a,b
	or c
	jr nz,al7
	ret
; The longer way, HL, is how many points there are, and half of it what it starts with
shortof:
	ld (LINEX1),hl
	ld b,h
	ld c,l
	inc bc
	srl h
	rr l
	ret
jpix:	jp (ix)
jpix2:	push hl
	push de
	call jpix
	pop de
	pop hl
	ret
xrect:	call clamped
	if MSX2
	call bigscreen
	jr c,rc1
	ld ix,nvbxln
	jp bigbox
rc1:
	endif
	ld hl,(LINEX1)
	push hl
	ld hl,(LINEY1)
	push hl
	ld hl,(LINEX2)
	push hl
	ld hl,(LINEY2)
	push hl
	ld hl,(LINEY1)
	ld (LINEY2),hl
	call aline2		; the top
	call rcback
	ld hl,(LINEY2)
	ld (LINEY1),hl
	call aline2		; the bottom
	call rcback
	ld hl,(LINEX1)
	ld (LINEX2),hl
	call aline2
	call rcback
	ld hl,(LINEX2)
	ld (LINEX1),hl
	call aline2
	pop hl
	pop hl
	pop hl
	pop hl
	ret
rcback:	ld hl,2
	add hl,sp
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld (LINEY2),de
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld (LINEX2),de
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld (LINEY1),de
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld (LINEX1),de
	ret
	if MSX2
; The video chip's own line, from the left to the right
bigline:
	ld hl,(LINEX1)
	ld (BLK+4),hl
	ld bc,(LINEX2)
	call apart
	push hl
	ld hl,(LINEY1)
	ld (BLK+6),hl
	ld bc,(LINEY2)
	call apart
	ld c,0
	jr nc,bl1
	ld c,8			; up
bl1:	pop de			; HL down, DE across
	rst 20h
	jr c,bl2
	inc c			; more down than across
	ex de,hl
bl2:	ld (BLK+8),de
	ld (BLK+10),hl
	ld a,c
	ld (BLK+13),a
	ld a,(ATRBYT)
	ld (BLK+12),a
	ld a,(LOGOPR)
	and 0Fh
	or 70h
	ld (BLK+14),a
	ld ix,topage
	jp jpix
bigbox:	ld hl,(GXP)
	push hl
	ld hl,(GYP)
	push hl
	ld hl,(LINEX2)
	ld (GXP),hl
	ld hl,(LINEY2)
	ld (GYP),hl
	ld bc,(LINEX1)
	ld de,(LINEY1)
	call jpix
	pop hl
	ld (GYP),hl
	pop hl
	ld (GXP),hl
	ret
	endif
xfillrect:
	call clamped
	if MSX2
	call bigscreen
	jr c,fr1
	ld ix,nvbxfl
	call bigbox
	ret
fr1:
	endif
	ld bc,(LINEY1)
	ld hl,(LINEY2)
	call apart
	ld a,l
	inc a
	ld hl,(LINEY1)
	jr c,fr2
	ld hl,(LINEY2)
fr2:	ld h,a			; H lines from L on
	push hl
	ld bc,(LINEX1)
	ld hl,(LINEX2)
	call apart
	inc hl
	jr nc,fr3
	ld bc,(LINEX1)
	jr fr4
fr3:	ld bc,(LINEX2)
fr4:	pop de
	ex de,hl
fr5:	push hl
	push de
	push bc
	ld e,l
	ld d,0
	call JMAPXYC
	pop bc
	pop hl
	push hl
	push bc
	call JNSETCX
	pop bc
	pop de
	pop hl
	inc l
	dec h
	jr nz,fr5
	ret
xcircle:	ld hl,(CR)
	ld (CPX),hl
	ex de,hl
	ld hl,1
	or a
	sbc hl,de
	ld (CDIFF),hl
	ld hl,0
	ld (CPY),hl
cc1:	ld hl,(CPX)
	ld de,(CPY)
	or a
	sbc hl,de
	jp m,cc9
	call eight
	ld hl,(CPY)
	inc hl
	ld (CPY),hl
	add hl,hl
	inc hl
	ld de,(CDIFF)
	bit 7,d
	jr nz,cc2
	push hl
	ld hl,(CPX)
	dec hl
	ld (CPX),hl
	add hl,hl
	ex de,hl
	pop hl
	or a
	sbc hl,de
	ld de,(CDIFF)
cc2:	add hl,de
	ld (CDIFF),hl
	jr cc1
cc9:	ld a,(CLINE)
	rrca
	push af
	ld hl,(CFROM)
	call c,spoke
	pop af
	rrca
	ld hl,(CTO)
	call c,spoke
	ret
; The points of all eighths
eight:	ld b,0
ei1:	push bc
	ld a,b
	inc a
	srl a
	ld hl,(CN)		; how far round it is: the even ones on from their start, the odd ones back from their end
	add hl,hl
	ld de,0
	inc a
ei2:	dec a
	jr z,ei3
	ex de,hl
	add hl,de
	ex de,hl
	jr ei2
ei3:	ld hl,(CPY)
	bit 0,b
	jr z,ei4
	call minushl
ei4:	add hl,de
	ex de,hl
	ld hl,(CFROM)
	ld bc,(CTO)
	push hl
	or a
	sbc hl,bc
	pop hl
	jr z,ei5
	jr c,ei5
	rst 20h			; it goes through 0: not what's between the two
	jr c,ei6
	jr z,ei6
	ld h,b
	ld l,c
	rst 20h
	jr c,ei7
	jr ei6
ei5:	ex de,hl
	rst 20h
	jr c,ei7
	ld d,b
	ld e,c
	rst 20h
	jr c,ei6
	jr nz,ei7
ei6:	pop bc
	push bc
	call place
	call onepoint
ei7:	pop bc
	inc b
	ld a,b
	cp 8
	jr nz,ei1
	ret
; BC and DE the point that CPX and CPY make in eighth B
place:	ld de,(CPX)
	ld hl,(CPY)
	ld a,b
	inc a
	and 2			; 1, 2, 5 and 6 are the other way round
	jr z,pl1
	ex de,hl
pl1:	ld a,b			; DE across, HL up
	sub 2
	cp 4
	jr nc,pl2
	ex de,hl
	call minushl
	ex de,hl
pl2:	ld a,b
	cp 4
	call c,minushl
	ld a,(CTALL)
	or a
	jr z,pl3
	ex de,hl
	call aspect
	ex de,hl
	jr pl4
pl3:	call aspect
pl4:	ld bc,(CY)
	add hl,bc
	ex de,hl
	ld bc,(CX)
	add hl,bc
	ld b,h
	ld c,l
	ret
; HL times CASP by 256
aspect:	ld bc,(CASP)
	ld a,b
	or a
	ret nz
	push de
	bit 7,h
	push af
	call neghl
	ex de,hl
	ld b,d
	ld c,e
	ld de,(CASP)
	call mul16
	ld a,l
	ld l,h
	ld h,c
	add a,a
	jr nc,as1
	inc hl
as1:	pop af
	call nz,minushl
	pop de
	ret
; A line from the middle to the point that's HL round
spoke:	call hltodac
	call maf
	ld hl,(CN)
	add hl,hl
	add hl,hl
	add hl,hl
	ld a,h
	or l
	ret z
	push hl
	call mfa
	ld hl,HOLD
	call mmf
	pop hl
	call hltodac
	call maf
	ld hl,HOLD
	call mfm
	call decdiv
	ld hl,twopi
	call timesc
	call pushdac
	call xsine
	call radius
	call minushl
	ld (CAT),hl
	ld hl,DAC
	call popto
	call xcosine
	call radius
	ex de,hl
	ld hl,(CAT)
	ld a,(CTALL)
	or a
	jr z,sp1
	ex de,hl
	call aspect
	ex de,hl
	jr sp2
sp1:	call aspect
sp2:	call pl4
	call setxy2
	ld bc,(CX)
	ld de,(CY)
	call setxy1
	jp xaline
radius:	call maf
	ld hl,(CR)
	call hltodac
	call decmul
	ld hl,DAC
	ld a,(hl)
	push af
	res 7,(hl)
	ld hl,half5
	call plusc
	call frcint
	pop af
	rla
	jp c,minushl
	ret
twopi:	db 65,62h,83h,18h,53h,07h,17h,96h
