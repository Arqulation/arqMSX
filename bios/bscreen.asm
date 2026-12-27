; arqMSX's open BIOS: BASIC's statements for the screen. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
	local
; To and from the video memory, all of it on an MSX2
	if MSX2
RVRAM	equ 174h
WVRAM	equ 177h
	else
RVRAM	equ 4Ah
WVRAM	equ 4Dh
	endif
JREADC	equ 11Dh
JSETATR	equ 11Ah
JSETC	equ 120h
JNSETCX	equ 123h
JRIGHTC	equ 0FCh
JLEFTC	equ 0FFh
JUPC	equ 102h
JDOWNC	equ 108h
JSCALXY	equ 10Eh
JMAPXYC	equ 111h
DRWFLG	equ 0FCBBh
DRWSCL	equ 0FCBCh
DRWANG	equ 0FCBDh
GXP	equ 0FCB3h
GYP	equ 0FCB5h
LGOP	equ 0FB02h

; --- Where: (x,y), or STEP(x,y) from the last one. BC and DE, which are the last one from then on
	chunk
coord:	cp TSTEP
	jr nz,co1
	rst 10h
	ld bc,(GRPACX)
	ld de,(GRPACY)
	jr co2
co1:	ld bc,0
	ld de,0
co2:	push de
	push bc
	rst 8
	db '('
	call getint
	pop bc
	ex de,hl
	add hl,bc
	ex (sp),hl
	push hl
	ex de,hl
	call chrgot
	rst 8
	db ','
	call getint
	rst 8
	db ')'
	ex de,hl
	pop bc
	add hl,bc
	ld (GRPACY),hl
	ld (GYP),hl
	ex de,hl
	pop bc
	ld (GRPACX),bc
	ld (GXP),bc
	jp chrgot
getint:	call frmevl
	push hl
	call frcint
	ex de,hl
	pop hl
	ret
; A graphic screen, or it's a wrong call
wantgraph:
	ld a,(SCRMOD)
	cp 2
	jp c,fcer
	jp chrgot
; The colour behind a comma, or A when there's none, and an operation behind another
colorarg:
	ld e,a
	xor a
	ld (LGOP),a
	call chrgot
	jr z,ca2
	cp ','
	jp nz,synerr
	rst 10h
	cp ','
	jr z,ca2
	push de
	call getb
	pop bc
ca2:	ld a,e
	call JSETATR
	jp c,fcer
	jp chrgot
operarg:
	call chrgot
	ret z
	rst 8
	db ','
; AND, OR, XOR, PSET and PRESET, or with a T in front
opername:
	if MSX2
	ld c,0
	cp 'T'
	jr nz,on1
	rst 10h
	ld c,8
on1:	ld b,0
	cp 0C2h
	jr z,on2
	inc b
	cp 0F6h
	jr z,on2
	inc b
	cp 0F7h
	jr z,on2
	inc b
	cp 0F8h
	jr z,on2
	inc b
	cp 0C3h
	jp nz,synerr
on2:	ld a,b
	or c
	ld (LGOP),a
	rst 10h
	ret
	else
	jp synerr
	endif

	chunk
presetstt:
	ld a,(BAKCLR)
	jr ps0
psetstt:
	ld a,(FORCLR)
ps0:	push af
	call wantgraph
	call coord
	pop af
	push bc
	push de
	call colorarg
	call operarg
	pop de
	pop bc
	push hl
	call onepoint
	pop hl
	ret
onepoint:
	push bc
	push de
	call JSCALXY
	jr nc,op1
	call JMAPXYC
	call JSETC
op1:	pop de
	pop bc
	ret
pointfn:
	call wantgraph
	ld bc,(GRPACX)
	push bc
	ld bc,(GRPACY)
	push bc
	call coord
	push hl
	call JSCALXY
	ld hl,-1
	jr nc,pf1
	call JMAPXYC
	call JREADC
	ld l,a
	ld h,0
pf1:	call makint
	pop hl
	pop bc
	ld (GRPACY),bc
	pop bc
	ld (GRPACX),bc
	ret

; --- LINE
LINEX1	equ PARM1+16
LINEY1	equ PARM1+18
LINEX2	equ PARM1+20
LINEY2	equ PARM1+22
	chunk
linestt:
	cp 85h
	jp z,lineinput
	call wantgraph
	ld bc,(GRPACX)
	ld de,(GRPACY)
	cp 0F2h
	call nz,coord
	push bc
	push de
	call chrgot
	rst 8
	db 0F2h
	call coord
	push bc
	push de
	ld a,(FORCLR)
	call colorarg
	ld b,0
	jr z,ln3
	rst 8
	db ','
	cp ','
	jr z,ln2
	rst 8
	db 'B'
	inc b
	cp 'F'
	jr nz,ln2
	inc b
	rst 10h
