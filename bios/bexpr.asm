; arqMSX's open BIOS: what BASIC works out. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

; The expression at HL, to DAC and VALTYP. HL is at what follows it
	local
	hole 4C64h
frmevl:	jp fe0
	hole 4EF8h
	ret			; (loaders that leave their screen address on the stack go here)
	hole 517Ah		; the number in DAC gets the type A: programs in machine code use it, and 73ACh too
	jp totype
	hole 521Ch
getbyt:	jp getb
	hole 542Fh
frmqnt:	jp fq0
	chunk
fe0:	ld d,0
; and as far as what binds more than D
fe1:	push de
	push hl
	ld hl,-118		; there's to be some stack left
	add hl,sp
	ld de,(STREND)
	rst 20h
	jp c,omerr
	pop hl
	call operand
	pop de
fe2:	call chrgot
	ret z
	ld c,a
	sub 0EEh
	ret c
	cp 15
	ret nc
	cp 3
	jr nc,fe4
; A comparison: up to three signs, > 1, = 2 and < 4
	ld a,d
	cp 100
	ret nc
	push de
	ld d,0
fe3:	ld a,(hl)
	sub 0EEh
	jr c,fe3c
	cp 3
	jr nc,fe3c
	ld e,1
	jr z,fe3c
	or a
	jr z,fe3b
	inc e
	dec a
	jr z,fe3b
	inc e
	inc e
fe3b:	ld a,d
	xor e
	cp d
	ld d,a
	jp c,synerr
	rst 10h
	jr fe3
fe3c:	ld a,d
	pop de
	ld b,100
	ld c,a
	jr fe5
fe4:	push hl
	ld hl,levels-3
	ld b,0
	ld e,a
	ld a,c
	ld c,e
	add hl,bc
	ld b,(hl)
	ld c,a
	pop hl
	ld a,d
	cp b
	ret nc
	push bc
	push de
	rst 10h
	pop de
	pop bc
; The left one goes on the stack, then the right one's worked out. C is what's to be done, B how much it binds
fe5:	push de
	ex de,hl
	call getypr
	jr z,fe7
	jp m,fe7
	jp po,fe6
	ld hl,(DAC+6)
	push hl
	ld hl,(DAC+4)
	push hl
fe6:	ld hl,(DAC+2)
	push hl
	ld hl,(DAC)
	push hl
	jr fe8
fe7:	ld hl,(DAC+2)
	push hl
fe8:	ld a,(VALTYP)
	ld h,a
	ld l,c
	push hl
	ld a,b
	ex de,hl
	ld d,a
	call fe1
	ld (TEMP2),hl
	pop bc			; C what's to be done, B the left one's type
	ld a,b
	cp 3
	jp z,strop
	ld a,(VALTYP)
	cp 3
	jp z,tmerr
	or b
	cp 2
	jr nz,fe9
	pop de
	ld hl,(DAC+2)
	call intop
	jr fe10
fe9:	call toarg		; the left one in ARG and both double
	call realop
fe10:	ld hl,(TEMP2)
	pop de
	jp fe2
; + - * / ^ AND OR XOR EQV IMP MOD, 5Ch
levels:	db 121,121,124,124,127,80,70,60,50,40,122,123

; Two whole numbers, DE and HL
	chunk
intop:	ld a,c
	cp 8
	jr c,intcomp
	sub 0F1h
	jp z,iadd
	dec a
	jp z,isub
	dec a
	jp z,imult
	cp 3
	jr nc,bitop
	push bc			; / and ^ are done with real ones
	push de
	call hltodac
	call maf
	pop hl
	call hltodac
	pop bc
	jp ro3
; (and those of bits)
bitop:	sub 3
	jr z,bo1
	dec a
	jr z,bo2
	dec a
	jr z,bo3
	dec a
	jr z,bo4
	dec a
	jr z,bo5
	dec a
	jp z,imod
	jp idiv
bo1:	ld a,h
	and d
	ld h,a
	ld a,l
	and e
	jr bo9
bo2:	ld a,h
	or d
	ld h,a
	ld a,l
	or e
	jr bo9
