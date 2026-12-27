; arqMSX's open BIOS: BASIC's variables and strings. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; A variable is its type (which is how many bytes it takes), its name's two letters and those bytes. An array has its length
; from there on, how many dimensions, how long each is with the last one first, and all of it. A string's three bytes are its
; length and where it is

	local
	chunk
letstt:	call ptrget
	xor a
	ld (SUBFLG),a		; (FOR's variable is no array, but what it's given can be from one)
	push de
	ld a,(VALTYP)
	push af
	call chrgot
	rst 8
	db TEQ
	call frmevl
	pop af
	pop de
	push hl
	ld (TEMP),de
	call assign
	pop hl
	ret
; What's in DAC to the variable at DE, which is of type A
assign:	cp 3
	jr z,as3
	push de
	push af
	call totype
	pop af
	pop hl
; DAC, of type A, to HL
dacto:	cp 2
	jp nz,vmovmf
	ld de,(DAC+2)
	ld (hl),e
	inc hl
	ld (hl),d
	ret
as3:	push de
	call wantstr
	ld hl,(DAC+2)
	push hl
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld hl,(VARTAB)		; one that's in the program can stay there
	rst 20h
	jr c,as4
	ld hl,(TXTTAB)
	rst 20h
	jr c,as6
as4:	pop hl			; and one that was only just made
	push hl
	ld bc,-TEMPST
	add hl,bc
	jr nc,as5
	ld bc,-30
	add hl,bc
	jr c,as5
	ld hl,(FRETOP)
	rst 20h
	jr nc,as5
	ld hl,(MEMSIZ)
	rst 20h
	jr nc,as6
as5:	pop hl
	push hl
	call copystr
	pop hl
	call freedesc
	ld hl,DSCTMP
	jr as7
as6:	pop hl
	call freedesc
as7:	pop de
	ld bc,3
	ldir
	ret
; The string whose description is at HL again in the space for strings: its description in DSCTMP
copystr:
	push hl
	ld a,(hl)
	call makestr
	pop hl
	ld c,(hl)
	ld b,0
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,b
	or c
	ret z
	ldir
	ret
wantstr:
	rst 28h
	ret z
	jp tmerr

; --- Room for strings
; DE room for A characters, which DSCTMP then describes. A and BC stay
	chunk
makestr:
	push bc
	push af
	call strroom
	pop af
	ld (DSCTMP),a
	ld (DSCTMP+1),de
	pop bc
	ret
newroom: call makestr
	ld hl,DSCTMP
	ret
strroom:
	push af
	call sr1
	jr c,sr2
	pop af
	ret
sr2:	call garbage
	pop af
	call sr1
	ret nc
	jp oserr
sr1:	ld e,a
	ld d,0
	ld hl,(FRETOP)
	or a
	sbc hl,de
	ld de,(STKTOP)
	rst 20h
	ret c
	ld (FRETOP),hl
	inc hl
	ex de,hl
	or a
	ret
; What DSCTMP describes becomes DAC's, as one of the few that can be there without a variable
putstr:	ld de,DSCTMP
putde:	ld hl,(TEMPPT)
	ld a,l
	cp (TEMPST+30) and 0FFh
	jp z,sterr
	ld (DAC+2),hl
	ex de,hl
	ld bc,3
	ldir
	ld (TEMPPT),de
	ld a,3
	ld (VALTYP),a
	ret
; The string in DAC isn't needed there any more: HL its description, whose characters stay until there's a new one
frestr:	call wantstr
	ld hl,(DAC+2)
fredesc:
	push de
	push bc
	call freedesc
	jr nz,fd9
	ld a,(hl)		; the last one that was made: its room as well
	or a
	jr z,fd9
	push hl
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld hl,(FRETOP)
	inc hl
	rst 20h
	jr nz,fd8
	dec hl
	ld c,a
	pop de
	push de
	ld a,(de)
	ld c,a
	ld b,0
	add hl,bc
	ld (FRETOP),hl
fd8:	pop hl
fd9:	pop bc
	pop de
	ret
; Z when HL's was the last one in the list, which it then has left
freedesc:
	push hl
	ld de,(TEMPPT)
	dec de
	dec de
	dec de
	rst 20h
	pop hl
	ret nz
	ld (TEMPPT),de
	ret
