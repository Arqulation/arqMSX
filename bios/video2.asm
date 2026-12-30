; arqMSX's open BIOS: the MSX2's video chip and screens 4 to 8, for its main ROM and its sub-ROM
; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

; Register C's place in what's kept of them: 8 to 23 have one of their own
keepreg:
	ld a,c
	cp 8
	jr nc,kk6
	push hl			; (most are one of these)
	ld hl,RG0SAV
	add a,l
	ld l,a
	ld (hl),b
	pop hl
	ld a,b
	ld b,0
	ret
kk6:	push hl
	push bc
	ld a,b
	ld b,0
	ld hl,RG8SAV-8
	add hl,bc
	ld b,a
	ld a,c
	cp 24
	jr nc,kk5
	ld (hl),b
kk4:	ld a,b
	pop bc
	ld b,0			; (as WRTVDP leaves it)
	pop hl
	ret
kk5:	sub 25			; (an MSX2+'s, two further on)
	cp 3
	jr nc,kk4
	inc hl
	inc hl
	ld (hl),b
	jr kk4

	chunk 0
; Z on an MSX2+'s screen 10, where a point's own 16 colours are in the upper bits of a byte whose lower three are colour of
; the picture around it
is10:	ld a,(RG25SAV)
	cpl
	and 10h
	ret nz
	ld a,(MODE)
	and 20h
	ret
	chunk 0
; A colour of those as the bits of a byte: Z and 8 more for a point that takes it
bits10:	add a,a
	add a,a
	add a,a
	add a,a
	ret
	if INSUB=0
adapt10:
	call is10
	ret nz
	push ix
	ld ix,0221h
	jp subrom
	chunk 0
sendblk: ld hl,BLK
	jp command
	else
	chunk 0
; The command in BLK with a colour in it, for screen 10: without an operation the byte's lower bits stay, which takes two
adapt10:
	call is10
	ret nz
	push hl
	ld hl,BLK+12
	ld a,(hl)
	call bits10
	ld (hl),a
	ld a,(BLK+14)
	and 0Fh
	jr nz,ad9
	push bc
	ld a,(ACPAGE)
	ld (BLK+7),a
	ld a,(hl)
	or 8
	push af
	ld (hl),7
	ld hl,BLK+14
	ld a,(hl)
	push af
	inc (hl)		; AND
	call sendblk
	pop af
	or 2			; OR
	ld (BLK+14),a
	pop af
	ld (BLK+12),a
	pop bc
ad9:	pop hl
	ret
	chunk 0
sendblk: ld hl,BLK
	jp command
	chunk 0
; The same for a letter, whose two colours are E and D
letter10:
	call is10
	ret nz
	ld a,e
	call bits10
	ld e,a
	ld a,d
	call bits10
	ld d,a
	ld a,(BLK+14)
	and 0Fh
	ret nz
	push de
	ld a,7
	ld (BLK+12),a
	ld a,81h
	ld (BLK+14),a
	call sendblk
	ld a,0B2h
	ld (BLK+14),a
	pop de
	set 3,e
	set 3,d
	ret
	endif

	chunk 0
; HL to read from or to write to. Screens 0 to 3 have 16 KB, as an MSX's, while bit 3 of MODE is 0; 5 to 8 the page that's drawn on
setrd2:
	push bc
	ld b,0
	jr sw1
setwrt2:
	push bc
	ld b,40h
sw1:	ld a,(SCRMOD)
	cp 4
	jr nc,sw2
	ld a,(MODE)		; (a program can say that they have more)
	and 8
	jr z,sw3
sw2:	call pagebits
	ld c,a
	ld a,h
	rlca
	rlca
	and 3
	xor c			; (what's behind a page's end is the other one of its pair)
sw3:	di
	out (VDPREG),a
	ld (RG8SAV+6),a
	ld a,8Eh
	out (VDPREG),a
	ld a,l
	out (VDPREG),a
	ld a,h
	and 3Fh
	or b
	out (VDPREG),a
	ei
	pop bc
	ret
; The same, with all of HL on every screen
nsetrd:
	push bc
	ld b,0
	jr sw2
nstwrt:
	push bc
	ld b,40h
	jr sw2
; The same in the first 16 KB only, as the main ROM's older entries have it on every screen
setrd14:
	ld a,h
	and 3Fh
	jr sw4
setwrt14:
	ld a,h
	and 3Fh
	or 40h
sw4:	push af
	xor a
	di
	out (VDPREG),a
	ld a,8Eh
	out (VDPREG),a
	ld a,l
	out (VDPREG),a
	pop af
	out (VDPREG),a
	ei
	ret
	out (VDPREG),a		; (nobody gets here: programs look for the first OUT behind SETWRT's jump, for its port)
	chunk 0
rdvrm14:
	call setrd14
	ex (sp),hl
	ex (sp),hl
	in a,(VDPDAT)
	ret
wrtvrm14:
	push af
	call setwrt14
	ex (sp),hl
	ex (sp),hl
	pop af
	out (VDPDAT),a
	ret
	chunk 0
; And FILVRM has it on screens 0 to 4
fil14:
	push af
	ld a,(SCRMOD)
	cp 5
	jr nc,f14a
	call setwrt14
	jp fv0
f14a:	pop af
	jp filvrm
bigfil:
	push af
	call nstwrt
	jp fv0
	chunk 0
; Register 14's bits of the page
pagebits:
	ld a,(SCRMOD)
	cp 5
	ld a,0
	ret c
	ld a,(SCRMOD)
	cp 7
	ld a,(ACPAGE)
	jr c,pb1
	add a,a
pb1:	add a,a
	ret
	chunk 0
nrdvrm:
	call nsetrd
	ex (sp),hl
	ex (sp),hl
	in a,(VDPDAT)
	ret
nwrvrm:
	push af
	call nstwrt
	ex (sp),hl
	ex (sp),hl
	pop af
	out (VDPDAT),a
	ret

	chunk 0
; An MSX2's have the interrupts on or off afterwards as they were
	chunk 0
chgmodk: call keepi
	dw chgmod
	chunk 0
initxtk: call keepi
	dw initxt
	chunk 0
init32k: call keepi
	dw init32
	chunk 0
inigrpk: call keepi
	dw inigrp
	chunk 0
inimltk: call keepi
	dw inimlt
	chunk 0
	if INSUB
clsanyk: call keepi
	dw clsany
	else
clsk:	call keepi
	dw cls
	endif
	chunk 0
keepi:	ex (sp),hl
	push af
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,i
	jp po,ki1
	pop af
	ex (sp),hl
	ret
ki1:	pop af
	call ki2
	di
	pop hl
	ret
ki2:	jp (hl)
	chunk 0
; Status register A
vdpsta:
	call vdpst0
	ei
	ret
	chunk 0
; And with the interrupts off after it, which programs that read more of them count on
vdpst0:
	push bc
	ld b,a
	di
	out (VDPREG),a
	ld a,8Fh
	out (VDPREG),a
	ex (sp),hl
	ex (sp),hl
	in a,(VDPREG)
	ld b,a
	xor a
	out (VDPREG),a
	ld a,8Fh
	out (VDPREG),a
	ld a,b
	pop bc
	ret
	chunk 0
; Until the chip's done with a command
cmdwait:
	ld a,2
	call vdpsta
	rrca
	jr c,cmdwait
	ret
; The 15 bytes at HL to registers 32 to 46, the last of which is the command
command:
	call cmdwait
	di
	ld a,32
	out (VDPREG),a
	ld a,91h
	out (VDPREG),a
	ld bc,0F00h+VDPIND
	otir
	ei
	ret

	chunk 0
; What the older screens need of the newer registers
plain:
	push hl
	push de
	xor a
	ld (DPPAGE),a
	ld (ACPAGE),a
	ld (RG8SAV+15),a
	ld a,(SCRMOD)
	or a
	jr z,pn2
	xor a
	ld (RG8SAV+3),a
pn2:	ld hl,RG8SAV		; what programs changed there gets to the chip
	ld c,8
pn3:	ld b,(hl)
	inc hl
	call wrtvdp
	inc c
	ld a,c
	cp 24
	jr c,pn3
	call noscroll
	ld a,(SCRMOD)		; (a circle's shape: screens 6 and 7 have points of half the width)
	sub 6
	cp 2
	ld hl,100h
	ld d,h
	ld e,l
	jr nc,pn1
	inc h
	ld de,80h
pn1:	ld (ASPCT1),hl
	ld (ASPCT2),de
	xor a
	call setlines
	pop de
	pop hl
	ret
	chunk 0
; An MSX2+'s registers for scrolling and for screens 10 to 12, when they aren't 0
noscroll:
	ld hl,(RG25SAV+1)
	ld a,(RG25SAV)
	ld b,a
	or h
	or l
	ret z
	if INSUB=0
	push ix
	ld ix,0224h
	jp subrom
	else
	ld a,b
	and 0E4h
	ld b,a
	ld c,25
	call wrtvdp
	ld b,0
	ld c,26
	call wrtvdp
	ld b,0
	ld c,27
	call wrtvdp
	ld b,0
	ld c,23
	jp wrtvdp
; Screen A from 9 on, carry when there's none. 10 to 12 are screen 8 with a bit or two in register 25, and don't clear it when
; it's there already
modeset:
	cp 10
	ret c
	cp 13
	ccf
	ret c
	ld b,a
	ld a,(SCRMOD)
	cp 8
	push bc
	ld a,8
	call nz,chgmod
	pop bc
	ld hl,MODE
	ld a,b
	ld b,18h
	cp 11
	jr c,ms1
	jr nz,ms3
	set 5,(hl)
	jr ms2
ms3:	ld b,8
	jr ms2
ms1:	res 5,(hl)
ms2:	ld a,(RG25SAV)
	and 0E7h
	or b
wr25:	ld b,a
	ld c,25
wr25b:	call wrtvdp
	or a
	ret
; SET SCROLL: DE for its number B, from 0. Carry when that's too much
setscroll:
	ld a,d
	djnz sr2
	or a			; down
	jr nz,srbad
	ld b,e
	ld c,23
	jr wr25b
sr2:	inc b
	jr nz,sr3
	cp 2			; across: the eights of points, upwards, and how many points less
	ccf
	ret c
	ld hl,7
	add hl,de
	srl h
	rr l
	srl h
	rr l
	srl h
	rr l
	ld a,l
	and 3Fh
	ld b,a
	ld c,26
	call wrtvdp
	ld a,e
	neg
	and 7
	ld b,a
	ld c,27
	jr wr25b
sr3:	or a
	jr nz,srbad
	ld a,e
	cp 2
	ccf
	ret c
	or a
	bit 0,b			; 2 the mask, 3 the pages
	ld b,2
	jr z,sr4
	dec b
sr4:	or a
	ld a,(RG25SAV)
	jr z,sr5
	or b
	jr wr25
sr5:	cpl
	or b
	cpl
	jr wr25
srbad:	scf
	ret
	endif
	chunk 0
; 212 lines when A is 80h, 192 when it's 0
setlines:
	ld b,a
	ld a,(RG8SAV+1)
	and 7Fh
	or b
	ld b,a
	ld c,9
	jp wrtvdp

; Screen 0 with more than 40 columns has its tables elsewhere
	if INSUB=0
wide:	push ix
	ld ix,0D5h
	jp subrom
settxt80: push ix
	ld ix,0E5h
	jp subrom
	else
wide:
	ld hl,(TXTNAM)
	ld (NAMBAS),hl
	ld hl,1000h
	ld (CGPBAS),hl
	call chgclr
	call putfont
	call clstext
	ld hl,0800h		; no letter blinks
	ld bc,270
	xor a
	call filvrm
	call settxt80
	jp shown
	chunk 0
settxt80:
	ld de,0410h
	call setmode
	ld bc,0302h
	call wrtvdp
	ld bc,2703h
	call wrtvdp
	ld bc,0204h
	jp wrtvdp

	endif
; Screens 4 to 8
chgmod2:
	cp 9
	ret nc
	jp cm0
	chunk 0
	if INSUB
cm0:
	push af
	call disscr
	pop af
	ld (SCRMOD),a
	sub 4
	ld l,a
	ld h,0
	ld d,h
	ld e,l
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,de		; by 9
	ld de,modes
	add hl,de
	push hl
	call plain
	pop hl
	ld d,(hl)
	inc hl
	ld e,0
	push hl
	call setmode1
	pop hl
	ld de,newregs
	ld b,6
nm1:	push bc
	ld b,(hl)
	inc hl
	ld a,(de)
	inc de
	ld c,a
	push de
	push hl
	cp 3			; (3 and 4 stay in screens 5 to 8)
	jr z,nm2
	cp 4
	scf
	jr nz,nm3
nm2:	ld a,(SCRMOD)
	cp 5
nm3:	call c,wrtvdp
	pop hl
	pop de
	pop bc
	djnz nm1
	ld a,(hl)
	inc hl
	ld e,(hl)
	ld d,0
	call setlines
	ld hl,tables
	add hl,de
	call usetabs
	ld a,(SCRMOD)
	cp 4
	call z,allnames
	call clsany
	call hidespr2
	call chgclr
	jp shown
	chunk 0
newregs: db 2,3,4,5,11,6
; Register 0's bits, registers 2, 3, 4, 5, 11 and 6, the lines, and where in the tables
modes:	db 4,6,0FFh,3,3Fh,0,7,0,0
	db 6,1Fh,0,0,0EFh,0,0Fh,80h,10
	db 8,1Fh,0,0,0EFh,0,0Fh,80h,10
	db 0Ah,1Fh,0,0,0F7h,1,1Eh,80h,20
	db 0Eh,1Fh,0,0,0F7h,1,1Eh,80h,20
tables:	dw 1800h,2000h,0,1E00h,3800h
	dw 0,0,0,7600h,7800h
	dw 0,0,0,0FA00h,0F000h
	else
cm0:	push ix
	ld ix,0D1h
	jp subrom
	endif

	if INSUB
; NZ while there's no line of the picture (register S#2's VR)
inblank:
	di
	ld a,2
	out (VDPREG),a
	ld a,8Fh
	out (VDPREG),a
	in a,(VDPREG)
	push af
	xor a
	out (VDPREG),a
	ld a,8Fh
	out (VDPREG),a
	pop af
	ei
	and 40h
	ret

	chunk 0
; The page that's shown, and the sprites' tables in it, as the picture's lower border starts: also when it's in one already.
; Programs count on the time that takes, with an interrupt in it
setpag:
	push bc
spw1:	call inblank
	jr nz,spw1
spw2:	call inblank
	jr z,spw2
	ld a,(DPPAGE)
	rrca
	rrca
	rrca
	and 60h
	or 1Fh
	ld b,a
	ld c,2
	call wrtvdp
	ld a,(SCRMOD)
	cp 7
	ld a,(DPPAGE)
	jr nc,sp1
	and 3
	add a,a
	add a,a
	add a,a
	add a,a
	or 0Fh			; the patterns are at 7800h of 32 KB
	ld b,a
	ld c,6
	call wrtvdp
	ld a,(DPPAGE)
	and 3
	ld b,a
	ld a,0EFh
	jr sp2
sp1:	and 1			; or F000h of 64
	rrca
	rrca
	rrca
	or 1Eh
	ld b,a
	ld c,6
	call wrtvdp
	ld a,(DPPAGE)
	and 1
	add a,a
	inc a
	ld b,a
	ld a,0F7h
sp2:	push af
	ld c,11
	call wrtvdp
	pop bc
	ld c,5
	call wrtvdp
	pop bc
	ret
	endif

	if INSUB
	chunk 0
; A as a byte of its points: two of screen 5 or 7, four of 6, or one of 8
fillbyte:
	ld b,a
	ld a,(SCRMOD)
	cp 8
	ld a,b
	ret z
	ld a,(SCRMOD)
	cp 6
	ld a,b
	jr z,fb1
	and 0Fh
	ld b,a
	add a,a
	add a,a
	add a,a
	add a,a
	or b
	ret
fb1:	ld b,a			; (either half of a color of four bits)
	rrca
	rrca
	or b
	and 3
	ld b,a
	add a,a
	add a,a
	or b
	ld b,a
	add a,a
	add a,a
	add a,a
	add a,a
	or b
	ret

	endif
	chunk 0
chgclr2:
	ld a,(BDRCLR)
	ld b,a
	ld c,7
	jp wrtvdp

	if INSUB
; The page that's drawn on, all in the background's colour
cls2:
	ld hl,0
	ld (BLK+4),hl
	ld (BLK+6),hl
	call wideh
	ld (BLK+8),hl
	ld hl,212
	ld (BLK+10),hl
	ld a,(BAKCLR)
	call fillbyte
	ld (BLK+12),a
	call is10
	jr nz,cl10
	ld a,(BAKCLR)
	call bits10
	or 8
	ld (BLK+12),a
cl10:	xor a
	ld (BLK+13),a
	ld a,0C0h
	ld (BLK+14),a
	else
cls2:	push ix
	ld ix,115h
	jp subrom
	chunk 0
	endif
; The command in BLK, on the page that's drawn on
topage:
	ld a,(ACPAGE)
	ld (BLK+7),a
	ld hl,BLK
	call command
	jp cmdwait
	chunk 0
; HL how many points a line has
wideh:
	ld hl,256
	ld a,(SCRMOD)
	cp 6
	jr z,wh1
	cp 7
	ret nz
wh1:	add hl,hl
	ret

; The sprites of screens 4 to 8 have a colour for each line, 512 bytes before their attributes
	if INSUB
clrspr2:
	ld a,10
	call pace
	ld hl,(PATBAS)
	ld bc,2048
	xor a
	call filvrm
hidespr2:
	ld hl,(ATRBAS)
	ld de,-512
	add hl,de
	ld bc,512
	ld a,(FORCLR)		; (all of it: FFh puts those that aren't used 32 points to the left)
	call filvrm
	ld hl,(ATRBAS)
	call setwrt
	ld bc,2000h
cq1x:	ld a,217
	out (VDPDAT),a
	push bc
	pop bc
	in a,(VDPDAT)		; (where it is across stays)
	push bc
	pop bc
	ld a,(RG1SAV)
	and 2
	ld a,c
	jr z,cq2x
	add a,a
	add a,a
cq2x:	out (VDPDAT),a
	inc c
	ld a,(FORCLR)
	nop
	out (VDPDAT),a
	djnz cq1x
	ret
	else
clrspr2:
	push ix
	ld ix,0F5h
	jp subrom
	endif

	chunk 0
	if INSUB
; --- The palette. Each screen has a copy of it in the video memory: red and blue in a byte, then green

; HL where screen SCRMOD has it
palette:
	push de
	ld a,(SCRMOD)
	ld l,a
	ld h,0
	add hl,hl
	ld de,palettes
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	or a
	jr nz,pt1
	ld a,(LINLEN)
	cp 41
	jr c,pt1
	ld de,0F00h
pt1:	ex de,hl
	pop de
	ret
	chunk 0
palettes: dw 0400h,2020h,1B80h,2020h,1B80h,7680h,7680h,0FA80h,0FA80h

iniplt:
	push hl
	call palette
	call setwrt
	ld hl,colors
	ld b,32
ip1:	ld a,(hl)
	inc hl
	out (VDPDAT),a
	push hl
	pop hl
	djnz ip1
	ld hl,colors
	call firstcolor
	ld b,32
ip2:	ld a,(hl)
	inc hl
	out (VDPPAL),a
	push hl
	pop hl
	djnz ip2
	ld a,15			; (the last one)
	ld (RG8SAV+8),a
	pop hl
	ret
	chunk 0
rstplt:
	push hl
	call palette
	call firstcolor
	call setrd
	ld b,32
	ex (sp),hl
	ex (sp),hl
rp1:	in a,(VDPDAT)
	out (VDPPAL),a
	push hl
	pop hl
	djnz rp1
	pop hl
	ret
	chunk 0
firstcolor:
	ld b,0
	ld c,16
	jp wrtvdp
; Color A: red and blue in B, and green in C
getplt:
	push hl
	ld e,a
	ld d,0
	call palette
	add hl,de
	add hl,de
	call rdvrm
	ld b,a
	inc hl
	call rdvrm
	ld c,a
	pop hl
	ret
	chunk 0
; Color D: red and blue in A, and green in E
setplt:
	push hl
	push de
	push bc
	push af
	ld b,d
	ld c,16
	call wrtvdp
	pop af
	push af
	out (VDPPAL),a
	push de
	push hl
	call palette
	ld e,d
	ld d,0
	add hl,de
	add hl,de
	pop de
	pop de
	ld a,e
	out (VDPPAL),a
	pop af
	call wrtvrm
	inc hl
	ld a,e
	call wrtvrm
	pop bc
	pop de
	pop hl
	ret
	chunk 0
colors:	db 0,0,0,0,11h,6,33h,7,17h,1,27h,3,51h,1,27h,6
	db 71h,1,73h,3,61h,6,64h,6,11h,4,65h,2,55h,5,77h,7
	else
iniplt:	push ix
	ld ix,141h
	jp subrom
	endif
