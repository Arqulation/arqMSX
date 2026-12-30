; arqMSX's open BIOS: BASIC's prompt, its programs and what runs them. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; HL is where in the program it is all along. A statement starts with the character behind its word in A, and CHRGTR's
; flags, and ends with a RET, with HL at what follows it

HREADY	equ 0FF07h
HMAIN	equ 0FF0Ch
HDIRD	equ 0FF11h
HBINL	equ 0FE76h
HERRP	equ 0FEFDh
HERRF	equ 0FF02h
HERRO	equ 0FFB1h
HNEWS	equ 0FF3Eh
HGONE	equ 0FF43h
HCRUN	equ 0FF20h
HWIDT	equ 0FF84h
HSCRE	equ 0FFC0h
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
	if MSX2
; The slots' part of page 1: see ownrd
	page1
own1:	ld a,c
	rrca
	rrca
	and 3
	xor b
	and 3
	xor b			; (the slot in the low two bits)
	and 0F3h
	ld (0FFFFh),a
	bit 7,c
	jr z,own2
	ld e,(hl)
	jr own3
own2:	ld (hl),e
own3:	ld a,b
	and 0F3h
	ld (0FFFFh),a
	jp ownend
	endif
	chunk
basic:	ld sp,(HIMEM)
	xor a
	ld (XSLOTS),a
	call basmem
	call stkehook
	call scratch
	call romtext
	if MSX2
	ld ix,0218h		; the screen SET SCREEN kept, and SET TITLE's
	call extrom
	call dspfnk0
	else
	ld a,(2Ch)
	and 0F0h
	push af
	call nz,initxt
	pop af
	call z,init32		; (in Japan)
	call dspfnk
	endif
	call hellomsg
	call diskgo
	jp ready
	chunk
; A cartridge with a program in BASIC at 8000h: it's run from there, on the screen there is, and its variables are at C000h
romtext:
	call romslot		; C the slot
	ret nc
	ld hl,8008h
	call slotword
	inc de
	jp rt4
	chunk
rt4:	ld (TXTTAB),de
	ld a,80h
	ld (PTRFLG),a
	ld h,80h
	ld a,c
	call enaslt
	ei
	jp rt5
	chunk
rt5:	ld hl,(ROMVARS)
	ld a,h
	cp 0C0h
	jr nc,rt6
	ld hl,0C000h
rt6:	ld (VARTAB),hl
	jp runat
	chunk
basinit: db ':',0,0,0,0
; BASIC's memory as it is with no program. A real one has it so before it starts cartridges, and some look
basmem:	pop hl
	ld (TEMP3),hl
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
	ld de,200
	call setmem
	ld sp,(STKTOP)
	call scratch
	ld hl,(TEMP3)
	jp (hl)
	if MSX2
	chunk
dspfnk0:
	ld a,(CNSDFG)
	or a
	jp nz,dspfnk
	ret
	endif

; Files' buffers for MAXFIL and 0, strings of DE bytes and the stack below HIMEM
	chunk
setmem:	push de
	ld hl,(HIMEM)
	ld de,-267
	ld a,(MAXFIL)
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
	push hl
	ld hl,160
	add hl,de
	ex de,hl
	pop hl
	rst 20h
	jr c,omerr2
sm2c:	pop hl
	ld (STKTOP),hl
	pop hl
	ld (MEMSIZ),hl
	inc hl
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
	ld hl,265
	add hl,de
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
runat:	call runc
	jp 4601h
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
	ld (PTRFLG),a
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
	ld hl,0			; (under all that's put there)
	push hl
	ld (SAVSTK),sp
	push bc
	ld hl,(TEMP)
	ret
FNLEV	equ PRMSTK

; --- The prompt
	chunk
ready1:	ld sp,(SAVSTK)
	call intext
	ld a,(EXPTBL)
	call HREADY
	ei
	call freshline		; (behind the hook)
okmain:
	if MSX2
	ld ix,021Bh		; SET PROMPT's
	call extrom
	endif
	ld hl,okmsg
	if MSX2
	call z,prtext
	else
	call prtext
	endif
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
mainline:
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
	call HDIRD
	jp newstt
okmsg:	db "Ok",13,10,0

; The crunched line in KBUF, BC long, is line DE. An empty one takes it away
	chunk
storeline:
	ld (DOT),de
	push de
	push bc
	call numbers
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
	push hl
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
	pop hl
	jr sl8
sl9:	pop de
	pop de
	ld h,b
	ld l,c
sl8:	call linkfrom		; (the lines before it stay where they are)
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
	chunk
linkall: call links
	ret
; Every line says where the next is
links:	ld hl,(TXTTAB)
linkfrom:	ld e,l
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
	jr linkfrom

	chunk
upper:	cp 'a'
	ret c
	cp 'z'+1
	ret nc
	and 0DFh
	ret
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

	chunk
; DE the number at HL, after & and its base's letter in A
basedn:	call spaces		; (behind the &)
	call upper
based:	cp 'H'
	ld b,4
	jr z,bs1
	cp 'B'
	ld b,1
	jr z,bs1
	ld b,3
	cp 'O'
	jp nz,synerr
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
	push bc
	ld a,1			; the base
bs4:	add a,a
	djnz bs4
	pop bc
	cp c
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