ln2:	push bc
	call operarg
	pop bc
ln3:	ld a,b
	pop de
	pop bc
	call setxy2
	pop de
	pop bc
	call setxy1
	push hl
	or a
	jr z,ln4
	dec a
	jr z,ln5
	call fillrect
	jr ln6
ln5:	call rect
	jr ln6
ln4:	call aline
ln6:	pop hl
	ret
setxy1:	ld (LINEX1),bc
	ld (LINEY1),de
	ret
setxy2:	ld (LINEX2),bc
	ld (LINEY2),de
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
	jr setxy2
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
aline:	call clamped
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
al1:	ld bc,(LINEX1)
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
rect:	call clamped
	if MSX2
	call bigscreen
	jr c,rc1
	ld ix,nvbxln
	jr bigbox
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
fillrect:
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

; --- CIRCLE (x,y),r,colour,from,to,ratio
CX	equ PARM1+24
CY	equ PARM1+26
CR	equ PARM1+28
CN	equ PARM1+30		; how many points an eighth has
CFROM	equ PARM1+32		; which it starts and ends with
CTO	equ PARM1+34
CASP	equ PARM1+36		; the ratio times 256, of the lesser of the two
CTALL	equ PARM1+38		; not 0 when that's x
CPX	equ PARM1+40		; the point it's at
CPY	equ PARM1+42
CDIFF	equ PARM1+44
CLINE	equ PARM1+46		; bits 0 and 1: a line from the middle to its start and its end
CAT	equ PARM1+48
	chunk
circlestt:
	call wantgraph
	call coord
	ld (CX),bc
	ld (CY),de
	rst 8
	db ','
	call getint
	ld (CR),de
	ld a,(FORCLR)
	call colorarg1
	push hl
	ld hl,(CR)		; an eighth of it: the radius by the root of 2
	call hltodac
	ld hl,root2
	call timesc
	call frcint
	ld (CN),hl
	ld de,0
	ld (CFROM),de
	add hl,hl
	add hl,hl
	add hl,hl
	ld (CTO),hl
	xor a
	ld (CLINE),a
	pop hl
	ld bc,1
	ld de,CFROM
	call circarg
	ld bc,2
	ld de,CTO
	call circarg
	call chrgot
	jr z,ci5
	rst 8
	db ','
	call frmevl
	push hl
	call frcdbl
	call maf
	call mfmone
	call xdcomp		; is it more than 1?
	dec a
	ld a,0
	jr z,ci3
	call decdiv
	ld a,1
ci3:	ld (CTALL),a
	call z,mfa
	ld hl,n256
	call timesc
	call frcint
	ld (CASP),hl
	pop hl
	jr ci6
ci5:	push hl
	ld hl,(ASPCT1)
	xor a
	ld (CTALL),a
	ld a,h
	or a
	jr z,ci5b
	ld hl,(ASPCT2)
	ld a,h
	or a
	jr nz,ci5b
	inc a
	ld (CTALL),a
ci5b:	ld (CASP),hl
	pop hl
ci6:	call chrgot
	jp nz,synerr
	push hl
	call circle
	pop hl
	ret
colorarg1:
	ld e,a
	xor a
	ld (LGOP),a
	call chrgot
	jr z,cg1
	rst 8
	db ','
	cp ','
	jr z,cg1
	push de
	call getb
	pop bc
cg1:	ld a,e
	call JSETATR
	jp c,fcer
	ret
; An angle behind a comma for DE, bit C in CLINE when it's below zero. It can be left out
circarg:
	call chrgot
	ret z
	rst 8
	db ','
	cp ','
	ret z
	push bc
	push de
	call frmevl
	pop de
	pop bc
	push hl
	push de
	push bc
	call frcdbl
	ld hl,DAC
	bit 7,(hl)
	res 7,(hl)
	pop bc
	jr z,cr1
	ld hl,CLINE
	ld a,(hl)
	or c
	ld (hl),a
cr1:	ld hl,turninv
	call timesc
	ld hl,(CN)
	add hl,hl
	add hl,hl
	add hl,hl
	push hl
	call maf
	pop hl
	call hltodac
	call decmul
	ld hl,half5
	call plusc
	call frcint
	ex de,hl
	pop hl
	ld (hl),e
	inc hl
	ld (hl),d
	pop hl
	call chrgot
	ret
