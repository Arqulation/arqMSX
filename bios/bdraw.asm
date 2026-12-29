; arqMSX's open BIOS: BASIC's lines, boxes and circles. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
	local
; VDP(DE) in A, or carry when there's none
xvdpof:	ld a,d
	if MSX2
	or a
	jr z,vf1
	ld a,e			; VDP(-1) on are the other status registers
	neg
	cp 10
	jr nc,vfbad
	call vdpsta
	or a
	ret
vf1:	ld a,e
	cp 8
	jr z,vf2
	jr c,vf3
	cp 25
	ld hl,RG8SAV-9
	jr c,vf4
	jr z,vfbad
	cp 29
	jr nc,vfbad
	call isplus
	jr c,vfbad
	ld hl,RG25SAV-26
	jr vf4
	else
	or a
	jr nz,vfbad
	ld a,e
	cp 8
	jr z,vf2
	jr nc,vfbad
	endif
vf3:	ld hl,RG0SAV
vf4:	add hl,de
	ld a,(hl)
	or a
	ret
vf2:	ld a,(STATFL)
	or a
	ret
vfbad:	scf
	ret
; BASE(E) in HL, or carry when there's none
xbaseof:
	if MSX2
	ld a,(LINL40)		; 80 columns have their letters at 1000h, whatever's in TXTCGP
	cp 41
	jr c,bf7
	ld a,e
	cp 2
	ld hl,1000h
	ret z
bf7:
	endif
	ld a,e
	cp 20
	jr nc,bf1
	ld c,e
	call baseat
bf2:	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	or a
	ret
bf1:
	if MSX2
	cp 45
	jr c,bf0
	call isplus
	ret c
	cp 65
	ccf
	ret c
