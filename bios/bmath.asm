; arqMSX's open BIOS: BASIC's arithmetic. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; A real number is 0 for zero, or a sign bit and a power of ten (64 for 0), then 14 decimal digits after the point (6 for a
; single one). DAC and ARG have a 15th and 16th behind them while they're worked on

; --- What's moved from here to there
	local
	chunk
xtf:	pop de			; what's on the stack and DAC change places
	ld (DECTMP),de
	ld hl,HOLD2
	call popto
	call pushdac
	ld hl,HOLD2
	call mfm
	jr toback
; Four words from the stack to HL, under who called, and DAC onto it
popto:	pop ix
	ld b,4
po1:	pop de
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	djnz po1
	jp (ix)
pushdac:
	ld hl,DAC+7
pushto:	pop ix
	ld b,4
pp2:	ld d,(hl)
	dec hl
	ld e,(hl)
	dec hl
	push de
	djnz pp2
	jp (ix)
pha:	ld hl,ARG
	jr ph1
phf:	ld hl,DAC
ph1:	pop de
	ld (DECTMP),de
	call popto
	jr toback
ppa:	ld hl,ARG+7
	jr pp1
ppf:	ld hl,DAC+7
pp1:	pop de
	ld (DECTMP),de
	call pushto
toback:	ld hl,(DECTMP)
	jp (hl)
pushf:	pop de
	ld hl,(DAC+2)
	push hl
	ld hl,(DAC)
	push hl
	ex de,hl
	jp (hl)
	chunk
mfm4:	ld de,DAC
	ex de,hl
mhd4:	ex de,hl
	ld bc,4
	ldir
	ret
mvrm:	ld b,(hl)
	inc hl
	ld c,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld e,(hl)
	inc hl
	ret
vmov:	ex de,hl
	ld a,(VALTYP)
	ld c,a
	ld b,0
	ldir
	ret

; --- Plus and minus
	chunk
; Subtraction and addition begin with ARG's sign
decsub:	ld hl,ARG
	ld a,(hl)
	or a
	ret z
	xor 80h
	ld (hl),a
decadd:	ld a,(ARG)
	or a
	ret z
	ld b,a
	xor a
	ld (ARG+8),a
	ld (DAC+8),a
	ld a,(DAC)
	or a
	jp z,mfa
	xor b
	push af
	ld a,(DAC)
	and 7Fh
	ld c,a
	ld a,b
	and 7Fh
	sub c
	jr z,da2
	jr c,da1
	push af			; the larger one to DAC
	ld hl,DAC
	ld de,ARG
	ld b,8
da0:	ld a,(de)
	ld c,(hl)
	ld (hl),a
	ld a,c
	ld (de),a
	inc hl
	inc de
	djnz da0
	pop af
	jr da2
da1:	neg
da2:	cp 16
	jr nc,da9
	call shrarg
	pop af
	rla
	ld hl,ARG+8
	ld de,DAC+8
	ld b,8
	jr c,da5
	or a
da3:	ld a,(de)
	adc a,(hl)
	daa
	ld (de),a
	dec hl
	dec de
	djnz da3
	jp nc,decrou
	call incexp
	ld hl,DAC+1
	ld a,1
	call shr8
	jp decrou
da9:	pop af
	ret
da5:	or a
da6:	ld a,(de)
	sbc a,(hl)
	daa
	ld (de),a
	dec hl
	dec de
	djnz da6
	jp nc,decnrm
	ld hl,DAC+8		; it's below zero: the other sign
	ld b,8
	or a
da7:	ld a,0
	sbc a,(hl)
	daa
	ld (hl),a
	dec hl
	djnz da7
	ld a,(hl)
	xor 80h
	ld (hl),a
	jp decnrm
; ARG's digits to the right by A
shrarg:	srl a
	push af
	jr z,sa9
	ld c,a
	ld b,0
	ld hl,ARG+8
	or a
	sbc hl,bc
	ld de,ARG+8
	ld a,8
	sub c
	push bc
	ld c,a
	lddr
	pop bc
	ld b,c
	xor a
sa8:	ld (de),a
	dec de
	djnz sa8