root2:	db 64,70h,71h,06h,78h,11h,86h,55h
n256:	db 67,25h,60h,0,0,0,0,0
circle:	ld hl,(CR)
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
	call sine
	call radius
	call minushl
	ld (CAT),hl
	ld hl,DAC
	call popto
	call cosine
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
	jp aline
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

; --- PAINT (x,y),colour,border
PBORD	equ PARM1+50
PCOL	equ PARM1+51
PX	equ PARM1+52
PRUN	equ PARM1+54
PTOP	equ PARM1+56		; the places still to do, x and y each, are kept above the variables
	chunk
paintstt:
	call wantgraph
	call coord
	push bc
	push de
	ld a,(FORCLR)
	call colorarg1
	ld a,(ATRBYT)
	ld (PCOL),a
	ld e,a
	call chrgot
	jr z,pa1
	rst 8
	db ','
	call getb
pa1:	ld a,e
	ld (PBORD),a
	pop de
	pop bc
	push hl
	ld hl,(STREND)
	ld (PTOP),hl
	call JSCALXY
	jp nc,fcer
	push hl
	call pnew
	pop hl
pa2:	ld hl,(PTOP)
	ld de,(STREND)
	rst 20h
	jp z,pa9
	dec hl
	ld e,(hl)
	dec hl
	ld b,(hl)
	dec hl
	ld c,(hl)
	ld (PTOP),hl
	ld d,0
	push de
	ld (PX),bc
	call JMAPXYC
	call pfree
	jr z,pa8
; To the left as far as it goes
pa3:	ld hl,(PX)
	ld a,h
	or l
	jr z,pa5
	dec hl
	ld (PX),hl
	call JLEFTC
	call pfree
	jr nz,pa3
	ld hl,(PX)
	inc hl
	ld (PX),hl
	call JRIGHTC
; and to the right, with the colour
pa5:	ld hl,0
	ld (PRUN),hl
pa6:	call pfree
	jr z,pa7
	call JSETC
	ld hl,(PRUN)
	inc hl
	ld (PRUN),hl
	ld de,(PX)
	add hl,de
	call atedge
	jr nc,pa7
	call JRIGHTC
	jr pa6
; The lines above and below: where there's something to do again
pa7:	pop de
	push de
	ld a,e
	or a
	jr z,pa7b
	dec e
	call pline
pa7b:	pop de
	push de
	inc e
	ld a,(SCRMOD)
	cp 5
	ld a,212
	jr nc,pa7c
	ld a,(SCRMOD)
	cp 3
	ld a,192
	jr nz,pa7c
	ld a,48
pa7c:	cp e
	call nz,pline
	call breakx
	jr nc,pa8
	pop de
	pop hl
	ret
pa8:	pop de
	jp pa2
pa9:	pop hl
	ret
; Carry while HL is on the screen
atedge:	ld a,(SCRMOD)
	cp 3
	jr nz,ae1
	ld a,l
	cp 64
	ret
ae1:	ld de,256
	cp 6
	jr z,ae2
	cp 7
	jr nz,ae3
ae2:	ld de,512
ae3:	rst 20h
	ret
; Z when it's the border's or done
pfree:	call JREADC
	ld hl,PBORD
	cp (hl)
	ret z
	inc hl
	cp (hl)
	ret
pline:	ld bc,(PX)
	push de
	push bc
	call JMAPXYC
	pop bc
	pop de
	ld hl,(PRUN)
	xor a			; whether the one before was free
pn1:	push hl
	push af
	call pfree
	jr z,pn3
	pop af
	or a
	call z,pnew
	ld a,1
	jr pn4
pn3:	pop af
	xor a
pn4:	push af
	push bc
	push de
	call JRIGHTC
	pop de
	pop bc
	inc bc
	pop af
	pop hl
	dec hl
	inc h
	dec h
	jr nz,pn1
	inc l
	dec l
	jr nz,pn1
	ret
pnew:	ld hl,(PTOP)
	ld (hl),c
	inc hl
	ld (hl),b
	inc hl
	ld (hl),e
	inc hl
	ld (PTOP),hl
	ld bc,100
	push hl
	add hl,bc
	or a
	sbc hl,sp
	pop hl
	jp nc,omerr
	ld bc,-3
	add hl,bc
	ld c,(hl)
	inc hl
	ld b,(hl)
	ret

; --- DRAW. Its string is read as a voice's is, with IX
DVOICE	equ PARM1+58		; to +37
DPREF	equ PARM1+96		; bit 0: it doesn't draw; bit 1: it goes back
	chunk
drawstt:
	call wantgraph
	call frmevl
	push hl
	call frestr
	ld ix,DVOICE
	call vstring
	ld a,(DRWFLG)
	or a
	jr nz,dw0
	ld a,(FORCLR)
	call JSETATR
