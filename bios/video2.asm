; arqMSX's open BIOS: the MSX2's video chip and screens 4 to 8, for its main ROM and its sub-ROM
; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

; Register C's place in what's kept of them: 8 to 23 have one of their own
keepreg:
	push hl
	push bc
	ld a,b
	ld b,0
	ld hl,RG0SAV
	bit 3,c
	jr nz,kk1
	bit 4,c
	jr z,kk2
kk1:	ld hl,RG8SAV-8
kk2:	add hl,bc
	ld b,a
	ld a,c
	cp 24
	ld a,b
	jr nc,kk4
	ld (hl),a
kk4:	pop bc
	ld b,0			; (as WRTVDP leaves it)
	pop hl
	ret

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
	add a,c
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
	push bc
	ld b,0
	xor a
	jr sw3
setwrt14:
	push bc
	ld b,40h
	xor a
	jr sw3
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
; Status register A
vdpsta:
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
	ei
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
	ld b,a
	ld c,10
	call wrtvdp
	ld b,0
	ld c,11
	call wrtvdp
	xor a
	call setlines
	pop de
	pop hl
	ret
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
wide:
	ld hl,0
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

; Screens 4 to 8
chgmod2:
	cp 9
	ret nc
	ld b,a			; (interrupts are on or off afterwards as they were)
	ld a,i
	push af
	ld a,b
	call cm0
	pop af
	di
	ret po
	ei
	ret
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
	call wrtvdp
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
	xor a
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
