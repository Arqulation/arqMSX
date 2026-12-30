; arqMSX's open BIOS: numbers as text, for PRINT and its USING. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
	local
; DAC as text, at HL: as PRINT has it when A is 0, and by A, B and C for USING
xpufout:	or a
	jp m,using
	call signof		; (a space for the sign, or it)
	ld hl,FBUFFR+1
	ld (hl),' '
	jp p,fo1
	ld (hl),'-'
	push hl
	call negfn
	pop hl
fo1:	inc hl
	ex de,hl
	call getypr
	push de
	call m,wholedbl
	pop hl
	ld a,(DAC)
	or a
	jr nz,fo2
	ld (hl),'0'
	inc hl
	jr foend
fo2:	ld b,14			; its digits without the zeros behind them
	ld a,(VALTYP)
	cp 4
	jr nz,fo3
	push hl
	call frcdbl
	pop hl
	ld b,6
fo3:	ld a,b
	dec a
	call digit
	cp '0'
	jr nz,fo4
	djnz fo3
fo4:	ld c,0
	ld a,(DAC)
	sub 64
	ld e,a			; those before the point
	jp m,fo8
	cp 15
	jr nc,fo9
	or a
	jr z,fo7
fo5:	call fodig
	dec e
	jr nz,fo5
	ld a,c
	cp b
	jr nc,foend
fo7:	ld (hl),'.'
	inc hl
fo6:	ld a,c
	cp b
	jr nc,foend
	call fodig
	jr fo6
foend:	ld (hl),0
	ld hl,FBUFFR+1
	ret
fodig:	ld a,c
	call digit
	ld (hl),a
	inc hl
	inc c
	ret
fo8:	inc a			; .01 is as small as goes without a xpower
	jr nz,fo9
	ld (hl),'.'
	inc hl
	ld (hl),'0'
	inc hl
	jr fo6
fo9:	call fodig
	ld a,b
	dec a
	jr z,fo10
	ld (hl),'.'
	inc hl
fo11:	call fodig
	ld a,c
	cp b
	jr c,fo11
fo10:	ld a,e
	dec a
	call foexp
	jr foend
; A as a xpower: E, the sign and two digits
foexp:	ld (hl),'E'
	inc hl
	ld (hl),'+'
	or a
	jp p,fx1
	ld (hl),'-'
	neg
fx1:	inc hl
	ld (hl),'0'-1
fx2:	inc (hl)
	sub 10
	jr nc,fx2
	add a,'0'+10
	inc hl
	ld (hl),a
	inc hl
	ret

; By A: 40h commas, 20h stars in front, 10h a dollar sign, 8 a plus, 4 the sign behind it, 1 with a xpower; B places before
; the point, and C behind it with the point
UF	equ HOLD2
UB	equ HOLD2+1
UC	equ HOLD2+2
USIGN	equ HOLD2+3
UEXP	equ HOLD2+4
UAT	equ FBUFFR+25		; where the point is
using:	ld (UF),a
	ld (UC),bc		; (B is behind C)
	ld a,b
	ld (UB),a
	call signof
	ld b,' '
	rla
	jr nc,us1
	ld b,'-'
	push bc
	call negfn
	pop bc
	jr us2
us1:	ld a,(UF)
	and 8
	jr z,us2
	ld b,'+'
us2:	ld a,b
	ld (USIGN),a
	call frcdbl
	ld a,(UC)
	or a
	jr z,us3
	dec a
us3:	ld c,a			; the digits behind the point
	ld a,(UF)
	rra
	jp c,usepow
	ld a,(DAC)
	cp 79
	jr c,us3b
	ld hl,FBUFFR		; 1E14 and more: as PRINT has it, whatever the places are
	ld (hl),'%'
	push hl
	xor a
	call xpufout
	pop hl
	ret
us3b:	ld a,c
	call roundat
us3c:
	ld hl,UAT
	ld a,(DAC)
	or a
	jr z,us5
	sub 64
	jr z,us5
	jr c,us5
; The whole part, backwards from the point
	ld b,a
	ld c,0