dw0:	xor a
	ld (LGOP),a
dw1:	ld (DPREF),a
dw2:	call pchar
	jr c,dw9
	cp ';'
	jr z,dw2
	ld hl,dcmds
	ld b,dcmdsn
dw3:	cp (hl)
	inc hl
	jr z,dw4
	inc hl
	inc hl
	djnz dw3
	jp fcer
dw4:	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld de,dw5
	push de
	push hl
	ld a,b
	ld de,1
	cp 5			; (B, N, M and X have none)
	call nc,pnum1
	ret
dw5:	xor a
	jr dw1
dw9:	pop hl
	ret
pnum1:	push de
	call pnum
	pop hl
	ret nc
	ex de,hl
	ret
dcmds:	db 'U'
	dw dup
	db 'D'
	dw ddown
	db 'L'
	dw dleft
	db 'R'
	dw dright
	db 'E'
	dw dupr
	db 'F'
	dw ddownr
	db 'G'
	dw ddownl
	db 'H'
	dw dupl
	db 'A'
	dw dangle
	db 'C'
	dw dcolor
	db 'S'
	dw dscale
	db 'B'
	dw dblank
	db 'N'
	dw dback
	db 'M'
	dw dmove
	db 'X'
	dw pexec
dcmdsn	equ 15
dangle:	ld a,e
	and 3
	ld (DRWANG),a
	ret
dcolor:	ld a,e
	call JSETATR
	ld a,1
	ld (DRWFLG),a
	ret
dscale:	ld a,e
	ld (DRWSCL),a
	ret
dblank:	ld b,1
	jr db1
dback:	ld b,2
db1:	pop hl
	ld a,(DPREF)
	or b
	jp dw1
dup:	call dneg
	ld bc,0
	jr drel
ddown:	ld bc,0
	jr drel
dleft:	call dneg
	jr dr1
dright:
dr1:	ld b,d
	ld c,e
	ld de,0
	jr drel
dupr:	ld b,d
	ld c,e
	call dneg
	jr drel
ddownr:	ld b,d
	ld c,e
	jr drel
ddownl:	push de
	call dneg
	ld b,d
	ld c,e
	pop de
	jr drel
dupl:	call dneg
	ld b,d
	ld c,e
	jr drel
dneg:	ex de,hl
	call minushl
	ex de,hl
	ret
dmove:	call pchar
	jp c,fcer
	cp '+'
	jr z,dm1
	cp '-'
	jr z,dm1
	call pback
	call pnum
	jp c,fcer
	push de
	call dcomma
	call pnum
	jp c,fcer
	pop bc
	jr dabs
dm1:	call dsigned
	push de
	call dcomma
	call pchar
	jp c,fcer
	cp '+'
	jr z,dm2
	cp '-'
	jr z,dm2
	call pback
	ld a,'+'
dm2:	call dsigned
	pop bc
; By BC across and DE down, times the scale and turned
drel:	ld h,d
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
; To BC and DE
dabs:	push bc
	push de
	call setxy2
	ld bc,(GRPACX)
	ld de,(GRPACY)
	call setxy1
	ld a,(DPREF)
	rrca
	jr c,da1
	push ix
	call aline
	pop ix
da1:	pop de
	pop bc
	ld a,(DPREF)
	bit 1,a
	ret nz
	ld (GRPACX),bc
	ld (GRPACY),de
	ld (GXP),bc
	ld (GYP),de
	ret
dcomma:	call pchar
	jp c,fcer
	cp ','
	ret z
	jp fcer
dsigned:
	push af
	call pnum
	jp c,fcer
	pop af
	cp '-'
	jp z,dneg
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

; --- The screen itself
	chunk
screenstt:
	cp ','
	jr z,sc1
	call getb
	if MSX2
	cp 9
	else
	cp 4
	endif
	jp nc,fcer
	push hl
	push af
	ld a,(SCRMOD)
	cp 2
	pop bc
	ld a,b
	call c,sclk
	call 5Fh
	xor a
	ld (DRWFLG),a
	pop hl
sc1:	call argnext
	ret z
	jr c,sc2
	cp 4
	jp nc,fcer
	push hl
	ld c,a
	ld a,(RG1SAV)
	and 0FCh
	or c
	ld b,a
	ld c,1
	call 47h
	call 69h
	pop hl
sc2:	call argnext
	ret z
	jr c,sc3
	ld (CLIKSW),a
sc3:	call argnext
	ret z
	jr c,sc4
	dec a
	cp 2
	jp nc,fcer
	call setbaud
sc4:	call argnext
	ret z
	jr c,sc6
	ld (0F417h),a
