; arqMSX's open BIOS: what BASIC prints, reads and lists. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

; --- Text to the screen, the printer or a file
	local
	chunk
prtext:	ld a,(hl)
	inc hl
	or a
	ret z
	rst 18h
	jr prtext
crlf:	ld a,13
	rst 18h
	ld a,10
	rst 18h
	ret
; A new line, unless it is one
freshline:
	call outcol
	or a
	ret z
	jr crlf
prde:	ex de,hl
; HL as a number up to 65535, with nothing around it
prhl:	push bc
	push de
	ld de,10000
	ld c,0
	call ph2
	ld de,1000
	call ph2
	ld de,100
	call ph2
	ld de,10
	call ph2
	ld a,l
	add a,'0'
	rst 18h
	pop de
	pop bc
	ret
ph2:	ld b,'0'-1
ph3:	inc b
	or a
	sbc hl,de
	jr nc,ph3
	add hl,de
	ld a,b
	or c
	cp '0'
	ret z			; (none in front)
	ld c,b
	ld a,b
	rst 18h
	ret
; A the column that what's printed is at, from 0
outcol:	call isflio
	jr z,oc5
	ld a,11			; (nobody knows for a file: a comma is always 3 spaces there, and TAB nothing)
	ret
oc5:	ld a,(PRTFLG)
	or a
	ld a,(LPTPOS)
	ret nz
	ld a,(CSRX)
	dec a
	ret
; Back to the screen
toscreen:
	push hl
	ld hl,0
	ld (PTRFIL),hl
	xor a
	ld (PRTFLG),a
	pop hl
	ret
; Text mode and a new line, for what BASIC has to say. The printer's line is ended too
backtext:
	call toscreen
	ld a,(LPTPOS)
	or a
	jr z,bt1
	ld a,1
	ld (PRTFLG),a
	call crlf
	call toscreen
bt1:	ld a,(SCRMOD)
	cp 2
	call nc,totext
	jp freshline
; HL's string, with a new line first when the screen has no room for it
prstr:	call getypr
	jr nz,prnum
	call frestr
	ld b,(hl)
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	call fits
	inc b
ps1:	dec b
	ret z
	ld a,(hl)
	inc hl
	rst 18h
	jr ps1
prnum:	xor a
	call pufout
	push hl
	ld b,0
ps2:	ld a,(hl)
	inc hl
	inc b
	or a
	jr nz,ps2
	pop hl
	call fits
	call prtext
	ld a,' '
	rst 18h
	ret
fits:	call isflio
	ret nz
	ld a,(PRTFLG)
	or a
	ret nz
	ld a,(CSRX)
	dec a
	ret z
	add a,b
	jr c,ft1
	dec a
	push hl
	ld hl,LINLEN
	cp (hl)
	pop hl
	ret c
ft1:	jp crlf

; --- PRINT
	chunk
lprintstt:
	ld a,1
	ld (PRTFLG),a
	call chrgot
	jr pr1
printstt:
	cp '#'
	call z,prfile
pr1:	call chrgot
	jr nz,pr2
prnl:	call crlf
prend:	jp toscreen
pr2:	jr z,prend
	cp TUSING
	jp z,prusing
	cp 0DBh
	jr z,prtab
	cp 0DFh
	jr z,prspc
	cp ','
	jr z,prcomma
	cp ';'
	jr z,prsemi
	call frmevl
	push hl
	call prstr
	pop hl
	call chrgot
	jr z,prnl
	jp pr2
prcomma:
	push hl
	call outcol
	ld b,a
	call isflio
	jr nz,pm2
	ld a,(PRTFLG)
	or a
	ld a,238
	jr nz,pm1
	ld a,(LINLEN)		; the last place that there's another 14 columns behind
	ld c,-28 and 0FFh
pm0:	push af
	ld a,c
	add a,14
	ld c,a
	pop af
	sub 14
	jr nc,pm0
	ld a,c
	or a
	jp p,pm1
	xor a