; All strings that something still has go together at the top again, each time the highest that hasn't
	chunk
garbage:
	ld hl,(MEMSIZ)
	ld (FRETOP),hl
ga1:	ld hl,(STKTOP)
	ld (TEMP8),hl
	ld hl,0
	ld (TEMP9),hl
	ld hl,TEMPST
ga2:	ld de,(TEMPPT)
	rst 20h
	jr z,ga3
	call gacheck
	jr ga2
ga3:	ld hl,(VARTAB)
ga4:	ld de,(ARYTAB)
	rst 20h
	jr z,ga6
	ld a,(hl)
	inc hl
	inc hl
	inc hl
	cp 3
	jr nz,ga5
	call gacheck
	jr ga4
ga5:	ld e,a
	ld d,0
	add hl,de
	jr ga4
ga6:	ld de,(STREND)
	rst 20h
	jr z,ga9
	ld a,(hl)
	inc hl
	inc hl
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ex de,hl
	add hl,de
	ex de,hl		; DE the next one
	cp 3
	jr z,ga7
	ex de,hl
	jr ga6
ga7:	ld a,(hl)
	inc hl
	ld c,a
	ld b,0
	add hl,bc
	add hl,bc
ga8:	rst 20h
	jr z,ga6
	push de
	call gacheck
	pop de
	jr ga8
ga9:	ld hl,(TEMP9)
	ld a,h
	or l
	ret z
	ld c,(hl)
	ld b,0
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	push hl
	ld hl,(TEMP8)
	add hl,bc
	dec hl
	ld de,(FRETOP)
	lddr
	ld (FRETOP),de
	inc de
	pop hl
	ld (hl),d
	dec hl
	ld (hl),e
	jp ga1
; The string described at HL, which goes on by 3: the highest below FRETOP so far?
gacheck:
	ld a,(hl)
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	or a
	ret z
	push hl
	ld hl,(FRETOP)
	rst 20h
	jr c,gc9
	ld hl,(TEMP8)
	rst 20h
	jr nc,gc9
	ld (TEMP8),de
	pop hl
	push hl
	dec hl
	dec hl
	dec hl
	ld (TEMP9),hl
gc9:	pop hl
	ret

; --- Finding a variable
	hole 57F5h		; a point, BC and DE
	jp onepoint
	hole 58C1h		; a box, a line and a box's outline: programs in machine code use these
	jp boxat
	hole 58FCh
	jp lineat
	hole 5912h
	jp rectat
	hole 59DAh		; PAINT to the color A, from the point that's on the stack
	jp paintto
	hole 59E3h		; PAINT from BC and DE, to BDRATR
	jp paintat
	hole 5B19h		; CIRCLE behind its radius, DE: around GXPOS and GYPOS
	jp circleat
; HL at its name: DE where what it holds is, and VALTYP. HL behind it. It's made when it isn't there
	hole 5EA4h
ptrget:	xor a
	ld (DIMFLG),a
	jp ptrnew
	hole 5F5Dh
	jp ptrget
	hole 6627h		; room for a string of A characters, in DSCTMP
	jp newroom
	hole 67D0h
	jp frestr
	hole 6EC6h		; BLOAD, with what follows it at HL
	call chrgot
	jp bloadstt
	hole 72D4h		; a byte from the tape
	jp ctapi
	hole 72E9h		; the tape runs up to where its bytes begin
	push hl
	push de
	push bc
	call ctapin
	pop bc
	pop de
	pop hl
	ret
	hole 73ACh		; the program at TXTTAB runs
	jp runat
	hole 7810h		; (which ON it is, for a compiler: none that it can do)
	scf
	ret
	chunk
paintto:	call 129h
	jp c,fcer
	pop de
	pop bc
	jp paintat
	chunk
ptrnew:	call getname
	jp c,arrayat
	push hl
	call findvar
	call c,makevar
	pop hl
	ret
; BC its name and VALTYP its type, carry when it's an array's. HL behind it, at what follows
getname:
	ld a,(hl)
	call isalpha
	jp nc,synerr
	call upper
	ld b,a
	ld c,0
	push af
	rst 10h			; (it may have spaces in it)
	call isname
	jr nc,gm2
	call upper
	ld c,a