us4:	dec b
	ld a,b
	call digit
	dec hl
	ld (hl),a
	inc c
	ld a,b
	or a
	jr z,us6
	ld a,(UF)
	and 41h			; (none with an exponent)
	cp 40h
	jr nz,us4
	ld a,c
us7:	sub 3
	jr z,us8
	jr nc,us7
	jr us4
us8:	dec hl
	ld (hl),','
	jr us4
us5:	ld a,(UC)		; a 0, when there's room besides the sign, or nothing else
	cp 2
	jr c,us5b
	call uswide
	jr z,us6
us5b:
	dec hl
	ld (hl),'0'
us6:	ld a,(UF)
	and 10h
	jr z,us9
	dec hl
	ld a,(2Ch)
	and 0F0h
	ld (hl),'$'
	jr nz,cu1
	ld (hl),5Ch		; (in Japan)
cu1:
us9:	ld a,(UF)
	and 4
	jr nz,us10
	ld a,(USIGN)
	cp ' '
	jr z,us10
	dec hl
	ld (hl),a
us10:	call uspad
; And behind the point
	push hl
	ld hl,UAT
	ld a,(UC)
	or a
	jr z,us12
	ld (hl),'.'
	inc hl
	ld b,a
	ld a,(DAC)
	or a
	jr nz,us13
	ld a,64
us13:	sub 64
	ld c,a			; the first digit's number
us14:	dec b
	jr z,us12
	ld a,c
	inc c
	or a
	jp m,us15
	call usdig
	jr us16
us15:	ld a,'0'
us16:	ld (hl),a
	inc hl
	jr us14
us12:	ld a,(UF)
	rra
	ld a,(UEXP)
	call c,foexp
	call ussign
	ld (hl),0
	pop hl
	ret
; (all digits of nothing are 0)
usdig:	push hl
	ld hl,DAC
	inc (hl)
	dec (hl)
	pop hl
	jp nz,digit
	ld a,'0'
	ret
ussign:	ld a,(UF)
	and 4
	ret z
	ld a,(USIGN)
	ld (hl),a
	inc hl
	ret
; Z when B is no more than the sign's place
uswide:	ld a,(UB)
	or a
	ret z
	ld a,(USIGN)
	cp ' '
	ld a,(UB)
	jr z,uw1
	ld b,a
	ld a,(UF)
	and 4
	ld a,b
	jr nz,uw1
	dec a
uw1:	or a
	ret
; What's at HL is filled up to B places before the point, or a % says it's more
uspad:	ld a,UAT and 0FFh
	sub l
	ld b,a
	ld a,(UB)
	sub b
	ret z
	jr c,up2
	ld b,a
	ld a,(UF)
	and 20h
	ld a,' '
	jr z,up1
	ld a,'*'
up1:	dec hl
	ld (hl),a
	djnz up1
	ret
up2:	dec hl
	ld (hl),'%'
	ret
; Half of the last of A places behind the point more
roundat:
	ld hl,DAC
	inc (hl)
	dec (hl)
	ret z
	ld b,a
	add a,(hl)
	sub 78			; (there are no digits behind the last)
	ret p
	push bc
	ld hl,half5
	call mam
	pop bc
	ld hl,ARG
	ld a,(hl)
	sub b
	ld (hl),a
	jp decadd