sc6:	call argnext
	ret z
	ret c
	if MSX2
	push hl
	ld c,a
	and 1
	rlca
	rlca
	rlca
	ld b,a
	ld a,c
	and 2
	add a,a
	or b
	ld b,a
	ld a,(RG8SAV+1)
	and 0F3h
	or b
	ld b,a
	ld c,9
	call 47h
	pop hl
	endif
	ret
; The tape's speed: A 0 for 1200 baud, 1 for 2400
setbaud:
	push hl
	ld hl,baud1
	or a
	jr z,sc5
	ld hl,baud2
sc5:	ld de,0F406h
	ld bc,5
	ldir
	pop hl
	ret
baud1:	db 53h,5Ch,26h,2Dh,15
baud2:	db 25h,2Dh,14,16h,31
sclk:	ret
; What's behind the next comma: Z at the end, carry when there's nothing, else A
argnext:
	call chrgot
	ret z
	rst 8
	db ','
	jr z,an2
	cp ','
	scf
	ret z
	call getb
	or a
	ld a,e
	jr nz,an1
	inc a			; (not Z)
	ld a,e
an1:	ccf
	ccf
	ret
an2:	jp z,synerr
	ret

colorstt:
	if MSX2
	cp TEQ
	jp z,colorset
	cp 0C7h
	jp z,colorspr
	endif
	ld de,FORCLR
	ld b,3
	cp ','
	jr z,cs2
	jr cs1
cs0:	call chrgot
	jr z,cs9
	rst 8
	db ','
	jr z,cs9
	cp ','
	jr z,cs2
cs1:	push bc
	push de
	call getb
	pop de
	pop bc
	push af
	ld a,(SCRMOD)
	cp 8
	jr z,cs3
	pop af
	cp 16
	jp nc,fcer
	push af
cs3:	pop af
	ld (de),a
cs2:	inc de
	djnz cs0
cs9:	push hl
	ld a,(SCRMOD)
	call 62h
	pop hl
	ret
clsstt:	ret nz
	push hl
	xor a
	call 0C3h
	pop hl
	ret
widthstt:
	call getb
	or a
	jp z,fcer
	ld c,a
	ld a,(SCRMOD)
	or a
	ld a,c
	jr nz,wd1
	if MSX2
	cp 81
	else
	cp 41
	endif
	jp nc,fcer
	ld (LINL40),a
	jr wd2
wd1:	cp 33
	jp nc,fcer
	ld (LINL32),a
wd2:	ld a,(SCRMOD)
	cp 2
	ret nc
	push hl
	call 5Fh
	pop hl
	ret
locatestt:
	ld de,(CSRY)
	push de
	cp ','
	jr z,lo1
	call getb
	inc a
	pop de
	ld d,a
	push de
	call chrgot
	jr z,lo3
lo1:	rst 8
	db ','
	cp ','
	jr z,lo2
	call getb
	inc a
	pop de
	ld e,a
	push de
	call chrgot
	jr z,lo3
lo2:	rst 8
	db ','
	call getb
	push hl
	or a
	ld a,1Bh
	rst 18h
	ld a,'x'
	jr z,lo2b
	ld a,'y'
lo2b:	rst 18h
	ld a,'5'
	rst 18h
	pop hl
lo3:	ex (sp),hl
	call 0C6h
	pop hl
	ret
beepstt:
	ret nz
	push hl
	call 0C0h
	pop hl
	ret

; --- The function keys
	chunk
keystt:	cp TON
	jr z,ky1
	cp TOFF
	jr z,ky2
	cp 93h			; LIST
	jr z,ky3
	cp '('
	jp z,ky5
	call getb
	dec a
	cp 10
	jp nc,fcer
	call keyat
	push de
	call chrgot
	rst 8
	db ','
	call frmevl
	pop de
	push hl
	push de
	call frestr
	pop de
	ld c,(hl)
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,c
	cp 16
	jr c,ky6
	ld a,15
ky6:	ld b,a
	ld c,16
	or a
	jr z,ky8
ky7:	ld a,(hl)
	inc hl
	ld (de),a
	inc de
	dec c
	djnz ky7
ky8:	xor a
	ld (de),a
	inc de
	dec c
	jr nz,ky8
	ld a,(SCRMOD)
	cp 2
	call c,0C9h
	pop hl
	ret
ky1:	call 0CFh
	jr ky4
ky2:	call 0CCh
ky4:	rst 10h
	ret
keyat:	add a,a			; DE where key A's text is
	add a,a
	add a,a
	add a,a
	ld e,a
	ld d,0
	push hl
	ld hl,FNKSTR
	add hl,de
	ex de,hl
	pop hl
	ret