bf0:	sub 20
	cp 5
	jr c,bf3
	ld c,0			; (screen 6's are where screen 5's are, and 8's and an MSX2+'s where 7's)
	cp 15
	jr c,bf5
	ld c,5
bf5:	cp 10
	jr c,bf6
	sub 5
	jr bf5
bf6:	add a,c
bf3:	ld e,a
	ld d,0
	ld hl,bigbases
	add hl,de
	add hl,de
	jr bf2
bigbases:
	dw 1800h,2000h,0,1E00h,3800h
	dw 0,0,0,7600h,7800h
	dw 0,0,0,0FA00h,0F000h
	else
	scf
	ret
	endif
; Where a piece of a file from or for the video memory can be: DE, and HL how long. It's all that's free, or a channel's 256
; bytes, and ends where 16 KB do
xvbuf:	ld de,(STREND)
	ld hl,(XSP)		; (the stack's elsewhere here)
	ld bc,-300h
	add hl,bc
	or a
	sbc hl,de
	jr c,vb1
	ld l,0
	ld a,h
	cp 2
	jr nc,vb2
vb1:	call bufst
	ex de,hl
	ld hl,256
vb2:	push de
	push hl
	ld de,(FRBEG)
	ld a,d
	and 3Fh
	ld d,a
	ld hl,4000h
	or a
	sbc hl,de
	pop bc
	pop de
	jp lesser
; DRAW's way BC and DE, times the scale and turned: where it ends
xturned:	ld h,d
	ld l,e
	call dtimes
	ex de,hl
	ld h,b
	ld l,c
	call dtimes
	ld a,(DRWANG)
	inc a
dt1:	dec a
	jr z,dt2
	ex de,hl		; a quarter round: x is y, and y is x below zero
	push af
	ex de,hl
	call minushl
	ex de,hl
	pop af
	jr dt1
dt2:	ld bc,(GRPACX)
	add hl,bc
	push hl
	ld hl,(GRPACY)
	add hl,de
	ex de,hl
	pop bc
	ret
; HL times the scale by 4
dtimes:	ld a,(DRWSCL)
	or a
	ret z
	push de
	push bc
	push hl
	call neghl
	ld b,h
	ld c,l
	ld a,(DRWSCL)
	ld e,a
	ld d,0
	call mul16
	srl c
	rr h
	rr l
	srl c
	rr h
	rr l
	pop af
	rla
	call c,minushl
	pop bc
	pop de
	ret
; A voice's string, A deep, waits for another
xpdown:
	inc (ix+MDEEP)
	ld c,a
	add a,a
	add a,c
	push ix
	pop hl
	ld c,a
	ld b,0
	add hl,bc
	ld bc,MDEEP+1
	add hl,bc
	ld a,(ix+MLEFT)
	ld (hl),a
	inc hl
	ld a,(ix+MAT)
	ld (hl),a
	inc hl
	ld a,(ix+MAT+1)
	ld (hl),a
	ret
; Back to the string that had an X in it: Z when there's none
xpexit:	ld a,(ix+MDEEP)
	or a
	ret z
	dec a
	ld (ix+MDEEP),a
	push hl
	push bc
	ld c,a
	add a,a
	add a,c
	push ix
	pop hl
	ld c,a
	ld b,0
	add hl,bc
	ld bc,MDEEP+1
	add hl,bc
	ld a,(hl)
	inc hl
	ld (ix+MLEFT),a
	ld a,(hl)
	inc hl
	ld (ix+MAT),a
	ld a,(hl)
	ld (ix+MAT+1),a
	pop bc
	pop hl
	or 1
	ret
; How long a note of length C is at a voice's tempo: BC and HL
xnotelen:
	ld e,(ix+MTEMPO)
	ld d,0
	ld hl,0
	ld b,c
ps1:	add hl,de
	djnz ps1
	ex de,hl
	ld a,(ROMID)		; 60 frames a second are 14400 for a whole note at a quarter a minute, 50 are 12000
	rla
	ld bc,14400
	jr nc,ps2
	ld bc,12000
ps2:	ld hl,-1		; BC divided by DE
ps3:	inc hl
	ld a,c
	sub e
	ld c,a
	ld a,b
	sbc a,d
	ld b,a
	jr nc,ps3
	ld b,h
	ld c,l
	ret
; A note of length DE and tone period HL as it goes into the queue: B bytes at HL
xpacket:
	push hl
	ex de,hl
	ld a,h
	or a
	jr nz,xk1
	ld a,l
	cp 5			; (the shortest there is)
	jr nc,xk1
	ld l,5
xk1:	ex de,hl
	pop hl
	ld (ix+MPACK+2),e
	ld c,1
	ld a,h
	or l
	ld a,80h		; (no sound)
	jr z,xk4
	ld a,(ix+MVOL)
	bit 6,a
	jr z,xk2
	res 6,(ix+MVOL)
	ld b,(ix+MPER+1)
	ld (ix+MPACK+4),b
	ld b,(ix+MPER)
	ld (ix+MPACK+5),b
	ld (ix+MPACK+6),h
	ld (ix+MPACK+7),l
	ld c,5
	jr xk3
xk2:	ld (ix+MPACK+4),h
	ld (ix+MPACK+5),l
	ld c,3
xk3:	or 80h
xk4:	ld (ix+MPACK+3),a
	ld a,c
	rrca
	rrca
	rrca
	or d
	ld (ix+MPACK+1),a
	inc c
	inc c
	ld (ix+MPACK),c
	ld b,c
	push ix
	pop hl
	ld de,MPACK+1
	add hl,de
	ret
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
aline2:
; Downwards, or from the second end when it's level. The order of the points decides on what colours they share
	ld hl,(LINEY1)
	ld de,(LINEY2)
	rst 20h
	call c,lswap
	if MSX2
	call bigscreen
	jp nc,bigline
	ld de,(LINEY2)
	endif
	ld bc,(LINEX2)
	call JMAPXYC
	ld bc,(LINEY1)
	ld hl,(LINEY2)
	call apart
	push hl
	ld bc,(LINEX1)
	ld hl,(LINEX2)
	call apart
	ld ix,JRIGHTC
	jr nc,al2
	ld ix,JLEFTC
al2:	pop de			; HL across, DE down
	rst 20h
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
	call jdown
al5:	call jpix2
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
	call jpix2
al8:	call jdown
	pop bc
	dec bc
	ld a,b
	or c
	jr nz,al7
	ret
lswap:	ld hl,(LINEX1)
	ld de,(LINEX2)
	ld (LINEX1),de
	ld (LINEX2),hl
	ld hl,(LINEY1)
	ld de,(LINEY2)
	ld (LINEY1),de
	ld (LINEY2),hl
	ex de,hl
	ret
jdown:	push hl
	push de
	call JDOWNC
	pop de
	pop hl
	ret
; The longer way, HL, is how many points there are, and half of it less one what it starts with
shortof:
	ld (LINEX1),hl
	ld b,h
	ld c,l
	inc bc
	dec hl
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
	ld hl,(LINEX2)
	ld (LINEX1),hl
	call aline2
	call rcback
	ld hl,(LINEX1)
	ld (LINEX2),hl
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
; The video chip's own line
bigline:
	ld hl,(LINEX2)
	ld (BLK+4),hl
	ld bc,(LINEX1)
	call apart
	push hl
	sbc a,a
	and 4			; to the left
	ld c,a
	push bc
	ld hl,(LINEY2)
	ld (BLK+6),hl
	ld bc,(LINEY1)
	call apart
	pop bc
	pop de			; HL down, DE across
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
	ld ix,drawbox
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
; The same from the work area that ASCII's books show
xcircle2:
	ld hl,(0F941h)		; CSCLXY
	ld (CTALL),hl
	ld hl,(0F935h)		; CLINEF
	ld (CLINE),hl
	ld de,cwork
	ld b,7
xi1:	push bc
	ex de,hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld c,(hl)
	inc hl
	ld b,(hl)
	inc hl
	push hl
	ex de,hl
	ld a,(hl)
	ld (bc),a
	inc hl
	inc bc
	ld a,(hl)
	ld (bc),a
	pop de
	pop bc
	djnz xi1
	xor a
	ld (LGOP),a
	if MSX2
	ld (LGKEPT),a
	endif
	jr xcircle
cwork:	dw 0FCB3h,CR,0FCB7h,CX,0FCB9h,CY,0F931h,CASP,0F936h,CN,0F93Fh,CFROM,0F933h,CTO
xcircle:	ld hl,(CR)
	ld (CPX),hl
	ex de,hl
	ld hl,1
	or a
	sbc hl,de
	ld (CDIFF),hl
	ld hl,0
	ld (CPY),hl
cc1:	call eight
	ld de,(CPX)		; (the one past the diagonal is still drawn)
	ld hl,(CPY)
	rst 20h
	ret nc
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
	ld (CAT),hl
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
	ld hl,(CFROM)		; (when it ends where it starts, only that one counts)
	call ishere
	ld a,(CLINE)
	jr z,ei8
	ld hl,(CTO)
	call ishere
	jr nz,ei9
	ld a,(CLINE)
	rrca
ei8:	rrca
	jr nc,ei9
	call spoke
	jr ei7
ei9:	call onepoint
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
ishere:	push de
	ld de,(CAT)
	rst 20h
	pop de
	ret
; A line from this point to the middle
spoke:
	if MSX2
	call lgback		; (it's a line like LINE's, with the operation that was last given)
	endif
	call setxy1
	ld bc,(CX)
	ld de,(CY)
	call setxy2
	if MSX2
	call xaline
	xor a
	ld (LGOP),a
	ret
	else
	jp xaline
	endif

; --- What PAINT needs
PINV	equ PARM1+58
; The points around the one at BC, DE up to the border's colour are painted: PX has the first and PRUN how many. Z when they were already
xpaintrun:
	ld (PX),bc
	push de
	call xpmap
	call xbits
	jr c,xp3
	ld hl,(PKNOWN+2)
	or a
	sbc hl,bc
	jr nz,xp1a
	ld a,(PKNOWN+4)
	cp e
	jr z,xp1b
xp1a:	ld hl,0
	ld (PKNOWN),hl
xp1b:	ld h,b
	ld l,c
	call prow
	jr xp4
xp3:	ld a,(PCOL)		; (there it's always the paint's colour that ends it)
	ld (PBORD),a
	ld hl,256
	or a
	sbc hl,bc
	ex de,hl
	call xspan
	jr z,xp4
	ld (PRUN),hl
	pop de
	push de
	call xpmap
	ld de,(PX)
	call xspanl
	ex de,hl
	ld hl,(PX)
	or a
	sbc hl,de
	ld (PX),hl
	ld hl,(PRUN)
	add hl,de
	ld (PRUN),hl
	or 1
xp4:	ld hl,0
	ld (PKNOWN),hl
	pop de
	ret z
	push de
	ld hl,PNOWX
	ld de,PLASTX
	ld bc,5
	ldir
	pop de
	ld hl,(PX)
	ld (PNOWX),hl
	ld bc,(PRUN)
	add hl,bc
	ld (PNOWX+2),hl
	ld a,e
	ld (PNOWX+4),a
	ld bc,(PX)
	call xpmap
	ld hl,(PRUN)
	call JNSETCX
	or 1
	ret
xpmap:	ld (PLINEY),de
	push hl
	push de
	push bc
	call JMAPXYC
	pop bc
	pop de
	pop hl
	ret
; HL how wide the screen is, A how many lines it has
xwidth:	ld a,(SCRMOD)
	ld hl,64
	cp 3
	ret z
	ld hl,256
	cp 6
	jr z,xw1
	cp 7
	ret nz
xw1:	ld hl,512
	ret
xprows:	ld a,(SCRMOD)
	cp 5
	ld a,212
	ret nc
	ld a,(SCRMOD)
	cp 3
	ld a,48
	ret z
	ld a,192
	ret
; C when it's screen 2 or 4, whose points are bits
xbits:	ld a,(SCRMOD)
	cp 2
	jr z,xb1
	cp 4
	jr z,xb1
	or a
	ret
xb1:	scf
	ret
; From where the graphics cursor is, which is point BC, HL gets how many points to the right are like the first, DE at most, and NZ
; when PAINT has to go there: see paintrow.asm. BC stays
xspan:
	call xbits
	jr c,xs0
	ld a,(PLASTY)		; the line this one was painted from has nothing to do where it's painted itself
	ld hl,PLINEY
	cp (hl)
	jr nz,xn1
	ld hl,(PLASTX)
	or a
	sbc hl,bc
	jr z,xn0
	jr nc,xn1
xn0:	ld h,b
	ld l,c
	add hl,de
	push de
	ex de,hl
	ld hl,(PLASTE)
	or a
	sbc hl,de
	pop hl
	jr nc,xn3
	ex de,hl
xn1:	ld h,b
	ld l,c
	call pspan
	ret z
	ld (PKNOWN+2),bc
	ld a,(PLINEY)
	ld (PKNOWN+4),a
	or 1
	ret
xn3:	xor a
	ret
xs0:	push bc
xs5:	push de
	xor a
	ld (PINV),a
	call JFETCHC
	ld c,a
	call xbyte
	ld a,b
	and c
	push af			; NZ when it isn't free
	jr z,xs6
	ld a,0FFh
	ld (PINV),a
	xor b
	ld b,a
xs6:	ld a,b			; C the point's bit, B those that are different
	and c
	jr nz,xs9
	dec de
	ld a,d
	or e
	jr z,xs8
	srl c
	jr nc,xs6
xs7:	ld bc,8
	add hl,bc
	ld c,80h
	call xbyte
	ld a,b
	or a
	jr nz,xs6
	ld a,d
	or a
	jr nz,xs7b
	ld a,e
	cp 9
	jr c,xs6
xs7b:	push hl
	ld hl,-8
	add hl,de
	ex de,hl
	pop hl
	jr xs7
xs8:	srl c			; the cursor goes behind the last
	jr nc,xs9
	ld bc,8
	add hl,bc
	ld c,80h
xs9:	ld a,c
	call JSTOREC
	pop af
	pop hl
	push af
	or a
	sbc hl,de
	pop af
	pop bc
	ld a,1
	jr z,xs10
	xor a
	ret
xs10:	or a
	ret
PLINEY	equ PARM1+61
PLASTX	equ PARM1+68		; where the line before the last that was painted starts and ends, and which it is
PLASTE	equ PARM1+70
PLASTY	equ PARM1+72
PNOWX	equ PARM1+73		; and the last one
pwide	equ xwidth
pread:	push hl
	push de
	push bc
	ld b,h
	ld c,l
	ld de,(PLINEY)
	call JMAPXYC
	call JREADC
	pop bc
	pop de
	pop hl
	ret
pfind:	push de
	ld e,a
	bit 2,b
	jr nz,xf4
xf1:	bit 6,l			; (there are 64)
	jr nz,xf3
	call pread
	sub e
	jr z,xf2
	ld a,2
xf2:	cp b
	jr z,xf3
	inc hl
	jr xf1
xf3:	pop de
	ret
xf4:	call pread
	cp e
	jr z,xf5
	ld a,l
	or a
	jr z,xf3
	dec hl
	jr xf4
xf5:	inc hl
	jr xf3
	include "paintrow.asm"
; On screens 2 and 4 HL gets how many free points there are on the left of the cursor's, DE at most
xspanl:
xl4:	push de
	xor a
	ld (PINV),a
	call JFETCHC
	ld c,a
	call xbyte
xl5:	ld a,d
	or e
	jr z,xl9
	sla c
	jr nc,xl8
xl6:	ld bc,-8
	add hl,bc
	ld c,1
	call xbyte
	ld a,b
	or a
	jr nz,xl8
	ld a,d
	or a
	jr nz,xl7
	ld a,e
	cp 9
	jr c,xl8
xl7:	push hl
	ld hl,-8
	add hl,de
	ex de,hl
	pop hl
	jr xl6
xl8:	ld a,b
	and c
	jr nz,xl9
	dec de
	jr xl5
xl9:	pop hl
	or a
	sbc hl,de
	ret
; B: which points of the byte at HL are the border's or the paint's, turned round when PINV has FFh
xbyte:	push hl
	push de
	push bc
	call RDVRM2
	ld d,a
	push de
	ld de,(GRPCGP)
	or a
	sbc hl,de
	ld de,(GRPCOL)
	add hl,de
	pop de
	call RDVRM2
	ld e,a
	rrca
	rrca
	rrca
	rrca
	call xdone
	ld c,0
	jr nz,xy1
	ld c,d
xy1:	ld a,e
	call xdone
	ld a,0
	jr nz,xy2
	ld a,d
	cpl
xy2:	or c
	ld hl,PINV
	xor (hl)
	pop bc
	ld b,a
	pop de
	pop hl
	ret
xdone:	and 0Fh
	ld hl,PBORD
	cp (hl)
	ret z
	inc hl
	cp (hl)
	ret
RDVRM2	equ 4Ah

