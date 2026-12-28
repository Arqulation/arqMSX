; arqMSX's open BIOS: BASIC's functions of real numbers. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Each takes DAC as a double number and leaves one there. bcoef.py worked out what's in bcoef.asm

	local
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

xtangent:
	call pushdac
	call xcosine
	ld hl,HOLD2
	call popto
	call pushdac
	ld hl,HOLD2
	call mfm
	call xsine
	ld hl,ARG
	call popto
	ld a,(ARG)
	or a
	jp z,overr
	jp decdiv
xcosine:	ld hl,turninv
	call timesc
	ld hl,quarter
	call plusc
	jr si1
xsine:	ld a,(DAC)
	rla
	jr nc,sin1
	call negfn8		; (below zero it's the mirror image, and the smallest ones aren't lost)
	call sin1
	jp negfn8
sin1:	ld hl,turninv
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
	jp xintfn
xarctan:	ld a,(DAC)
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

xlogarith:
	ld hl,DAC
	ld a,(hl)
	dec a
	jp m,fcer
	inc a
	sub 64
	ld c,a			; the xpower, and what's left between .316 and 3.16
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

xexpo:	ld hl,log10e
	call timesc
; 10 to the xpower of DAC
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
	call whole		; HL the nearest whole xpower
	ld (DECTMP),hl
	call maf
	ld hl,DAC
	call popto
	ld hl,(DECTMP)
	ld a,h
	or a
	jp nz,overr
	ld a,l
	cp 66
	jp nc,overr
	call decsub
	ld a,(DAC)
	ld c,a
	and 7Fh
	ld (DAC),a
	pop de			; (D: the whole power's sign)
	push de
	ld a,(DECTMP)
	cp 65
	jr c,ex2
	ld a,c			; 65 and more, up or down: too much
	or a
	jp z,overr
	jp p,overr
ex2:	ld a,c
	xor d
	push af
	ld hl,expcoef
	call poly
	pop af
	rla
	call c,onedivby
	ld hl,DAC
	pop af
	rla
	ld a,(DECTMP)
	jr c,ex3
	add a,(hl)
	jp m,overr
	ld (hl),a
	ret
ex3:	ld b,a
	ld a,(hl)
	sub b
	jp z,zerdac
	jp c,zerdac
	ld (hl),a
	ret
; Three figures and more: too much, but -129 to -32768 is just nothing
ex5:	call digits5
	jp c,overr
	pop af
	rla
	jp nc,overr
	ld de,129
	rst 20h
	jp c,overr
	ld de,32769
	rst 20h
	jp nc,overr
	jp zerdac
onedivby:
	call maf
	call mfmone
	jp decdiv

xsqroot:	ld a,(DAC)
	or a
	ret z
	jp m,fcer
	ld hl,HOLD2
	push af
	call mmf
	pop af
	sub 63
	sra a			; half the xpower, up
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

; DAC to the xpower of ARG, both double. Whole powers are multiplied out
xpower:	ld a,(ARG)
	or a
	jp z,mfmone2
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
	call xcutoff
	jr nz,pw5
	call whole
	jr c,pw5
	pop de			; (it was the xpower)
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
	ld a,(DAC)		; (one that got too small is too large then)
	or a
	jp z,overr
	jp onedivby
mfmone2:
	jp mfmone
pw5:	ld hl,HOLD
	call mfm
	call xlogarith
	ld hl,ARG
	call popto
	call decmul
	jp xexpo
; DE to the xpower of HL
xintexp: ld a,h			; small powers of whole numbers, as long as they are small too
	or a
	jr nz,ie9
	ld a,l
	dec a
	cp 15
	jr nc,ie9
	push hl
	push de
	ex de,hl
	call neghl
	ld a,e			; how often
	ex de,hl		; DE the number, HL it so far
	ld h,d
	ld l,e
ie1:	dec a
	jr z,ie2
	push af
	ld b,h
	ld c,l
	call mul16
	jr c,ie8
	bit 7,h
	jr nz,ie8
	pop af
	jr ie1
ie2:	pop de
	pop bc
	bit 7,d
	jr z,ie3
	bit 0,c
	call nz,minushl
ie3:	jp hltodac
ie8:	pop af
	pop de
	pop hl
ie9:	push de
	call hltodac
	call maf
	pop hl
	call hltodac
	jp xpower

; The numbers go in a row of 10^14, each the one before times rnda and then rndc more: that's how a real one's do.
; Below zero it's the row that starts with DAC's digits, and for zero the last one again
xrandom:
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
	include "bcoef.asm"
; The digits of DAC divided by ARG: what's left stays where it is, and what's taken off it is there twice, the other time a digit
; further. It's over when there's nothing left
xdvloop:
	push ix
	ld hl,DAC+1
	ld de,HOLD8+1
	ld bc,7
	ldir
	xor a
	ld (HOLD8),a
	ld (ARG),a
	ex de,hl
	ld b,9
dv0:	ld (hl),a
	inc hl
	djnz dv0
	ex de,hl
	ld hl,ARG
	ld c,8
	ldir
	ld (de),a
	ld hl,DVLOW
	ld b,9
dv1:	rrd
	inc hl
	djnz dv1
	call dvlast
	ld (DVLOWE),hl
	sub (DVLOW-1) and 0FFh
	ld (DVLOWN),a
	ld hl,ARG+8
	call dvlast
	ld (DVHIGHE),hl
	sub (ARG-1) and 0FFh
	ld (DVHIGHN),a
	ld de,HOLD8
	ld hl,DAC+1
dv2:	push hl
	ld a,(ARG+1)
	ld c,a
	ld hl,(DVHIGHE)
	ld a,(DVHIGHN)
	call dvdigit
	rlca
	rlca
	rlca
	rlca
	pop hl
	ld (hl),a
	push hl
	ld a,(DVLOW+1)
	ld c,a
	ld hl,(DVLOWE)
	ld a,(DVLOWN)
	call dvdigit
	pop hl
	or (hl)
	ld (hl),a
	inc hl
	inc de
	push hl
	ld h,d
	ld l,e
	xor a
dv3:	cp (hl)			; (at the latest DVLOW+1 isn't 0)
	inc hl
	jr z,dv3
	ld a,l
	pop hl
	cp (DVLOW+2) and 0FFh
	ld a,l
	jr z,dv4
	cp (DAC+9) and 0FFh
	jr nz,dv2
	pop ix
	ret
dv4:	cp (DAC+9) and 0FFh
	jr z,dv5
	ld (hl),0
	inc hl
	ld a,l
	jr dv4
dv5:	pop ix
	ret
; The last one before HL that isn't 0, and A its address's low byte
dvlast:	xor a
dl1:	dec hl
	cp (hl)
	jr z,dl1
	ld a,l
	ret
; A how often the A bytes that end at HL, the first digits of which are C, go into what's left at DE. (All in the same page)
dvdigit:
	ld ixh,a
	ld ixl,0
	ld (DVEND),hl
dg1:	ld h,d
	ld l,e
	ld a,(hl)
	or a
	jr nz,dg2
	inc hl
	ld a,(hl)
	cp c
	jr c,dg5
dg2:	push de
	ld a,e
	add a,ixh
	dec a
	ld e,a
	ld hl,(DVEND)
	ld b,ixh
	or a
dg3:	ld a,(de)
	sbc a,(hl)
	daa
	ld (de),a
	dec hl
	dec de
	djnz dg3
	jr c,dg4
	pop de
	inc ixl
	jr dg1
dg4:	ld a,e
	add a,ixh
	ld e,a
	ld hl,(DVEND)
	ld b,ixh
dg4b:	ld a,(de)
	adc a,(hl)
	daa
	ld (de),a
	dec hl
	dec de
	djnz dg4b
	pop de
dg5:	ld a,ixl
	ret
; HL how many points round a circle the angle in DAC is, and bit C in CLINE when it's below zero
xcircang:
	push bc
	call frcsng		; (six digits of it, and of a turn, or an arc that's to end at 1.5 pi may end a point before it)
	call frcdbl
	ld hl,DAC
	bit 7,(hl)
	res 7,(hl)
	pop bc
	jr z,xa1
	ld hl,CLINE
	ld a,(hl)
	or c
	ld (hl),a
xa1:	ld hl,oneturn
	call timesc
	call cutsng		; (six digits of that too, and the rest is cut off)
	call over1
	jp nz,fcer
	ld hl,(CN)
	add hl,hl
	add hl,hl
	add hl,hl
	push hl
	call maf
	pop hl
	call hltodac
	call decmul
	jp frcint
oneturn: db 64,15h,91h,55h,0,0,0,0	; 1 by 2 pi
; NZ when DAC is more than 1
over1:	ld a,(DAC)
	cp 65
	jr c,xo1
	ret nz
	ld hl,(DAC+1)
	ld a,(DAC+3)
	or h
	ret nz
	ld a,l
	sub 10h
	ret
xo1:	xor a
	ret
; HL a circle's ratio, DAC, times 256, or the reverse of it when it's more than 1, and A whether it was
xcircasp:
	call frcsng
	call frcdbl
	ld a,(DAC)
	dec a
	jp m,fcer
	call over1
	ld a,0
	jr z,xa2
	call maf
	call mfmone
	call decdiv
	call cutsng
	ld a,1
xa2:	push af
	ld hl,n256
	call timesc
	call frcint
	pop af
	ret
n256:	db 67,25h,60h,0,0,0,0,0
