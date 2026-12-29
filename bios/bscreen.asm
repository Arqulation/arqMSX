; arqMSX's open BIOS: BASIC's statements for the screen. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
	local
; To and from the video memory, all of it on an MSX2
	if MSX2
RVRAM	equ 174h
WVRAM	equ 177h
RVADDR	equ 16Eh
WVADDR	equ 171h
	else
RVRAM	equ 4Ah
WVRAM	equ 4Dh
RVADDR	equ 50h
WVADDR	equ 53h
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
JFETCHC	equ 114h
JSTOREC	equ 117h
DRWFLG	equ 0FCBBh
DRWSCL	equ 0FCBCh
DRWANG	equ 0FCBDh
GXP	equ 0FCB3h
GYP	equ 0FCB5h
LGOP	equ 0FB02h
LGKEPT	equ PARM1+47

; --- Where: (x,y), or STEP(x,y) from the last one. BC and DE, which are the last one from then on
	chunk
coordat:
	cp '@'			; (some let that be there)
	call z,chrgtr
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
	ld b,85
gn9:	djnz gn9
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
	jp z,moerr
	if MSX2
	cp ','			; (PUT KANJI's mode can be behind none)
	ret z
	endif
; AND, OR, XOR, PSET and PRESET, or with a T in front
opername:
	if MSX2
	ld c,8
	cp 0D9h			; (TOR is TO and an R by now, and TAND is TAN and a D)
	ld b,2
	ld d,'R'
	jr z,on0
	inc a
	jr nz,on0b
	rst 10h
	cp 8Dh
	jp nz,synerr
	dec b
	ld d,'D'
on0:	rst 10h
	cp d
	jr z,on2
	jp synerr
on0b:	dec a
	ld c,0
	cp 'T'
	jr nz,on1
	rst 10h
	ld c,8
on1:	push hl
	push bc
	ld hl,ops
	ld bc,5
	cpir
	jp nz,synerr
	ld a,4
	sub c
	pop bc
	pop hl
	ld b,a
on2:	ld a,b
	or c
	ld (LGOP),a
	rst 10h
	ret
ops:	db 0C2h,0F6h,0F7h,0F8h,0C3h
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
	if MSX2
	inc a
	jr nz,pf1
	call is10
	jr nz,pf1
	dec h			; (-1)
	endif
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
	call nz,coordat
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
; From machine code: BC and DE one end, GXP and GYP the other, and ATRBYT the colour. HL stays
boxat:	ld a,2
	jr lineby
lineat:	xor a
	jr lineby
rectat:	ld a,1
lineby:	push hl
	call setxy2
	ld bc,(GXP)
	ld de,(GYP)
	call setxy1
	pop hl
	push hl
	or a
	jr z,ln4
	dec a
	jr z,ln5
	call fillrect
	jr ln6
setxy1:	ld (LINEX1),bc
	ld (LINEY1),de
	ret
setxy2:	ld (LINEX2),bc
	ld (LINEY2),de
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
CLINE	equ PARM1+46		; (a byte) bits 0 and 1: a line from the middle to its start and its end
CAT	equ PARM1+48
	chunk
circlestt:
	call wantgraph
	call coordat
	ld (CX),bc
	ld (CY),de
	rst 8
	db ','
	call getint
circle1:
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
	call circasp
	ld (CTALL),a
	ld (CASP),hl
	pop hl
	jr ci6
ci5:	push hl
	ld hl,(ASPCT2)
	xor a
	cp h
	jr z,ci5b
	ld hl,(ASPCT1)
	inc a
ci5b:	ld (CTALL),a
	ld (CASP),hl
	pop hl
ci6:	call chrgot
	jp nz,synerr
	push hl
	call circle
	if MSX2
	jp pa9
lgback:	ld a,(LGKEPT)
	ld (LGOP),a
	ret
	else
	pop hl
	ret
	endif
circin:	push hl
	call circle2
	pop hl
	ret
colorarg1:
	ld e,a
	if MSX2
	ld a,(LGOP)		; (it's back after the statement)
	ld (LGKEPT),a
	endif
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
	call circang
	ex de,hl
	pop hl
	ld (hl),e
	inc hl
	ld (hl),d
	pop hl
	call chrgot
	ret
root2:	db 64,70h,71h,06h,78h,11h,86h,55h
; --- PAINT (x,y),colour,border
PBORD	equ PARM1+50
PCOL	equ PARM1+51
PX	equ PARM1+52
PRUN	equ PARM1+54
PLEFT	equ PARM1+88
PTOP	equ PARM1+56		; the places still to do, x and y each, are kept above the variables
	chunk
paintstt:
	call wantgraph
	call coordat
	push bc
	push de
	ld a,(FORCLR)
	call colorarg1
	ld a,(ATRBYT)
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
paint1:	ld a,(ATRBYT)
	ld (PCOL),a
	ld hl,(STREND)
	ld (PTOP),hl
	ld a,255		; (no line's been painted yet)
	ld (PARM1+67),a
	ld (PARM1+72),a
	ld (PARM1+77),a
	call JSCALXY
	jp nc,fcer
	if MSX2
	call chknew
	jr c,pt1
	ld ix,022Dh		; (the sub-ROM does all of it there)
	call extrom
	jp c,omerr
	jp pa9
pt1:
	endif
	call pnew
	jp panext
paintat:
	ld a,(0FCB2h)
	ld (PBORD),a
	push hl
	jr paint1
	chunk
circleat:
	ld bc,(0FCB3h)
	ld (CX),bc
	ld bc,(0FCB5h)
	ld (CY),bc
	jp circle1
	chunk
panext:	ld hl,(PTOP)
	ld de,(STREND)
	rst 20h
	jr z,pa9
	dec hl
	ld e,(hl)
	dec hl
	ld b,(hl)
	dec hl
	ld c,(hl)
	ld (PTOP),hl
	ld d,0
	push de
	call paintrun
	jr z,pa8
; The lines above and below: where there's something to do again
	pop de
	push de
	ld a,e
	dec e
	or a
	call nz,pline
	pop de
	push de
	inc e
	call prows
	cp e
	call nz,pline
	call breakx
	jr nc,pa8
	pop de
pa9:	pop hl
	if MSX2
	jp lgback
	else
	ret
	endif
pa8:	pop de
	jr panext
	chunk
pline:	ld bc,(PX)
	call pmap
	ld hl,(PRUN)
pn1:	ld (PLEFT),hl
	push de
	ex de,hl
	call span		; HL how far it's the same, NZ when it's free
	pop de
	call nz,pnew
	push hl
	add hl,bc
	ld b,h
	ld c,l
	pop hl
	push de
	ex de,hl
	ld hl,(PLEFT)
	or a
	sbc hl,de
	pop de
	jr nz,pn1
	ret
	chunk
pnew:	push hl
	ld hl,(PTOP)
	ld (hl),c
	inc hl
	ld (hl),b
	inc hl
	ld (hl),e
	inc hl
	ld (PTOP),hl
	push bc
	ld bc,100
	add hl,bc
	pop bc
	or a
	sbc hl,sp
	pop hl
	ret c
	jp omerr

; --- DRAW. Its string is read as a voice's is, with IX
DVOICE	equ PARM1+58		; to +37
DPREF	equ PARM1+98		; bit 0: the next move doesn't draw; bit 1: it goes back
	chunk
drawstt:
	call wantgraph
	call frmevl
	push hl
	call frestr
	ld ix,DVOICE
	call vstring
; (in the colour that was last drawn in, or COLOR's when that came after, and with the operation that was last given)
	xor a
dw1:	ld (DPREF),a
dw2:	call pchar
	jr c,dw8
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
	ld de,dw2
	push de
	push hl
	ld a,b
	cp 5			; (B, N, M and X have none)
	ret c
	push bc
	call pnum
	pop bc
	jp nc,small
	ld a,b			; it's 1 when there's none, but for A, C and S
	cp 8
	jr c,dfc
	ld de,1
	ret
dfc:	jp fcer
dw8:	call pexit
	jr nz,dw2
	pop hl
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
dangle:	jr nz,dfc
	cp 4
	jr nc,dfc
	ld (DRWANG),a
	ret
dcolor:	jr nz,dfc
	call JSETATR
	jr c,dfc
	ld a,1
	ld (DRWFLG),a
	ret
dscale:	jr nz,dfc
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
dupl:	call dneg
ddownr:	ld b,d
	ld c,e
	jr drel
ddownl:	push de
	call dneg
	ld b,d
	ld c,e
	pop de
	jr drel
dneg:	ex de,hl
	call minushl
	ex de,hl
	ret
dmove:	call pchar
	jp c,fcer
	push af
	call pback
	call dcoord
	push de
	call pchar
	jp c,fcer
	cp ','
	jp nz,fcer
	call dcoord
	pop bc
	pop af
	cp '+'			; (that's how far, when the first has a sign)
	jr z,drel
	cp '-'
	jr nz,dabs
; By BC across and DE down, times the scale and turned
drel:	call turned
; To BC and DE
dabs:	push bc
	push de
	call setxy1
	ld bc,(GRPACX)
	ld de,(GRPACY)
	call setxy2
	ld a,(DPREF)
	rrca
	jr c,da1
	push ix
	call aline
	pop ix
da1:	pop de
	pop bc
	ld hl,DPREF
	bit 1,(hl)
	ld (hl),0
	ret nz
	ld (GRPACX),bc
	ld (GRPACY),de
	ld (GXP),bc
	ld (GYP),de
	ret
dcoord:	call pnum
	ret nc
	call pchar
	jp c,fcer
	call pback
	ld de,0
	ret

; --- The screen itself
	chunk
screenstt:
	call HSCRE
	cp ','
	jr z,sc1
	call getb
	if MSX2=0
	cp 4
	jp nc,fcer
	endif
	push hl
	push af
	ld a,(SCRMOD)
	cp 2
	pop bc
	ld a,b
	call c,sclk
	if MSX2
	cp 9
	jr nc,sc00
	call 5Fh
	jr sc01
sc00:	call isplus
	ld ix,0227h
	call nc,extrom
	jp c,fcer
sc01:	call iniplt		; the standard colours, too
	else
	call 5Fh
	endif
	call setzones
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
	if MSX2
	chunk
; Carry when it isn't an MSX2+ or a later one. A stays
isplus:	ld c,a
	ld a,(002Dh)
	cp 2
	ld a,c
	ret
	endif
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
	jr z,an3
	call getb
	or a
	ld a,e
	jr nz,an1
	inc a			; (not Z)
	ld a,e
an1:	ccf
	ccf
	ret
an2:	jp moerr
an3:	or a			; (not Z)
	scf
	ret

colorstt:
	if MSX2
	jp z,colornew
	cp TEQ
	jp z,colorset
	cp 0C7h
	jp z,colorspr
	endif
	ld de,(FORCLR)		; all of them are read first: none changes when there's an error
	ld a,(FORCLR+2)
	ld c,a
	ld b,3
	ld a,(hl)
	cp ','
	jr z,cs2
	jr cs1
cs0:	call chrgot
	jr z,cs2
	rst 8
	db ','
	if MSX2
	jp z,moerr
	else
	jr nz,cs3		; (an MSX1 doesn't mind when only the first one's there)
	ld a,b
	cp 2
	jr z,cs2
	jp moerr
cs3:
	endif
	cp ','
	jr z,cs2
cs1:	push bc
	push de
	call getb
	pop de
	pop bc
	call colorof
	jp c,fcer
	ld e,a
cs2:	ld a,e			; (the next one is in E)
	ld e,d
	ld d,c
	ld c,a
	djnz cs0
	ld (FORCLR),de
	ld (FORCLR+2),a
	push hl
	ld a,(FORCLR)
	ld (ATRBYT),a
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
	call HWIDT
	or a
	jp z,fcer
	ld c,a
	ld a,(0FCB0h)		; (OLDSCR: the text screen there is or was)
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
wd2:	push hl
	ld hl,LINLEN
	ld b,(hl)
	cp b
	jr z,wd4		; (nothing at all when it's that wide already)
	ld (hl),a
	push af
	call setzones
	xor a
	ld (TTYPOS),a
	pop af
	ld c,a
	ld a,(SCRMOD)
	cp 2
	jr nc,wd4
	if MSX2
	or a
	jr nz,wd3
	ld a,40			; (80 columns are another picture)
	cp b
	sbc a,a
	ld b,a
	ld a,40
	cp c
	sbc a,a
	cp b
	ld a,0
	jr z,wd3
	call 5Fh
	call iniplt
	jr wd4
	endif
wd3:	ld a,12			; the text goes, the characters' shapes and colours stay (and a cursor shows again)
	rst 18h
wd4:	pop hl
	ret
locatestt:
	ld b,0
lo9:	djnz lo9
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
	ex (sp),hl		; the place first, or the cursor stays at the old one as well
	push af
	call 0C6h
	pop af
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
	ret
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
ky1:	push hl
	call 0CFh
	jr ky4
ky2:	push hl
	call 0CCh
ky4:	pop hl
	rst 10h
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
	call sprscr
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
	if MSX2
	pop af			; (from 64 they're behind the table when they're big)
	push hl
	else
	call 8Ah
	cp 32
	pop bc
	jr nz,sn1
	ld a,b
	cp 64
	jp nc,fcer
sn1:	push hl
	ld a,b
	endif
	call 84h
	if MSX2
	ld a,(SCRMOD)		; (up to screen 3 there are 16 KB, over and over)
	cp 4
	jr nc,sn2
	res 6,h
sn2:
	endif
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
sprscr:	ld a,(SCRMOD)
	or a
	jp z,fcer
	jp chrgot
putsprite:
	call sprscr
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
	ld (SPP),a		; (a comma: no place given)
	cp ','
	jr z,ps4
	call coordat
	push hl
	call spat
	pop hl
ps4:	call argnext
	jr z,ps8
	jr c,ps6
	ld c,a
	if MSX2
	ld a,(SCRMOD)
	cp 4
	jr nc,ps7
	endif
	ld a,c
	cp 16
	jp nc,fcer
	ld a,(PARM1+65)
	and 80h
	or c
	ld (PARM1+65),a
	push hl
	call spplace
	pop hl
	jr ps6
	if MSX2
ps7:	bit 7,c			; (40h and 20h are the lines' own marks)
	jp nz,fcer
	push hl
	call spside
	pop hl
	endif
ps6:	call argnext
	jr z,ps8
	jp c,synerr
	call spattern
ps8:	push hl
	call spwrite
	pop hl
	ret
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
	if MSX2
	call frcadr
	else
	call frcint
	endif
	ex de,hl
	pop hl
	if MSX2
	ret
	else
	ld a,d
	cp 40h
	ret c
	jp fcer
	endif
vpeekfn:
	if MSX2
	call frcadr
	else
	call frcint
	ld a,h
	cp 40h
	jp nc,fcer
	endif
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
	jr z,vs2		; (there's no 24)
	cp 29
	jr nc,vs3
	push bc
	call isplus
	pop bc
	jr nc,vs1
	jp fcer
vs3:	sub 33
	cp 15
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
	call vdpof
	jp c,fcer
	call fnbyte
	pop hl
	ret
basesteps: db 10,6,11,7,11,13
basestt:
	call vdpnum
	push de
	rst 8
	db TEQ
	call getint
	pop bc
	push hl
	ld a,c
	cp 20
	jp nc,fcer
	push af			; each table has its own steps, and lies below 4000h
	ld hl,basesteps+5
	sub 11
	cp 2
	jr c,bs3
	ld l,basesteps and 0FFh
	ld h,basesteps/256
	add a,11
bs4:	sub 5
	jr nc,bs4
	add a,5
	add a,l
	ld l,a
	jr nc,bs3
	inc h
bs3:	ld b,(hl)		; (a power of two)
	ld hl,1
bs5:	add hl,hl
	djnz bs5
	dec hl
	ld a,h
	or 0C0h
	and d
	ld b,a
	ld a,l
	and e
	or b
	jp nz,fcer
	pop af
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
	call baseof
	jp c,fcer
	call fnword
	pop hl
	ret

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
	call mf1
	pop hl
	jp clearc
; For programs: MAXFILES = A, and the stack's where it's to be then
maxfiles:
	pop hl
	ld (TEMP3),hl
	call mf1
	ld hl,(STKTOP)
	ld sp,hl
	ld de,0
	push de
	ld hl,(TEMP3)
	jp (hl)
mf1:	ld (MAXFIL),a
	ld hl,(MEMSIZ)
	ld de,(STKTOP)
	or a
	sbc hl,de
	ex de,hl
	jp setmem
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
	call HPLAY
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
	call pdown
	ld b,(ix+MDEEP)
	ld hl,(DAC+2)
	call vstring
	ld (ix+MDEEP),b
	ret
; The string's done: Z when it was the first one, else what was left is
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
