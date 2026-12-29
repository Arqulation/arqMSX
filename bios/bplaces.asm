; arqMSX's open BIOS: where programs in machine code find BASIC. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; The places are those that MSXs' own tables of statements and functions say, or that programs use. A statement has what follows it at HL

	hole 4000h		; programs find BASIC's slot by its first three bytes: E5h, CDh and 39h
	push hl
	call basfirst
	pop hl
	ret
	if MSX2=0
	hole 4016h
	jp outstt
	endif
	if MSX2=0
	hole 401Ch
	jp waitstt
	endif
	hole 4039h
basfirst: ret
	hole 4055h
	jp synerr
	hole 406Fh
error:	jp errgo
	hole 409Bh
ready:	jp ready1
	hole 4173h		; a line at HL + 1 as if it had been typed: there are programs that go here
	jp mainline
	hole 4253h		; the program's lines are linked anew: HL is its last byte then
	jp linkall
; The same from DE on
	hole 4257h
	ex de,hl
	jp linkfrom
	if MSX2=0
	hole 4524h
	jp forstt
	endif
	hole 4601h
newstt:	jp newst0
	hole 4666h
	jp kchrgtr
	if MSX2=0
	hole 4718h
	jp defstr
	endif
	if MSX2=0
	hole 471Bh
	jp defint
	endif
	if MSX2=0
	hole 471Eh
	jp defsng
	endif
	if MSX2=0
	hole 4721h
	jp defdbl
	endif
	hole 475Ah
fcerr:	jp fcer
	if MSX2=0
	hole 479Eh
	jp runstt
	endif
	if MSX2=0
	hole 47B2h
	jp gosubstt
	endif
	if MSX2=0
	hole 47E8h
	jp gotostt
	endif
	if MSX2=0
	hole 4821h
	jp returnstt
	endif
	if MSX2=0
	hole 485Bh
	jp datastt
	endif
	if MSX2=0
	hole 4880h
	jp letstt
	endif
	if MSX2=0
	hole 48E4h
	jp onstt
	endif
	if MSX2=0
	hole 495Dh
	jp resumestt
	endif
	if MSX2=0
	hole 49AAh
	jp errstt
	endif
	if MSX2=0
	hole 49B5h
	jp autostt
	endif
	if MSX2=0
	hole 49E5h
	jp ifstt
	endif
	if MSX2=0
	hole 4A1Dh
	jp lprintstt
	endif
	if MSX2=0
	hole 4A24h
	jp printstt
	endif
	hole 4AFFh		; PRINT is to the screen again
	xor a
	push hl
	ld h,a
	ld l,a
	ld (PTRFIL),hl
	pop hl
	ret
	hole 4B0Eh
	call chrgot
	jp linestt
	if MSX2=0
	hole 4B6Ch
	jp inputstt
	endif
	if MSX2=0
	hole 4B9Fh
	jp readstt
	endif
	hole 4C64h
	jp kfrmevl
frmevl	equ frmev0
	hole 4D86h		; compilers' programs call what's in page 0 by way of this
	jp (hl)
	hole 4EF8h
	ret			; (loaders that leave their screen address on the stack go here)
	if MSX2=0
	hole 501Dh
	jp defstt
	endif
	hole 517Ah		; the number in DAC gets the type A: programs in machine code use it, and 73ACh too
	jp totype
	if MSX2=0
	hole 51C9h
	jp widthstt
	endif
	hole 521Ch
getbyt:	jp kgetbyt
	if MSX2=0
	hole 5229h
	jp lliststt
	endif
	if MSX2=0
	hole 522Eh
	jp liststt
	endif
	hole 527Bh		; the text at HL is printed, up to a 0, where HL is then
pzstr:	ld a,(hl)
	or a
	ret z
	rst 18h
	inc hl
	jr pzstr
	if MSX2=0
	hole 53E2h
	jp deletestt
	endif
	if MSX2=0
	hole 5423h
	jp pokestt
	endif
	hole 542Fh
	jp kfrmqnt
frmqnt	equ frmqn0
	if MSX2=0
	hole 5468h
	jp renumstt
	endif
	if MSX2=0
	hole 55A8h
	jp callstt
	endif
	if MSX2=0
	hole 57E5h
	jp presetstt
	endif
	hole 57EAh
	call chrgot
	jp psetstt
	hole 57F5h		; a point, BC and DE
	jp onepoint
	hole 58C1h		; a box, a line and a box's outline: programs in machine code use these
	jp boxat
	hole 58FCh
	jp lineat
	hole 5912h
	jp rectat
; A line from BC and DE to GXPOS and GYPOS
	hole 593Ch
	jp lineat
	hole 59C5h
	call chrgot
	jp paintstt
	hole 59DAh		; PAINT to the color A, from the point that's on the stack
	jp paintto
	hole 59E3h		; PAINT from BC and DE, to BDRATR
	jp paintat
	hole 5B11h
	call chrgot
	jp circlestt
	hole 5B19h		; CIRCLE behind its radius, DE: around GXPOS and GYPOS
	jp circleat
	if MSX2=0
	hole 5D6Eh
	jp drawstt
	endif
	if MSX2=0
	hole 5E9Fh
	jp dimstt
	endif