pm1:	cp b
	jr z,pm3
	jr c,pm3
pm2:	ld a,b
pm4:	sub 14
	jr nc,pm4
	neg
	ld b,a
	call manysp
	jr pm5
pm3:	call crlf
pm5:	pop hl
prsemi:	rst 10h
	jp pr2
prspc:	call prarg
	jr pt2
prtab:	call prarg
	push bc
	call outcol
	pop bc
	ld c,a
	ld a,b
	sub c
	jr c,pt3
	ld b,a
pt2:	inc b
	dec b
	call nz,manysp
pt3:	call chrgot
	cp ';'
	jr z,prsemi
	jp pr2
manysp:	ld a,' '
	rst 18h
	djnz manysp
	ret
; B the number in brackets, within the screen's width
prarg:	rst 10h
	call posint
	rst 8
	db ')'
	dec hl
	push hl
	ld b,e
	ld a,d
	or a
	jr nz,pa1
	ld a,(PRTFLG)
	or a
	jr nz,pa3
	call isflio
	jr nz,pa3
pa1:	ex de,hl
	ld a,(LINLEN)
	ld e,a
	ld d,0
pa2:	or a
	sbc hl,de
	jr nc,pa2
	add hl,de
	ld b,l
pa3:	pop hl
	inc hl
	ret

; PRINT USING
	chunk
UDESC	equ PARM1		; its description, and how far it's been used
UOFF	equ PARM1+2
UANY	equ PARM1+3		; not 0 once there was a place for something
prusing:
	rst 10h
	call frmevl
	call wantstr
	ld de,(DAC+2)
	ld (UDESC),de
	rst 8
	db ';'
	ld a,(de)
	or a
	jp z,fcer
	xor a
	ld (UANY),a
pu1:	xor a
	ld (UOFF),a
pu2:	call ugetc		; what's in between is printed
	jr c,pu8
	call ufield
	jr nc,pu3
	rst 18h
	jr pu2
pu3:	push af
	ld a,1
	ld (UANY),a
	call chrgot
	jr z,pu9b		; nothing more: it ends here
	push bc
	ld de,(UDESC)
	push de
	ld a,(UOFF)
	push af
	call frmevl
	pop af
	ld (UOFF),a
	pop de
	ld (UDESC),de
	pop bc
	pop af
	push hl
	cp 0FEh
	jr c,pu4
	call ustring
	jr pu5
pu4:	push af
	push bc
	call getypr
	jp z,tmerr
	pop bc
	pop af
	or 80h
	call pufout
	call prtext
pu5:	pop hl
	call chrgot
	jr z,pu6
	cp ';'
	jr z,pu7
	cp ','
	jp nz,synerr
pu7:	rst 10h
	jr z,pu9
	jr pu2
pu8:	ld a,(UANY)
	or a
	jp z,fcer
	call chrgot
	jr nz,pu1
	jr pu9
; The last one: what's behind it still comes, and then a new line
pu6:	call utail
	call crlf
	jr pu9
pu9b:	pop af
	call crlf
pu9:	push hl
	ld hl,(UDESC)
	call fredesc
	pop hl
	jp toscreen
utail:	call ugetc
	ret c
	call ufield
	ret nc
	rst 18h
	jr utail
; A the next character of the form, or carry. UPEEK leaves it there
ugetc:	call upeek
	ret c
	push hl
	ld hl,UOFF
	inc (hl)
	pop hl
	ret
upeek:	push hl
	push de
	ld hl,(UDESC)
	ld a,(UOFF)
	cp (hl)
	jr nc,uk1
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld l,a
	ld h,0
	add hl,de
	ld a,(hl)
	or a
	scf
uk1:	ccf
	pop de
	pop hl
	ret
; Is A the start of a place for something? Then no carry, and A is FEh for a string of B characters, FFh for a whole one, or
; a number's form with B and C
ufield:	ld bc,0
	cp '!'
	jr z,uf1
	ld d,a
	call abroad
	ld a,d
	jr z,uf6
	cp '&'			; whole, and between two \ of a length; in Japan @ and &
	jr z,uf2
	cp 5Ch
	jr z,uf3
	jr ufnum