ky3:	rst 10h
	push hl
	ld hl,FNKSTR
	ld b,10
kl1:	push hl
	ld c,16
kl2:	ld a,(hl)
	inc hl
	or a
	jr z,kl4
	cp 32
	jr nc,kl3
	ld a,' '
kl3:	rst 18h
	dec c
	jr nz,kl2
kl4:	call crlf
	pop hl
	ld de,16
	add hl,de
	djnz kl1
	pop hl
	ret
ky5:	inc hl
	call getb
	push af
	rst 8
	db ')'
	pop af
	dec a
	cp 10
	jp nc,fcer
	ld de,TKEY
; ON, OFF or STOP for the event that's A on from DE
trapnum:
	push hl
	ld c,a
	add a,a
	add a,c
	ld l,a
	ld h,0
	add hl,de
	ex de,hl
	pop hl
	jp trapset
strigstt:			; (behind its FFh)
	rst 10h
	rst 8
	db '('
	call getb
	push af
	rst 8
	db ')'
	pop af
	cp 5
	jp nc,fcer
	ld de,TRSTRIG
	jr trapnum
intervalstt:
	call isinterval
	jp nz,synerr
	call chrgot
	ld de,TRINT
	jp trapset

; --- Sprites
	chunk
spritestt:
	cp TON
	jr z,sr1
	cp TOFF
	jr z,sr1
	cp TSTOP
	jr z,sr1
	call spritenum
	push de
	rst 8
	db TEQ
	call frmevl
	pop de
	push hl
	push de
	call frestr
	pop de
	ld c,(hl)
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	call 8Ah
	ld b,a