; HL at its name: DE where what it holds is, and VALTYP. HL behind it. It's made when it isn't there
	hole 5EA4h
	jp kptrget
	hole 5F5Dh
	jp kptrget
	if MSX2=0
	hole 6286h
	jp new
	endif
; What RUN begins with: no variables, and HL before the program's first line
	hole 629Ah
	jp runc
	hole 6315h		; CIRCLE's rest: a program has filled its work area
	jp circin
	if MSX2=0
	hole 63C9h
	jp restorestt
	endif
	if MSX2=0
	hole 63E3h
	jp stopstt
	endif
	if MSX2=0
	hole 63EAh
	jp endstt
	endif
	if MSX2=0
	hole 6424h
	jp contstt
	endif
	if MSX2=0
	hole 6439h
	jp troffstt
	endif
	if MSX2=0
	hole 643Eh
	jp swapstt
	endif
	if MSX2=0
	hole 6477h
	jp erasestt
	endif
	if MSX2=0
	hole 64AFh
	jp clearstt
	endif
	if MSX2=0
	hole 6527h
	jp nextstt
	endif
	hole 6627h		; room for a string of A characters, in DSCTMP
	jp newroom
; The text at HL is printed, up to a 0 or a quotation mark. It's BASIC's value after that: a USR routine that ends with
; this gives a string
	hole 6678h
	call strlit
	call frestr
	jp putdesc
	hole 67D0h
	jp frestr
	if MSX2=0
	hole 6AB7h
	jp openstt
	endif
; Opens file A: the device is in D, what for in E, and its name in FILNAM
	hole 6AFAh
	jp openfor
	if MSX2=0
	hole 6B5Eh
	jp mergestt
	endif
	if MSX2=0
	hole 6B9Ch		; a program's there, up to HL
	jp ldbin
	hole 6BA3h
	jp savestt
	endif
	if MSX2=0
	hole 6C14h
	jp closestt
	endif
	hole 6C1Ch
	jp closeall
	if MSX2=0
	hole 6C2Ah
	jp lfilesstt
	endif
	if MSX2=0
	hole 6C2Fh
	jp filesstt
	endif
	hole 6C48h
	jp fileout
	if MSX2=0
	hole 6E92h
	jp bsavestt
	endif
	hole 6EC6h		; BLOAD, with what follows it at HL (a cartridge takes 6EC9h on the stack for it)
	call fspec
	jp blname
	hole 6EF4h		; its end: it runs when there's an R in FCBEh
	ld a,(0FCBEh)
	cp 'R'
	jp blgo
	if MSX2=0
	hole 6FB7h
	jp csavestt
	endif
	if MSX2=0
	hole 703Fh
	jp cloadstt
	endif
	if MSX2=0
	hole 7070h		; (it's read by the one that strays to 7FD9h, before that)
	ret
	endif
	hole 707Ah		; a program's in, from TXTTAB on: Ok, by way of the main loop's hook
	call links
	inc hl
	ld (VARTAB),hl
	jp loadrc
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
	if MSX2=0
	hole 73B7h
	jp motorstt
	endif
	if MSX2=0
	hole 73CAh
	jp soundstt
	endif
	hole 73E5h
playplace:		; (the table's too: compilers' programs go where it says, and with this page only)
	call chrgot
	jp playstt
	if MSX2=0
	hole 7758h
	jp putstt
	endif
	if MSX2=0
	hole 775Bh
	jp getstt
	endif
	if MSX2=0
	hole 7766h
	jp locatestt
	endif
	hole 7810h
	jp whichon
	if MSX2=0
	hole 786Ch
	jp keystt
	endif
	if MSX2=0
	hole 7911h
	jp timestt
	endif
	hole 7980h
	call chrgot
	jp colorstt
	if MSX2=0
	hole 79CCh
	jp screenstt
	endif
	if MSX2=0
	hole 7A48h
	jp spritestt
	endif
	if MSX2=0
	hole 7B37h
	jp vdpstt
	endif
	if MSX2=0
	hole 7B5Ah
	jp basestt
	endif
	if MSX2=0
	hole 7BE2h
	jp vpokestt
	endif
; All from the start
	hole 7C76h
	jp warm
	hole 7D2Fh		; for disks' ROMs: the word here is the routine that shows the start-up picture, and behind it's the message
	dw 6Ch
	jp hellomsg
	hole 7D43h		; how much memory's free, shown
	jp prfree
	hole 7E10h		; the program at TXTTAB runs as a cartridge's does
	ld a,h
	ld (0FBB1h),a
	call runc
	jp 4601h
	if MSX2=0
	hole 7E4Bh
	jp maxstt
	endif
; MAXFILES = A
	hole 7E6Bh
	jp maxfiles
; Another cartridge's text runs as code first, and strays to here
	if MSX2=0
	hole 7FD9h
	ret
	endif
; Programs in machine code that call these have something in IX, and count on it afterwards
	chunk
kptrget:
	push ix
	push iy
	call ptrget
	jr kback
kfrmevl:
	push ix
	push iy
	call frmevl
	jr kback
kfrmqnt:
	push ix
	push iy
	call frmqnt
	jr kback
kgetbyt:
	push ix
	push iy
	call getb
kback:	pop iy
	pop ix
	ret
	chunk
ptrget:	xor a
	ld (DIMFLG),a
	jp ptrnew
