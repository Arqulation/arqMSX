; arqMSX's open BIOS: BASIC's part in the main ROM's third 16 KB. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; It's in slot 0 at 8000h, where BASIC has its program: so what's there reads and writes C000h and up only, and has a stack
; of its own. What it's called by, here, goes back to its own caller. All registers go there and come back

XHL	equ PARM1+90
XSP	equ PARM1+92
XSLOTS	equ PARM1+94		; what was in A8h, or 0 while the RAM's there
ROMVARS	equ PARM1+96		; where a cartridge's program has its variables, when that's C000h or more
XSTACK	equ BUF+258
WORDB	equ PARM1+16
	chunk
baseset: call xrom
	dw xbaseset
pitch:	call xrom
	dw xpitch
pperiod:	call xrom
	dw xpperiod
	if MSX2
pbytes: call xrom
	dw xpbytes
plines: call xrom
	dw xplines
cspan:	call xrom
	dw xcspan
setpage: call xrom
	dw xsetpage
spside: call xrom
	dw xspside
sprcolors: call xrom
	dw xsprcolors
spritecolor: call xrom
	dw xspritecolor
	endif
fintype: push af			; (the program's lines are read from in there too)
	ld a,(XSLOTS)
	or a
	jr z,ft1
	pop af
	jp xfintype
ft1:	pop af
	call xrom
	dw xfintype
spat:	call xrom
	dw xspat
spplace: call xrom
	dw xspplace
spattern: call xrom
	dw xspattern
spwrite: call xrom
	dw xspwrite
colorof: call xrom
	dw xcolorof
setzones: call xrom
	dw xsetzones
tangent:	call xrom
	dw xtangent
cosine:	call xrom
	dw xcosine
sine:	call xrom
	dw xsine
arctan:	call xrom
	dw xarctan
logarith:	call xrom
	dw xlogarith
expo:	call xrom
	dw xexpo
dvloop:	ld a,(XSLOTS)		; a part that's there already divides too
	or a
	jp nz,xdvloop
	call xrom
	dw xdvloop
sqroot:	call xrom
	dw xsqroot
power:	call xrom
	dw xpower
intexp:	call xrom
	dw xintexp
circang: call xrom
	dw xcircang
circasp: call xrom
	dw xcircasp
pdown:	call xrom
	dw xpdown
pexit:	call xrom
	dw xpexit
notelen: call xrom
	dw xnotelen
packet:	call xrom
	dw xpacket
vbuf:	call xrom
	dw xvbuf
vdpof:	call xrom
	dw xvdpof
baseof:	call xrom
	dw xbaseof
turned:	call xrom
	dw xturned
nmdrive: call xrom
	dw xnmdrive
nmcheck: call xrom
	dw xnmcheck
fcbname: call xrom
	dw xfcbname
swapname: call xrom
	dw xswapname
fixer:	call xrom
	dw xfixer
intfn:	call xrom
	dw xintfn
cystart: call xrom
	dw xcystart
cynext:	call xrom
	dw xcynext
filelen: call xrom
	dw xfilelen
notraps: call xrom
	dw xnotraps
pdlfn:	call xrom
	dw xpdlfn
padfn:	call xrom
	dw xpadfn
random:	call xrom
	dw xrandom
pufout:	call xrom
	dw xpufout
foutb:	call xrom
	dw xfoutb
fouto:	call xrom
	dw xfouto
fouth:	call xrom
	dw xfouth
findmsg: call xrom
	dw xfindmsg
rdtext:	call xrom
	dw xrdtext
	chunk
saymsg:	call findmsg
	jr prt3
hellomsg: ld hl,hello
	call prt3
prfree:	ld hl,(STKTOP)
	ld de,(STREND)
	or a
	sbc hl,de
	call prhl
	ld hl,bytesfree
; Text in the third part
prt3:	call rdtext
	ret z
	rst 18h
	jr prt3
	chunk
aline:	call xrom
	dw xaline
rect:	call xrom
	dw xrect
fillrect:	call xrom
	dw xfillrect
circle2: call xrom
	dw xcircle2
blregs:	call xrom
	dw xblregs
circle:	call xrom
	dw xcircle
paintrun:	call xrom
	dw xpaintrun
pmap:	call xrom
	dw xpmap
span:	call xrom
	dw xspan
prows:	call xrom
	dw xprows
wordof:	call xrom
	dw xwordof
romslot:	call xrom
	dw xromslot
	chunk 0
; This one's text can be all of BUF: so the stack's elsewhere
crunch:
	xor a
	ld d,a
	ld e,a
	call HCRUN
	di
	ld (XSP),sp
	ld sp,0F74Eh+100	; (PARM2: nothing's worked out now)
	in a,(SLTSEL)
	ld (XSLOTS),a
	and 0CFh
	out (SLTSEL),a
	call xcrunch
	call xout
	ld sp,(XSP)
	ei
	ret
	if PARTS
	low
	else
	chunk 2680h
	endif
; An interrupt while BASIC's third part is there: a program's own routine can be in the RAM that it's instead of
kin:	push bc
	in a,(SLTSEL)
	ld b,a
	ld a,(XSLOTS)
	xor b
	and 0CFh		; (it's that only when no other page differs)
	jr nz,kin1
	ld a,(XSLOTS)
	and 30h
	jr z,kin1
	or b
	out (SLTSEL),a
	call keyint1
	di
	in a,(SLTSEL)
	and 0CFh
	out (SLTSEL),a
	pop bc
	pop af
	ei
	ret
kin1:	pop bc
	pop af
	jp keyint1
	chunk 0
xrom:	ld (XHL),hl
	pop hl
	push af
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	pop af
	ld (XSP),sp
	ld sp,XSTACK
	push hl
	push af
	di
	in a,(SLTSEL)
	ld (XSLOTS),a
	and 0CFh
	out (SLTSEL),a
	ei
	pop af
	ld hl,xback
	ex (sp),hl
	push hl
	ld hl,(XHL)
	ret
xback:	call xout
	ld sp,(XSP)
	ei
	ret
; The RAM is back, when it wasn't
xout:	push af
	ld a,(XSLOTS)
	or a
	jr z,xout1
	di
	out (SLTSEL),a
	xor a
	ld (XSLOTS),a
xout1:	pop af
	ret
