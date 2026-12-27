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

; A constant at HL times DAC, or added to it, or taken from it
	chunk
timesc:	call mam		; DAC times the constant at HL
	jp decmul
plusc:	call mam
	jp decadd
minusc:	call mam
	jp decsub
negfn8:	ld hl,DAC
	ld a,(hl)
	or a
	ret z
	xor 80h
	ld (hl),a
	ret
mfmone:	ld hl,done
	jp mfm
rndstart: db 0,40h,64h,96h,51h,37h,23h,58h