uf6:	cp '@'
	jr z,uf2
	cp '&'
	jr nz,ufnum
uf1:	inc b
uf1b:	ld a,0FEh
	or a
	ret
uf2:	ld a,0FFh
	or a
	ret
uf3:				; two of it with spaces between
	ld a,(UOFF)
	ld e,a
	ld b,2
uf4:	call ugetc
	jr c,uf5
	cp d
	jr z,uf1b
	inc b
	cp ' '
	jr z,uf4
uf5:	ld a,e
	ld (UOFF),a
	ld a,d
	scf
	ret
ufnum:	ld d,a
	ld a,(UOFF)
	ld e,a
	push de
	ld a,d
	ld d,0			; its form
	cp '+'
	jr nz,un2
	set 3,d
	inc b
	call ugetc
	jr c,unno
un2:	cp '*'
	jr z,un3
	call iscurr
	jr z,un4
	cp '#'
	jr z,un6
	cp '.'
	jr z,un5
unno:	pop de
	ld a,e
	ld (UOFF),a
	ld a,d
	scf
	ret
un5:	call upeek
	jr c,unno
	cp '#'
	jr nz,unno
	ld c,1
	jr un9
un3:	call upeek
	jr c,unno
	cp '*'
	jr nz,unno
	call ugetc
	set 5,d
	ld b,2
	call upeek
	jr c,un20
	call iscurr
	jr nz,un7
	call ugetc
	inc b
	set 4,d
	jr un7
un4:	ld e,a
	call upeek
	jr c,unno
	cp e
	jr nz,unno
	call ugetc
	set 4,d
	ld b,2
	jr un7
un6:	inc b
un7:	call upeek
	jr c,un20
	cp '#'
	jr z,un8
	cp ','
	jr nz,un10
	set 6,d
un8:	call ugetc
	jr un6
un10:	cp '.'
	jr nz,un12
	call ugetc
	ld c,1
un9:	call upeek
	jr c,un20
	cp '#'
	jr nz,un12
	call ugetc
	inc c
	jr un9
un12:	ld a,(UOFF)		; four ^
	push af
	ld e,4
un13:	call ugetc
	jr c,un14
	cp '^'
	jr nz,un14
	dec e
	jr nz,un13
	pop af
	set 0,d
	jr un15
un14:	pop af
	ld (UOFF),a
un15:	call upeek
	jr c,un20
	bit 3,d
	jr nz,un20
	cp '-'
	jr z,un16
	cp '+'
	jr nz,un20
	set 3,d
un16:	set 2,d
	call ugetc
un20:	ld a,d
	pop de
	or a
	ret
	chunk
; Z in Japan
abroad:	ld a,(2Ch)
	and 0F0h
	ret
	chunk
; The sign for money: Z when A is it
iscurr:	push bc
	ld b,a
	call currency
	cp b
	ld a,b
	pop bc
	ret
	chunk
currency:
	call abroad
	ld a,5Ch
	ret z
	ld a,'$'
	ret
	chunk
; The string in DAC in B characters, or whole
ustring:
	push af
	push bc
	call frestr
	pop bc
	pop af
	inc a
	ld c,(hl)
	jr nz,ug1
	ld b,c
ug1:	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	inc b
ug2:	dec b
	ret z
	ld a,c
	or a
	ld a,' '
	jr z,ug3
	dec c
	ld a,(hl)
	inc hl
ug3:	rst 18h
	jr ug2

; --- INPUT
	chunk
inputstt:
	cp '#'
	jp z,infile
	cp '"'
	jr nz,ip1
	inc hl
	call strlit
	push hl
	call frestr
	call ps0
	pop hl
	rst 8
	db ';'