sr2:	ld a,c			; (what isn't there is empty)
	or a
	jr z,sr3
	dec c
	ld a,(hl)
	inc hl
sr3:	ex de,hl
	push bc
	call WVRAM
	pop bc
	ex de,hl
	inc de
	djnz sr2
	pop hl
	ret
sr1:	ld de,TRSPR
	jp trapset
; $(n): DE where its pattern is
spritenum:
	rst 8
	db '$'
	rst 8
	db '('
	call getb
	push af
	rst 8
	db ')'
	call 8Ah
	cp 32
	pop bc
	jr nz,sn1
	ld a,b
	cp 64
	jp nc,fcer
sn1:	push hl
	ld a,b
	call 84h
	ex de,hl
	pop hl
	jp chrgot
spritefn:
	call spritenum
	push hl
	push de
	call 8Ah
	push af
	call makestr
	pop bc
	pop hl
sf1:	push bc
	call RVRAM
	pop bc
	ld (de),a
	inc de
	inc hl
	djnz sf1
	call putstr
	pop hl
	ret
; PUT SPRITE number,(x,y),colour,pattern
SPN	equ PARM1+58
SPC	equ PARM1+59
SPP	equ PARM1+60
putsprite:
	rst 10h
	call getb
	cp 32
	jp nc,fcer
	ld (SPN),a
	push hl
	call 87h
	ld de,PARM1+62		; what it has now
	ld b,4
ps1:	push bc
	call RVRAM
	ld (de),a
	pop bc
	inc hl
	inc de
	djnz ps1
	pop hl
	call chrgot
	jp z,synerr
	rst 8
	db ','
	cp ','
	jr z,ps4
	call coord
	push hl
	ld h,b
	ld l,c
	ld bc,256
	ld a,(SCRMOD)
	cp 6
	jr z,ps2
	cp 7
	jr nz,ps3
ps2:	srl h
	rr l
ps3:	ld a,(PARM1+65)
	and 7Fh
	bit 7,h
	jr z,ps5
	push de
	ld de,32
	add hl,de
	pop de
	or 80h
ps5:	ld (PARM1+65),a
	ld a,l
	ld (PARM1+63),a
	ld a,e
	ld (PARM1+62),a
	pop hl
ps4:	call argnext
	jr z,ps8
	jr c,ps6
	cp 16
	jp nc,fcer
	ld c,a
	if MSX2
	ld a,(SCRMOD)
	cp 4
	jr nc,ps7
	endif
	ld a,(PARM1+65)
	and 80h
	or c
	ld (PARM1+65),a
	jr ps6
	if MSX2
ps7:	push hl
	ld a,(PARM1+65)
	and 80h
	or c
	call spritecolor
	pop hl
	endif
ps6:	call argnext
	jr z,ps8
	jp c,synerr
	push af
	call 8Ah
	cp 32
	pop bc
	ld a,b
	jr nz,ps9
	add a,a
	add a,a
ps9:	ld (PARM1+64),a
ps8:	push hl
	ld a,(SPN)
	call 87h
	ld de,PARM1+62
	ld b,4
	if MSX2
	ld a,(SCRMOD)		; (sprites with a colour for each line have none here)
	cp 4
	jr c,ps10
	dec b
ps10:
	endif
ps11:	push bc
	ld a,(de)
	call WVRAM
	pop bc
	inc hl
	inc de
	djnz ps11
	pop hl
	ret
	if MSX2
; Sprite SPN's 16 lines in colour A
spritecolor:
	push af
	call sprcolors
	pop af
	ld bc,16
	jp 16Bh
; HL where sprite SPN's lines' colours are
sprcolors:
	ld a,(SPN)
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	ld de,(ATRBAS)
	add hl,de
	ld de,-512
	add hl,de
	ret
	endif

; --- The chips and the memory
	chunk
vpokestt:
	call vaddr
	push de
	call combyt
	pop de
	push hl
	ex de,hl
	call WVRAM
	pop hl
	ret
vaddr:	call frmevl
	push hl
	call frcadr
	ex de,hl
	pop hl
	ld a,(SCRMOD)
	cp 5
	ret nc
	ld a,d
	cp 40h
	ret c
	jp fcer
vpeekfn:
	call frcadr
	call RVRAM
	jp fnbyte
pokestt:
	call frmqnt
	push de
	call combyt
	pop de
	ld (de),a
	ret
outstt:	call frmqnt
	push de
	call combyt
	pop bc
	out (c),a
	ret
waitstt:
	call frmqnt
	push de
	call combyt
	pop bc
	push bc
	ld d,a
	ld e,0
	push de
	call chrgot
	pop de
	jr z,wt1
	push de
	call combyt
	pop bc
	ld d,b
	ld e,a
wt1:	pop bc
wt2:	in a,(c)
	xor e
	and d
	ret nz
	push hl
	push de
	push bc
	call breakkey
	pop bc
	pop de
	pop hl
	jr wt2
soundstt:
	call getb
	cp 14
	jp nc,fcer
	push af
	call combyt
	ld e,a
	pop af
	push hl
	cp 7
	jr nz,so1
	ld c,a
	ld a,e			; (the two ports stay as they're to be)
	and 3Fh
	or 80h
	ld e,a
	ld a,c
so1:	call 93h
	pop hl
	ret
motorstt:
	ld b,255
	jr z,mo1
	inc b
	cp TOFF
	jr z,mo2
	inc b
	rst 8
	db TON
	dec hl
mo2:	rst 10h
mo1:	ld a,b
	jp 0F3h
timestt:
	rst 8
	db TEQ
	call frmqnt
	ld (JIFFY),de
	ret
; VDP(n) and BASE(n)
vdpnum:	call paren
	push hl
	call frcint
	ex de,hl
	pop hl
	ret
vdpstt:	call vdpnum
	push de
	rst 8
	db TEQ
	call getb
	pop bc
	push hl
	ld b,a
	ld a,c
	if MSX2
	cp 8
	jr c,vs1
	jr z,vs2
	dec c			; VDP(9) on are registers 8 on
	cp 25
	jr c,vs1
	sub 33
	cp 14
	jr c,vs1
vs2:	jp fcer
	else
	cp 8
	jp nc,fcer
	endif
vs1:	call 47h
	pop hl
	ret
vdpfn:	call vdpnum
	push hl
	ld a,d
	if MSX2
	or a
	jr z,vf1
	ld a,e			; VDP(-1) on are the other status registers
	neg
	cp 10
	jp nc,fcer
	call vdpsta
	jr vf9
vf1:	ld a,e
	cp 8
	jr z,vf2
	jr c,vf3
	cp 25
	jp nc,fcer
	ld hl,RG8SAV-9
	jr vf4
	else
	or a
	jp nz,fcer
	ld a,e
	cp 8
	jr z,vf2
	jp nc,fcer
	endif
vf3:	ld hl,RG0SAV
vf4:	add hl,de
	ld a,(hl)
	jr vf9
vf2:	ld a,(STATFL)
vf9:	call fnbyte
	pop hl
	ret
basestt:
	call vdpnum
	push de
	rst 8
	db TEQ
	call frmqnt
	pop bc
	push hl
	ld a,c
	cp 20
	jp nc,fcer
	call baseat
	ld (hl),e
	inc hl
	ld (hl),d
	ld a,c			; the screen that's there now is put there
	ld b,-1 and 0FFh
bs1:	inc b
	sub 5
	jr nc,bs1
	ld a,(SCRMOD)
	cp b
	jr nz,bs2
	ld hl,bs2
	push hl
	or a
	jp z,78h
	dec a
	jp z,7Bh
	dec a
	jp z,7Eh
	jp 81h
bs2:	pop hl
	ret
baseat:	ld hl,TXTNAM
	ld b,0
	add hl,bc
	add hl,bc
	ret
basefn:	call vdpnum
	push hl
	ld a,e
	cp 20
	jr nc,bf1
	ld c,e
	call baseat
bf2:	ld e,(hl)
	inc hl
	ld d,(hl)
	ex de,hl
	call fnword
	pop hl
	ret
bf1:
	if MSX2
	cp 45
	jp nc,fcer
	sub 20
	cp 5
	jr c,bf3
	cp 15
	jr c,bf4		; (screen 6's are where screen 5's are, and 8's where 7's)
	ld c,5
	jr bf4b
bf4:	ld c,0
bf4b:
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
	jp fcer
	endif

; --- Memory
	chunk
clearstt:
	jp z,clearc
	call posint
	push de
	call chrgot
	jr z,cl1
	rst 8
	db ','
	call frmqnt
	push hl
	ld hl,(HIMEM)
	rst 20h
	jr z,cl0
	ld hl,0F380h
	rst 20h
	jp c,fcer
	ld (HIMEM),de
cl0:	pop hl
cl1:	pop de
cl2:	push hl
	call closeall
	call setmem
	pop hl
	jp clearc
maxstt:	rst 8			; MAXFILES=
	db 0B7h
	rst 8
	db TEQ
	call getb
	cp 16
	jp nc,fcer
	push hl
	push af
	call closeall
	pop af
	ld (MAXFIL),a
	ld hl,(MEMSIZ)
	ld de,(STKTOP)
	or a
	sbc hl,de
	ex de,hl
	call setmem
	pop hl
	jp clearc
runstt:	jr z,ru1
	call isline
	jp nz,runfile
	call linget
	ld (TEMP2),de
	call runc
	ld de,newstt
	push de
	ld de,(TEMP2)
	ld hl,-1
	ld (CURLIN),hl
	jp gotode
ru1:	jp runc

; --- PLAY
playstt:
	ld ix,VCBA
	ld b,3
py1:	push bc
	push ix
	ld a,(hl)
	or a
	jr z,py4
	cp ':'
	jr z,py4
	cp ','
	jr z,py3
	call frmevl
	call wantstr
	pop ix
	ld de,(DAC+2)
	ld (ix+3),e
	ld (ix+4),d
	ld (ix+5),1
	jr py5
py3:	pop ix
	ld (ix+5),0
py5:	ld de,37
	add ix,de
	pop bc
	call chrgot
	cp ','
	jr nz,py6
	rst 10h
	jr py7
py6:	ld a,0
py7:	djnz py1
	jr py8
py4:	pop ix
	ld (ix+5),0
	ld de,37
	add ix,de
	pop bc
	djnz py1
py8:	call chrgot
	jp nz,synerr
	ld ix,VCBA
	ld b,3
py9:	push bc
	ld a,(ix+5)
	or a
	ld a,0
	ld (ix+MLEFT),a
	jr z,py10
	push hl
	ld l,(ix+3)
	ld h,(ix+4)
	push hl
	call vstring
	pop hl
	pop hl
py10:	ld (ix+5),1
	ld de,37
	add ix,de
	pop bc
	djnz py9
	push hl
	ld hl,TEMPST
	ld (TEMPPT),hl
	pop hl
	jp playall
; IX's string is the one described at HL
vstring:
	ld a,(hl)
	inc hl
	ld (ix+MLEFT),a
	ld a,(hl)
	inc hl
	ld (ix+MAT),a
	ld a,(hl)
	ld (ix+MAT+1),a
	ld (ix+MDEEP),0
	ret
; X: the string of the variable that's named is read first, and then what's left of this one
pexec:	call pname
	call wantstr
	ld a,(ix+MDEEP)
	cp 5
	jp nc,omerr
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
	ld b,(ix+MDEEP)
	ld hl,(DAC+2)
	call vstring
	ld (ix+MDEEP),b
	ret
; The string's done: Z when it was the first one, else what was left is
pexit:	ld a,(ix+MDEEP)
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
; What the name up to a semicolon has, to DAC
pname:	ld de,FBUFFR
	ld b,40
pq1:	push de
	push bc
	call pchar
	pop bc
	pop de
	jp c,fcer
	cp ';'
	jr z,pq2
	ld (de),a
	inc de
	djnz pq1
	jp fcer
pq2:	xor a
	ld (de),a
	push ix
	ld hl,FBUFFR
	call frmevl
	pop ix
	ret
