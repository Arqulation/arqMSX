; arqMSX's open BIOS: BASIC's prompt, its programs and what runs them. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; HL is where in the program it is all along. A statement starts with the character behind its word in A, and CHRGTR's
; flags, and ends with a RET, with HL at what follows it

HREADY	equ 0FF07h
HMAIN	equ 0FF0Ch
HERRO	equ 0FFB1h
HNEWS	equ 0FF3Eh
TTHEN	equ 0DAh
TGOTO	equ 89h
TGOSUB	equ 8Dh
TELSE	equ 0A1h
TREM	equ 8Fh
TDATA	equ 84h
TIF	equ 8Bh
TTO	equ 0D9h
TSTEP	equ 0DCh
TEQ	equ 0EFh
TOFF	equ 0EBh
TON	equ 95h
TSTOP	equ 90h
TUSING	equ 0E4h
TFORL	equ 24		; how long FOR's entry on the stack is

; --- It starts: page 1 is this ROM's
	local
	chunk 0
basgo:	ld a,(EXPTBL)
	ld h,40h
	call enaslt
	ei
	jp basic
	chunk
basic:	ld sp,(HIMEM)
	xor a
	ld (XSLOTS),a
	ld hl,basinit
	ld de,ENDPRG
	ld bc,5
	ldir
	ld hl,2C00h+':'
	ld a,l
	ld (KBFMIN),a
	ld a,h
	ld (BUFMIN),a
	ld a,1
	ld (MAXFIL),a
	ld hl,10
	ld (AUTINC),hl
	ld hl,(BOTTOM)
	ld (hl),0
	inc hl
	ld (TXTTAB),hl
	ld hl,USRTAB
	ld b,10
ba1:	ld (hl),fcerr and 0FFh
	inc hl
	ld (hl),fcerr/256
	inc hl
	djnz ba1
	ld de,200
	call setmem
	ld sp,(STKTOP)
	call scratch
	call initxt
	call dspfnk0
	ld hl,hello
	call prtext
	call prfree
	call diskgo
	jp ready
hello:	db "arqMSX BASIC",13,10,0
prfree:	ld hl,(STKTOP)
	ld de,(STREND)
	or a
	sbc hl,de
	call prhl
	ld hl,bytesfree
	jp prtext
bytesfree: db " Bytes free",13,10,0
basinit: db ':',0,0,0,0
dspfnk0:
	ld a,(CNSDFG)
	or a
	jp nz,dspfnk
	ret

; Files' buffers for MAXFIL and 0, strings of DE bytes and the stack below HIMEM
	chunk
setmem:	push de
	ld hl,(HIMEM)
	call isdisk		; (with a disk each has an FCB of its too)
	ld de,-267
	jr nz,sm0c
	ld de,-304
sm0c:	ld a,(MAXFIL)
	inc a
sm1c:	add hl,de
	dec a
	jr nz,sm1c
	dec hl
	dec hl
	pop de
	push hl
	or a
	sbc hl,de
	jr c,omerr2
	push hl
	ld de,(VARTAB)		; there's to be some room for the rest
	ld a,d
	or e
	jr z,sm2c
	inc d
	rst 20h
	jr c,omerr2
sm2c:	pop hl
	ld (STKTOP),hl
	pop hl
	ld (MEMSIZ),hl
	inc hl
	ld (FILTAB),hl
	ld a,(MAXFIL)
	inc a
	ld b,a
	ld e,l
	ld d,h
	ld l,b			; (the table is two bytes for each)
	ld h,0
	add hl,hl
	add hl,de
	ex de,hl		; HL the table, DE the first buffer
sm3:	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	xor a
	ld (de),a
	push hl
	call isdisk
	ld hl,265
	jr nz,sm4c
	ld l,302-256
sm4c:	add hl,de
	ex de,hl
	pop hl
	djnz sm3
	ld hl,(FILTAB)
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld de,9
	add hl,de
	ld (NULBUF),hl
	ret
omerr2:	jp omerr

; NEW, and with no program all of it: no variables and nothing going on
	chunk
