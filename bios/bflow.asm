; arqMSX's open BIOS: the statements that say what's done next, and errors. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

; --- One statement after the other, from HL: at a colon, or the 0 at a line's end
	local
	hole 4601h
newstt:	jp ns0
	hole 4666h
	jp chrgtr
	hole 475Ah
fcerr:	jp fcer
	chunk
ns0:	ld (SAVTXT),hl
	ld (SAVSTK),sp
	ei
	ld a,(ONGSBF)
	or a
	call nz,trapped
	ld a,(INTFLG)
	or a
	call nz,stopped
	ld a,(hl)
	cp ':'
	jr z,gone
	or a
	jp nz,synerr
	inc hl
	ld a,(hl)
	inc hl
	or (hl)
	jp z,endprog
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld (CURLIN),de
	ld a,(TRCFLG)
	or a
	call nz,trace
gone:	rst 10h
gone2:	ld de,newstt
	push de
	ret z
gone3:	cp '_'
	jp z,callstt
	sub 81h
	jp c,letstt
	cp 58h
	jr nc,gn1
	ex de,hl
	add a,a
	ld l,a
	ld h,0
	jr nc,gn0
	inc h
gn0:	ld bc,statements
	add hl,bc
	ld c,(hl)
	inc hl
	ld b,(hl)
	push bc
	ex de,hl
	jp chrgtr
gn1:	cp 0FFh-81h
	jp nz,synerr
	inc hl			; MID$ can be given something
	ld a,(hl)
	cp 83h
	jp z,midstt
	cp 0A3h
	jp z,strigstt
	cp 85h
	jp nz,synerr
	dec hl
	jp intervalstt
trace:	push hl
	ld a,'['
	rst 18h
	call prde
	ld a,']'
	rst 18h
	pop hl
	ret
; Ctrl and Stop end it, and Stop alone has it wait for another one
	chunk
stopped:
	cp 3
	jr z,sp3
	xor a
	ld (INTFLG),a
	call HNEWS
	push hl
sp1c:	ei
	halt
	ld hl,INTFLG
	ld a,(hl)
	or a
	jr z,sp1c
	ld (hl),0
	cp 3
	pop hl
	ret nz
	ld (hl),0
sp3:	xor a
	ld (INTFLG),a
	ld a,(TRPTBL+30)	; (ON STOP has it do something else)
	rra
	ret c
	call kilbuf2
	pop af
	jp brk
kilbuf2:
	push hl
	call kilbuf
	pop hl
	ret

; --- Errors: E is which
	chunk
synerr:	ld e,2
	jp error
fcer:	ld e,5
	jp error
overr:	ld e,6
	jp error
omerr:	ld e,7
	jp error
ulerr:	ld e,8
	jp error
bserr:	ld e,9
	jp error
dderr:	ld e,10
	jp error
dv0err:	ld e,11
	jp error
tmerr:	ld e,13
	jp error
oserr:	ld e,14
	jp error
lserr:	ld e,15
	jp error
sterr:	ld e,16
	jp error
lberr:	ld e,25
	jp error
moerr:	ld e,24
	jp error
errstt:	call getb		; ERROR
	ld e,a
	or a
	jr z,fcer
	jp error
errgo:	call HERRO
	ld hl,(CURLIN)
	ld (ERRLIN),hl
	ld a,h
	and l
	inc a
	jr z,er1
	ld (DOT),hl
er1:	ld sp,(SAVSTK)
	ld a,e
	ld (ERRFLG),a
	ld hl,(SAVTXT)
	ld (ERRTXT),hl
	push de
	call errtidy
	pop de
	ld hl,(CURLIN)
	ld a,h
	and l
	inc a
	jr z,er2
	ld (OLDLIN),hl
	ld hl,(SAVTXT)
	ld (OLDTXT),hl
	ld hl,(ONELIN)
	ld a,h
	or l
	jr z,er2
	ld a,(ONEFLG)
	or a
	jr nz,er2
	dec a
	ld (ONEFLG),a
	jp gone4
er2:	xor a
	ld (ONEFLG),a
	push de
	call backtext
	pop de
	ld hl,messages
	ld a,e
	cp 26
	jr c,er3
	sub 24
	cp 26
	jr c,er4
	cp 47
	jr c,er5
er4:	ld a,23
	jr er3
er5:	sub 1			; 50 and on come after the 25th
er3:	ld b,a
er6:	dec b
	jr z,er8
er7:	ld a,(hl)
	inc hl
	or a
	jr nz,er7
	jr er6