; With a xpower: as many digits before the point as there are places but one
usepow:	ld a,(UF)		; (all of them when the sign's behind it)
	and 4
	ld a,(UB)
	jr nz,ue1
	dec a			; (-1 without any: a zero behind the point, then)
ue1:	ld b,a
	add a,c
	ld e,a			; all digits
	ld a,(DAC)
	or a
	ld d,0
	jr z,ue2
	push af			; rounded as a number of 0.1 to 1
	ld a,64
	ld (DAC),a
	ld a,e
	push de
	push bc
	call roundat
	pop bc
	pop de
	pop af
	sub 64
	ld hl,DAC
	add a,(hl)
	sub 64
	sub b
	ld d,a
	ld a,b			; its digits are put as that number's from here on
	add a,64
	ld (hl),a
ue2:	ld a,d
	ld (UEXP),a
	jp us3c

; The whole number in DAC with base 2, 8 and 16, without zeros in front
xfoutb:	ld bc,1001h
	jr fb1
xfouto:	ld bc,0603h
	jr fb1
xfouth:	ld bc,0404h
fb1:	ld hl,(DAC+2)
	ld de,FBUFFR+1
	push de
	ld a,c
	cp 3
	ld a,0
	jr nz,fb2
	add hl,hl		; (the first octal digit is one bit)
	rla
	jr fb4
fb2:	push bc
	ld b,c
fb3:	add hl,hl
	rla
	djnz fb3
	pop bc
fb4:	or a
	jr nz,fb5
	ld a,b			; the last one always is there
	dec a
	jr z,fb5
	push hl
	ld hl,FBUFFR+1
	or a
	sbc hl,de
	pop hl
	jr z,fb7
	xor a
fb5:	add a,'0'
	cp '9'+1
	jr c,fb6
	add a,7
fb6:	ld (de),a
	inc de
fb7:	xor a
	djnz fb2
	ld (de),a
	pop hl
	ret

; BASE(C) becomes DE
xbaseset:
	ld a,c
	cp 20
	jp nc,fcer
	push af			; each table has its own steps, and lies below 4000h
	ld hl,basesteps+5
	sub 11
	cp 2
	jr c,base3
	ld l,basesteps and 0FFh
	ld h,basesteps/256
	add a,11
base4:	sub 5
	jr nc,base4
	add a,5
	add a,l
	ld l,a
	jr nc,base3
	inc h
base3:	ld b,(hl)		; (a power of two)
	ld hl,1
base5:	add hl,hl
	djnz base5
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
	ret
basesteps: db 10,6,11,7,11,13

; The period of note B (0 is A) with what's behind it, A, at the octave of the voice at IX: carry when that's no sign and has to
; be put back (0 there isn't: the string's end)
xpitch:	ld c,0
	ld e,b
	ld d,c
	ld hl,pitches
	add hl,de
	ld b,(hl)
	or a
	jr z,pitch3
	cp '-'
	jr z,pitch2
	cp '+'
	jr z,pitch1
	cp '#'
	jr z,pitch1
	inc c
	jr pitch3
pitch1:	inc b			; (B+ is the C of the same octave, and C- its B)
	ld a,b
	sub 12
	jr nz,pitch3
	ld b,a
	jr pitch3
pitch2:	dec b
	jp p,pitch3
	ld b,11
pitch3:	ld a,(ix+MOCT)		; twelve to an octave
	dec a
	ld e,a
	add a,a
	add a,e
	add a,a
	add a,a
	add a,b
	push bc
	call xpperiod
	pop bc
	rr c
	ret
pitches: db 9,11,0,2,4,5,7	; A to G

	local
; The tone period of note A, 0 a C of octave 1: each octave's are half the one's below it
xpperiod:
	ld b,0
pp1:	cp 12
	jr c,pp2
	sub 12
	inc b
	jr pp1
pp2:	add a,a
	ld e,a
	ld d,0
	ld hl,periods
	add hl,de
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,b
	or a
	ret z
pp3:	srl h
	rr l
	djnz pp3
	ret nc
	inc hl
	ret
; 3579545 / 32 / the note's frequency, with A of octave 4 at 440
periods:
	dw 3421,3228,3047,2876,2715,2562,2419,2283,2155,2034,1920,1812
; The last place that there's another 14 columns behind, for the comma
xsetzones:
	ld a,(LINLEN)
	ld c,-28 and 0FFh
sz1:	push af
	ld a,c
	add a,14
	ld c,a
	pop af
	sub 14
	jr nc,sz1
	ld a,c
	ld (CLMLST),a
	ret
; COLOR's number in A as it's kept, carry when there's none
xcolorof:
	push bc
	ld c,a
	ld a,(SCRMOD)
	cp 8
	jr nz,co1
	if MSX2
	call is10
	jr z,co2
	endif
	ld a,c
	or a
	pop bc
	ret
co1:
	if MSX2
	cp 6
	jr nz,co2
	ld a,c			; two points' colors beside each other: the same twice, or from 16 on any two
	cp 32
	jr nc,co3
	sub 16
	jr nc,co4
	and 3
	ld c,a
	add a,a
	add a,a
	add a,c
co4:	or a
	pop bc
	ret
co2:
	endif
	ld a,c
	cp 16
co3:	ccf
	pop bc
	ret
; A part of a sprite just read: the one-color modes have it at once, whatever is wrong with the rest
; (Before that: where it is, X in BC and Y in E)
xspat:	ld h,b
	ld l,c
	ld a,(PARM1+65)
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
xspplace:
	if MSX2
	ld a,(SCRMOD)
	cp 4
	jr c,xspwrite
	ld a,(PARM1+65)		; the others only have which side of the edge it is, on every line
	and 80h
	ld c,a
	push bc
	call sprread
	pop bc
	push de
	push hl
	ld b,16
sp1:	ld a,(hl)
	and 7Fh
	or c
	ld (hl),a
	inc hl
	djnz sp1
	pop hl
	pop de
	ld bc,16
	jp 5Ch
; Sprite SPN's 16 lines' colors at HL (CPB), from DE in the video memory
sprread:
	call xsprcolors
	push hl
	ld de,CPB
	push de
	ld bc,16
	call 59h
	pop hl
	pop de
	ret
	endif
	jr xspwrite
	if MSX2
; The color C with the side of the edge the sprite is on: the lines have it when no place was given
xspside:
	ld a,(SPP)
	cp ','
	ld a,(PARM1+65)
	jr nz,sd1
	push bc
	call xsprcolors
	call RVRAM
	pop bc
sd1:	and 80h
	or c
	jp xspritecolor
	endif
; The number A of a pattern in a mode with colored lines, for a sprite whose place wasn't given,
; ends up as its line
xspattern:
	push af
	call 8Ah
	cp 32
	pop bc
	ld a,b
	jr nz,ps9
	cp 64
	jp nc,fcer
	add a,a
	add a,a
ps9:
	if MSX2
	push af
	ld a,(SCRMOD)
	cp 4
	jr c,sp2
	ld a,(SPP)
	cp ','
	jr nz,sp2
	pop af
	ld (PARM1+62),a
	ret
sp2:	pop af
	endif
	ld (PARM1+64),a
	ret
; Sprite SPN's place, pattern and color as they are at PARM1+62
xspwrite:
	ld a,(SPN)
	ld b,4
	if MSX2
	ld a,(SCRMOD)		; (sprites with a color for each line have none here)
	cp 4
	ld a,(SPN)
	jr c,sw1
	dec b
	call sw1
; The ones behind it go along as long as a line of theirs is marked as one with those in front
sw3:	ld a,(SPN)
	inc a
	cp 32
	ret nc
	ld (SPN),a
	call sprread
	ld bc,1000h		; (and C all their marks)
sw4:	ld a,(hl)
	or c
	ld c,a
	inc hl
	djnz sw4
	bit 6,c
	ret z
	ld a,(SPN)
	ld b,2
	call sw1
	jr sw3
	endif
sw1:	push bc
	call 87h
	pop bc
	ld de,PARM1+62
sw2:	push bc
	ld a,(de)
	call WVRAM
	pop bc
	inc hl
	inc de
	djnz sw2
	ret
; The digits and the power that fin found, C, D and the sign as carry, as a number of its type
xfintype:
	push af
	ld a,d
	or a
	jr z,xi20
	ld a,(DECCNT)
	add a,64
	jr z,xi20
	jp m,overr		; (as wrong when it's too small as when it's too large)
	ld (DAC),a
	call decrou
	pop af
	push af
	call c,negfn8
; Its type
xi20:	ld a,(DECCNT+1)
	or a
	jr nz,xi22
	ld a,d
	cp 7
	ld a,8
	jr nc,xi23
	ld a,c
	inc a
	ld a,4
	jr nz,xi23
	call whole
	ld a,4
	jr c,xi23
	call makint
	jr xi25
xi22:	cp 2
	jr z,xi26
	cp 3
	jr nz,xi23
	ld a,d
	cp 7
	ld a,8
	jr nc,xi23
	ld a,4
xi23:	push af
	call dbltyp
	pop af
	cp 4
	call z,frcsng
	jr xi25
xi26:	call dbltyp
	call frcint
xi25:	pop af
	ret
	if MSX2
; Sprite SPN's 16 lines in color A
; HL = the bytes of HL lines of the picture
xpbytes:	ld a,h
	or a
	jp nz,fcer
	ld b,l
	ld hl,0
	ld a,b
	or a
	ret z
	ld de,(CPB+8)
	xor a
by1:	add hl,de
	adc a,0
	djnz by1
	ld c,a
	ld a,(SCRMOD)
	cp 8
	ld a,c
	ret z			; (too many for 8 can't be)
	ld de,1			; 2 points in a byte
	ld b,1
	ld a,(SCRMOD)
	cp 6
	jr nz,by2
	ld e,3			; 4
	inc b
by2:	ld a,c
	add hl,de
	adc a,0
by3:	rra
	rr h
	rr l
	or a
	djnz by3
	ret

; CPBUF and CPROWS
xplines:	ld hl,(STREND)
	ld (CPBUF),hl
	ex de,hl
	ld hl,(XSP)
	ld bc,-600
	add hl,bc
	or a
	sbc hl,de
	jr c,ln3
	push hl
	ld hl,4			; four lines are always whole bytes
	call xpbytes
	ld a,h
	or l
	jp z,fcer
	ex de,hl
	pop hl
	ld b,0
ln1:	or a
	sbc hl,de
	jr c,ln2
	inc b
	ld a,b
	cp 60
	jr c,ln1
ln2:	ld a,b
	or a
	jr z,ln3
	add a,a
	add a,a
	ld (CPROWS),a
	ret
; There's next to no memory: KBUF does, but for its start, where the statement can be. (What the sub-ROM's told is in BUF)
ln3:	ld hl,KBUFEND-260
	ld (CPBUF),hl
	ld c,4
ln4:	ld b,0			; as many lines as are whole bytes: 4 always are
	ld h,b
	ld l,c
	push bc
	call xpbytes
	pop bc
	or a
	jr nz,ln5
	dec hl
	or h
	jr nz,ln5
	ld a,c
	ld (CPROWS),a
	ret
ln5:	srl c
	jp z,omerr
	ld a,(SCRMOD)
	cp 8
	jr nc,ln4
	sub 6
	ld b,1
	jr nz,ln6
	ld b,3
ln6:	ld a,(CPB+8)
	dec c
	jr z,ln7
	add a,a
ln7:	inc c
	and b
	jr z,ln4
	jp omerr
; Bit A of the direction, and how far from HL's word to BC, in the word 8 on. HL is the next word
xcspan:	push af
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	push hl
	ld h,b
	ld l,c
	or a
	sbc hl,de
	jr nc,cspan1
	ex de,hl
	ld hl,0
	or a
	sbc hl,de
	pop de
	pop af
	push de
	ld de,PARM1+29
	ex de,hl
	or (hl)
	ld (hl),a
	ex de,hl
	jr cspan2
cspan1:	pop de
	pop af
	push de
cspan2:	ex de,hl
	inc de
	pop hl
	push hl
	ld bc,6
	add hl,bc
	ld (hl),e
	inc hl
	ld (hl),d
	pop hl
	ret
; SET PAGE, with what it's to be in CPB
xsetpage:	ld a,(SCRMOD)
	ld c,4
	sub 5
	jp c,fcer
	cp 2
	jr c,se6b
	ld c,2
se6b:	ld de,(CPB)
	ld a,d
	cp c
	jp nc,fcer
	ld a,e
	cp c
	jp nc,fcer
	halt			; (at the start of a picture)
	ld a,(DPPAGE)
	cp e
	ld (DPPAGE),de
	ld ix,13Dh
	jp nz,extrom
	ret
xspritecolor:
	push af
	call xsprcolors
	pop af
	ld bc,16
	jp 16Bh
; HL where sprite SPN's lines' colors are
xsprcolors:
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
; What a program that BLOAD starts finds in the registers. It's always the same, and a game does its sums at DE
xblregs:
	ld hl,(0FCBFh)
	ld de,7
	ld a,(FRDEV+1)
	or a
	jr nz,bg1
	ld bc,2
	push bc
	pop af
	ld b,3
	ld c,a
	ld ix,0F38Bh
	ld iy,0DE92h
	ret
bg1:	ld bc,0			; from tape
	if MSX2
	ld ix,6678h
	ld iy,8744h
	else
	push bc
	pop ix
	push bc
	pop iy
	endif
	ld c,40h
	push bc
	pop af
	ld c,b
	ret
	if MSX2
	include "workinit.asm"
	endif
; PDL and PAD
xpdlfn:	call dacbyte
	dec a
	cp 12
	jp nc,fcer
	inc a
	call gtpdl
	jp fnbyte
xpadfn:	call dacbyte
	cp 20
	jp nc,fcer
	push af
	if MSX2
	call gtpad2
	else
	call gtpad
	endif
	pop bc
	ld c,a
	ld a,b
	and 3			; (the places are numbers, the rest is yes or no)
	jr z,pf1
	cp 3
	jr z,pf1
	ld a,c
	jp fnbyte
pf1:	ld a,c
	ld l,a
	ld h,a
	jp makint
; BHL as a number
xfilelen:
	push bc
	call fnword
	pop bc
	ld a,b
	or a
	ret z
	push bc
	call frcdbl
	pop bc
lf1:	push bc
	call maf
	ld hl,n65536
	call mfm
	call decadd
	pop bc
	djnz lf1
	ret
n65536:	db 69,65h,53h,60h,0,0,0,0
xnotraps:
	push hl
	ld hl,TRPTBL
	ld b,54
	xor a
nt5:	ld (hl),a
	inc hl
	djnz nt5
	ld (ONGSBF),a
	pop hl
	ret
; COPY's names: from FILNM2 on drive C, to FILNAM on FRDEV's
xcystart:
	ld a,c
	call xcydrv
	ld (CYFROM),a
	ld a,(FRDEV)
	call xcydrv
	ld (CYTO),a
	xor a
	ld (CYDONE),a
	ld (CYANY),a
	ld a,(FILNAM)
	cp ' '
	jr nz,xcs1
	ld hl,FILNM2
	ld de,FILNAM
	ld bc,11
	ldir
xcs1:
	ld hl,FILNM2
	ld de,CYNAME
	ld bc,11
	ldir
	ld hl,FILNAM
	ld c,11
	ldir
	ret
; NAME's drive is the first name's, C, and the second one's has to be the same
xnmdrive:
	ld a,(FRDEV)
	or a
	jr z,xnd1
	push hl
	push bc
	call xcydrv
	pop bc
	push af
	ld a,c
	call xcydrv
	ld b,a
	pop af
	pop hl
	cp b
	ret z
	ld e,71
	jp error
xnd1:	ld a,c
	ld (FRDEV),a
	ret
; The name at HL as it is in an FCB, to DE: capitals, * filled up, and no space in the middle of either part
xfcbname:
	ld b,8
	call fc1
	ld b,3
fc1:	ld c,0
fc2:	ld a,(hl)
	inc hl
	cp '*'
	jr z,fc5
	cp ' '			; (small letters stay: the disk doesn't mind, and an open file is another one with them)
	jr nz,fc3
	ld c,1
	jr fc4
fc3:	dec c
	jp z,badname
	inc c
fc4:	ld (de),a
	inc de
	djnz fc2
	ret
fc5:	ld a,'?'
	ld (de),a
	inc de
	dec b
	ret z
	inc hl
	jr fc5
; FILNAM for FILNM2
xswapname:
	push hl
	ld hl,FILNAM
	ld de,FILNM2
	ld b,11
sn1:	ld c,(hl)
	ld a,(de)
	ld (hl),a
	ld a,c
	ld (de),a
	inc hl
	inc de
	djnz sn1
	pop hl
	ret
; Letters that a disk's file can't have
xnmcheck:
	ld de,FILNAM
	ld b,11
xnc1:	ld a,(de)
	inc de
	push bc
	ld hl,badlets
	ld bc,9
	cpir
	pop bc
	jp z,badname
	djnz xnc1
	ret
badlets: db 34,"+,/;=[\]"
; Drive A, 1 the first: 0 is the one that's current
xcydrv:	or a
	ret nz
	ld c,19h
	call bdos
	inc a
	ret
; The next file that's like the first name: that's in FILNAM then, and what it's called there in FILNM2. Carry after the last
xcynext:
	ld de,CYFCB
	ld a,(CYFROM)
	ld (FRDEV),a
	ld (de),a
	inc de
	ld hl,CYNAME
	call xfcbname
	ld b,25
	xor a
xcy1:	ld (de),a
	inc de
	djnz xcy1
	ld de,CYDMA
	ld c,1Ah
	call bdos
	ld a,(CYDONE)
	inc a
	ld b,a
	ld c,11h
xcy2:	push bc
	ld de,CYFCB
	call bdos
	pop bc
	or a
	jr nz,xcy6
	ld c,12h
	djnz xcy2
	ld hl,CYDONE
	inc (hl)
	ld a,(CYDMA+13)		; (a directory isn't one. Without MSX-DOS 2 this is 0)
	and 10h
	jr nz,xcynext
	ld a,1
	ld (CYANY),a
	ld hl,CYDMA+1
	ld de,FILNAM
	ld bc,11
	ldir
	ld hl,CYNAME+11
	ld de,FILNM2
	call xfcbname
	ld hl,FILNAM
	ld de,FILNM2
	ld bc,0B00h
xcy3:	ld a,(de)
	cp '?'
	jr nz,xcy4
	ld a,(hl)
	ld (de),a
xcy4:	xor (hl)
	or c
	ld c,a
	inc hl
	inc de
	djnz xcy3
	ld hl,CYFROM		; not onto itself
	ld a,(CYTO)
	xor (hl)
	or c
	jp z,fcer
	or a
	ret
xcy6:	ld a,(CYANY)
	or a
	jp z,notfnd
	scf
	ret
xfixer:	call getypr
	ret m
	jp z,tmerr
	call frcdbl
	jp xcutoff
xintfn:	call getypr
	ret m
	jp z,tmerr
	call frcdbl
	ld a,(DAC)
	push af
	call xcutoff
	pop bc
	ret z
	bit 7,b
	ret z
	call one2arg
	jp decsub
; NZ when there was something, of a double DAC
xcutoff:	ld a,(DAC)
	or a
	ret z
	and 7Fh
	sub 64
	jr c,ct2
	jr z,ct2
	cp 14
	jr nc,ct3
	push hl
	ld b,0			; whether there's any
	srl a
	ld c,a
	ld hl,DAC+1
	jr nc,ct1
	add a,l
	ld l,a
	ld a,(hl)		; half a byte is one's before the point
	and 0Fh
	ld b,a
	xor (hl)
	ld (hl),a
	inc c
	ld l,(DAC+1) and 0FFh
ct1:	ld a,l
	add a,c
	ld l,a
ct1b:	ld a,l
	cp (DAC+8) and 0FFh
	jr z,ct1c
	ld a,(hl)
	or b
	ld b,a
	ld (hl),0
	inc hl
	jr ct1b
ct1c:	pop hl
	ld a,b
	or a
	ret
ct2:	xor a			; all of it is
	ld (DAC),a
	inc a
	ret
ct3:	xor a
	ret
; DE by HL, which isn't 0: HL, and DE what's left
xdivide:
	ld a,h
	xor d
	push af
	ld a,d
	push af
	call neghl
	ex de,hl
	call neghl
	ld b,h
	ld c,l			; BC by DE
	ld hl,0
	ld a,16
id1:	sla c
	rl b
	adc hl,hl
	or a
	sbc hl,de
	jr nc,id2
	add hl,de
	jr id3
id2:	inc c
id3:	dec a
	jr nz,id1
	pop af
	rla
	call c,minushl
	ld d,b
	ld e,c
	ex de,hl
	pop af
	rla
	call c,minushl
	ret