ip1:	push hl
ip2:	call qinlin
	jp c,ipbrk
	inc hl
	pop de
	push de
	ld a,(hl)
	or a
	ex de,hl
	jr nz,ip3
	pop de
	jp datastt3		; nothing typed leaves them as they were
ip3:	push de
	call ptrnew
	push de
	pop ix
	pop de
	ex de,hl		; HL what was typed, DE the statement
	push de
	push ix
	ld a,(VALTYP)
	push af
	ld c,0
	call getitem
	jr c,ipredo
	call spaces
	or a
	jr z,ip4
	cp ','
	jr nz,ipredo
ip4:	pop af
	pop de
	push hl
	call assign
	pop de
	pop hl
	call chrgot
	jr z,ip6
	rst 8
	db ','
	ld a,(de)
	inc de
	or a
	jr nz,ip3
	push hl			; there's more to come
	ld a,'?'
	rst 18h
	call qinlin
	jp c,ipbrk
	inc hl
	ex de,hl
	pop hl
	jr ip3
ip6:	pop bc
	ld a,(de)
	or a
	ret z
	push hl
	ld hl,extramsg
	call prtext
	pop hl
	ret
ipredo:	pop af
	pop af
	pop af
	ld hl,redomsg
	call prtext
	call errtidy
	jr ip2
ipbrk:	ld hl,(SAVTXT)
	jp brk
extramsg: db "?Extra ignored",13,10,0
redomsg: db "?Redo from start",13,10,0
ps0:	ld b,(hl)
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	inc b
	jp ps1
; An item of type A at HL, to DAC. A string ends at a comma, or C. Carry when it isn't what was asked for
getitem:
	push af
	call spaces
	pop af
	cp 3
	jr z,gi5
	push de
	ld a,(hl)
	cp '&'
	jr nz,gi3b
	inc hl
	ld a,(hl)
	call upper
	call based
	ex de,hl
	call makint
	ex de,hl
	pop de
	or a
	ret
gi3b:	ld a,(hl)
	call isdigit
	jr c,gi4b
	cp '.'
	jr z,gi4b
	cp '+'
	jr z,gi4b
	cp '-'
	jr z,gi4b
	or a
	jr z,gi4b		; (nothing is 0)
	cp ','
	jr z,gi4b
	cp ':'
	jr z,gi4b
	pop de
	scf
	ret
gi4b:	call fin
	pop de
	or a
	ret
gi5:	ld a,(hl)
	cp '"'
	jr nz,gi6b
	inc hl
	call strlit
	or a
	ret
gi6b:	ld (DSCTMP+1),hl
	ld b,0
gi7b:	ld a,(hl)
	or a
	jr z,gi8b
	cp ','
	jr z,gi8b
	cp c
	jr z,gi8b
	inc hl
	inc b
	jr nz,gi7b
gi8b:	ld a,b
	ld (DSCTMP),a
	push hl
	call putstr
	pop hl
	or a
	ret
; LINE INPUT
lineinput:
	rst 10h
	cp '#'
	jp z,linefile
	cp '"'
	jr nz,li1
	inc hl
	call strlit
	push hl
	call frestr
	call ps0
	pop hl
	rst 8
	db ';'
li1:	call ptrnew
	call wantstr
	push hl
	push de
	call inlin
	jp c,ipbrk
	inc hl
strbuf:	ld (DSCTMP+1),hl	; what's at HL up to a 0 is the string's
	ld b,255
li2:	inc b
	ld a,(hl)
	inc hl
	or a
	jr nz,li2
	ld a,b
	ld (DSCTMP),a
	call putstr
	pop de
	ld a,3
	call assign
	pop hl
	ret

; --- READ and RESTORE. DATPTR is at the comma or the end before the next one
	chunk
readstt:
	call ptrnew
	push hl
	push de
	ld a,(VALTYP)
	push af
	ld hl,(DATPTR)
	ld a,(hl)
	cp ','
	jr z,rd5
