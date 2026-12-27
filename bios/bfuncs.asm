; arqMSX's open BIOS: BASIC's functions of real numbers. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Each takes DAC as a double number and leaves one there. bcoef.py worked out what's in bcoef.asm

	local
	chunk
PTAB	equ HOLD2		; the table that's added up, and how many are left
; DAC = the sum of the table at HL times DAC's odd powers
polyodd:
	ld (PTAB),hl
	call pushdac
	call maf
	call decmul
	call polysq
	ld hl,ARG
	call popto
	jp decmul
; The same with DAC itself for the powers
poly:	ld (PTAB),hl
polysq:	ld hl,HOLD
	call mmf
	ld hl,(PTAB)
	ld a,(hl)
	inc hl
	ld (PTAB+2),a
	call mfm
	jr py2
py1:	ld (PTAB),hl
	ld hl,HOLD
	call mam
	call decmul
	ld hl,(PTAB)
	call mam
	push hl
	call decadd
	pop hl
py2:	ld a,(PTAB+2)
	dec a
	ld (PTAB+2),a
	jr nz,py1
	ret

	chunk
timesc:	call mam		; DAC times the constant at HL
	jp decmul
plusc:	call mam
	jp decadd
minusc:	call mam
	jp decsub
; The other way round: ARG from it, and divided into it
fromc:	push hl
	call maf
	pop hl
	call mfm
	jp decsub
; Below zero, less than, or more: the constant at HL against DAC, as XDCOMP
againstc:
	call mam
	jp xdcomp

	chunk
tangent:
	call pushdac
	call cosine
	ld hl,HOLD2
	call popto
	call pushdac
	ld hl,HOLD2
	call mfm
	call sine
	ld hl,ARG
	call popto
	jp decdiv
cosine:	ld hl,turninv
	call timesc
	ld hl,quarter
	call plusc
	jr si1
sine:	ld hl,turninv
	call timesc
si1:	call pushdac		; the part of a turn
	call dblint
	call maf
	ld hl,DAC
	call popto
	call decsub
	ld hl,quarter
	call againstc
	dec a
	jr nz,si2
	ld hl,half5		; more than a quarter: its mirror image
	call fromc
	ld hl,mquarter
	call againstc
	inc a
	jr nz,si2
	ld hl,half5		; and more than three quarters
	call plusc
	call negfn8
si2:	ld hl,sincoef
	jp polyodd
dblint:	ld a,8
	ld (VALTYP),a
	jp intfn
negfn8:	ld hl,DAC
	ld a,(hl)
	or a
	ret z
	xor 80h
	ld (hl),a
	ret

	chunk
arctan:	ld a,(DAC)
	or a
	ret z
	push af
	and 7Fh
	ld (DAC),a
	ld hl,done
	call againstc
	dec a			; more than 1: that of what 1 is divided by it
	push af
	jr nz,at1
	call maf
	ld hl,done
	call mfm
	call decdiv
at1:	ld hl,tan12
	call againstc
	dec a
	push af
	jr nz,at2
	call pushdac
	ld hl,root3
	call plusc
	ld hl,HOLD2
	call popto
	call pushdac
	ld hl,HOLD2
	call mfm
	ld hl,root3
	call timesc
	ld hl,done
	call minusc
	ld hl,ARG
	call popto
	call decdiv
at2:	ld hl,atncoef
	call polyodd
	pop af
	ld hl,pi6
	call z,plusc
	pop af
	ld hl,halfpi
	call z,fromc
	pop af
	rla
	ret nc
	jp negfn8

	chunk
logarith:
	ld hl,DAC
	ld a,(hl)
	dec a
	jp m,fcer
	inc a
	sub 64
	ld c,a			; the power, and what's left between .316 and 3.16
	ld (hl),64
	inc hl
	ld a,(hl)
	cp 32h
	jr nc,lg1
	dec hl
	inc (hl)
	dec c
lg1:	ld b,0
	bit 7,c
	jr z,lg2
	dec b
lg2:	push bc
	call pushdac
	ld hl,done
	call plusc
	ld hl,HOLD2
	call popto
	call pushdac
	ld hl,HOLD2
	call mfm
	ld hl,done
	call minusc
	ld hl,ARG
	call popto
	call decdiv
	ld hl,logcoef
	call polyodd
	pop hl
	ld (HOLD8),hl
	call pushdac
	ld hl,(HOLD8)
	call hltodac
	ld hl,ln10
	call timesc
	ld hl,ARG
	call popto
	jp decadd

	chunk
expo:	ld hl,log10e
	call timesc
; 10 to the power of DAC
tento:	ld a,(DAC)
	or a
	jp z,mfmone
	push af
	and 7Fh
	ld (DAC),a
	cp 67
	jr nc,ex5
	call pushdac
	ld hl,half5
	call plusc
	call dblint
	call whole		; HL the nearest whole power
	ld (DECTMP),hl
	call maf
	ld hl,DAC
	call popto
	ld hl,(DECTMP)
	ld a,h
	or a
	jr nz,ex5
	ld a,l
	cp 64
	jr nc,ex5
	call decsub
	ld a,(DAC)
	push af
	and 7Fh
	ld (DAC),a
	ld hl,expcoef
	call poly
	pop af
	rla
	call c,onedivby
	ld hl,DAC
	ld a,(DECTMP)
	add a,(hl)
	jp m,overr
	ld (hl),a
	pop af
	rla
	ret nc