new:	ret nz
scratch:
	ld hl,(TXTTAB)
	xor a
	ld (hl),a
	inc hl
	ld (hl),a
	inc hl
	ld (VARTAB),hl
	ld (TRCFLG),a
	ld (AUTFLG),a
; What RUN begins with: HL and BC stay
runc:	ld hl,(TXTTAB)
	dec hl
clearc:	ld (TEMP),hl
	call notraps
	ld b,26			; DEFDBL A-Z
	ld hl,DEFTBL
	ld a,8
cc0:	ld (hl),a
	inc hl
	djnz cc0
	ld hl,rndstart
	ld de,RNDX
	ld c,8
	ldir
	xor a
	ld (ONEFLG),a
	ld l,a
	ld h,a
	ld (ONELIN),hl
	ld (OLDTXT),hl
	ld hl,(MEMSIZ)
	ld (FRETOP),hl
	call closeall
	call restor0
	ld hl,(VARTAB)
	ld (ARYTAB),hl
	ld (STREND),hl
	ld hl,TEMPST
	ld (TEMPPT),hl
	xor a
	ld (FNLEV),a
	pop bc			; the stack's from its start again
	ld sp,(STKTOP)
	ld (SAVSTK),sp
	push bc
	ld hl,(TEMP)
	ret
FNLEV	equ PRMSTK

; --- The prompt
	hole 406Fh
error:	jp errgo
	hole 409Bh
ready:	jp ready1
	chunk
ready1:	ld sp,(SAVSTK)
	ld a,(EXPTBL)
	call HREADY
	ei
	call backtext
	ld hl,okmsg
	call prtext