rd1b:	ld a,(hl)
	or a
	jr nz,rd3
	inc hl
	ld a,(hl)
	inc hl
	or (hl)
	ld e,4
	jp z,error
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld (DATLIN),de
	inc hl
	jr rd1b
rd3:	cp TDATA
	jr z,rd5
	call skiptok
	jr rd1b
rd5:	inc hl
	ld c,':'
	pop af
	push af
	call getitem
	jr c,rderr
	call spaces
	or a
	jr z,rd6
	cp ':'
	jr z,rd6
	cp ','
	jr nz,rderr
rd6:	ld (DATPTR),hl
	pop af
	pop de
	call assign
	pop hl
	call chrgot
	ret z
	rst 8
	db ','
	jr readstt
rderr:	ld hl,(DATLIN)
	ld (CURLIN),hl
	jp synerr
restorestt:
	jr z,restor0
	call wantline
	push hl
	call fndlin
	jp nc,ulerr
	ld h,b
	ld l,c
	dec hl
	jr rs5
restor0:
	push hl
	ld hl,(TXTTAB)
	dec hl
rs5:	ld (DATPTR),hl
	pop hl
	ret

; --- LIST and what else has to do with lines
	chunk
lliststt:
	ld a,1
	ld (PRTFLG),a
liststt:
	call chrgot
	call lines2
	pop de			; (it doesn't go on after it)
ls1:	ld h,b
	ld l,c
	ld a,(hl)
	inc hl
	or (hl)
	jr z,ls9
	call breakkey
	push hl
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ex (sp),hl
	dec hl
	ld c,(hl)
	inc hl
	ld b,(hl)
	pop hl
	push bc
	push hl
	ld hl,(TEMP3)
	rst 20h
	pop hl
	jr c,ls8
	ld (DOT),de
	call listline
	call crlf
	pop bc
	jr ls1
ls8:	pop bc
ls9:	call toscreen
	jp ready
breakkey:
	push hl
	push bc
	call iscntc
	pop bc
	pop hl
	ld a,(INTFLG)
	cp 3
	ret nz
	xor a
	ld (INTFLG),a
	call kilbuf2
	ld hl,(SAVTXT)
	jp brk
; Two lines' numbers at HL, either of which can be left out: BC where the first is, and TEMP3 the last
lines2:	ld de,0
	ld bc,65530
	jr z,l2e
	cp 0F2h
	jr z,l2a
	call oneline
	ld b,d
	ld c,e
	call chrgot
	jr z,l2e
	rst 8
	db 0F2h
	jr l2b
l2a:	rst 10h
l2b:	ld bc,65530
	jr z,l2e
	push de
	call oneline
	ld b,d
	ld c,e
	pop de
	call chrgot
	jp nz,synerr
l2e:	ld (TEMP3),bc
	push hl
	call fndlin
	pop hl
	ret
oneline:
	ld de,(DOT)
	cp '.'
	jp nz,wantline
	rst 10h
	ret
; Line DE, whose text is at HL
listline:
	push hl
	call prde
	pop hl
	ld a,' '
	rst 18h
	jr listtext
lt0:	call listout
; The text at HL as it was typed
listtext:
	ld a,(hl)
	inc hl
	or a
	ret z
	cp '"'
	jr z,ltstr
	cp ':'
	jr z,ltcolon
	cp 80h
	jr nc,lttok
	cp 20h
	jp c,ltnum
	jr lt0
listout:
	rst 18h
	ret
ltstr:	rst 18h
	ld a,(hl)
	or a
	ret z
	inc hl
	cp '"'
	jr nz,ltstr
	jr lt0
ltcolon:
	ld a,(hl)
	cp TELSE
	jr z,listtext
	cp TREM
	ld a,':'
	jr nz,lt0
	inc hl
	ld a,(hl)
	cp 0E6h
	jr z,lt4
	dec hl
	ld a,':'
	jr lt0
lt4:	inc hl
	ld a,27h
	rst 18h
	jr ltrest
ltrest:	ld a,(hl)
	or a
	ret z
	inc hl
	rst 18h
	jr ltrest
lttok:	ld c,a
	cp 0FFh
	jr nz,lt5
	ld a,(hl)
	inc hl
	and 7Fh
	ld c,a
lt5:	call prword
	ld a,c
	cp TREM
	jr z,ltrest
	cp TDATA
	jr nz,listtext
lt6:	ld a,(hl)
	or a
	ret z
	cp ':'
	jr z,listtext
	inc hl
	rst 18h
	cp '"'
	jr nz,lt6
lt7:	ld a,(hl)
	or a
	ret z
	inc hl
	rst 18h
	cp '"'
	jr nz,lt7
	jr lt6
; The word whose number is C
prword:	push hl
	ld hl,signs2
	ld b,signs2n
pw1b:	ld a,(hl)
	inc hl
	cp c
	ld a,(hl)
	inc hl
	jr z,pw9
	djnz pw1b
	call wordof
	jr c,pw8
	ld hl,WORDB
	ld a,(hl)
	inc hl
pw7:	rst 18h
	ld a,(hl)
	inc hl
	bit 7,a
	jr z,pw7
	and 7Fh
pw9:	rst 18h
pw8:	pop hl
	ret
signs2:	db 0EEh,'>',TEQ,'=',0F0h,'<',0F1h,'+',0F2h,'-',0F3h,'*',0F4h,'/',0F5h,'^',0FCh,5Ch,0E6h,27h
signs2n	equ 10
; A number, whose first byte is A
ltnum:	cp 11h
	jr c,ln1b
	cp 1Bh
	jr nc,ln1b
	add a,'0'-11h
	rst 18h
	jp listtext
ln1b:	cp 0Fh
	jr nz,ln2
	ld e,(hl)
	inc hl
	ld d,0
	jr ln3
ln2:	cp 1Dh
	ld c,4
	jr z,ln5
	cp 1Fh
	ld c,8
	jr z,ln5
	cp 0Bh
	jr c,ln9
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	cp 0Bh
	jr z,ln6
	cp 0Ch
	jr z,ln7
	cp 0Dh			; (a line's address isn't used here)
ln3:	push hl
	call prde
ln4:	pop hl
	jp listtext
ln9:	rst 18h
	jp listtext
ln6:	push hl
	ex de,hl
	call makint
	call fouto
	ld b,'O'
	jr ln8
ln7:	push hl
	ex de,hl
	call makint
	call fouth
	ld b,'H'
ln8:	ld a,'&'
	rst 18h
	ld a,b
	rst 18h
	call prtext
	jr ln4
ln5:	ld a,c
	ld (VALTYP),a
	ld b,0
	ld de,DAC
	ldir
	push hl
	xor a
	call pufout
	inc hl
	push hl
	call prtext
	pop hl
; A sign says what it is when it could be something else
	ld a,(VALTYP)
	cp 8
	ld bc,700h+'#'
	jr z,ln10
	ld bc,700h+'!'
ln10:	ld d,0
ln11:	ld a,(hl)
	inc hl
	or a
	jr z,ln12
	cp '.'
	jr z,ln13
	cp 'E'
	jr z,ln4
	inc d
	jr ln11
ln13:	ld a,c
	cp '!'
	jr z,ln4
	jr ln11
ln12:	ld a,c
	cp '#'
	jr z,ln14
	call whole
	jr c,ln4
ln15:	ld a,c
	rst 18h
	jr ln4
ln14:	ld a,d
	cp b
	jr c,ln15
	jr ln4

	chunk
deletestt:
	jp z,fcer
	call lines2
	push bc
	ld de,(TEMP3)
	call fndlin
	jr c,de2		; (HL is the one after it)
	ld h,b
	ld l,c
de2:	pop bc
	push hl
	or a
	sbc hl,bc
	pop hl
	jp z,fcer
	jp c,fcer
	call dellines
	call links
	call runc
	jp ready
autostt:
	ld de,10
	push de
	jr z,au2
	cp ','
	jr z,au1
	pop af
	call oneline
	push de
au1:	ld de,(AUTINC)
	call chrgot
	ld de,10
	jr z,au2
	rst 8
	db ','
	ld de,(AUTINC)
	jr z,au2
	call wantline
au2:	ld a,d
	or e
	jp z,fcer
	ld (AUTINC),de
	pop de
	ld (AUTLIN),de
	ld a,1
	ld (AUTFLG),a
	call toscreen
	jp main1
; RENUM new, from, step
RNEW	equ PARM1
RFROM	equ PARM1+2
RSTEP	equ PARM1+4
renumstt:
	ld bc,10
	ld (RNEW),bc
	ld (RSTEP),bc
	ld bc,0
	ld (RFROM),bc
	jr z,renum
	cp ','
	jr z,rn1b
	call wantline
	ld (RNEW),de
	jr z,renum
rn1b:	rst 8
	db ','
	jr z,renum
	cp ','
	jr z,rn2b
	call oneline
	ld (RFROM),de
	jr z,renum
rn2b:	rst 8
	db ','
	call wantline
	ld (RSTEP),de
	jp nz,synerr
renum:	ld hl,(RSTEP)
	ld a,h
	or l
	jp z,fcer
	ld de,(RFROM)		; those before it have to stay below the new ones
	call fndlin
	push bc
	ld de,(RNEW)
	call fndlin
	pop hl
	push hl
	or a
	sbc hl,bc
	jr z,rn3b
	jp nc,fcer
rn3b:	pop hl
	push hl
	ld de,(RNEW)
rn4b:	ld a,(hl)		; and there's to be a number for each
	inc hl
	or (hl)
	jr z,rn5b
	dec hl
	call nextline
	push hl
	ld hl,(RSTEP)
	add hl,de
	ex de,hl
	pop hl
	jp c,fcer
	jr rn4b
; The numbers in the program: each one that's there becomes what it'll be
rn5b:	ld hl,(TXTTAB)
rn6b:	ld a,(hl)
	inc hl
	or (hl)
	jp z,rn10
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld (DATLIN),de
rn7b:	ld a,(hl)
	cp 0Eh
	jr z,rn8c
	call skiptok
	jr nz,rn7b
	inc hl
	jr rn6b
rn8c:	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	push hl
	ld a,d
	or e
	jr z,rn9b
	call fndlin
	jr nc,rn9c
	ld hl,(RFROM)
	ex de,hl
	rst 20h
	jr c,rn9b		; (one that stays)
	ld h,b
	ld l,c			; how many from the first on
	ld de,(RNEW)
	ld bc,(RFROM)
	push hl
	push de
	ld d,b
	ld e,c
	call fndlin
	pop de
	ld h,b
	ld l,c
	pop bc
rn11:	or a
	sbc hl,bc
	add hl,bc
	jr z,rn12
	call nextline
	push hl
	ld hl,(RSTEP)
	add hl,de
	ex de,hl
	pop hl
	jr rn11
rn12:	pop hl
	ld (hl),d
	dec hl
	ld (hl),e
	inc hl
	push hl
rn9b:	pop hl
	inc hl
	jr rn7b
rn9c:	push de
	ld hl,undefmsg
	call prtext
	pop hl
	call prhl
	ld hl,inmsg
	call prtext
	ld hl,(DATLIN)
	call prhl
	call crlf
	jr rn9b
undefmsg: db "Undefined line ",0
; And then the lines' own
rn10:	pop hl
	ld de,(RNEW)
rn13:	ld a,(hl)
	inc hl
	or (hl)
	jr z,rn14
	dec hl
	push hl
	inc hl
	inc hl
	ld (hl),e
	inc hl
	ld (hl),d
	pop hl
	call nextline
	push hl
	ld hl,(RSTEP)
	add hl,de
	ex de,hl
	pop hl
	jr rn13
rn14:	call runc
	jp ready
nextline:
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ret