gm1:	rst 10h
	call isname
	jr c,gm1
gm2:	pop de			; D the first letter
	call vartype
	jr z,gm3
	push hl
	ld e,d
	ld d,0
	ld hl,DEFTBL-'A'
	add hl,de
	ld a,(hl)
	pop hl
	dec hl
gm3:	ld (VALTYP),a
	rst 10h
	cp '('
	jr z,gm4
	cp '['
	jr z,gm4
	or a
	ret
gm4:	ld a,(SUBFLG)
	or a
	ret nz			; (FOR's and DEF FN's can't be)
	scf
	ret
; Z and the type in A, for %, $, ! and #
vartype:
	ld a,(hl)
	cp '%'
	ld a,2
	ret z
	ld a,(hl)
	cp '$'
	ld a,3
	ret z
	ld a,(hl)
	cp '!'
	ld a,4
	ret z
	ld a,(hl)
	cp '#'
	ld a,8
	ret
spaces:	ld a,(hl)
	cp ' '
	ret nz
	inc hl
	jr spaces
; DE where variable BC of VALTYP holds what it does, or carry
findvar:
	ld hl,(ARYTAB)
	ex de,hl
	ld hl,(VARTAB)
	ld a,(VALTYP)
	jr fv2
fv1:	ld a,(hl)		; over this one
	inc hl
	inc hl
	inc hl
	add a,l
	ld l,a
	jr nc,fv1b
	inc h
fv1b:	ld a,(VALTYP)
fv2:	push af
	rst 20h
	jr z,fv9
	pop af
	cp (hl)
	jr nz,fv1
	inc hl
	ld a,(hl)
	cp b
	jr nz,fv3
	inc hl
	ld a,(hl)
	cp c
	jr z,fv4
	dec hl
fv3:	dec hl
	jr fv1
fv4:	inc hl
	ex de,hl
	or a
	ret
fv9:	pop af
	scf
	ret
; DE a new one, BC of VALTYP, with nothing in it
makevar:
	push bc
	ld a,(VALTYP)
	add a,3
	ld c,a
	ld b,0
	call morevars
	ld hl,(STREND)
	push hl
	add hl,bc
	ld (STREND),hl
	ex de,hl
	pop hl
	push bc
	push hl
	ld bc,(ARYTAB)
	or a
	sbc hl,bc
	ld b,h
	ld c,l
	inc bc
	pop hl
	lddr
	pop bc
	ld hl,(ARYTAB)
	push hl
	add hl,bc
	ld (ARYTAB),hl
	pop hl
	ld a,(VALTYP)
	pop bc
	ld (hl),a
	inc hl
	ld (hl),b
	inc hl
	ld (hl),c
	inc hl
	ld d,h
	ld e,l
	ld b,a
	xor a
mv1:	ld (hl),a
	inc hl
	djnz mv1
	ret
; BC more bytes at STREND, or it's out of memory
morevars:
	ld hl,(STREND)
	add hl,bc
	jr c,mv9
	ld de,120
	add hl,de
	jr c,mv9
	sbc hl,sp
	ret c
mv9:	jp omerr

; --- Arrays. HL is at the bracket, BC the name
	chunk
arrayat:
	ld a,(DIMFLG)
	push af
	ld a,(VALTYP)
	push af
	xor a
	ld (DIMFLG),a
	push bc
	ld b,a
aa1:	push bc			; its numbers go on the stack, under the name
	rst 10h
	call posint
	pop bc
	inc b
	push de
	pop ix
	ex (sp),ix
	push ix
	call chrgot
	cp ','
	jr z,aa1
	cp ')'
	jr z,aa2
	cp ']'
	jp nz,synerr
aa2:	inc hl
	ld (TEMP2),hl
	ld a,b
	pop bc
	ld (DECCNT),a		; how many
	ld l,a
	ld h,0
	add hl,hl
	add hl,sp
	inc hl
	ld a,(hl)
	ld (VALTYP),a
	inc hl
	inc hl
	ld a,(hl)
	ld (DIMFLG),a
	call findarray
	jr c,aa5
	ld a,(DIMFLG)
	or a
	jp nz,dderr
; Where in it: HL is at how many numbers it has
aa3:	ld a,(DECCNT)
	cp (hl)
	jp nz,bserr
	inc hl
	ld b,a
	ld de,0
aa4:	ld a,b
	pop bc			; the number, from the last to the first
	push af
	push bc
	ld c,(hl)
	inc hl
	ld b,(hl)
	inc hl
	ex (sp),hl
	or a
	sbc hl,bc
	jp nc,bserr
	add hl,bc
	push hl
	call mul16b		; DE = DE times BC
	pop hl
	add hl,de
	ex de,hl
	pop hl
	pop af
	ld b,a
	djnz aa4
	push hl
	ld a,(VALTYP)
	call timestype
	pop de
	add hl,de
	ex de,hl
	pop af
	pop af
	ld hl,(TEMP2)
	ret
; A new one. Without DIM every number's up to 10
aa5:	ld a,(DECCNT)
	add a,a
	add a,6			; (its head)
	push bc
	ld c,a
	ld b,0
	call morevars
	pop bc
	ld hl,(STREND)
	ld a,(VALTYP)
	ld (hl),a
	inc hl
	ld (hl),b
	inc hl
	ld (hl),c
	inc hl
	inc hl
	inc hl
	ld a,(DECCNT)
	ld (hl),a
	inc hl
	ld (TEMP3),sp
	ld de,1
	ld b,a
aa6:	push bc
	push de
	push hl
	ld de,11
	ld a,(DIMFLG)
	or a
	jr z,aa7
	ld hl,(TEMP3)
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld (TEMP3),hl
	inc de
aa7:	pop hl
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	ld b,d
	ld c,e
	pop de
	push hl
	call mul16b
	jp c,omerr
	pop hl
	pop bc
	djnz aa6
	push hl
	ld a,(VALTYP)
	call timestype
	jp c,omerr
	ld b,h
	ld c,l
	pop de			; BC bytes from DE on
	push de
	push bc
	ld hl,(STREND)
	or a
	ex de,hl
	sbc hl,de
	add hl,bc
	jp c,omerr
	ld b,h
	ld c,l
	push bc
	call morevars
	pop bc
	ld hl,(STREND)
	push hl
	add hl,bc
	ld (STREND),hl
	pop hl
	inc hl
	inc hl
	inc hl
	dec bc
	dec bc
	dec bc
	dec bc
	dec bc
	ld (hl),c
	inc hl
	ld (hl),b
	inc hl
	ld (TEMP3),hl
	pop bc
	pop hl
aa8:	ld (hl),0
	inc hl
	dec bc
	ld a,b
	or c
	jr nz,aa8
	ld hl,(TEMP3)
	ld a,(DIMFLG)
	or a
	jp z,aa3
	ld a,(DECCNT)		; DIM: that's all
	inc a
	inc a
	ld l,a
	ld h,0
	add hl,hl
	add hl,sp
	ld sp,hl
	ld hl,(TEMP2)
	ret
; Array BC of VALTYP: HL at how many numbers it has, or carry
findarray:
	ld hl,(ARYTAB)
fa2:	ld de,(STREND)
	rst 20h
	scf
	ret z
	ld a,(VALTYP)
	cp (hl)
	inc hl
	jr nz,fa3
	ld a,(hl)
	cp b
	jr nz,fa3
	inc hl
	ld a,(hl)
	dec hl
	cp c
fa3:	inc hl
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ret z			; (no carry)
	add hl,de
	jr fa2
; DE = DE times BC, and carry when that's too much. All but BC and DE go
mul16b:	call mul16
	ex de,hl
	ret
; HL = DE times A, a type
timestype:
	ld l,a
	ld h,0
	ld b,h
	ld c,l
	jp mul16

	chunk
dimstt:	ld a,1
	ld (DIMFLG),a
	call ptrnew
	xor a
	ld (DIMFLG),a
	call chrgot
	ret z
	rst 8
	db ','
	jr dimstt
erasestt:
	ld a,1
	ld (SUBFLG),a
	call getname
	xor a
	ld (SUBFLG),a
	push hl
	call findarray
	jp c,fcerr
	push hl
	add hl,de		; the next one
	ex (sp),hl
	ld de,-5
	add hl,de
	pop de
	push hl
	ld hl,(STREND)
	or a
	sbc hl,de
	ld b,h
	ld c,l
	ex de,hl
	pop de
	ld a,b
	or c
	jr z,er1c
	ldir
er1c:	ld (STREND),de
	pop hl
	call chrgot
	ret z
	rst 8
	db ','
	jr erasestt
; --- DEFINT, DEFSNG, DEFDBL and DEFSTR
	chunk
defint:	ld a,2
	jr df1c
defstr:	ld a,3
	jr df1c
defsng:	ld a,4
	jr df1c
defdbl:	ld a,8
df1c:	ld (FORTYP),a
df2c:	call defletter
	ld c,a
	ld b,a
	call chrgot
	cp 0F2h
	jr nz,df3c
	rst 10h
	call defletter
	ld b,a
df3c:	ld a,b
	sub c
	jp c,synerr
	inc a
	push hl
	ld hl,DEFTBL
	ld b,0
	add hl,bc
	ld b,a
	ld a,(FORTYP)
df4c:	ld (hl),a
	inc hl
	djnz df4c
	pop hl
	call chrgot
	ret z
	rst 8
	db ','
	jr df2c
defletter:
	ld a,(hl)
	call isalpha
	jp nc,synerr
	call upper
	sub 'A'
	push af
	rst 10h
	pop af
	ret

; --- DEF FN and FN. The variable of its name, with the first letter's top bit set, is where its definition is
	chunk
defstt:	cp 0DDh
	jp z,defusr
	rst 8
	db 0DEh
	call fnname
	push hl
	call findvar
	call c,makevar
	pop hl
	ex de,hl
	ld (hl),e
	inc hl
	ld (hl),d
	ex de,hl
	push hl
	ld hl,(CURLIN)
	ld a,h
	and l
	inc a
	ld e,12			; (it'd be gone with the next thing typed)
	jp z,error
	pop hl
	ld a,(hl)
	cp '('
	jp nz,datastt3
dn1c:	rst 10h			; its variables are made now: later they'd move the arrays
	call simplevar
	call chrgot
	cp ','
	jr z,dn1c
	rst 8
	db ')'
	jp datastt3
simplevar:
	ld a,1
	ld (SUBFLG),a
	call ptrnew
	xor a
	ld (SUBFLG),a
	ret
fnname:	ld a,1
	ld (SUBFLG),a
	call getname
	xor a
	ld (SUBFLG),a
	set 7,b
	ret
; HL at the name: DAC what it comes to
fncall:	call fnname
	ld a,(VALTYP)
	push af			; the result's type
	push hl
	call findvar
	jr nc,fn0
	ld e,18
	jp error
fn0:	ex de,hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	pop hl			; HL the caller's text and DE the definition's
	ld ix,(TEMPPT)
	push ix
	ld b,0
	call spaces
	ld a,(de)
	cp '('
	jp nz,fn4
	ld a,(hl)
	cp '('
	jp nz,synerr
; Each one's value goes on the stack: 8 bytes, or where a string's description is, then where its variable is, and its type
fn1:	inc de
	inc hl
	push bc
	ex de,hl
	call spaces
	push de
	call simplevar
	pop bc			; BC the caller's
	push hl
	push de
	ld a,(VALTYP)
	push af
	ld h,b
	ld l,c
	call spaces
	call frmevl
	pop af
	pop de
	pop bc			; BC the definition's
	ex (sp),hl		; HL how many so far, and the caller's text there
	push bc
	push de
	push hl
	push af
	cp 3
	jr z,fn2
	call totype
	jr fn3
fn2:	call wantstr
	ld de,(DAC+2)
	ld hl,-TEMPST
	add hl,de
	jr nc,fn2b
	ld bc,-30
	add hl,bc
	jr nc,fn2c
fn2b:	call putde
fn2c:	ld hl,(DAC+2)
	ld (DAC),hl
fn3:	pop af
	pop bc
	pop de
	ld (TEMP3),de
	pop de
	pop hl
	ld (TEMP2),hl		; (the caller's)
	push de
	pop ix
	ld hl,(DAC+6)
	push hl
	ld hl,(DAC+4)
	push hl
	ld hl,(DAC+2)
	push hl
	ld hl,(DAC)
	push hl
	ld hl,(TEMP3)
	push hl
	ld l,a
	push hl
	ld hl,(TEMP2)
	push ix
	pop de
	inc b
	ex de,hl
	call spaces
	ex de,hl
	call spaces
	ld a,(de)
	cp (hl)
	jp nz,synerr
	cp ','
	jp z,fn1
	cp ')'
	jp nz,synerr
	inc hl
	inc de
fn4:	ld ix,0
	add ix,sp
	push hl			; where the caller goes on
	push bc
	push ix
	push de
	call fnswap
	pop hl
	call spaces
	rst 8
	db TEQ
	call frmevl
	call chrgot
	jp nz,synerr
	call getypr
	jr nz,fn5
	ld hl,(DAC+2)		; a string: its description is kept while the others go
	ld de,DSCTMP
	ld bc,3
	ldir
fn5:	pop ix
	pop bc
	push bc
	call fnswap
	pop bc
	pop de			; where the caller goes on
	ld a,b
	or a
	jr z,fn7
fn6:	ld hl,12
	add hl,sp
	ld sp,hl
	djnz fn6
fn7:	pop hl
	ld (TEMPPT),hl
	pop bc			; B its type
	push de
	ld a,(VALTYP)
	cp 3
	jr nz,fn8
	ld a,b
	cp 3
	jp nz,tmerr
	call putstr
	pop hl
	ret
fn8:	ld a,b
	call totype
	pop hl
	ret
; The B variables whose values are from IX on, and those, change places
fnswap:	ld a,b
	or a
	ret z
fs3:	push bc
	ld b,(ix+0)
	ld l,(ix+2)
	ld h,(ix+3)
	ld a,b
	cp 3
	jr nz,fs4
	ld e,(ix+4)
	ld d,(ix+5)
	jr fs6
fs4:	push ix
	pop de
	inc de
	inc de
	inc de
	inc de
	cp 2
	jr nz,fs6
	inc de
	inc de
fs6:	ld c,(hl)
	ld a,(de)
	ld (hl),a
	ld a,c
	ld (de),a
	inc hl
	inc de
	djnz fs6
	ld bc,12
	add ix,bc
	pop bc
	djnz fs3
	ret
fnundo:	ret

; --- DEF USR and USR
	chunk
usrnum:	call chrgot		; HL at the table's entry, DE the text
	jr c,uu1
	cp 1Bh
	jr nc,uu0
	sub 11h
	jr c,uu0
	push af
	rst 10h
	pop af
	jr uu2
uu0:	xor a
	jr uu2
uu1:	jp synerr
uu2:	ex de,hl
	add a,a
	ld hl,USRTAB
	add a,l
	ld l,a
	ret nc
	inc h
	ret
defusr:	inc hl
	call usrnum
	push hl
	ex de,hl
	call chrgot
	rst 8
	db TEQ
	call frmqnt
	ex (sp),hl
	ld (hl),e
	inc hl
	ld (hl),d
	pop hl
	ret
usrfn:	call usrnum
	ld c,(hl)
	inc hl
	ld b,(hl)
	push bc
	ex de,hl
	call chrgot
	call paren
	pop de
	push hl
	ld hl,usret
	push hl
	push de
	ld a,(VALTYP)
	cp 3
	jr nz,us1b
	call frestr
	ex de,hl		; DE its description
	ld a,3
us1b:	ld hl,DAC
	ret
usret:	pop hl
	ret

	chunk
swapstt:
	call ptrnew
	push de
	ld a,(VALTYP)
	push af
	call chrgot
	rst 8
	db ','
	call getname		; (it has to be there)
	jr c,sw2
	push hl
	call findvar
	jp c,fcer
	pop hl
	jr sw3
sw2:	call arrayat
sw3:	pop bc
	ld a,(VALTYP)
	cp b
	jp nz,tmerr
	ex (sp),hl
sw1:	ld c,(hl)
	ld a,(de)
	ld (hl),a
	ld a,c
	ld (de),a
	inc hl
	inc de
	djnz sw1
	pop hl
	ret
