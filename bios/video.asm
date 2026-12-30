; arqMSX's open BIOS: the video chip and screens 0 to 3, for the main ROM and an MSX2's sub-ROM
; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

; --- The video chip

wrtvdp:
	ld a,b
	di
	out (VDPREG),a
	ld a,c
	or 80h
	out (VDPREG),a
	ei
	if MSX2
	jp keepreg
	else
	push hl
	ld a,b
	ld b,0
	ld hl,RG0SAV
	add hl,bc
	ld (hl),a
	pop hl
	ret
	endif
	low
rdvdp:
	in a,(VDPREG)
	ret
	if MSX2
setrd	equ setrd2
setwrt	equ setwrt2
	else
setrd:
	ld a,l
	di
	out (VDPREG),a
	ld a,h
	and 3Fh
	out (VDPREG),a
	ei
	ret
setwrt:
	ld a,l
	di
	out (VDPREG),a
	ld a,h
	and 3Fh
	or 40h
	out (VDPREG),a
	ei
	ret
	endif
	part
rdvrm:
	call setrd
	if MSX2=0
	ex (sp),hl
	ex (sp),hl
	endif
	in a,(VDPDAT)
	ret
wrtvrm:
	push af
	call setwrt
	if MSX2=0
	ex (sp),hl
	ex (sp),hl
	endif
	pop af
	out (VDPDAT),a
	ret
	low
filvrm:
	push af
	call setwrt
fv0:	ld a,c
	or a
	jr z,fv1
	inc b
fv1:	ld c,b
	ld b,a
	pop af
fv2:	out (VDPDAT),a
	if MSX2
	nop
	else
	ex (sp),hl		; (as long as a real one takes)
	ex (sp),hl
	endif
	djnz fv2
	dec c
	jr nz,fv2
	ret
	low
ldirmv:
	call setrd
	ex (sp),hl
	ex (sp),hl
lm1:	in a,(VDPDAT)
	ld (de),a
	inc de
	dec bc
	ld a,b
	or c
	jr nz,lm1
	ret
ldirvm:
	ex de,hl
	call setwrt
lv1:	ld a,(de)
	out (VDPDAT),a
	inc de
	dec bc
	ld a,b
	or c
	jr nz,lv1
	ret
	low

disscr:
	ld a,(RG1SAV)
	and 0BFh
	jr en1
; A new screen is done: it's shown, and an MSX2 has its interrupts on whatever they were. (Real ones take their time with it, and
; programs count on that: their interrupts come when they're ready for them)
shown:
	ld a,(SCRMOD)
	call pace
shown1:
	if MSX2
	ld a,(RG1SAV)
	and 7Fh
	or 60h
	jr en1
	endif
enascr:
	ld a,(RG1SAV)
	or 40h
en1:	ld b,a
	ld c,1
	jp wrtvdp

; The mode's bits: register 0's in D, 1's in E
setmode:
	if MSX2
	push hl
	call plain
	pop hl
setmode1:
	endif
	ld a,(RG0SAV)
	if MSX2
	and 0F1h
	or d
	else
	bit 1,d
	jr nz,sm9
	and 1
sm9:	or d
	endif
	ld b,a
	ld c,0
	push de
	call wrtvdp
	pop de
	ld a,(RG1SAV)
	and 0E7h
	or e
	ld b,a
	ld c,1
	jp wrtvdp
	low

