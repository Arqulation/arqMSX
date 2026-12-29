; arqMSX's open BIOS: the statements that say what's done next, and errors. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

; --- One statement after the other, from HL: at a colon, or the 0 at a line's end
	local
	chunk
newst0:
ns0:	ld (SAVTXT),hl
	ld b,38			; what a real one takes longer, here and at each number: games are written for its speed
ns9:	djnz ns9
	ld (SAVSTK),sp
	ei
	ld a,(ONGSBF)
	or a
	call nz,trapped
ns5:	ld a,(INTFLG)
	or a
	call nz,stopped
	call HNEWS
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
	ld de,newstt
	push de
	ret z
gone2:	call HGONE		; (which can put another statement's token in A)
	cp '_'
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
errgo:	call xout
	call vlback
	if MSX2
	xor a			; (what the video chip's still drawing ends there)
	di
	out (VDPREG),a
	ld a,80h+46
	ei
	out (VDPREG),a
	endif
	call HERRO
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
	jr z,er3		; (one that's typed can go to ON ERROR's line too)
	ld (OLDLIN),hl
	ld hl,(SAVTXT)
	ld (OLDTXT),hl
er3:	ld hl,(ONELIN)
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
	call HERRP
	call HERRF		; (a program that takes over here still has its own screen)
	call backtext
	ld a,7
	rst 18h
	pop de
	call saymsg
	ld hl,(ERRLIN)
in9:	ld a,h
	and l
	inc a
	jr z,er9
	push hl
	ld hl,inmsg
	call prtext
	pop hl
	call prhl
er9:	jp ready		; (which ends the line, behind its hook)
inmsg:	db " in ",0
errtidy:
	ld hl,TEMPST
	ld (TEMPPT),hl
	xor a
	ld (FLGINP),a
	ld (DIMFLG),a
	ld (SUBFLG),a
	ld (NLONLY),a
	ld h,a
	ld l,a
	ld (PTRFIL),hl
	ld a,(LPTPOS)		; (what the printer has begun is ended)
	or a
	jr z,et1
	ld (PRTFLG),a
	call crlf
	xor a
	ld (PRTFLG),a
et1:	jp fnundo
; HL a line: its statements
gone4:	jp newstt

; --- END, STOP and CONT
	chunk
endprog:
	ld a,(ONEFLG)
	or a
	ld e,21
	jp nz,error
	ld hl,(CURLIN)
	ld a,h
	and l
	inc a
	jp z,ready		; (what was typed leaves files open)
	call 0FEF8h		; (H.PRGE)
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
	ld a,d
	and e
	inc a
	jr z,en4
	ld (OLDLIN),de
	ld (OLDTXT),hl
en4:	pop af
	jp z,ready
	ld hl,breakmsg
	call HERRF
	call backtext
	ld hl,breakmsg
	call prtext
	ld hl,(CURLIN)
	jp in9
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
	chunk
; DE where a line is, or the byte before it, as programs saved while they ran have it: its number
lnumat:	push hl
	ld hl,3
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	pop hl
	ret
; DE the number at HL: digits, or as they're stored. HL behind it, with no spaces gone over
	chunk
linget:	ld a,(hl)
	cp 0Eh
	jr z,lg4
	cp 0Dh
	jr z,lg6
	ld de,0
lg5:	push hl			; (a typed one may have spaces in it)
	call spaces
	call isdigit
	jr c,lg7
	pop hl
	ret
lg7:	push hl
	push af
	ld hl,6552
	rst 20h
	pop hl
	ld a,h
	pop hl
	jr nc,lg8
	pop hl			; (what's too large ends before its last digit)
	ret
lg8:	inc sp
	inc sp
	push hl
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
lg6:	call lg4
	jp lnumat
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
	call target
	ex de,hl
	ret
; HL behind the line's number at HL, and DE what's before that line. A program's own number becomes that address, as on
; a real one: it needn't be looked for again
	chunk
target:	ld a,(hl)
	cp 0Dh
	jr z,tg2
	push hl
	call wantline
	push hl
	call gotode
	pop de
	pop bc			; HL the line, DE behind the number, BC the number
	push hl
	ld hl,PTRFLG
	bit 7,(hl)
	jr nz,tg1
	set 0,(hl)		; (a line that's typed isn't kept: no harm in it there)
	pop hl
	push hl
	ld a,0Dh
	ld (bc),a
	inc bc
	ld a,l
	ld (bc),a
	inc bc
	ld a,h
	ld (bc),a
tg1:	pop hl
	ex de,hl
	ret
tg2:	call lg4
	dec hl
	rst 10h
	ret
; They're numbers again, before the program's changed or saved. DE and BC stay
	if MSX2
	chunk
numbers:
	ld ix,21Eh
	jp extrom
	endif
	chunk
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
	call nc,fndlin		; (a trap can come between a jump and its line: that's further on then)
	jr gt7
gt4:	pop hl
	call fndlin
gt7:	jp nc,ulerr
	ld h,b
	ld l,c
	dec hl
	ret
gosubstt:
	call target
; DE before a line, HL where it comes back to
gosubde:
	ld bc,8Dh		; (and B a trap's number)
	pop ix
	push hl
	push hl
	ld hl,(CURLIN)
	ex (sp),hl
	push bc
	ld bc,newstt
	push bc
	push de
	call stackroom
	pop hl
	ret
returnstt:
	ld de,0
	jr z,rt1
	call target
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
	jp z,datastt3
	ex de,hl
	ret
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
	jp gone2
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
on3:	call target
	pop af
	jp z,gosubde
	ex de,hl
	ret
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
	ld hl,(ERRLIN)
	ld (CURLIN),hl
	jp error
resumestt:
	ld a,(ONEFLG)
	or a
	jr nz,rs0
	ld h,a			; (none, and then no error's caught)
	ld l,a
	ld (ONELIN),hl
	ld e,22
	jp error
rs0:	xor a
	ld (ONEFLG),a
	ld (ERRFLG),a		; (ERR is 0 after it)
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
	ld a,(VALTYP)
	ld (FORTYP),a
	push hl
	call datastt3
	ex de,hl
	ld hl,4			; this very one goes, and all in it: another with the variable stays
	add hl,sp
fr1:	ld a,(hl)
	cp 82h
	jr nz,fr3
	push hl
	ld bc,4			; (what's behind it)
	add hl,bc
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
	pop de			; (what waited for it comes a statement later)
	rst 10h
	ld (SAVTXT),hl
	ld (SAVSTK),sp
	jp ns5
stoptrap:
	ld de,TRSTOP
	jr trapset
; ON KEY, STRIG, SPRITE, STOP and INTERVAL GOSUB: carry when it was one
ontrap:	call whichon
	jr nc,ot0
	call chrgot
	or a
	ret
ot0:
	push hl			; three bytes for each
	ld l,b
	ld h,0
	ld e,l
	ld d,h
	add hl,hl
	add hl,de
	ld de,TKEY
	add hl,de
	ex de,hl
	pop hl
	ld b,c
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
	chunk
; Which of them is at HL, for compilers too: B the first one's number, C how many there are, and carry when it's none.
; HL is at the last of it, and for INTERVAL that's its time, in DE too
whichon:
	ld bc,10
	cp 0CCh
	ret z
	ld bc,0A01h
	cp TSTOP
	ret z
	inc b
	cp 0C7h
	ret z
	cp 0FFh
	jr nz,wo2
	inc hl
	ld a,(hl)
	ld bc,0C05h
	cp 0A3h
	ret z
	dec hl
	cp 85h
	jr nz,wo2
	call isinterval
	jr nz,wo2
	call chrgot
	rst 8
	db TEQ
	call frmqnt
	ld a,d
	or e
	jp z,fcer
	ld (INTVAL),de
	ld (INTCNT),de
	ld bc,1101h
	dec hl
	xor a
	ret
wo2:	scf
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