onedivby:
	call maf
	call mfmone
	jp decdiv
mfmone:	ld hl,done
	jp mfm
ex5:	pop af
	rla
	jp nc,overr
	jp zerdac

	chunk
sqroot:	ld a,(DAC)
	or a
	ret z
	jp m,fcer
	ld hl,HOLD2
	push af
	call mmf
	pop af
	sub 63
	sra a			; half the power, up
	push af
	ld a,64
	ld (DAC),a
	ld hl,c75
	call timesc
	ld hl,c28
	call plusc
	pop bc
	push bc
	bit 0,c
	ld hl,c316
	call z,timesc		; (the odd ones are a tenth less)
	pop bc
	ld hl,DAC
	ld a,(hl)
	add a,b
	ld (hl),a
	ld b,4
sq3:	push bc
	call pushdac		; the middle between it and the number divided by it
	call maf
	ld hl,HOLD2
	call mfm
	call decdiv
	ld hl,ARG
	call popto
	call decadd
	ld hl,half5
	call timesc
	pop bc
	djnz sq3
	ret

; DAC to the power of ARG, both double. Whole powers are multiplied out
	chunk
power:	ld a,(ARG)
	or a
	jr z,mfmone2
	ld b,a
	ld a,(DAC)
	or a
	jr nz,pw1
	bit 7,b
	ret z
	jp dv0err
pw1:	ld hl,HOLD
	call mmf
	ld hl,ARG+7
	call pushto
	ld hl,ARG
	call mfm
	call cutoff
	jr nz,pw5
	call whole
	jr c,pw5
	pop de			; (it was the power)
	pop de
	pop de
	pop de
	push hl
	call neghl
	push hl
	ld hl,done
	ld de,HOLD2
	call mdh
	pop bc
pw2:	srl b
	rr c
	push bc
	jr nc,pw3
	ld hl,HOLD2
	call mfm
	ld hl,HOLD
	call timesc
	ld hl,HOLD2
	call mmf
pw3:	pop bc
	ld a,b
	or c
	jr z,pw4
	push bc
	ld hl,HOLD
	call mfm
	call maf
	call decmul
	ld hl,HOLD
	call mmf
	pop bc
	jr pw2
pw4:	ld hl,HOLD2
	call mfm
	pop hl
	bit 7,h
	ret z
	jp onedivby
mfmone2:
	jp mfmone
pw5:	ld hl,HOLD
	call mfm
	call logarith
	ld hl,ARG
	call popto
	call decmul
	jp expo
; DE to the power of HL
intexp:	push de
	call hltodac
	call maf
	pop hl
	call hltodac
	jp power

; The numbers go in a row of 10^14, each the one before times rnda and then rndc more: that's how a real one's do.
; Below zero it's the row that starts with DAC's digits, and for zero the last one again
	chunk
random:	call frcdbl
	ld a,(DAC)
	or a
	jr z,rn5
	jp p,rn1
	ld hl,DAC+1
	ld de,RNDX+1
	ld bc,7
	ldir
rn1:	ld hl,HOLD2
	ld b,8
	xor a
rn0:	ld (hl),a
	inc hl
	djnz rn0
	ld de,RNDX+1
	ld b,7
rn2:	push de
	push bc
	ld a,(de)
	push af
	rrca
	rrca
	rrca
	rrca
	call rnd1
	pop af
	call rnd1
	pop bc
	pop de
	inc de
	djnz rn2
	ld hl,rndc+6
	call add7
	ld hl,HOLD2+1
	ld de,RNDX+1
	ld bc,7
	ldir
rn5:	ld hl,RNDX
	call mfm
	xor a
	ld (de),a
	ld a,64
	ld (DAC),a
	call dbltyp
	jp decnrm
rnd1:	and 0Fh
	ld c,a
	ld hl,HOLD2+7
	call shl8
	ld hl,rnda+6
rd1:	srl c
	push hl
	call c,add7
	pop hl
	ld de,7
	add hl,de
	ld a,c
	or a
	jr nz,rd1
	ret
add7:	ld de,HOLD2+7
	ld b,7
	or a
ad1:	ld a,(de)
	adc a,(hl)
	daa
	ld (de),a
	dec hl
	dec de
	djnz ad1
	ret
rnda:	db 21h,13h,24h,86h,54h,05h,19h	; once, twice, 4 and 8 times
	db 42h,26h,49h,73h,08h,10h,38h
	db 84h,52h,99h,46h,16h,20h,76h
	db 69h,05h,98h,92h,32h,41h,52h
rndc:	db 14h,38h,98h,20h,42h,08h,21h
rndstart: db 0,40h,64h,96h,51h,37h,23h,58h
	chunk
	include "bcoef.asm"