; The five tables at HL (names, colours, patterns, sprites' attributes and patterns) to registers 2 to 6
settabs:
	ld de,tabshift
	ld c,2
st1:	call onetab
	ld a,c
	cp 7
	jr nz,st1
	ret
onetab:	ld a,(hl)
	inc hl
	push hl
	ld h,(hl)
	ld l,a
	ld a,(de)
	inc de
	ld b,a
	xor a
st2:	add hl,hl
	rla
	djnz st2
	ld b,a
	pop hl
	inc hl
	call wrtvdp
	inc c
	ret
	low
tabshift: db 6,10,5,9,5

settxt:
	if MSX2
	ld a,(LINL40)
	cp 41
	jp nc,settxt80
	endif
	ld de,0010h
	call setmode
	ld hl,TXTNAM
	if MSX2
	ld de,tabshift		; (the others stay what they were, as on every MSX2)
	ld c,2
	call onetab
	ld hl,TXTNAM+4
	inc c
	inc de
	jr onetab
	else
	jr settabs
	endif
sett32:
	ld de,0
	call setmode
	ld hl,T32NAM
	jr settabs
	if MSX2*(1-INSUB)
setgrp:	push ix
	ld ix,0EDh
	jp subrom
	else
setgrp:
	ld de,0200h
	call setmode
	ld hl,GRPNAM
	call settabs
	ld a,(RG0SAV+3)
	or 7Fh
	ld b,a
	ld c,3
	call wrtvdp
	ld a,(RG0SAV+4)
	or 3
	ld b,a
	ld c,4
	jp wrtvdp
	endif
	low
	if MSX2=0
setmlt:
	ld de,0008h
	call setmode
	ld hl,MLTNAM
	jp settabs
	endif

	if INSUB=0
	if PARTS=0
clsgap:	ds 777h-$		; (a turbo R has some of its own here: turbo.asm)
	jp clsany		; three disks call this address, in the middle of the first BIOS, to clear the screen
	low
grpjmp:	jp grpprt		; (what's at 008Fh is this address's upper half, and one disk runs into it: 07h does nothing)
	endif
	endif

initxt:
	call disscr
	xor a
	ld (SCRMOD),a
	ld (OLDSCR),a
	ld a,(LINL40)
	ld (LINLEN),a
	if MSX2
	ld a,8
	ld (TXTNAM+3),a
	call settxt		; (first: screens 7 and 8 have the video memory in another order)
	ld a,(LINLEN)
	cp 41
	jp nc,wide
	endif
	ld hl,(TXTNAM)
	ld (NAMBAS),hl
	ld hl,(TXTNAM+4)
	ld (CGPBAS),hl
	call chgclr
	call putfont
	call clstext
	if MSX2=0
	call settxt
	endif
	jp shown
	low
init32:
	call init32a
	jp shown
init32a:
	call disscr
	ld a,1
	ld (SCRMOD),a
	ld (OLDSCR),a
	ld a,(LINL32)
	ld (LINLEN),a
	if MSX2
	call sett32
	endif
	ld hl,T32NAM
	call usetabs
	call chgclr
	call hidespr		; (their patterns stay)
	call putfont
	call clstext
	jp sett32
	part
	low
; The tables in use, from those at HL
usetabs:
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld (NAMBAS),de
	inc hl
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld (CGPBAS),de
usespr:	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld (ATRBAS),de
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld (PATBAS),de
	ret

	if MSX2
; Screens 0 to 7 have 16 colors
fourbits:
	push af
	ld hl,FORCLR
	ld a,0Fh
	and (hl)
	ld (hl),a
	inc hl			; BAKCLR
	ld a,0Fh
	and (hl)
	ld (hl),a
	pop af
	ret
	endif
	part
	if MSX2*(1-INSUB)
inigrp:	push ix
	ld ix,0DDh
	jp subrom
	else
inigrp:
	call disscr
	ld a,2
	ld (SCRMOD),a
	if MSX2
	call setgrp
	endif
	if MSX2
	ld hl,GRPNAM
	call usetabs
	else
	ld hl,GRPNAM+6		; (where the text is stays: a line can be asked for, unseen)
	call usespr
	endif
	if INSUB
	call allnames
	else
	ld hl,(GRPNAM)
	call setwrt
	ld b,3
	xor a
ig1:	out (VDPDAT),a
	inc a
	nop
	jr nz,ig1
	djnz ig1
	endif
	call clsgrp
	call hidespr
	call chgclr
	call setgrp
	jp shown
	endif
	part
	if INSUB
; Each of the three thirds has the names 0 to 255
allnames:
	ld hl,(GRPNAM)
	call setwrt
	ld b,3
	xor a
ig1:	out (VDPDAT),a
	inc a
	nop
	jr nz,ig1
	djnz ig1
	ret
	endif
	low
putfont:
	ld hl,(CGPNT+1)
	ld de,(CGPBAS)
	ld bc,2048
	push hl
	ld hl,EXPTBL
	ld a,(CGPNT)
	cp (hl)
	pop hl
	if INSUB
	ld ix,5Ch		; (the main ROM isn't here)
	jp z,inmain
	else
	jp z,ldirvm
	endif
; From another slot, a byte at a time
	ex de,hl
	call setwrt
	ex de,hl
pf1:	push bc
	ld a,(CGPNT)
	call rdslt
	ei
	out (VDPDAT),a
	pop bc
	inc hl
	dec bc
	ld a,b
	or c
	jr nz,pf1
	ret
	part

	if MSX2=0
chgmodk equ chgmod
initxtk equ initxt
init32k equ init32
inigrpk equ inigrp
inimltk equ inimlt
clsk	equ cls
	endif
chgmod:
	if MSX2
	cp 8
	call c,fourbits
	endif
	cp 1
	jp c,initxt
	jp z,init32
	cp 3
	jp c,inigrp
	if MSX2
	jp z,inimlt
	jp chgmod2
	else
	jp inimlt		; (3, and all that an MSX doesn't have)
	endif

chgclr:
	ld a,(SCRMOD)
	if MSX2
	cp 4
	jp nc,chgclr2
	endif
	or a
	jr z,cl0
	dec a
	jr nz,cl1
	call twocolors
	ld hl,(T32COL)
	ld bc,32
	call filvrm
cl1:	ld a,(BDRCLR)
	if MSX2
	else
	and 0Fh
	endif
	jr cl2
	low
cl0:	call twocolors
cl2:	ld b,a
	ld c,7
	jp wrtvdp
twocolors:
	ld a,(FORCLR)
	add a,a
	add a,a
	add a,a
	add a,a
	ld b,a
	ld a,(BAKCLR)
	if MSX2
	else
	and 0Fh
	endif
	or b
	ret
	low

cls:
	ret nz			; (as BASIC's CLS is called: Z for the end of its statement)
	push hl
	call clsany
	pop hl
	ret
clsany:
	ld a,(SCRMOD)
	cp 2
	jr c,clstext
	jr z,clsgrp
	if MSX2
	cp 4
	jr z,clsgrp
	jp nc,cls2
	endif
clsmlt:
	ld a,(BAKCLR)
	and 0Fh
	ld b,a
	add a,a
	add a,a
	add a,a
	add a,a
	or b
	ld hl,(MLTCGP)
	ld bc,1536
	jp filvrm
	low
clsgrp:
	ld hl,(GRPCGP)
	ld bc,6144
	xor a
	call filvrm
	ld a,(BAKCLR)
	and 0Fh
	ld hl,(GRPCOL)
	ld bc,6144
	jp filvrm
clstext:
	ld hl,(NAMBAS)
	ld bc,768
	ld a,(SCRMOD)
	or a
	jr nz,ct1
	ld bc,960
	if MSX2
	ld a,(LINLEN)
	cp 41
	jr c,ct1
	ld bc,1920
	endif
ct1:	ld a,' '
	call filvrm
	ld hl,LINTTB
	ld b,24
ct2:	ld (hl),b
	inc hl
	djnz ct2
	ld hl,0101h
	ld (CSRY),hl
	jp fnksb
	low

clrspr:
	if MSX2
	ld a,(SCRMOD)
	cp 4
	jp nc,clrspr2
	endif
	ld a,9
	call pace
	ld hl,(PATBAS)
	ld bc,2048
	xor a
	call filvrm
; None is seen, and they have patterns of their own
hidespr:
	ld hl,(ATRBAS)
	call setwrt
	ld bc,2000h
cp1:	ld a,209
	out (VDPDAT),a
	push bc
	pop bc
	in a,(VDPDAT)		; (where it is across stays)
	push bc
	pop bc
	ld a,(RG1SAV)
	and 2
	ld a,c
	jr z,cp2
	add a,a
	add a,a
cp2:	out (VDPDAT),a
	ld a,(FORCLR)
	inc c
	nop
	out (VDPDAT),a
	djnz cp1
	ret
	low

calpat:
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	call gspsiz
	cp 8
	jr z,ca1
	add hl,hl
	add hl,hl
ca1:	ld de,(PATBAS)
	add hl,de
	ret
	low
calatr:
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	ld de,(ATRBAS)
	add hl,de
	ret
gspsiz:
	ld a,(RG1SAV)
	rrca
	rrca
	ld a,8
	ret nc
	ld a,32
	ret