bo4:	call bo3
notint:	ld a,h
	cpl
	ld h,a
	ld a,l
	cpl
	jr bo9
bo5:	ld a,d
	cpl
	or h
	ld h,a
	ld a,e
	cpl
	or l
	jr bo9
bo3:	ld a,h
	xor d
	ld h,a
	ld a,l
	xor e
bo9:	ld l,a
	jp makint
intcomp:
	push bc
	call icmp		; 1 when DE is less
	pop bc
; A = 1, 0 or -1 for less, the same and more, against the signs asked for in C
compared:
	inc a			; 2, 1 and 0: bits 4, 2 and 1
	add a,a
	jr nz,cp1b
	inc a
cp1b:	and c
	jr z,cp2b
	ld a,255
cp2b:	ld l,a
	ld h,a
	jp makint
; DAC double from what's on the stack, B's type, and ARG from DAC
toarg:	pop ix
	ld a,(VALTYP)
	cp b
	jr nc,ta1b
	ld a,b
ta1b:	push af			; (the finer one's)
	push bc
	call frcdbl
	call maf
	pop bc
	pop af
	ld (FORTYP),a
	ld a,b
	cp 2
	jr z,ta3
	ld hl,0
	ld (DAC+4),hl
	ld (DAC+6),hl
	pop hl
	ld (DAC),hl
	pop hl
	ld (DAC+2),hl
	cp 4
	jr z,ta2b
	pop hl
	ld (DAC+4),hl
	pop hl
	ld (DAC+6),hl
ta2b:	jp (ix)
ta3:	pop hl
	push ix
	push bc
	call hltodac
	pop bc
	ret
realop:	ld a,c
	cp 8
	jr nc,ro2
	push bc
	call xdcomp
	pop bc
	neg
	jr compared
ro2:	sub 0F1h
	ld hl,decadd
	jr z,ro4
	dec a
	ld hl,decsub
	jr z,ro4
	dec a
	ld hl,decmul
	jr z,ro4
	dec a
ro3:	ld a,c
	cp 0F4h
	jp z,decdiv
	cp 0F5h
	jr z,ro5
	push bc			; of bits: whole numbers
	call frcint
	push hl
	call mfa
	call dbltyp
	call frcint
	pop de
	pop bc
	jp intop
ro5:	jp power
ro4:	call jphl
	ld a,(FORTYP)
	cp 8
	ret z
	jp frcsng
jphl:	jp (hl)

; Two strings: together, or compared
	chunk
strop:	call wantstr
	ld a,c
	cp 0F1h
	jr z,so4
	cp 8
	jp nc,tmerr
	pop de			; the left one's description
	push bc
	push de
	call frestr
	ex de,hl
	pop hl
	push de
	call fredesc
	pop de
	ld c,(hl)
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ex de,hl		; HL the right one, DE and C the left one's letters
	ld b,(hl)
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	inc b
	inc c
so1:	dec b
	jr z,so2
	dec c
	ld a,1
	jr z,so3		; the left one's a part of it: less
	ld a,(de)
	cp (hl)
	inc de
	inc hl
	jr z,so1
	ld a,1
	jr c,so3
	ld a,255
	jr so3
so2:	dec c
	ld a,0
	jr z,so3
	dec a
so3:	pop bc
	call compared
	jr so9
so4:	pop hl
	push hl
	ld a,(hl)
	ld hl,(DAC+2)
	push hl
	add a,(hl)
	jp c,lserr
	call makestr
	pop hl
	ex (sp),hl
	call strto
	ex (sp),hl
	call strto
	call freedesc		; the right one was made last
	pop hl
	call freedesc
	call putstr
so9:	ld hl,(TEMP2)
	pop de
	jp fe2
; HL's characters to DE. HL stays
strto:	push hl
	ld c,(hl)
	ld b,0
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,c
	or a
	jr z,sx9
	ldir
sx9:	pop hl
	ret

; --- One thing: a number, a string, a variable, a function
	chunk
operand:
	call chrgot
	jr nz,op1
	or a
	ld e,24
	jp z,error
	jp synerr
op1:	jp c,opnum
	call isalpha
	jr c,opvar
	cp 20h
	jp c,opconst
	inc hl
	cp '"'
	jp z,strlit
	cp 0F1h
	jr z,operand
	cp 0F2h
	jr z,opneg
	cp 0E0h
	jp z,opnot
	cp '('
	jr z,opparen
	cp '&'
	jp z,opbase
	cp 0FFh
	jp z,opfn
	cp '.'
	jp z,opnum1
	dec hl
	ld de,operands
	ld b,a
op2:	ld a,(de)
	or a
	jp z,synerr
	inc de
	cp b
	jr z,op3
	inc de
	inc de
	jr op2
op3:	ex de,hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	push hl
	ex de,hl
	jp chrgtr
opvar:	call getname
	jr c,op5
	push hl
	call findvar
	jr c,op4
op6:	call varval
	pop hl
	ret
op5:	call arrayat
	push hl
	jr op6
op4:	ld hl,nothing8		; one that isn't there isn't made
	ex de,hl
	jr op6
nothing8: db 0,0,0,0,0,0,0,0
; What the variable at DE holds
varval:	ld a,(VALTYP)
	cp 3
	jr z,vv3
	ex de,hl
	cp 2
	jp nz,vmovfm
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld (DAC+2),hl
	ret
vv3:	ld (DAC+2),de
	ret
opparen:
	call frmevl
	rst 8
	db ')'
	ret
paren:	rst 8
	db '('
	jr opparen
opneg:	ld d,125
	call fe1
	push hl
	call negfn
	pop hl
	ret
opnot:	ld d,90
	call fe1
	push hl
	call frcint
	call notint
	pop hl
	ret
; A number as it's stored
opconst:
	inc hl
	cp 11h
	jr c,oc1
	cp 1Bh
	jr nc,oc3
	sub 11h
oc0:	ld e,a
	ld d,0
	jr oc2
oc1:	cp 0Fh
	jr nz,oc4
	ld a,(hl)
	inc hl
	jr oc0
oc3:	cp 1Ch
	jr z,oc4
	cp 1Dh
	ld c,4
	jr z,oc5
	ld c,8
	cp 1Fh
	jp nz,synerr
oc5:	ld a,c
	ld (VALTYP),a
	ld de,DAC
	ld b,0
	ldir
	ret
oc4:	cp 0Bh
	jp c,synerr
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
oc2:	ld (DAC+2),de
	ld a,2
	ld (VALTYP),a
	ret
opnum1:	dec hl
opnum:	jp fin
opbase:	ld a,(hl)
	call upper
	call based
	jr oc2
; A string in quotes stays where it is
strlit:	ld (DSCTMP+1),hl
	ld b,0
sl1c:	ld a,(hl)
	or a
	jr z,sl2c
	inc hl
	cp '"'
	jr z,sl2c
	inc b
	jr nz,sl1c
	jp lserr
sl2c:	ld a,b
	ld (DSCTMP),a
	push hl
	call putstr
	pop hl
	ret

; --- Functions
	chunk
opfn:	ld a,(hl)
	sub 81h
	cp 30h
	jp nc,synerr
	ld c,a
	ld b,0
	push bc
	rst 10h
	pop bc
	push hl
	ld hl,functions
	add hl,bc
	add hl,bc
	ld e,(hl)
	inc hl
	ld d,(hl)
	pop hl
	ld a,c
	cp 3			; LEFT$, RIGHT$ and MID$ have more
	jr nc,of1
	push de
	ret
of1:	push de
	push bc
	call paren
	pop bc
	pop de
	push hl
	ld hl,fnback
	push hl
	push de
	ld a,c
	cp 6
	ret c
	cp 14
	jp c,frcdbl
	ret
fnback:	pop hl
	ret
functions:
	dw leftfn,rightfn,midfn,sgnfn,intfn,absfn,sqroot,random,sine,logarith,expo,cosine,tangent,arctan,frefn
	dw inpfn,posfn,lenfn,strfn,valfn,ascfn,chrfn,peekfn,vpeekfn,spacefn,octfn,hexfn,lposfn,binfn,frcint,frcsng,frcdbl,fixer
	dw stickfn,strigfn,pdlfn,padfn,dskffn,fposfn,cvifn,cvsfn,cvdfn,eoffn,locfn,loffn,mkifn,mksfn,mkdfn
operands:
	db 0DDh
	dw usrfn
	db 0DEh
	dw fncall
	db 0E7h
	dw varptrfn
	db 0E1h
	dw erlfn
	db 0E2h
	dw errfn
	db 0E3h
	dw stringfn
	db 0E5h
	dw instrfn
	db 0E8h
	dw csrlinfn
	db 0E9h
	dw attrfn
	db 0EAh
	dw dskifn
	db 0ECh
	dw inkeyfn
	db 0EDh
	dw pointfn
	db 0CBh
	dw timefn
	db 0C7h
	dw spritefn
	db 0C8h
	dw vdpfn
	db 0C9h
	dw basefn
	db 0C1h
	dw playfn
	db 0CDh
	dw maxfn
	db 85h
	dw inputfn
	db 0

; What they give: a byte in A, a whole number in HL, and one up to 65535 in HL
	chunk
fnbyte:	ld l,a
	ld h,0
	jp makint
fnword:	bit 7,h
	jp z,makint
	push hl
	ld de,8000h
	or a
	sbc hl,de
	call hltodac
	call maf
	ld hl,b32768
	call mfm
	call decadd
	call dbltyp
	pop hl
	ret
b32768:	db 69,32h,76h,80h,0,0,0,0
; And what they're given: DAC as a byte, and as an address
dacbyte:
	call frcint
	ld a,h
	or a
	ld a,l
	ret z
	jp fcer
getb:	call frmevl
getb1:	push hl
	call dacbyte
	pop hl
	ld e,a
	ld d,0
	dec hl
	push de
	rst 10h
	pop de
	ld a,e
	ret
fq0:	call frmevl
	push hl
	call frcadr
	ex de,hl
	pop hl
	ret
posint:	call frmevl
	push hl
	call frcint
	ex de,hl
	pop hl
	bit 7,d
	ret z
	jp fcer
; Behind a comma
combyt:	call chrgot
	rst 8
	db ','
	jr getb

	chunk
lenfn:	call frestr
	ld a,(hl)
	jp fnbyte
ascfn:	call frestr
	ld a,(hl)
	or a
	jp z,fcer
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,(hl)
	jp fnbyte
chrfn:	call dacbyte
onechar:
	push af
	ld a,1
	call makestr
	pop af
	ld (de),a
	jp putstr
nostr:	xor a
	call makestr
	jp putstr
spacefn:
	call dacbyte
	ld c,' '
; A times C
manychar:
	call makestr
	or a
	jr z,mc2
	ld b,a
	ld a,c
mc1:	ld (de),a
	inc de
	djnz mc1
mc2:	jp putstr
stringfn:
	rst 8
	db '('
	call getb
	push af
	call chrgot
	rst 8
	db ','
	call frmevl
	rst 8
	db ')'
	pop bc
	push hl
	push bc
	ld a,(VALTYP)
	cp 3
	jr z,sf1
	call dacbyte
	jr sf2
sf1:	call ascfn
	ld a,l
sf2:	ld c,a
	pop af
	call manychar
	pop hl
	ret
hexfn:	call frcadr
	call fouth
	jr fromz
octfn:	call frcadr
	call fouto
	jr fromz
binfn:	call frcadr
	call foutb
	jr fromz
strfn:	xor a
	call pufout
; The text at HL up to a 0
fromz:	push hl
	ld b,255
fz1:	inc b
	ld a,(hl)
	inc hl
	or a
	jr nz,fz1
	ld a,b
	push bc
	call makestr
	pop bc
	pop hl
	ld c,b
	ld b,0
	ldir
	jp putstr
valfn:	call frestr
	ld a,(hl)
	or a
	jr z,vl9
	ld e,a
	ld d,0
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	push hl
	add hl,de		; a 0 behind it for a while
	ld d,(hl)
	ld (hl),0
	ex (sp),hl
	push de
	ld a,(hl)
	call spaces
	cp '&'
	jr nz,vl1
	inc hl
	ld a,(hl)
	call upper
	call based
	ex de,hl
	call makint
	jr vl2
vl1:	call fin
vl2:	pop de
	pop hl
	ld (hl),d
	ret
vl9:	ld l,a
	ld h,a
	jp makint

; LEFT$, RIGHT$ and MID$: the string, and a number behind it
	chunk
strnum:	rst 8
	db '('
	call frmevl
	call wantstr
	ld de,(DAC+2)
	push de
	call combyt
	pop de
	ret
leftfn:	call strnum
	ld b,a
	ld c,0
lf2:	push bc
	rst 8
	db ')'
	pop bc
; B characters of the string described at DE, from C on, or what there is of them
lf3:	push hl
	ld a,(de)
	sub c
	jr nc,lf4
	xor a
lf4:	cp b
	jr nc,lf5
	ld b,a
lf5:	ld a,b
	push de
	call makestr
	pop hl
	push hl
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,b
	ld b,0
	add hl,bc
	ld c,a
	or a
	jr z,lf6
	ldir
lf6:	pop hl
	call freedesc
	call putstr
	pop hl
	ret
rightfn:
	call strnum
	ld b,a
	ld a,(de)
	sub b
	jr nc,rf1
	xor a
rf1:	ld c,a
	jr lf2
midfn:	call strnum
	or a
	jp z,fcer
	dec a
	push de
	push af
	call midlen
	pop af
	pop de
	ld c,a
	jr lf2
; B the third number, or 255
midlen:	ld b,255
	call chrgot
	cp ')'
	ret z
	call combyt
	ld b,a
	ret
; MID$(A$,2,3)="..."
midstt:	rst 10h
	rst 8
	db '('
	call ptrnew
	call wantstr
	push de
	call combyt
	or a
	jp z,fcer
	dec a
	push af
	call midlen
	pop af
	ld c,a
	push bc
	rst 8
	db ')'
	rst 8
	db TEQ
	call frmevl
	pop bc
	pop de
	push hl
	push de
	push bc
	ld hl,(VARTAB)		; one that's in the program is copied first
	ex de,hl
	push hl
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	rst 20h
	pop hl
	jr nc,ms1
	push hl
	call copystr
	pop de
	ld hl,DSCTMP
	ld bc,3
	ldir
ms1:	call frestr
	pop bc
	pop de
	ld a,(de)
	sub c
	jp c,fcer
	jp z,fcer
	cp b
	jr nc,ms2
	ld b,a
ms2:	ld a,(hl)
	cp b
	jr nc,ms3
	ld b,a
ms3:	ld a,b
	or a
	jr z,ms9
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	push hl
	ex de,hl
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,b
	ld b,0
	add hl,bc
	ld c,a
	ex de,hl
	pop hl
	ldir
ms9:	pop hl
	ret

; INSTR(from, in, what)
	chunk
instrfn:
	rst 8
	db '('
	call frmevl
	ld c,1
	call getypr
	jr z,is1c
	call getb1
	or a
	jp z,fcer
	push af
	rst 8
	db ','
	call frmevl
	call wantstr
	pop bc
	ld c,b
is1c:	ld de,(DAC+2)
	push de
	push bc
	call chrgot
	rst 8
	db ','
	call frmevl
	rst 8
	db ')'
	push hl
	call frestr
	ex de,hl
	pop ix
	pop bc
	pop hl
	push ix
	push bc
	call fredesc
	pop bc
	ld a,(hl)		; HL's in what, DE's what's looked for, C from where
	sub c
	jr c,is8
	inc a
	ld b,a			; how many are left
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	push bc
	ld b,0
	dec c
	add hl,bc
	pop bc
	ld a,(de)
	or a
	ld a,c
	jr z,is9
is2:	ld a,(de)
	cp b
	jr z,is3
	jr nc,is8
is3:	push hl
	push de
	push bc
	ld b,a
	ex de,hl
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
is4:	ld a,(de)
	cp (hl)
	jr nz,is5
	inc de
	inc hl
	djnz is4
is5:	pop bc
	pop de
	pop hl
	ld a,c
	jr z,is9
	inc hl
	inc c
	djnz is2
is8:	xor a
is9:	call fnbyte
	pop hl
	ret

; --- Small ones
	chunk
frefn:	call getypr
	jr nz,fr9
	call frestr
	call garbage
	ld hl,(FRETOP)
	ld de,(STKTOP)
	jr fr10
fr9:	ld hl,0
	add hl,sp
	ld de,(STREND)
fr10:	or a
	sbc hl,de
	jp fnword
inpfn:	call frcadr
	ld b,h
	ld c,l
	in a,(c)
	jp fnbyte
posfn:	ld a,(CSRX)
	dec a
	jp fnbyte
lposfn:	ld a,(LPTPOS)
	jp fnbyte
peekfn:	call frcadr
	ld a,(hl)
	jp fnbyte
stickfn:
	call dacbyte
	cp 3
	jp nc,fcer
	call gtstck
	jp fnbyte
strigfn:
	call dacbyte
	cp 5
	jp nc,fcer
	call gttrig
sg9:	ld l,a
	ld h,a
	jp makint
pdlfn:	call dacbyte
	dec a
	cp 12
	jp nc,fcer
	inc a
	call gtpdl
	jp fnbyte
padfn:	call dacbyte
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
	jr sg9
erlfn:	push hl
	ld hl,(ERRLIN)
	call fnword
	pop hl
	ret
errfn:	push hl
	ld a,(ERRFLG)
	jr fn9b
csrlinfn:
	push hl
	ld a,(CSRY)
	dec a
fn9b:	call fnbyte
	pop hl
	ret
timefn:	push hl
	ld hl,(JIFFY)
	call fnword
	pop hl
	ret
inkeyfn:
	push hl
	call chsns
	jr z,ik1
	call chget
	call onechar
	jr ik2
ik1:	call nostr
ik2:	pop hl
	ret
varptrfn:
	rst 8
	db '('
	cp '#'
	jr z,vp1
	call ptrnew
	jr vp2
vp1:	rst 10h
	call getb
	push hl
	call fileat
	ex de,hl
	pop hl
vp2:	call chrgot
	rst 8
	db ')'
	push hl
	ex de,hl
	call makint
	pop hl
	ret
playfn:	call paren
	push hl
	call dacbyte
	cp 4
	jp nc,fcer
	ld b,a
	or a
	ld a,(MUSICF)
	jr z,pq2
pq3:	dec b
	jr z,pq4
	rrca
	jr pq3
pq4:	and 1
pq2:	and 7
	jr z,pq5
	ld a,255
pq5:	call sg9
	pop hl
	ret
maxfn:	rst 8			; MAXFILES
	db 0B7h
	push hl
	ld a,(MAXFIL)
	jr fn9b
; MKI$ and the like: DAC's bytes as a string, and back
mkifn:	call frcint
	ld a,2
	ld hl,DAC+2
	jr mk1
mksfn:	call frcsng
	ld a,4
	jr mk0
mkdfn:	call frcdbl
	ld a,8
mk0:	ld hl,DAC
mk1:	push hl
	call makestr
	pop hl
	ld c,a
	ld b,0
	ldir
	jp putstr
cvifn:	ld a,2
	ld de,DAC+2
	jr cv1b
cvsfn:	ld a,4
	jr cv0b
cvdfn:	ld a,8
cv0b:	ld de,DAC
cv1b:	push af
	push de
	call frestr
	pop de
	pop af
	cp (hl)
	jr z,cv2b
	jp nc,fcer
cv2b:	ld (VALTYP),a
	ld c,a
	ld b,0
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ldir
	ret
; INPUT$(n) from the keys, or INPUT$(n,#file)
	chunk
inputfn:
	rst 8
	db '$'
	rst 8
	db '('
	call getb
	push af
	ld a,(hl)
	cp ','
	jr z,if3
	rst 8
	db ')'
	pop af
	push hl
	push af
	call makestr
	pop af
	or a
	jr z,if2
	ld b,a
if1:	push bc
	push de
	call chget
	pop de
	pop bc
	cp 3
	jp z,ipbrk
	ld (de),a
	inc de
	djnz if1
if2:	call putstr
	pop hl
	ret
if3:	pop af
	jp infilefn