er8:	call prtext
	ld a,7
	rst 18h
inline:	ld hl,(ERRLIN)
in9:	ld a,h
	and l
	inc a
	jr z,er9
	push hl
	ld hl,inmsg
	call prtext
	pop hl
	call prhl
er9:	call crlf
	jp ready
inmsg:	db " in ",0
errtidy:
	ld hl,TEMPST
	ld (TEMPPT),hl
	xor a
	ld (FLGINP),a
	ld (DIMFLG),a
	ld (SUBFLG),a
	ld (NLONLY),a
	jp fnundo
; HL a line: its statements
gone4:	jp newstt

messages:
	db "NEXT without FOR",0,"Syntax error",0,"RETURN without GOSUB",0,"Out of DATA",0,"Illegal function call",0
	db "Overflow",0,"Out of memory",0,"Undefined line number",0,"Subscript out of range",0,"Redimensioned array",0
	db "Division by zero",0,"Illegal direct",0,"Type mismatch",0,"Out of string space",0,"String too long",0
	db "String formula too complex",0,"Can't CONTINUE",0,"Undefined user function",0,"Device I/O error",0,"Verify error",0
	db "No RESUME",0,"RESUME without error",0,"Unprintable error",0,"Missing operand",0,"Line buffer overflow",0
	db "FIELD overflow",0,"Internal error",0,"Bad file number",0,"File not found",0,"File already open",0
	db "Input past end",0,"Bad file name",0,"Direct statement in file",0,"Sequential I/O only",0,"File not OPEN",0
	db "Bad FAT",0,"Bad file mode",0,"Bad drive name",0,"Bad sector number",0,"File still open",0
	db "File already exists",0,"Disk full",0,"Too many files",0,"Disk write protected",0,"Disk I/O error",0
	db "Disk offline",0,"Rename across disk",0

; --- END, STOP and CONT
	chunk
endprog:
	ld a,(ONEFLG)
	or a
	ld e,21
	jp nz,error
	ld hl,(SAVTXT)
	jr en1
endstt:	ret nz
	xor a
	ld (ONEFLG),a
	push af
	jr en2
stopstt:
	jp nz,stoptrap		; STOP ON, OFF or STOP
brk:	push af
	ld a,1
	or a
	push af
	jr en3
en1:	xor a
	push af
en2:	push hl
	call closeall
	pop hl
en3:	ld (SAVTXT),hl
	ld de,(CURLIN)
	ld (ERRLIN),de
	ld a,d
	and e
	inc a
	jr z,en4
	ld (OLDLIN),de
	ld (OLDTXT),hl
en4:	pop af
	jp z,ready
	call backtext
	ld hl,breakmsg
	call prtext
	jp inline
breakmsg: db "Break",7,0
contstt:
	ret nz
	ld hl,(OLDTXT)
	ld a,h
	or l
	ld e,17
	jp z,error
	ld de,(OLDLIN)
	ld (CURLIN),de
	ret

; --- Lines' numbers
; DE the number at HL: digits, or as they're stored. HL behind it, with no spaces gone over
	chunk
linget:	ld a,(hl)
	cp 0Eh
	jr z,lg4
	cp 0Dh
	jr z,lg4
	ld de,0
lg5:	ld a,(hl)
	call isdigit
	ret nc
	push hl
	push af
	ld hl,6552
	rst 20h
	jp c,synerr
	pop af
	ld h,d
	ld l,e
	add hl,hl
	add hl,hl
	add hl,de
	add hl,hl
	sub '0'
	ld e,a
	ld d,0
	add hl,de
	ex de,hl
	pop hl
	inc hl
	jr lg5
lg4:	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ret
isline:	ld a,(hl)		; Z when there's one
	cp 0Eh
	ret z
	cp 0Dh
	ret
; The one at HL, or a syntax error
wantline:
	call isline
	jp nz,synerr
	call linget
	dec hl
	rst 10h
	ret

; --- GOTO, GOSUB and RETURN
	chunk
gotostt:
	call wantline
gotode:	push hl			; from here on, when it's further on
	ld hl,(CURLIN)
	ld a,h
	and l
	inc a
	jr z,gt4
	rst 20h
	jr nc,gt4
	ld hl,(SAVTXT)
	pop bc
	ld h,b
	ld l,c
gt5:	ld a,(hl)		; the next line's from this one's end
	or a
	jr z,gt6
	call skiptok
	jr gt5
gt6:	inc hl
	call fndfrom
	jr gt7
