; arqMSX's open BIOS: BASIC's numbers as text, and back. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

; The number at HL to DAC, of the smallest type that holds it or the one that's behind it. C is 0 when it has a point, B
; how many digits are behind that, and D how many it has
	local
	chunk
fin:	ex de,hl
	ld hl,DAC
	ld b,10
	xor a
fi0:	ld (hl),a
	inc hl
	djnz fi0
	ld (DECCNT),a		; the power
	ld (DECCNT+1),a		; its type, when that's certain
	ld c,255
	ex de,hl
	ld d,a
	dec hl
	rst 10h
	cp '-'
	jr z,fi1
	cp 0F2h
	jr z,fi1
	cp '+'
	jr z,fi2
	cp 0F1h
	jr z,fi2
	or a
	jr fi3
fi1:	scf
fi2:	push af
	rst 10h
	jr fi4
fi3:	push af
fi4:	ld a,(hl)
	call isdigit
	jr nc,fi5
	call findig
fi6:	rst 10h
	jr fi4
fi5:	cp '.'
	jr nz,fi7
	inc c
	jr z,fi6
	dec c			; (a second one ends it)
	jr fi12
fi7:	and 0DFh
	ld e,4
	cp 'E'
	jr z,fi8
	ld e,8
	cp 'D'
	jr z,fi8
	ld a,(hl)
	ld e,2
	cp '%'
	jr z,fi9
	ld e,4
	cp '!'
	jr z,fi9
	ld e,8
	cp '#'
	jr nz,fi12
fi9:	inc hl
	ld a,e
	ld (DECCNT+1),a
	jr fi12
fi8:	push hl			; E and D have a power behind them, or they're a word's
	rst 10h
	ld b,0
	cp '+'
	jr z,fi10
	cp 0F1h
	jr z,fi10
	cp '-'
	jr z,fi11
	cp 0F2h
	jr z,fi11
	call isdigit
	jr c,fi13
	pop hl
	jr fi12
fi11:	inc b
fi10:	rst 10h
fi13:	ex (sp),hl
	pop hl
	ld a,e
	ld (DECCNT+1),a
	ld e,0
fi14:	ld a,(hl)
	call isdigit
	jr nc,fi15
	sub '0'
	push af
	ld a,e
	cp 20
	jr c,fi16
	ld e,20			; (much too much stays so)
fi16:	ld a,e
	add a,a
	add a,a
	add a,e
	add a,a
	ld e,a
	pop af
	add a,e
	ld e,a
	rst 10h
	jr fi14
fi15:	ld a,e
	dec b
	jr nz,fi17
	neg
fi17:	ld e,a
	ld a,(DECCNT)
	add a,e
	ld (DECCNT),a
fi12:	pop af
	push hl
	push de
	push bc
	push af
	ld a,d
	or a
	jr z,fi21
	ld a,(DECCNT)
	add a,64
	jr z,fi21
	jp p,fi19
	cp 0C0h
	jp c,overr
	xor a
	jr fi21
fi19:	ld (DAC),a
	call decrou
	pop af
	push af
	call c,negfn8
; Its type
	ld a,(DECCNT+1)
	or a
	jr nz,fi22
	ld a,d
	cp 7
	ld a,8
	jr nc,fi23
	ld a,c
	inc a
	ld a,4
	jr nz,fi23
	call whole
	ld a,4
	jr c,fi23
	jr fi24
fi21:	ld hl,0
fi24:	call makint
	jr fi25
fi22:	cp 2
	jr z,fi26
fi23:	push af
	call dbltyp
	pop af
	cp 4
	call z,frcsng
	jr fi25
fi26:	call dbltyp
	call frcint
fi25:	pop af
	pop bc
	pop de
	pop hl
	ret
isdigit:
	cp '0'
	ccf
	ret nc
	cp '9'+1
	ret
; Another digit, A
findig:	sub '0'
	jr nz,fg1
	ld a,d
	or a
	jr nz,fg0
	inc c			; a zero in front: behind the point it's a power less
	dec c
	ret nz
	ld a,(DECCNT)
	dec a
	ld (DECCNT),a
	inc b
	ret
fg0:	xor a
fg1:	push af
	ld a,c
	or a
	jr nz,fg2
	inc b
	jr fg3
fg2:	ld a,(DECCNT)
	inc a
	ld (DECCNT),a
fg3:	pop af
	ld e,a
	ld a,d
	cp 16
	ret nc			; (no more than 16 count)
	inc d
	push hl
	srl a
	push af
	add a,(DAC+1) and 0FFh
	ld l,a
	ld h,DAC/256
	pop af
	ld a,e
	jr c,fg4
	rlca
	rlca
	rlca
	rlca
fg4:	or (hl)
	ld (hl),a
	pop hl
	ret

; DAC as text, at HL: as PRINT has it when A is 0, and by A, B and C for USING
	chunk
pufout:	or a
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
fo8:	inc a			; .01 is as small as goes without a power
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
; A as a power: E, the sign and two digits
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

; By A: 40h commas, 20h stars in front, 10h a dollar sign, 8 a plus, 4 the sign behind it, 1 with a power; B places before
; the point, and C behind it with the point
	chunk
UF	equ HOLD2
UB	equ HOLD2+1
UC	equ HOLD2+2
USIGN	equ HOLD2+3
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
	ld a,c
	call roundat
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
	and 40h
	jr z,us4
	ld a,c
us7:	sub 3
	jr z,us8
	jr nc,us7
	jr us4
us8:	dec hl
	ld (hl),','
	jr us4
us5:	call uswide		; a 0, when there's room besides the sign
	jr z,us6
	dec hl
	ld (hl),'0'
us6:	ld a,(UF)
	and 10h
	jr z,us9
	dec hl
	ld (hl),'$'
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
us12:	call ussign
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
uswide:	ld a,(USIGN)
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
	push bc
	ld hl,half5
	call mam
	pop bc
	ld hl,ARG
	ld a,(hl)
	sub b
	ld (hl),a
	jp decadd
; With a power: as many digits before the point as there are places but one
usepow:	ld a,(UF)		; (all of them when the sign's behind it)
	and 4
	ld a,(UB)
	jr nz,ue1
	or a
	jr z,ue1
	dec a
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
ue2:	ld hl,FBUFFR+1
	ld a,(UB)
	or a
	jr z,ue3
	ld a,(UF)
	and 4
	jr nz,ue3
	ld a,(USIGN)
ue4:	ld (hl),a
	inc hl
ue3:	ld c,0
	inc b
ue5:	dec b
	jr z,ue6
	call uedig
	jr ue5
ue6:	ld a,(UC)
	or a
	jr z,ue8
	ld (hl),'.'
	inc hl
	ld b,a
ue7:	dec b
	jr z,ue8
	call uedig
	jr ue7
ue8:	ld a,d
	call foexp
	call ussign
	ld (hl),0
	ld hl,FBUFFR+1
	ret
uedig:	ld a,c
	inc c
	call usdig
	ld (hl),a
	inc hl
	ret

; The whole number in DAC with base 2, 8 and 16, without zeros in front
	chunk
foutb:	ld bc,1001h
	jr fb1
fouto:	ld bc,0603h
	jr fb1
fouth:	ld bc,0404h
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