main1:	ld hl,-1
	ld (CURLIN),hl
	ld sp,(SAVSTK)		; (a FOR that's going on still is after STOP and CONT)
	call HMAIN
	ld a,(AUTFLG)
	or a
	jr z,mn3
	ld de,(AUTLIN)		; AUTO: the next line's number, and a star when it's there
	push de
	call prde
	pop de
	call fndlin
	ld a,'*'
	jr c,mn2
	ld a,' '
mn2:	rst 18h
	xor a
	ld (AUTFLG),a
	call inlin
	jr c,main1
	ld a,1
	ld (AUTFLG),a
	ld de,(AUTLIN)
	push de
	push hl
	ld hl,(AUTINC)
	add hl,de
	ld (AUTLIN),hl
	jr c,mn1
	ld de,65530
	rst 20h
	jr c,mn4
mn1:	xor a
	ld (AUTFLG),a
mn4:	pop hl
	pop de
	inc hl
	scf
	push af
	push de
	jr mn5
mn3:	call pinlin
	jr c,main1
	rst 10h
	or a
	jr z,main1
	call isdigit
	push af
	call c,linget
	push de
	ld a,(hl)
	cp ' '
	jr nz,mn5
	inc hl
mn5:	call crunch
	pop de
	pop af
	jr nc,direct
	call storeline
	jr main1
direct:	ld hl,KBFMIN
	ld (hl),':'
	jp newstt
okmsg:	db "Ok",13,10,0

; The crunched line in KBUF, BC long, is line DE. An empty one takes it away
	chunk
storeline:
	ld (DOT),de
	push de
	push bc
	call fndlin
	jr nc,sl5
	push bc			; the one that's there goes
	call dellines
	pop bc
	pop hl
	push hl
	jr sl6
sl5:	pop hl
	push hl
	ld a,l
	dec a
	or h
	jp z,ulerr		; (an empty one that isn't there)
sl6:	ld a,l
	dec a
	or h
	jr z,sl9
	push bc
	ld de,4			; its length with the next one's address and the number
	add hl,de
	ld b,h
	ld c,l
	ld hl,(VARTAB)
	add hl,bc
	jr c,omerr2b
	ld de,(STKTOP)
	dec d
	rst 20h
	jr nc,omerr2b
	pop de			; where it goes
	push de
	push bc
	call makeroom
	pop bc
	ld hl,(VARTAB)
	add hl,bc
	ld (VARTAB),hl
	pop hl
	pop bc
	pop de
	inc hl
	ld (hl),h		; (not 0, for links)
	inc hl
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	ex de,hl
	ld hl,KBUF
	ldir
	jr sl8
sl9:	pop bc
	pop de
sl8:	call links
	jp runc
omerr2b:
	jp omerr
; Everything from DE to VARTAB is BC further up
makeroom:
	ld hl,(VARTAB)
	push hl
	or a
	sbc hl,de
	ex (sp),hl		; how much there is
	push hl
	add hl,bc
	ex de,hl
	pop hl
	pop bc
	inc bc
	lddr
	ret
; The lines from BC up to HL go
dellines:
	ex de,hl
	ld hl,(VARTAB)
	or a
	sbc hl,de
	push hl
	ld l,c
	ld h,b
	ex de,hl
	pop bc
	ld a,b
	or c
	jr z,dl9
	ldir
dl9:	ld (VARTAB),de
	ret
; Line DE: C and Z when it's there, at BC, and the one after it is at HL. Else BC is where it would be; Z at the end
fndlin:	ld hl,(TXTTAB)
fndfrom:
	ld b,h
	ld c,l
	ld a,(hl)
	inc hl
	or (hl)
	dec hl
	ret z
	inc hl
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	rst 20h
	ld h,b
	ld l,c
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ccf
	ret z
	ccf
	ret nc
	jr fndfrom
; Every line says where the next is
links:	ld hl,(TXTTAB)
lk1:	ld e,l
	ld d,h
	ld a,(hl)
	inc hl
	or (hl)
	ret z
	inc hl
	inc hl
	inc hl
lk2:	call skiptok
	jr nz,lk2
	inc hl
	ex de,hl
	ld (hl),e
	inc hl
	ld (hl),d
	ex de,hl
	jr lk1

; Over one thing in a program, whatever its bytes: Z and nothing done at the line's end
	chunk
skiptok:
	ld a,(hl)
	or a
	ret z
	inc hl
	cp 0FFh
	jr z,st1
	cp TREM
	jr z,st5
	cp TDATA
	jr z,todata
	cp '"'
	jr z,st4
	cp 20h
	jr nc,st9
	cp 0Bh
	jr c,st9
	cp 0Fh
	jr z,st1
	jr c,st2
	cp 1Ch
	jr z,st2
	jr c,st9
	cp 1Dh
	jr z,st3
	cp 1Fh
	jr nz,st9
	inc hl
	inc hl
	inc hl
	inc hl
st3:	inc hl
	inc hl
st2:	inc hl
st1:	inc hl
st9:	or a
	ret
st4:	ld a,(hl)
	or a
	jr z,st8
	inc hl
	cp '"'
	jr nz,st4
	jr st9
st5:	ld a,(hl)
	or a
	jr z,st8
	inc hl
	jr st5
st8:	inc a
	ret
; HL to the statement's end, over strings
todata:	ld a,(hl)
	or a
	jr z,st8
	cp ':'
	jr z,st8
	inc hl
	cp '"'
	jr nz,todata
td1:	ld a,(hl)
	or a
	jr z,st8
	inc hl
	cp '"'
	jr nz,td1
	jr todata

; --- From text to what's stored: HL's in KBUF, and BC how long it is there with the 0
	chunk
crunch:	ld de,KBUF
	xor a
	ld (DORES),a
	ld (DONUM),a
cr1:	ld a,(hl)
	or a
	jp z,crend
	cp '"'
	jp z,crstring
	cp ' '
	jr z,crput
	cp '?'
	jr nz,cr2
	ld a,91h
	jr cr9
cr2:	call isdigit
	jp c,crnum
	cp '.'
	jp z,crnum
	cp '&'
	jp z,crbase
	cp 27h
	jr nz,cr3
	ld a,':'
	call crto
	ld a,TREM
	call crto
	ld a,0E6h
	inc hl
	jp crrest
cr3:	cp '_'
	jp z,crname
	call upper
	cp 'A'
	jr c,cr4
	cp 'Z'+1
	jp c,crword
cr4:	push hl			; a sign that has a number of its own?
	ld hl,crsigns
	ld bc,900h+0EEh
cr5:	cp (hl)
	jr z,cr6
	inc hl
	inc c
	djnz cr5
	jr cr7
cr6:	ld a,c
	cp 0F6h
	jr nz,cr7
	ld a,0FCh
cr7:	pop hl
; A sign or a letter: no name goes on after it. A line's number still can after a comma, a minus or an equals
cr8:	cp ','
	jr z,crput
	cp 0F2h
	jr z,crput
	cp TEQ
	jr z,crput
cr9:	push af
	xor a
	ld (DONUM),a
	pop af
crput:	inc hl
	push af
	xor a
	ld (DORES),a
	pop af
	call crto
	jp cr1
; A to the crunched line, if there's still room
crto:	ld (de),a
	inc de
	push hl
	ld hl,KBUFEND-4
	rst 20h
	pop hl
	ret nc
	jp lberr
crstring:
	call crto
	inc hl
	ld a,(hl)
	or a
	jp z,cr1
	cp '"'
	jr nz,crstring
	jr crput
crend:	ld (de),a		; three zeros: what follows a line isn't one
	inc de
	push de
	ld (de),a
	inc de
	ld (de),a
	pop hl
	ld bc,KBUF
	or a
	sbc hl,bc
	ld b,h
	ld c,l
	ret
upper:	cp 'a'
	ret c
	cp 'z'+1
	ret nc
	and 0DFh
	ret
crsigns: db ">=<+-*/^",5Ch
; _ and CALL: the name that follows stays as it is
	chunk
crname:	call crto
	inc hl
cn3:	ld a,(hl)
	call isname
	jr nc,cn4
	call upper
	call crto
	inc hl
	jr cn3
cn4:	xor a
	ld (DORES),a
	ld (DONUM),a
	jp cr1
isname:	call isdigit
	ret c
isalpha:
	cp 'A'
	ccf
	ret nc
	cp 'Z'+1
	ret c
	cp 'a'
	ccf
	ret nc
	cp 'z'+1
	ret

; A number: a line's, one of a name's digits, or any other
	chunk
crnum:	ld a,(DORES)
	or a
	ld a,(hl)
	jr z,cm1
	inc hl
	call crto
	jp cr1
cm1:	cp '.'
	jr z,cm2
	ld a,(DONUM)
	or a
	jr z,cm2
	push de
	call linget
	ex (sp),hl
	ex de,hl
	ld b,h
	ld c,l
	pop hl
	jr cmline
cm2:	push de
	call fin
	pop de
cm8:	dec hl			; (the spaces behind it stay)
	ld a,(hl)
	cp ' '
	jr z,cm8
	inc hl
	push hl
	ld hl,DAC
	ld a,(VALTYP)
	cp 2
	jr z,cm4
	ld b,a
	cp 4
	ld a,1Dh
	jr z,cm3
	ld a,1Fh
cm3:	call crto
cm3b:	ld a,(hl)
	inc hl
	call crto
	djnz cm3b
	pop hl
	jp cr1
cm4:	inc hl
	inc hl
	ld c,(hl)
	inc hl
	ld b,(hl)
	pop hl
	ld a,b
	or a
	jr nz,cm6
	ld a,c
	cp 10
	jr nc,cm5
	add a,11h
	call crto
	jp cr1
cm5:	ld a,0Fh
	call crto
	ld a,c
	call crto
	jp cr1
cm6:	ld a,1Ch
cm7:	call crto
	ld a,c
	call crto
	ld a,b
	call crto
	jp cr1
cmline:	ld a,0Eh
	jr cm7

; &H and &O become numbers, and &B stays
	chunk
crbase:	inc hl
	ld a,(hl)
	call upper
	cp 'H'
	ld c,0Ch
	jr z,cb1
	cp 'O'
	ld c,0Bh
	jr z,cb1
	push af
	ld a,'&'
	call crto
	pop af
	call crto
	inc hl
	ld a,1
	ld (DORES),a
	jp cr1
cb1:	push de
	push bc
	call based
	pop bc
	ex (sp),hl
	ex de,hl
	ex (sp),hl
	ld a,c
	pop bc
	call crto
	ld a,c
	call crto
	ld a,b
	call crto
	jp cr1
; DE the number at HL, after & and its base's letter in A
based:	cp 'H'
	ld b,4
	jr z,bs1
	cp 'B'
	ld b,1
	jr z,bs1
	ld b,3
	cp 'O'
	jr z,bs1
	dec hl			; (& alone is octal)
bs1:	inc hl
	ld de,0
bs2:	ld a,(hl)
	call upper
	sub '0'
	ret c
	cp 10
	jr c,bs3
	sub 7
	cp 10
	ret c
bs3:	push hl
	ld c,a
	ld a,b
	cp 4
	ld a,16
	jr z,bs4
	ld a,2
	bit 0,b
	jr z,bs4
	bit 1,b
	jr z,bs4
	ld a,8
bs4:	cp c
	jr z,bs6
	jr c,bs6
	ex de,hl
	push bc
bs5:	bit 7,h
	jp nz,overr
	add hl,hl
	djnz bs5
	pop bc
	ld a,l
	or c
	ld l,a
	ex de,hl
	pop hl
	inc hl
	jr bs2
bs6:	pop hl
	ret

; A letter: a word of BASIC's, or a name's
	chunk
crword:	push hl
	push de
	call lookup2
	jr c,cw1
	pop de
	pop hl
	ld a,(hl)
	call upper
	inc hl
	call crto
	ld a,1
	ld (DORES),a
	jp cr1
cw1:	pop de			; HL is behind it, and A its number
	pop bc
	ld c,a
	xor a
	ld (DORES),a
	ld (DONUM),a
	ld a,c
	bit 7,a
	jr nz,cw2
	ld a,0FFh
	call crto
	ld a,c
	or 80h
	call crto
	jp cr1
cw2:	cp TELSE
	jr nz,cw3
	ld a,':'
	call crto
cw3:	ld a,c
	cp TREM
	jr z,crrest
	cp TDATA
	jr z,crdata
	cp 0CAh
	jp nz,cw4
	call crto
cw5:	ld a,(hl)
	cp ' '
	jr nz,cw6
	call crto
	inc hl
	jr cw5
cw6:	jp cn3
cw4:	push hl
	ld hl,lineafter
	ld b,lineaftern
cw7:	cp (hl)
	inc hl
	jr z,cw8
	djnz cw7
	jr cw9
cw8:	ld a,1
	ld (DONUM),a
cw9:	pop hl
	ld a,c
	call crto
	jp cr1
; The rest of the line as it is
crrest:	call crto
	ld a,(hl)
	or a
	jp z,cr1
	inc hl
	jr crrest
crdata:	call crto
	push hl
	call todata
	pop bc
	push hl
	or a
	sbc hl,bc
	ld a,h
	or l
	ld h,b
	ld l,c
	ld b,a
	jr z,cd9
cd8:	ld a,(hl)
	inc hl
	call crto
	djnz cd8
cd9:	pop hl
	jp cr1
; Words that a line's number can follow
lineafter:
	db 89h,8Dh,0DAh,0A1h,8Ch,0A7h,8Eh,8Ah,93h,9Eh,0A8h,0AAh,0A9h,0E1h
lineaftern equ 14

; The word of BASIC's at HL: carry, its number in A, and HL behind it
	chunk
lookup2:
	ld de,words
	ld a,(hl)
	call upper
	sub 'A'
	ld b,a
	jr z,lw2
lw1:	ld a,(de)		; over the letters before it
	inc de
	or a
	jr nz,lw1
	djnz lw1
lw2:	push hl
	inc hl
lw3:	ld a,(de)
	or a
	jr z,lw9
	ld c,a
	and 7Fh
	ld b,a
	ld a,(hl)
	call upper
	cp b
	jr nz,lw5
	inc hl
	inc de
	bit 7,c
	jr z,lw3
	ld a,(de)
	pop de
	scf
	ret
lw5:	ld a,(de)		; not this one
	inc de
	rla
	jr nc,lw5
	inc de
	pop hl
	jr lw2
lw9:	pop hl
	or a
	ret