sa9:	pop af
	ret nc
	ld hl,ARG+1
	xor a
; Eight bytes from HL a digit to the right, with A's coming in
shr8:	ld b,8
sh1:	rrd
	inc hl
	djnz sh1
	ret

; DAC with no zeros in front, and rounded
	chunk
decnrm:	ld hl,DAC+1
	ld b,8
dn1:	ld a,(hl)
	or a
	jr nz,dn2
	inc hl
	djnz dn1
	ld (DAC),a
	ret
dn2:	ld a,8
	sub b
	jr z,dn4
	push af
	ld c,b
	ld b,0
	ld de,DAC+1
	ldir
	ld b,a
	xor a
dn3:	ld (de),a
	inc de
	djnz dn3
	pop af
	add a,a
	call decexp
dn4:	ld a,(DAC+1)
	cp 10h
	jr nc,decrou
	ld hl,DAC+8
	call shl8
	ld a,1
	call decexp
; and rounded by its 15th digit
decrou:	ld hl,DAC+8
	ld a,(hl)
	ld (hl),0
	cp 50h
	ret c
	ld b,7
; One more in the B bytes before HL
roundup:
dr1:	dec hl
	ld a,(hl)
	add a,1
	daa
	ld (hl),a
	ret nc
	djnz dr1
	ld (hl),10h
incexp:	ld hl,DAC
	inc (hl)
	ld a,(hl)
	and 7Fh
	ret nz
	jp overr
; The power of ten less A. Below the least there is it's zero, and the caller's caller goes on
decexp:	ld c,a
	ld hl,DAC
	ld a,(hl)
	ld b,a
	and 7Fh
	sub c
	jr c,de1
	jr z,de1
	ld c,a
	ld a,b
	and 80h
	or c
	ld (hl),a
	ret
de1:	pop af
zerdac:	xor a
	ld (DAC),a
	ret
; Eight bytes that end at HL a digit to the left
shl8:	ld b,8
	xor a
sl2:	rld
	dec hl
	djnz sl2
	ret

; --- Times
	chunk
decmul:	ld hl,DAC
	ld a,(hl)
	or a
	ret z
	ld a,(ARG)
	or a
	jp z,zerdac2
	ld b,a
	xor (hl)
	and 80h
	ld c,a
	ld a,b
	and 7Fh
	ld b,a
	ld a,(hl)
	and 7Fh
	add a,b
	sub 64
	jp c,zerdac2
	jp z,zerdac2
	cp 128			; (also when its first digit turns out to be zero)
	jp nc,overr
	ld e,a
	push de
	push bc
	ld hl,DAC+1		; its 1, 2, 4 and 8 times, with a byte in front
	ld de,HOLD8+1
	ld bc,7
	ldir
	xor a
	ld (HOLD8),a
	ld hl,HOLD8+7
	ld de,HOLD8+15
	ld c,3
mu5:	push hl
	push de
	ld b,8
	or a
mu6:	ld a,(hl)
	adc a,a
	daa
	ld (de),a
	dec hl
	dec de
	djnz mu6
	pop hl			; (this one is doubled next)
	pop de
	ld d,h
	ld e,l
	push hl
	ld hl,8
	add hl,de
	ex de,hl
	pop hl
	dec c
	jr nz,mu5
	ld hl,DAC
	ld b,10
	xor a
mu7:	ld (hl),a
	inc hl
	djnz mu7
	ld de,ARG+7
	ld b,7
mu8:	ld a,(de)		; (zeros at the end do nothing yet)
	or a
	jr nz,mu10
	dec de
	djnz mu8