gt4:	pop hl
	call fndlin
gt7:	jp nc,ulerr
	ld h,b
	ld l,c
	dec hl
	ret
gosubstt:
	call wantline
; DE a line, HL where it comes back to
gosubde:
	ld bc,8Dh		; (and B a trap's number)
gosubbc:
	pop ix
	push hl
	push hl
	ld hl,(CURLIN)
	ex (sp),hl
	push bc
	ld bc,newstt
	push bc
	push hl
	call stackroom
	pop hl
	jr gotode
returnstt:
	ld de,0
	jr z,rt1
	call wantline
rt1:	ld hl,2
	add hl,sp
rt2:	ld a,(hl)
	cp 82h
	jr nz,rt3
	ld bc,TFORL
	add hl,bc
	jr rt2
rt3:	cp 8Dh
	jr z,rt4
	ld e,3
	jp error
rt4:	ld sp,hl
	pop bc
	pop hl
	ld (CURLIN),hl
	pop hl
	ld a,b
	or a
	call nz,trapdone
	ld bc,newstt
	push bc
	ld a,d
	or e
	jr nz,gotode
	jp datastt3
; There's to be room on the stack: DE stays
stackroom:
	ld hl,(STREND)
	ld bc,100
	add hl,bc
	sbc hl,sp
	ret c
	jp omerr

; What's in DATA is gone over, and all behind REM and ELSE
	chunk
datastt:
	jp todata
remstt:	ld a,(hl)
	or a
	ret z
	call skiptok
	jr remstt

; --- IF
ifstt:	call frmevl
	call chrgot
	cp ','
	call z,chrgtr
	cp TGOTO
	jr z,if1
	rst 8
	db TTHEN
	dec hl
if1:	push hl
	call signof
	pop hl
	jr z,if4
if2:	rst 10h			; behind THEN, GOTO or ELSE
	ret z
	call isline
	jp z,gotostt
	jp gone3
if4:	ld b,1			; its ELSE: one for each IF on the way
if5:	call skiptok
	ret z
	ld a,(hl)
	cp TIF
	jr z,if6
	cp TELSE
	jr nz,if5
	djnz if5
	jr if2
if6:	inc b
	jr if5

; --- ON
	chunk
onstt:	cp 0A6h			; ON ERROR GOTO
	jr z,on5
	call ontrap
	ret c
	call getb
	ld b,a
	ld a,(hl)
	cp TGOSUB
	push af
	jr z,on1
	cp TGOTO
	jp nz,synerr
on1:	rst 10h
	inc b
	dec b
	jr z,on4
	dec b
	jr z,on3
	call isline
	jr nz,on6b		; (none for this one)
	call wantline
on6b:	call chrgot
	cp ','
	jr z,on1
	or a
	jr z,on4
	cp ':'
	jp nz,synerr
on4:	pop af
	jr datastt2		; more than there are
on3:	call wantline
	pop af
	jp z,gosubde
	jp gotode
datastt2:
	jp datastt3
on5:	rst 10h
	rst 8
	db TGOTO
	call wantline
	push hl
	ld a,d
	or e
	jr z,on6
	call fndlin
	jp nc,ulerr
	dec bc
	ld (ONELIN),bc
	pop hl
	ret
on6:	ld (ONELIN),de
	pop hl
	ld a,(ONEFLG)		; ON ERROR GOTO 0 while one's being dealt with: it's shown
	or a
	ret z
	ld a,(ERRFLG)
	ld e,a
	jp error
resumestt:
	ld a,(ONEFLG)
	or a
	ld e,22
	jp z,error
	xor a
	ld (ONEFLG),a
	call chrgot
	jr z,rs1
	cp 83h			; NEXT
	jr z,rs2
	call wantline
	ld a,d
	or e
	jp nz,gotode
rs1:	ld hl,(ERRLIN)
	ld (CURLIN),hl
	ld hl,(ERRTXT)
	ret
rs2:	call rs1
	ld a,(hl)
	or a
	jr nz,rs3
	inc hl
	inc hl
	inc hl
	inc hl
rs3:	inc hl
; To the end of the statement that HL's in, whatever's in it
datastt3:
	ld a,(hl)
	or a
	ret z
	cp ':'
	ret z
	call skiptok
	jr datastt3

; --- FOR and NEXT. On the stack, from below: 82h, its type, where the variable is, where it goes on, the line, the step
; and the last value, 8 bytes each
	chunk
forstt:	ld a,64h
	ld (SUBFLG),a		; (no arrays)
	call letstt
	xor a
	ld (SUBFLG),a
	ld a,(VALTYP)
	ld (FORTYP),a
	push hl
	ld de,(TEMP)
	ld hl,4			; the same variable's goes, and all in it
	add hl,sp
fr1:	ld a,(hl)
	cp 82h
	jr nz,fr3
	push hl
	inc hl
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	rst 20h
	pop hl
	ld bc,TFORL
	add hl,bc
	jr nz,fr1
	pop de
	ld sp,hl
	jr fr4
fr3:	pop de
	pop bc			; (newstt)
fr4:	ex de,hl
	call chrgot
	rst 8
	db TTO
	call fornum
	call keepdac
	call chrgot
	cp TSTEP
	jr z,fr5
	push hl
	ld hl,1
	call makint
	call fortype
	pop hl
	jr fr6
fr5:	rst 10h
	call fornum
fr6:	call keepdac
	ex de,hl
	ld hl,(CURLIN)
	push hl
	push de
	ld hl,(TEMP)
	push hl
	ld a,(FORTYP)
	ld b,a
	ld c,82h
	push bc
	ld hl,newstt
	push hl
	call stackroom
	ex de,hl
	ret
; DAC on the stack, and HL stays
keepdac:
	ld (TEMP2),hl
	pop hl
	ld (TEMP3),hl
	call pushdac
	ld hl,(TEMP3)
	push hl
	ld hl,(TEMP2)
	ret
; A number of the variable's type to DAC
fornum:	ld de,(TEMP)
	push de
	ld a,(FORTYP)
	push af
	call frmevl
	pop af
	ld (FORTYP),a
	pop de
	ld (TEMP),de
	push hl
	call fortype
	pop hl
	ret
fortype:
	ld a,(FORTYP)
; DAC of type A
totype:
	cp 2
	jp z,frcint
	cp 4
	jp z,frcsng
	cp 8
	jp z,frcdbl
	jp tmerr
FORTYP	equ SWPTMP+7

	chunk
nextstt:
	ld de,0
	jr z,nx1
nx0:	ld a,64h
	ld (SUBFLG),a
	call ptrget
	xor a
	ld (SUBFLG),a
nx1:	ld (TEMP),hl
	ld hl,2
	add hl,sp
nx2:	ld a,(hl)
	cp 82h
	jr nz,nxerr
	ld a,d
	or e
	jr z,nx4
	push hl
	inc hl
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	rst 20h
	pop hl
	jr z,nx4
	ld bc,TFORL
	add hl,bc
	jr nx2
nxerr:	ld e,1
	jp error
nx4:	ld sp,hl
	inc hl
	ld a,(hl)
	ld (VALTYP),a
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	push hl			; where it goes on is there
	cp 2
	jr nz,nx7
	ld bc,6
	add hl,bc
	ld c,(hl)
	inc hl
	ld b,(hl)
	push de
	ld de,7
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	pop hl
	push hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	or a
	adc hl,bc
	jp pe,overr
	ex de,hl
	ex (sp),hl
	ld (hl),e
	inc hl
	ld (hl),d
	pop hl
	bit 7,b
	call icomp
	bit 7,b
	jr z,nx5
	neg
nx5:	inc a
	jr z,nxdone
; Again
nxagain:
	pop hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld (CURLIN),hl
	ex de,hl
	jp newstt
nx7:	push af
	push de
	push hl
	ex de,hl
	call vmovfm
	call frcdbl
	pop hl
	ld bc,4
	add hl,bc
	call mam
	ld a,(ARG)
	ld (FORTYP),a		; (the step's sign)
	call decadd
	pop hl
	pop af
	cp 4
	push hl
	call z,frcsng
	pop hl
	call vmovmf
	pop hl
	push hl
	ld bc,12
	add hl,bc
	call mam
	call xdcomp
	ld b,a
	ld a,(FORTYP)
	rla
	ld a,b
	jr c,nx8
	neg
nx8:	inc a
	jr nz,nxagain
nxdone:	pop hl
	ld bc,TFORL-4
	add hl,bc
	ld sp,hl
	ld hl,newstt
	push hl
	ld hl,(TEMP)
	call chrgot
	cp ','
	ret nz
	rst 10h
	jp nx0

; --- What an event does: ON KEY and the like. Three bytes for each: 1 for on, 2 for held and 4 for come, and its line
	chunk
TKEY	equ TRPTBL
TRSTOP	equ TRPTBL+30
TRSPR	equ TRPTBL+33
TRSTRIG	equ TRPTBL+36
TRINT	equ TRPTBL+51
trapped:
	push hl
	ld hl,(CURLIN)
	ld a,h
	and l
	inc a
	jr z,tp9
	ld a,(ONEFLG)
	or a
	jr nz,tp9
	ld hl,TRPTBL
	ld b,18
tp1:	ld a,(hl)
	and 7
	cp 5
	jr z,tp2
	inc hl
	inc hl
	inc hl
	djnz tp1
	ld (ONGSBF),a
tp9:	pop hl
	ret
tp2:	ld (hl),1
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	dec hl
	dec hl
	push hl
	ld hl,ONGSBF
	dec (hl)
	pop hl
	ld a,d
	or e
	jr z,tp9		; (no line's said for it)
	ld (hl),3
	ld a,19
	sub b
	pop hl
	pop bc
	push hl
	ld hl,(CURLIN)
	push hl
	ld b,a
	ld c,8Dh
	push bc
	ex de,hl
	dec hl
	jp newstt
; RETURN from number A's: it isn't held any more
trapdone:
	push hl
	dec a
	ld c,a
	add a,a
	add a,c
	ld c,a
	ld b,0
	ld hl,TRPTBL
	add hl,bc
	call unhold
	pop hl
	ret
unhold:	ld a,(hl)
	or a
	ret z
	and 5
trapon:	di
	ld (hl),a
	cp 5
	jr nz,un1
	ld hl,ONGSBF
	inc (hl)
un1:	ei
	ret
notraps:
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
; ON, OFF or STOP at HL, for the event at DE
trapset:
	ld a,(hl)
	push hl
	ex de,hl
	cp TON
	jr z,tr1
	cp TOFF
	jr z,tr2
	cp TSTOP
	jp nz,synerr
	set 1,(hl)
	jr tr3
tr2:	ld (hl),0
	jr tr3
tr1:	ld a,(hl)
	and 4
	or 1
	call trapon
tr3:	pop hl
	rst 10h
	ret
stoptrap:
	ld de,TRSTOP
	jr trapset
; ON KEY, STRIG, SPRITE, STOP and INTERVAL GOSUB: carry when it was one
ontrap:	ld de,TKEY
	ld b,10
	cp 0CCh
	jr z,ot1
	ld de,TRSPR
	ld b,1
	cp 0C7h
	jr z,ot1
	ld de,TRSTOP
	cp TSTOP
	jr z,ot1
	cp 0FFh
	jr nz,ot9
	inc hl
	ld a,(hl)
	dec hl
	ld de,TRSTRIG
	ld b,5
	cp 0A3h
	jr z,ot0
	cp 85h
	jr nz,ot9
	call isinterval
	jr nz,ot9
	call chrgot
	rst 8
	db TEQ
	call frmqnt
	ld (INTVAL),de
	ld (INTCNT),de
	ld de,TRINT
	ld b,1
	dec hl
	jr ot1
ot0:	inc hl
ot1:	rst 10h
	rst 8
	db TGOSUB
ot2:	push bc
	push de
	call isline
	jr nz,ot4		; (none for this one)
	call linget
	push hl
	ld a,d
	or e
	jr z,ot3
	call fndlin
	jp nc,ulerr
	ld d,b
	ld e,c
ot3:	pop hl
	ex (sp),hl
	inc hl
	ld (hl),e
	inc hl
	ld (hl),d
	dec hl
	dec hl
	ex (sp),hl
ot4:	pop de
	pop bc
	call chrgot
	cp ','
	scf
	ret nz
	inc de
	inc de
	inc de
	rst 10h
	djnz ot2
	jp synerr
ot9:	call chrgot
	or a
	ret
; HL at INT, ER and VAL: behind it, with Z
isinterval:
	push hl
	inc hl
	inc hl
	ld a,(hl)
	inc hl
	cp 'E'
	jr nz,ii1
	ld a,(hl)
	inc hl
	cp 'R'
	jr nz,ii1
	ld a,(hl)
	inc hl
	cp 0FFh
	jr nz,ii1
	ld a,(hl)
	inc hl
	cp 94h
	jr nz,ii1
	pop de
	ret
ii1:	pop hl
	ret

; --- TRON, TROFF and what MSX-DOS's words do without a drive
	chunk
tronstt:
	ld a,1
	jr tf5
troffstt:
	xor a
tf5:	ld (TRCFLG),a
	ret

; What's being done again from HL's character
	chunk
chrgot:	dec hl
	jp chrgtr
