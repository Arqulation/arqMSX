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