mu9:	ld a,(de)
mu10:	push de
	push bc
	push af
	call mdigit
	pop af
	rrca
	rrca
	rrca
	rrca
	call mdigit
	pop bc
	pop de
	dec de
	djnz mu9
	pop bc
	pop de
	ld a,e
	cp 128
	jr nz,mu11
	ld a,(DAC+1)		; (one too many, unless there's a zero in front)
	cp 10h
	jp nc,overr
	ld hl,DAC+8
	push bc
	call shl8
	pop bc
	ld a,127
mu11:	or c
	ld (DAC),a
	ld b,190
mu12:	djnz mu12
	jp decnrm
zerdac2:
	jp zerdac
; DAC and digit A times the number, and all of it a digit to the right
mdigit:	and 0Fh
	ld c,a
	ld hl,HOLD8+7
md1:	srl c
	jr nc,md3
	push hl
	ld de,DAC+7
	ld b,8
	or a
md2:	ld a,(de)
	adc a,(hl)
	daa
	ld (de),a
	dec hl
	dec de
	djnz md2
	pop hl
md3:	ld de,8
	add hl,de
	ld a,c
	or a
	jr nz,md1
	ld hl,DAC
	ld b,9
	jp sh1

; --- Divided by
	chunk
decdiv:	ld hl,DAC
	ld a,(ARG)
	or a
	jp z,dv0err
	ld b,a
	ld a,(hl)
	or a
	ret z
	xor b
	and 80h
	ld c,a
	ld a,b
	and 7Fh
	ld b,a
	ld a,(hl)
	and 7Fh
	sub b
	add a,65
	jp m,dvover		; 128 to 191, or below zero
	jp z,zerdac2
	or c
	ld (DAC),a
	call dvloop
	jp decnrm
dvover:	cp 0C0h
	jp c,overr
	jp zerdac2
; --- Whole numbers
	chunk
umult:	push hl
	call mul16
	ex de,hl
	pop hl
	ret
; HL BC times DE, and carry when it's too much for 16 bits
mul16:	ld hl,0
	ld a,16
mt1:	add hl,hl
	rl c
	rl b
	jr nc,mt3
	add hl,de
	jr nc,mt3
	inc bc
mt3:	dec a
	jr nz,mt1
	ld a,b
	or c
	ret z
	scf
	ret
; HL DE times HL: a real number in DAC when it's too much
	chunk
imult:	push hl
	push de
	ld a,h
	xor d
	push af
	call neghl
	ex de,hl
	call neghl
	ld b,h
	ld c,l
	call mul16
	jr c,im2
	pop bc			; the sign is B's
	bit 7,h
	jr nz,im1		; (-32768 comes out as a real one too)
	bit 7,b
	call nz,minushl
	pop de
	pop de
	jp makint
im1:	push bc
im2:	pop bc
	pop hl
	pop de
	call todacs
	call decmul
	jp dbltyp
; DE in DAC and HL in ARG
todacs:	push de
	call hltodac
	call maf
	pop hl
	jp hltodac
; (and BC in DAC, DE in ARG)
swapped: ex de,hl
	ld d,b
	ld e,c
	jr todacs
; Without its sign
	chunk
neghl:	bit 7,h
	ret z
minushl:
	xor a
	sub l
	ld l,a
	sbc a,a
	sub h
	ld h,a
	ret
isub:	ex de,hl
	push hl
	push de
	or a
	sbc hl,de
	pop de
	pop bc
	jp po,makint2
	jp iaddbig
	chunk
iaddbig:
	call swapped
	call decsub
dbltyp:	ld a,8
	ld (VALTYP),a
	ret
makint2:
	jp makint
	chunk
iadd:	push hl
	push de
	or a
	adc hl,de
	pop de
	pop bc
	jp po,makint2
	call swapped
	call decadd
	jp dbltyp
; HL DE by HL, and DE what's left
	chunk
idiv:	ld a,h
	and l
	inc a
	jr nz,iv1
	ex de,hl		; by -1: 32768 is no whole number
	ld d,a
	ld e,a
	jp isub
iv1:	call divide
	jp makint
imod:	call divide
	ex de,hl
	jp makint
divide:	ld a,h
	or l
	jp z,dv0err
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
; HL as DAC's whole number
	chunk
makint:	ld (DAC+2),hl
	ld a,2
	ld (VALTYP),a
	ret
; A = 1 when DE is less than HL, 0, or -1
icmp:	ld a,h
	xor d
	jp m,ic5
	rst 20h
	jr z,ic6
	jr c,ic4
	ld a,1
	ret
ic5:	ld a,d			; two signs
	rla
	ld a,1
	ret c
ic4:	ld a,255
	ret
ic6:	xor a
	ret

; --- One kind of number from another
	chunk
; HL as a real number in DAC, and its type a double one's
hltodac:
	push de
	ld a,h
	and 80h
	ld c,a
	call neghl
	ld a,h
	or l
	jr z,hd3
	push bc
	ld de,0			; five digits, in A, D and E
	ld b,16
	xor a
	ld c,a
hd1:	add hl,hl
	ld a,e
	adc a,a
	daa
	ld e,a
	ld a,d
	adc a,a
	daa
	ld d,a
	ld a,c
	adc a,a
	daa
	ld c,a
	djnz hd1
	ld hl,DAC+1
	ld (hl),c
	inc hl
	ld (hl),d
	inc hl
	ld (hl),e
	inc hl
	ld b,5
	xor a
hd2:	ld (hl),a
	inc hl
	djnz hd2
	pop bc
	ld a,c
	or 70
	ld (DAC),a
	pop de
	push de
	call decnrm
	jr hd4
hd3:	ld (DAC),a
hd4:	pop de
	jp dbltyp2
	chunk
frcdbl:	call getypr
	ret nc
	jp z,tmerr
	jp m,fd1
	ld hl,DAC+4
	xor a
	ld b,4
fd0:	ld (hl),a
	inc hl
	djnz fd0
dbltyp2:
	ld a,8
	ld (VALTYP),a
	ret
wholedbl:
fd1:	ld hl,(DAC+2)
	jp hltodac
frcsng:	call getypr
	jp z,tmerr
	jp po,fs1		; (it's one)
	call m,fd1
	ld a,(DAC)
	or a
	jr z,fs1
	ld hl,DAC+4
	ld a,(hl)
	cp 50h
	ld b,3
	call nc,roundup
fs1:	ld hl,DAC+4
	xor a
	ld b,4
fs2:	ld (hl),a
	inc hl
	djnz fs2
	ld a,4
	ld (VALTYP),a
	ret
; HL the whole number that DAC is without its fraction
frcint:	call getypr
	jp z,tmerr
	ld hl,(DAC+2)
	ret m
	call whole
	jp c,overr
	jp makint
; And as an address, up to 65535
frcadr:	call getypr
	jp z,tmerr
	ld hl,(DAC+2)
	ret m
	call digits5
	jp c,overr
	ld a,(DAC)
	rla
	jr nc,fa1
	ld a,h
	cp 80h			; (-32768 will do)
	jr c,fa2
	jp nz,overr
	ld a,l
	or a
	jp nz,overr
fa2:	call minushl
fa1:	jp makint
; C how many of a letter's 8 columns there are before the picture's right edge
gxroom:	ld a,(SCRMOD)
	cp 3
	ld a,(GRPACX)
	jr nz,gr1
	rrca			; (blocks of four points)
	rrca
	or 0C0h
gr1:	neg
	ld c,8
	jr z,gr2
	cp c
	ret nc
	ld c,a
gr2:	ret
; B less 31, or A when that's 0 or more than it
clamp:	ld c,a
	ld a,b
	sub 32
	cp c
	inc a
	ret c
	ld a,c
	ret
; The cursor to column H, line L, as text does it: not beyond the edges, and a cursor that shows goes along
	chunk
setcur:	ld a,1Bh
	call chput
	ld a,'Y'
	call chput
	ld a,l
	add a,1Fh
	call chput
	ld a,h
	add a,1Fh
	jp chput
; HL what DAC is, carry when it's too much
	chunk
whole:	call digits5
	ret c
	ld a,(DAC)
	rla
	jr c,wh2
	ld a,h
	rla
	ret
wh2:	ex de,hl
	ld hl,8000h
	or a
	sbc hl,de
	ex de,hl
	ret c
	call minushl
	or a
	ret
digits5:
	ld hl,0
	ld a,(DAC)
	and 7Fh
	sub 65
	jr nc,dg0
	or a
	ret
dg0:	cp 5
	ccf
	ret c
	inc a
	ld b,a
	ld c,0
dg1:	push bc
	ld a,c
	call digit
	sub '0'
	ld d,h
	ld e,l
	add hl,hl
	jr c,dg3
	add hl,hl
	jr c,dg3
	add hl,de
	jr c,dg3
	add hl,hl
	jr c,dg3
	ld e,a
	ld d,0
	add hl,de
	jr c,dg3
	pop bc
	inc c
	djnz dg1
	or a
	ret
dg3:	pop bc
	ret
; Digit A of DAC, from 0, as a letter
digit:	push hl
	cp 16
	jr nc,dt2
	srl a
	push af
	add a,(DAC+1) and 0FFh
	ld l,a
	ld h,DAC/256
	pop af
	ld a,(hl)
	jr c,dt1
	rrca
	rrca
	rrca
	rrca
dt1:	and 0Fh
	jr dt3
dt2:	xor a
dt3:	add a,'0'
	pop hl
	ret

; --- Signs, and one against the other
	chunk
; A = 1, 0 or -1 as DAC is, and the flags
signof:	call getypr
	jp z,tmerr
	jp m,sn1
	ld a,(DAC)
	or a
	ret z
sn0:	rla
	sbc a,a
	ret nz
	inc a
	ret
sn1:	ld hl,(DAC+2)
	ld a,h
	or l
	ret z
	ld a,h
	jr sn0
absfn:	call signof
	ret p
negfn:	call getypr
	jp z,tmerr
	jp m,ng1
	ld hl,DAC
	ld a,(hl)
	or a
	ret z
	xor 80h
	ld (hl),a
	ret
ng1:	ld hl,(DAC+2)
	ld a,h
	xor 80h
	or l
	jr z,ng2
	call minushl
	jp makint
ng2:	call hltodac
	jr negfn
sgnfn:	call signof
	ld l,a
	rla
	sbc a,a
	ld h,a
	jp makint
; ARG against DAC: 1 when it's less
	chunk
xdcomp:	ld hl,DAC
	ld a,(ARG)
	ld b,a
	or a
	jr nz,xd1
	ld a,(hl)		; the other one's sign
	or a
	ret z
	jr sn0b
xd1:	xor (hl)
	jp m,xd4
	ld a,(hl)
	or a
	jr z,xd4
	ld de,ARG
	ld c,b
	ld b,8
xd2:	ld a,(de)
	cp (hl)
	jr nz,xd3
	inc hl
	inc de
	djnz xd2
	xor a
	ret
xd3:	sbc a,a
	xor c
	jr xd5
xd4:	ld a,b			; ARG's sign is what counts
xd5:	rla
	ccf
	sbc a,a
xd6:	ret nz
	inc a
	ret
sn0b:	jp sn0
fcomp:	ld (ARG),bc
	ld (ARG+2),de
	ld hl,0
	ld (ARG+4),hl
	ld (ARG+6),hl
	ld (DAC+4),hl
	ld (DAC+6),hl
	jp xdcomp

; --- Without what's behind the point
	chunk
fixer:	call getypr
	ret m
	jp z,tmerr
	call frcdbl
	jr cutoff
intfn:	call getypr
	ret m
	jp z,tmerr
	call frcdbl
	ld a,(DAC)
	push af
	call cutoff
	pop bc
	ret z
	bit 7,b
	ret z
	call one2arg
	jp decsub
one2arg:
	ld hl,done
	jp mam
; NZ when there was something, of a double DAC
cutoff:	ld a,(DAC)
	or a
	ret z
	and 7Fh
	sub 64
	jr c,ct2
	jr z,ct2
	cp 14
	jr nc,ct3
	ld c,a
	ld b,0			; whether there's any
ct1:	ld a,c
	call digit
	sub '0'
	or b
	ld b,a
	ld a,c
	call nodigit
	inc c
	ld a,c
	cp 14
	jr nz,ct1
	ld a,b
	or a
	ret
ct2:	xor a			; all of it is
	ld (DAC),a
	inc a
	ret
ct3:	xor a
	ret
nodigit:
	push hl
	srl a
	push af
	add a,(DAC+1) and 0FFh
	ld l,a
	ld h,DAC/256
	pop af
	ld a,0Fh
	jr nc,nd5
	ld a,0F0h
nd5:	and (hl)
	ld (hl),a
	pop hl
	ret
done:	db 65,10h,0,0,0,0,0,0
