; arqMSX's open BIOS: an MSX's main ROM.
; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Written from ASCII's MSX Technical Data Book and MSX2 Technical Handbook, whose names it keeps.
	include "work.asm"

	org 0
	di
	jp cold
	dw font
	db VDPDAT,VDPDAT
	jp synchr		; 0008
	db 0
	jp rdslt		; 000C
	db 0
	jp chrgtr		; 0010
	db 0
	jp wrslt		; 0014
	db 0
	jp outdo		; 0018
	db 0
	jp calslt		; 001C
	db 0
	jp dcompr		; 0020
	db 0
	jp enaslt		; 0024
	db 0
	jp getypr		; 0028
	db 11h,11h,0,0,0	; the letters, date and keyboard are the international ones; an MSX
	jp callf		; 0030
	db 0,0,0,0,0
	jp keyint		; 0038
	jp initio		; 003B
	jp inifnk
	jp disscr
	jp enascr
	jp wrtvdp
	jp rdvrm
	jp wrtvrm
	jp setrd
	jp setwrt
	jp filvrm
	jp ldirmv
	jp ldirvm
	jp chgmod
	jp chgclr
	db 0
	jp nmi			; 0066
	jp clrspr
	jp initxt
	jp init32
	jp inigrp
	jp inimlt
	jp settxt
	jp sett32
	jp setgrp
	jp setmlt
	jp calpat
	jp calatr
	jp gspsiz
	jp grpprt
	jp gicini		; 0090
	jp wrtpsg
	jp rdpsg
	jp strtms
	jp chsns
	jp chget
	jp chput
	jp lptout
	jp lptstt
	jp cnvchr
	jp pinlin
	jp inlin
	jp qinlin
	jp breakx
	jp iscntc
	jp iscntc
	jp beep			; 00C0
	jp cls
	jp posit
	jp fnksb
	jp erafnk
	jp dspfnk
	jp totext
	jp gtstck
	jp gttrig
	jp gtpad
	jp gtpdl
	jp tapion
	jp tapin
	jp tapiof
	jp tapoon
	jp tapout
	jp tapoof
	jp stmotr
	jp lftq
	jp putq
	jp rightc
	jp leftc
	jp upc
	jp tupc
	jp downc
	jp tdownc
	jp scalxy
	jp mapxyc
	jp fetchc
	jp storec
	jp setatr
	jp readc
	jp setc
	jp nsetcx
	jp gtaspc
	jp pntini
	jp scanr
	jp scanl
	jp chgcap
	jp chgsnd
	jp rslreg
	jp wslreg
	jp rdvdp
	jp snsmat
	jp HPHYD
	jp HFORM
	jp isflio
	jp outdlp
	jp getvcp
	jp getvc2
	jp kilbuf
	jp calbas
	ds 1B6h-$,0C9h

; --- Slots. A slot is E000SSPP: its primary, and its secondary with E

; For slot A and address HL: B the slot, C the address's part of the slot register, E the slot's bits in it
slbits:
	ld b,a
	ld a,h
	rlca
	rlca
	and 3
	ld e,a
	ld d,0
	push hl
	ld hl,masks
	add hl,de
	ld c,(hl)
	ld a,b
	and 3
	ld e,a
	ld hl,fours
	add hl,de
	ld a,(hl)
	and c
	ld e,a
	pop hl
	ret
masks:	db 3,0Ch,30h,0C0h
fours:	db 0,55h,0AAh,0FFh

; Puts L in the secondary slot register of the primary slot that H has in its top two bits, with the rest of the slot
; register in H too, and notes it. D is the slot register as it is. The stack isn't there while it does
subput:
	ld a,h
	out (SLTSEL),a
	ld a,l
	ld (0FFFFh),a
	ld a,d
	out (SLTSEL),a
	push de
	push hl
	ld a,h
	rlca
	rlca
	and 3
	ld e,a
	ld d,0
	ld a,l
	ld hl,SLTTBL
	add hl,de
	ld (hl),a
	pop hl
	pop de
	ret

; The secondary slot of B, for the part C of the register. HL is what subput takes to put it back
subset:
	ld a,b
	rrca
	rrca			; the primary in the top two bits, the secondary in the low two
	ld h,a
	push de
	push hl
	and 3
	ld e,a
	ld d,0
	ld hl,fours
	add hl,de
	ld a,(hl)
	pop hl
	pop de
	and c
	ld l,a
	in a,(SLTSEL)
	ld d,a
	xor h
	and 3Fh
	xor h
	ld h,a
	out (SLTSEL),a
	ld a,(0FFFFh)
	cpl
	ld b,a
	ld a,d
	out (SLTSEL),a
	ld a,c
	cpl
	and b
	or l
	ld l,a
	call subput
	ld l,b
	ret
; D the slot register, A as it is with E's slot in the part C
newreg:
	in a,(SLTSEL)
	ld d,a
	ld a,c
	cpl
	and d
	or e
	ret

rdslt:
	di
	call slbits
	bit 7,b
	jr nz,rdsub
rdpri:
	call newreg
	ld b,a
	ld a,h
	cp 40h
	ld a,b
	jp c,rdlow
	out (SLTSEL),a
	ld e,(hl)
	ld a,d
	out (SLTSEL),a
	ld a,e
	ret
rdlow:
	call RDPRIM
	ld a,e
	ret
rdsub:
	push hl
	call subset
	ex (sp),hl
	call rdpri
	ex (sp),hl
	ld b,a
	call subput
	pop hl
	ld a,b
	ret

wrslt:
	di
	push de
	call slbits
	bit 7,b
	jr nz,wrsub
	call newreg
	pop bc
	ld e,c
	jr wrpri
wrpri:
	ld b,a
	ld a,h
	cp 40h
	ld a,b
	jp c,WRPRIM
	out (SLTSEL),a
	ld (hl),e
	ld a,d
	out (SLTSEL),a
	ret
wrsub:
	push hl
	call subset
	ex (sp),hl
	call newreg
	ex af,af'
	pop bc
	pop de
	push de
	push bc
	in a,(SLTSEL)
	ld d,a
	ex af,af'
	call wrpri
	ex (sp),hl
	call subput
	pop hl
	pop de
	ret

enaslt:
	di
	call slbits
	bit 7,b
	jr z,enapri
	push hl
	call subset
	pop hl
enapri:
	call newreg
	ld b,a
	ld a,h
	cp 40h
	ld a,b
	jr c,enalow
	out (SLTSEL),a
	ret
enalow:
	ex af,af'
	ld a,b
	jp CLPRIM+8

calslt:
	di
	exx
	ex af,af'
	push iy
	pop af
	push ix
	pop hl
	call slbits
	bit 7,b
	jr nz,calsub
	call newreg
	ld e,a
	ld a,d
	push af
	ld a,e
	exx
	jp CLPRIM
calsub:
	call subset
	push hl
	call newreg
	ld hl,calback
	push hl
	ld e,a
	ld a,d
	push af
	ld a,e
	exx
	jp CLPRIM
calback:
	di
	ex af,af'
	exx
	pop hl
	in a,(SLTSEL)
	ld d,a
	call subput
	exx
	ex af,af'
	ret

callf:
	ex (sp),hl
	push af
	push de
	ld a,(hl)
	push af
	pop iy
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	push de
	pop ix
	pop de
	pop af
	ex (sp),hl
	jp calslt

calbas:
	ld iy,(EXPTBL-1)
	jp calslt

rslreg:
	in a,(SLTSEL)
	ret
wslreg:
	out (SLTSEL),a
	ret

; --- What BASIC has the restarts for

dcompr:
	ld a,h
	sub d
	ret nz
	ld a,l
	sub e
	ret
synchr:
	ex (sp),hl
	ld a,(hl)
	inc hl
	ex (sp),hl
	cp (hl)
	ret nz			; (a syntax error, once there's a BASIC to have it)
chrgtr:
	inc hl
	ld a,(hl)
	cp ':'
	ret nc
	cp ' '
	jr z,chrgtr
	cp '0'
	ccf
	inc a
	dec a
	ret
getypr:
	ld a,(0F663h)
	cp 8
	jr nc,gety1
	sub 3
	or a
	scf
	ret
gety1:
	sub 3
	or a
	ret
outdo:
	push af
	call HOUTD
	ld a,(0F416h)
	or a
	jr nz,outd1
	pop af
	jp chput
outd1:
	pop af
	jp outdlp

; --- The interrupt

nmi:
	call HNMI
	retn

keyint:
	push hl
	push de
	push bc
	push af
	exx
	ex af,af'
	push hl
	push de
	push bc
	push af
	push iy
	push ix
	call HKEYI
	in a,(VDPREG)
	or a
	jp p,kiend
	ld (STATFL),a
	call HTIMI		; (nothing more on the stack: some hooks leave by themselves)
	ei
	ld hl,(INTCNT)
	ld a,h
	or l
	jr z,ki1
	dec hl
	ld a,h
	or l
	jr nz,ki0
	ld hl,(INTVAL)
ki0:	ld (INTCNT),hl
ki1:	ld hl,(JIFFY)
	inc hl
	ld (JIFFY),hl
	call music
	ld hl,SCNCNT
	dec (hl)
	jp nz,kiend
	ld (hl),3
	call keyscan
	jp kiend

; --- The keyboard

keyscan:
	in a,(PORTC)
	and 0F0h
	ld c,a
	ld b,11
	ld hl,NEWKEY
ks1:	ld a,c
	out (PORTC),a
	in a,(KEYCOL)
	ld (hl),a
	inc c
	inc hl
	djnz ks1
	ld a,(NEWKEY+8)		; space is trigger 0
	and 1
	ld (TRGFLG),a
	ld hl,NEWKEY
	ld de,OLDKEY
	ld bc,0B00h		; the rows left, and whether anything changed
ks2:	ld a,(de)
	cp (hl)
	jr z,ks4
	ld c,1
	push bc
	push af
	ld a,(hl)
	ld (de),a
	cpl
	ld b,a
	pop af
	and b			; what's gone down
	pop bc
	push bc
	push hl
	call nz,ksrow
	pop hl
	pop bc
ks4:	inc hl
	inc de
	djnz ks2
	dec c
	jr nz,ks5
	ld a,13
	ld (REPCNT),a
	ret
; Nothing changed: what's held comes again, when the one before has been taken
ks5:	ld hl,REPCNT
	dec (hl)
	ret nz
	ld (hl),1
	call bufempty
	ret nz
	ld hl,NEWKEY
	ld b,11
ks6:	ld a,b
	cp 11-6
	jr z,ks8		; (not the row of Shift and Caps)
	ld a,(hl)
	cpl
	or a
	jr z,ks8
	ld c,a
	ld a,b
	cp 11-7
	ld a,c
	jr nz,ks7
	and 0EFh		; (nor Stop)
ks7:	push bc
	push hl
	call nz,ksrow
	pop hl
	pop bc
ks8:	inc hl
	djnz ks6
	ret

; The keys whose bits are in A, of the row that B counts down to
ksrow:
	push de
	ld c,a
	ld a,11
	sub b
	add a,a
	add a,a
	add a,a
	ld b,a
	ld a,c
kr1:	or a
	jr z,kr3
	rrca
	jr nc,kr2
	and 7Fh
	push af
	push bc
	ld a,b
	call keydown
	pop bc
	pop af
kr2:	inc b
	jr kr1
kr3:	pop de
	ret

; Key A goes down: its row by 8, and its bit
; A cartridge calls this for nothing that lasts
	org 44Eh
	ret

keydown:
	ld e,a
	ld d,0
	ld a,(NEWKEY+6)
	ld c,a			; Shift, Ctrl, Graph, Caps and Code, 0 for down
	ld a,e
	cp 48
	jr nc,kdspec
	ld a,c
	and 14h
	cp 14h
	ret nz			; (Graph's and Code's own letters aren't here yet)
	ld hl,keysplain
	bit 0,c
	jr nz,kd1
	ld hl,keysshift
kd1:	add hl,de
	ld a,(hl)
	or a
	ret z
	bit 1,c
	jr nz,kd2
	cp 40h
	ret c
	and 1Fh
	jr keyput
kd2:	ld b,a
	ld a,(CAPST)
	or a
	ld a,b
	jr z,keyput
	and 0DFh
	cp 'A'
	jr c,kd3
	cp 'Z'+1
	jr nc,kd3
	ld a,b
	xor 20h
	ld b,a
kd3:	ld a,b

; A character to the keyboard's buffer, with a click
keyput:
	push hl
	push de
	ld e,a
	ld hl,(PUTPNT)
	push hl
	call bufnext
	ld a,(GETPNT)
	cp l
	jr z,kpfull
	ld (PUTPNT),hl
	pop hl
	ld (hl),e
	call click
	pop de
	pop hl
	ret
kpfull:	pop hl
	pop de
	pop hl
	ret
bufnext:
	inc hl
	ld a,l
	cp BUFEND and 0FFh
	ret nz
	ld hl,KEYBUF
	ret
bufempty:
	ld a,(GETPNT)
	ld hl,PUTPNT
	cp (hl)
	ret
click:
	ld a,(CLIKSW)
	or a
	ret z
	ld a,0Fh
	out (PPICTL),a
	ld a,10
ck1:	dec a
	jr nz,ck1
	ld a,0Eh
	out (PPICTL),a
	ret

kdspec:
	cp 51
	jr z,kdcaps
	cp 53
	ret c
	cp 58
	jr c,kdfunc
	cp 60
	jr z,kdstop
	cp 65
	jr nz,kd4
	bit 0,c
	jr nz,kd4
	ld a,12			; Shift with Home clears the screen
	jr keyput
kd4:	ld hl,keyspecial-58
	add hl,de
	ld a,(hl)
	jr keyput
kdcaps:
	ld hl,CAPST
	ld a,(hl)
	cpl
	ld (hl),a
	jp chgcap
kdstop:
	ld a,4
	bit 1,c
	jr nz,kd5
	ld hl,(PUTPNT)
	ld (GETPNT),hl
	ld a,3
	call keyput
	ld a,3
kd5:	ld (INTFLG),a
	ret
kdfunc:
	sub 53
	bit 0,c
	jr nz,kd6
	add a,5
kd6:	add a,a
	add a,a
	add a,a
	ld l,a
	ld h,0
	add hl,hl
	ld de,FNKSTR
	add hl,de
	ld b,16
kd7:	ld a,(hl)
	or a
	ret z
	call keyput
	inc hl
	djnz kd7
	ret

keysplain:
	db "0123456789-=",5Ch,"[];",27h,60h,",./",0
	db "abcdefghijklmnopqrstuvwxyz"
keysshift:
	db ")!@#$%^&*(_+|{}:",22h,"~<>?",0
	db "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
keyspecial:
	db 27,9,0,8,18h,13
	db 32,11,12h,7Fh,1Dh,1Eh,1Fh,1Ch
	db "*+/01234"
	db "56789-,."

chgcap:
	or a
	ld a,0Ch
	jr nz,cc1
	inc a
cc1:	out (PPICTL),a
	ret
chgsnd:
	or a
	ld a,0Eh
	jr z,cs1
	inc a
cs1:	out (PPICTL),a
	ret

snsmat:
	di
	push bc
	ld c,a
	in a,(PORTC)
	and 0F0h
	or c
	out (PORTC),a
	in a,(KEYCOL)
	pop bc
	ei
	ret

breakx:
	push bc
	in a,(PORTC)
	and 0F0h
	or 6
	ld b,a
	out (PORTC),a
	in a,(KEYCOL)
	ld c,a			; Ctrl is bit 1 of row 6
	inc b
	ld a,b
	out (PORTC),a
	in a,(KEYCOL)
	rrca			; and Stop bit 4 of row 7
	rrca
	rrca
	or c
	pop bc
	and 2
	ret nz
	scf
	ret
iscntc:
	push af
	ld a,(INTFLG)
	or a
	jr z,ic1
	xor a
	ld (INTFLG),a
ic1:	pop af
	ret

kilbuf:
	ld hl,(PUTPNT)
	ld (GETPNT),hl
	ret

chsns:
	ei
	push hl
	call bufempty
	pop hl
	ld a,0			; (some look at A, and not at Z)
	ret z
	dec a
	ret

chget:
	push hl
	push de
	push bc
	call HCHGE
	call bufempty
	jr nz,cg2
	ld a,(CSRSW)
	or a
	call z,dspcsr
cg1:	ei
	halt
	call bufempty
	jr z,cg1
	ld a,(CSRSW)
	or a
	call z,eracsr
cg2:	ld hl,(GETPNT)
	ld b,(hl)
	call bufnext
	ld (GETPNT),hl
	ld a,b
	pop bc
	pop de
	pop hl
	ret

; --- The video chip

wrtvdp:
	ld a,b
	di
	out (VDPREG),a
	ld a,c
	or 80h
	out (VDPREG),a
	ei
	push hl
	ld a,b
	ld b,0
	ld hl,RG0SAV
	add hl,bc
	ld (hl),a
	pop hl
	ret
rdvdp:
	in a,(VDPREG)
	ret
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
rdvrm:
	call setrd
	ex (sp),hl
	ex (sp),hl
	in a,(VDPDAT)
	ret
wrtvrm:
	push af
	call setwrt
	ex (sp),hl
	ex (sp),hl
	pop af
	out (VDPDAT),a
	ret
filvrm:
	push af
	call setwrt
	ld a,c
	or a
	jr z,fv1
	inc b
fv1:	ld c,b
	ld b,a
	pop af
fv2:	out (VDPDAT),a
	nop
	djnz fv2
	dec c
	jr nz,fv2
	ret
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

disscr:
	ld a,(RG1SAV)
	and 0BFh
	jr en1
enascr:
	ld a,(RG1SAV)
	or 40h
en1:	ld b,a
	ld c,1
	jp wrtvdp

; The mode's bits: register 0's in D, 1's in E
setmode:
	ld a,(RG0SAV)
	and 0F1h
	or d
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

; The five tables at HL (names, colours, patterns, sprites' attributes and patterns) to registers 2 to 6
settabs:
	ld de,tabshift
	ld c,2
st1:	ld a,(hl)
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
	ld a,c
	cp 7
	jr nz,st1
	ret
tabshift: db 6,10,5,9,5

settxt:
	ld de,0010h
	call setmode
	ld hl,TXTNAM
	jr settabs
sett32:
	ld de,0
	call setmode
	ld hl,T32NAM
	jr settabs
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
setmlt:
	ld de,0008h
	call setmode
	ld hl,MLTNAM
	jp settabs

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
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld (ATRBAS),de
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld (PATBAS),de
	ret

initxt:
	call disscr
	xor a
	ld (SCRMOD),a
	ld (OLDSCR),a
	ld a,(LINL40)
	ld (LINLEN),a
	ld hl,(TXTNAM)
	ld (NAMBAS),hl
	ld hl,(TXTNAM+4)
	ld (CGPBAS),hl
	call chgclr
	call putfont
	call clstext
	call settxt
	jp enascr
init32:
	call disscr
	ld a,1
	ld (SCRMOD),a
	ld (OLDSCR),a
	ld a,(LINL32)
	ld (LINLEN),a
	ld hl,T32NAM
	call usetabs
	call chgclr
	call clrspr		; (first: the font may be where the sprites' patterns are)
	call putfont
	call clstext
	call sett32
	jp enascr
inigrp:
	call disscr
	ld a,2
	ld (SCRMOD),a
	ld hl,GRPNAM
	call usetabs
	ld hl,(GRPNAM)
	call setwrt
	ld b,3
	xor a
ig1:	out (VDPDAT),a
	inc a
	nop
	jr nz,ig1
	djnz ig1
	call clsgrp
	call clrspr
	call chgclr
	call setgrp
	jp enascr
inimlt:
	call disscr
	ld a,3
	ld (SCRMOD),a
	ld hl,MLTNAM
	call usetabs
	ld hl,(MLTNAM)
	call setwrt
	ld de,0600h		; six times four rows of the same 32 names
im1:	ld c,4
im2:	ld a,e
	ld b,32
im3:	out (VDPDAT),a
	inc a
	nop
	djnz im3
	dec c
	jr nz,im2
	ld e,a
	dec d
	jr nz,im1
	call clsmlt
	call clrspr
	call chgclr
	call setmlt
	jp enascr

putfont:
	ld hl,(CGPNT+1)
	ld de,(CGPBAS)
	ld bc,2048
	push hl
	ld hl,EXPTBL
	ld a,(CGPNT)
	cp (hl)
	pop hl
	jp z,ldirvm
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

chgmod:
	cp 1
	jp c,initxt
	jp z,init32
	cp 3
	jp c,inigrp
	jp z,inimlt
	ret

chgclr:
	ld a,(SCRMOD)
	or a
	jr z,cl0
	dec a
	jr nz,cl1
	call twocolors
	ld hl,(T32COL)
	ld bc,32
	call filvrm
cl1:	ld a,(BDRCLR)
	and 0Fh
	jr cl2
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
	and 0Fh
	or b
	ret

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

clrspr:
	ld hl,(PATBAS)
	ld bc,2048
	xor a
	call filvrm
	ld hl,(ATRBAS)
	call setwrt
	ld bc,2000h
cp1:	ld a,209
	out (VDPDAT),a
	push bc
	pop bc
	xor a
	out (VDPDAT),a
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

; --- Text on the screen

chput:
	push hl
	push de
	push bc
	push af
	call HCHPU
	ld b,a
	ld a,(SCRMOD)
	cp 2
	jr nc,cu1
	push bc
	ld a,(CSRSW)
	or a
	call nz,eracsr
	pop bc
	ld a,b
	call putch
	ld a,(CSRSW)
	or a
	call nz,dspcsr
cu1:	pop af
	pop bc
	pop de
	pop hl
	ret

putch:
	ld b,a
	ld a,(ESCCNT)
	or a
	ld a,b
	jp nz,escape
	call convert
	ret nc
	jr z,glyph
	cp 32
	jp c,control
	cp 7Fh
	jp z,rubout
glyph:
	push af
	ld hl,(CSRY)
	call textadr
	pop af
	call wrtvrm
	ld hl,(CSRY)
	ld a,(LINLEN)
	cp h
	jr z,gl1
	inc h
	ld (CSRY),hl
	ret
gl1:	xor a			; the line goes on in the next
	call setlink
	ld h,1
	ld (CSRY),hl
	jp linefeed

; Where the character at column H, line L is
textadr:
	push de
	push bc
	ld a,(SCRMOD)
	or a
	ld c,32
	jr nz,ta1
	ld c,40
ta1:	ld a,(LINLEN)
	ld b,a
	ld a,c
	sub b
	inc a
	srl a
	add a,h
	dec a
	ld e,a			; the column on the screen
	ld h,0
	dec l
	ld d,h
	push de
	add hl,hl
	add hl,hl
	add hl,hl		; by 8
	ld d,h
	ld e,l
	add hl,hl
	add hl,hl		; by 32
	bit 3,c
	jr z,ta2
	add hl,de
ta2:	pop de
	add hl,de
	ld de,(NAMBAS)
	add hl,de
	pop bc
	pop de
	ret

; A to line L's place in LINTTB: 0 when it goes on in the next
setlink:
	push hl
	push de
	ld h,0
	ld de,LINTTB-1
	add hl,de
	ld (hl),a
	pop de
	pop hl
	ret
getlink:
	push hl
	push de
	ld h,0
	ld de,LINTTB-1
	add hl,de
	ld a,(hl)
	or a
	pop de
	pop hl
	ret

; The lines there are, less the function keys'
lines:
	push hl
	ld hl,CNSDFG
	ld a,(CRTCNT)
	inc (hl)
	dec (hl)
	jr z,ln1
	dec a
ln1:	pop hl
	ret

control:
	ld hl,controls
	ld b,12
	call lookup
	ret nz
	ld hl,(CSRY)
	push de
	ret
; The routine for A of the B at HL to DE
lookup:
	cp (hl)
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ret z
	djnz lookup
	ret
controls:
	db 7
	dw beep
	db 8
	dw goleft
	db 9
	dw dotab
	db 10
	dw linefeed
	db 11
	dw gohome
	db 12
	dw clstext
	db 13
	dw doreturn
	db 27
	dw doescape
	db 1Ch
	dw goright
	db 1Dh
	dw goleft
	db 1Eh
	dw goup
	db 1Fh
	dw godown

posit:
	ld (CSRY),hl
	ret
gohome:
	ld hl,0101h
setpos:	ld (CSRY),hl
	ret
doreturn:
	ld h,1
	jr setpos
goup:	dec l
	ret z
	jr setpos
godown:
	call lines
	cp l
	ret z
	ret c
	inc l
	jr setpos
goright:
	ld a,(LINLEN)
	cp h
	jr z,gr1
	inc h
	jr setpos
gr1:	call lines
	cp l
	ret z
	ld h,1
	inc l
	jr setpos
goleft:
	dec h
	jr nz,setpos
	dec l
	ret z
	ld a,(LINLEN)
	ld h,a
	jr setpos
dotab:
	ld a,' '
	call glyph
	ld a,(CSRX)
	dec a
	and 7
	jr nz,dotab
	ret
linefeed:
	ld hl,(CSRY)
	call lines
	cp l
	jr z,lf1
	jr c,lf1
	inc l
	jr setpos
lf1:	ld l,1
	jr delline
rubout:
	ld hl,(CSRY)
	call goleft
	ld hl,(CSRY)
	call textadr
	ld a,' '
	jp wrtvrm

; Line L goes, and those under it come up
delline:
	call lines
	sub l
	jr c,blank
	jr z,blank
	ld b,a
dl1:	push bc
	inc l
	call getlink
	dec l
	call setlink
	inc l
	push hl
	call readline
	dec l
	call writeline
	pop hl
	pop bc
	djnz dl1
blank:
	ld a,1
	call setlink
	ld h,1
	; from column H of line L to its end
blankfrom:
	ld a,(LINLEN)
	inc a
	sub h
	ret c
	ret z
	ld c,a
	ld b,0
	push hl
	call textadr
	ld a,' '
	call filvrm
	pop hl
	ret
; A line comes in at L, and those under it go down
insline:
	call lines
	sub l
	jr c,blank
	jr z,blank
	ld b,a
	push hl
	ld c,l
	call lines
	ld l,a
il1:	push bc
	dec l
	call getlink
	inc l
	call setlink
	dec l
	push hl
	call readline
	inc l
	call writeline
	pop hl
	pop bc
	djnz il1
	pop hl
	jr blank
readline:
	push hl
	ld h,1
	call textadr
	ld de,LINWRK
	ld a,(LINLEN)
	ld c,a
	ld b,0
	call ldirmv
	pop hl
	ret
writeline:
	push hl
	ld h,1
	call textadr
	ex de,hl
	ld hl,LINWRK
	ld a,(LINLEN)
	ld c,a
	ld b,0
	call ldirvm
	pop hl
	ret

doescape:
	ld a,0FFh
es1:	ld (ESCCNT),a
	ret
; A comes after an escape: ESCCNT is 255 for its letter, 1 for x's figure, 2 for y's, 3 for Y's line and 4 its column
escape:
	ld b,a
	ld a,(ESCCNT)
	cp 1
	jr z,esx
	cp 2
	jr z,esy
	cp 3
	jr z,esline
	cp 4
	jr z,escol
	xor a
	ld (ESCCNT),a
	ld a,b
	ld hl,escapes
	ld b,16
	call lookup
	ret nz
	ld hl,(CSRY)
	push de
	ret
esx:	ld hl,CSTYLE		; x4: a full cursor, x5: none
	ld c,0
	jr es2
esy:	ld hl,CSTYLE		; y4: half of one, y5: one
	ld c,1
es2:	xor a
	ld (ESCCNT),a
	ld a,b
	cp '4'
	jr z,es3
	cp '5'
	ret nz
	ld hl,CSRSW
es3:	ld (hl),c
	ret
esline:	ld a,4
	ld (ESCCNT),a
	ld a,b
	sub 31
	ld b,a
	call lines
	cp b
	ret c
	ld a,b
	ld (CSRY),a
	ret
escol:	xor a
	ld (ESCCNT),a
	ld a,b
	sub 31
	ld b,a
	ld a,(LINLEN)
	cp b
	ret c
	ld a,b
	ld (CSRX),a
	ret
escapes:
	db "j"
	dw clstext
	db "E"
	dw clstext
	db "K"
	dw blankfrom
	db "J"
	dw toend
	db "l"
	dw blank
	db "L"
	dw insline
	db "M"
	dw delline
	db "Y"
	dw esbigy
	db "A"
	dw goup
	db "B"
	dw godown
	db "C"
	dw esright
	db "D"
	dw esleft
	db "H"
	dw gohome
	db "x"
	dw eslx
	db "y"
	dw esly
	db 27
	dw doescape
eslx:	ld a,1
	jp es1
esly:	ld a,2
	jp es1
esbigy:	ld a,3
	jp es1
esright:
	ld a,(LINLEN)
	cp h
	ret z
	inc h
	jp setpos
esleft:	dec h
	ret z
	jp setpos
toend:
	call blankfrom
te1:	call lines
	cp l
	ret z
	ret c
	inc l
	call blank
	jr te1

; The cursor is character 255, with the pattern of what's under it turned over
dspcsr:
	call HDSPC
	ld a,(SCRMOD)
	cp 2
	ret nc
	ld hl,(CSRY)
	call textadr
	push hl
	call rdvrm
	ld (CODSAV),a
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	ld de,(CGPBAS)
	add hl,de
	ld de,PATWRK
	ld bc,8
	call ldirmv
	ld hl,PATWRK
	ld b,8
	ld a,(CSTYLE)
	or a
	jr z,dc1
	ld hl,PATWRK+5
	ld b,3
dc1:	ld a,(hl)
	cpl
	ld (hl),a
	inc hl
	djnz dc1
	ld hl,(CGPBAS)
	ld de,255*8
	add hl,de
	ex de,hl
	ld hl,PATWRK
	ld bc,8
	call ldirvm
	pop hl
	ld a,255
	jp wrtvrm
eracsr:
	call HERAC
	ld a,(SCRMOD)
	cp 2
	ret nc
	ld hl,(CSRY)
	call textadr
	ld a,(CODSAV)
	jp wrtvrm

; Character 1 has the next, less 40h, as one of the first 32
cnvchr:
	call convert
	jr c,cv0
	cp a
	ret
cv0:	cp a
	scf
	ret
; The same, but with Z only for one of those 32
convert:
	push bc
	ld b,a
	ld a,(GRPHED)
	or a
	jr z,cv1
	xor a
	ld (GRPHED),a
	ld a,b
	sub 40h
	cp 32
	jr nc,cv2
	pop bc
	cp a
	scf
	ret
cv1:	ld a,b
	cp 1
	jr nz,cv2
	ld (GRPHED),a
	pop bc
	or a
	ret
cv2:	or 1			; not Z
	ld a,b
	pop bc
	scf
	ret

totext:
	call HTOTE
	ld a,(SCRMOD)
	cp 2
	ret c
	ld a,(OLDSCR)
	jp chgmod

; --- The function keys

; The end of an interrupt. Cartridges with a hook of their own jump here when they've done all there was
; to do, so it has to be where they know it to be, with IX on top of the stack
	org 0D02h
kiend:
	pop ix
	pop iy
	pop af
	pop bc
	pop de
	pop hl
	ex af,af'
	exx
	pop af
	pop bc
	pop de
	pop hl
	ei
	ret
; And one that waits for a key with interrupts off calls this, right behind it: the keyboard's looked at, and A isn't 0
; when HL points at a key
	call keyscan
	ld hl,(GETPNT)
	ld a,(PUTPNT)
	sub l
	ret


inifnk:
	ld hl,fnkinit
	ld de,FNKSTR
	ld bc,160
	ldir
	ret
fnkinit:
	db "color "
	ds 10
	db "auto "
	ds 11
	db "goto "
	ds 11
	db "list "
	ds 11
	db "run",13
	ds 12
	db "color 15,4,4",13
	ds 3
	db "cload",22h
	ds 10
	db "cont",13
	ds 11
	db "list.",13,1Eh,1Eh
	ds 8
	db 12,"run",13
	ds 11

fnksb:
	ld a,(CNSDFG)
	or a
	ret z
dspfnk:
	call HDSPF
	ld a,255
	ld (CNSDFG),a
	ld a,(SCRMOD)
	cp 2
	ret nc
	ld hl,(CSRY)		; the last line is theirs now
	ld a,(CRTCNT)
	cp l
	jr nz,df1
	ld l,1
	call delline
	ld hl,CSRY
	dec (hl)
df1:	ld hl,LINWRK
	ld b,40
df2:	ld (hl),' '
	inc hl
	djnz df2
	ld hl,FNKSTR
	ld a,(NEWKEY+6)
	rrca
	jr c,df3
	ld hl,FNKSTR+80
df3:	ld a,(LINLEN)
	ld c,-1
df4:	inc c
	sub 5
	jr nc,df4
	ld a,c			; a fifth of the line each, less a space
	ld de,LINWRK
	ld b,5
df5:	push bc
	push hl
	push de
	ld b,c
	dec b
df6:	ld a,(hl)
	inc hl
	or a
	jr z,df8
	cp 32
	jr nc,df7
	ld a,' '
df7:	ld (de),a
	inc de
	djnz df6
df8:	pop hl
	ld b,0
	add hl,bc
	ex de,hl
	pop hl
	ld bc,16
	add hl,bc
	pop bc
	djnz df5
	ld a,(CRTCNT)
	ld l,a
	jp writeline
erafnk:
	call HERAF
	xor a
	ld (CNSDFG),a
	ld a,(SCRMOD)
	cp 2
	ret nc
	ld a,(CRTCNT)
	ld l,a
	jp blank

; --- A line typed

pinlin:
	call HPINL
	ld a,(AUTFLG)
	or a
	jr nz,inlin
	ld hl,(CSRY)		; the line starts where the cursor's does
	ld h,1
	jr in0
qinlin:
	call HQINL
	ld a,'?'
	call chput
	ld a,' '
	call chput
inlin:
	call HINLI
	ld hl,(CSRY)
in0:	ld (FSTPOS),hl
	xor a
	ld (INSFLG),a
	ld (INTFLG),a
in1:	call chget
	cp 3
	jr z,instop
	cp 13
	jr z,inend
	cp 8
	jr z,inback
	cp 7Fh
	jr z,indel
	cp 12h
	jr z,ininsert
	cp 32
	jr c,in2
	push af
	ld a,(INSFLG)
	or a
	call nz,opengap
	pop af
in2:	call chput
	jr in1
ininsert:
	ld hl,INSFLG
	ld a,(hl)
	cpl
	ld (hl),a
	ld (CSTYLE),a
	jr in1
inback:
	ld hl,(CSRY)
	ld a,h
	dec a
	jr nz,ib1
	dec l
	jr z,in1
	call getlink
	jr nz,in1		; (the line before isn't this one's)
ib1:	ld a,1Dh
	call chput
indel:
	call closegap
	jr in1
instop:
	call toline
	ld a,13
	call chput
	ld a,10
	call chput
	xor a
	ld (BUF),a
	ld (CSTYLE),a
	ld hl,BUF-1
	scf
	ret
inend:
	xor a
	ld (CSTYLE),a
	call firstline
	ld de,BUF
ie1:	push hl
	ld h,1
	ld a,(FSTPOS)
	cp l
	jr nz,ie2
	ld a,(FSTPOS+1)
	ld h,a
ie2:	ld a,(LINLEN)
	inc a
	sub h
	ld b,a
	call textadr
ie3:	call rdvrm
	inc hl
	ld (de),a
	inc de
	djnz ie3
	pop hl
	call getlink
	jr nz,ie4
	inc l
	ld a,(CRTCNT)
	cp l
	jr nc,ie1
ie4:	ld hl,BUF-1		; the spaces at its end aren't part of it
ie5:	dec de
	ld a,e
	cp l
	jr nz,ie6
	ld a,d
	cp h
	jr z,ie7
ie6:	ld a,(de)
	cp ' '
	jr z,ie5
ie7:	inc de
	xor a
	ld (de),a
	call toline
	ld a,13
	call chput
	ld a,10
	call chput
	ld hl,BUF-1
	or a
	ret
; L the first of the lines that the cursor's is one of
firstline:
	ld hl,(CSRY)
fl1:	dec l
	jr z,fl2
	call getlink
	jr z,fl1
fl2:	inc l
	ret
; The cursor to the last of them
toline:
	ld hl,(CSRY)
tl1:	call getlink
	jr nz,tl2
	ld a,(CRTCNT)
	cp l
	jr z,tl2
	inc l
	jr tl1
tl2:	ld (CSRY),hl
	ret
; What's under the cursor and after it in the line moves on by one, or back by one
; The key click's bit off
	org 0F74h
	ld a,0Eh
	out (PPICTL),a
	ret

opengap:
	ld hl,(CSRY)
	call textadr
	ld a,(LINLEN)
	ld b,a
	ld a,(CSRX)
	ld c,a
	ld a,b
	sub c
	inc a
	ld b,a
	ld c,' '
og1:	call rdvrm
	push af
	ld a,c
	call wrtvrm
	pop af
	ld c,a
	inc hl
	djnz og1
	ret
closegap:
	ld hl,(CSRY)
	call textadr
	ld a,(CSRX)
	ld c,a
	ld a,(LINLEN)
	sub c
	ld b,a
	jr z,cz2
cz1:	inc hl
	call rdvrm
	dec hl
	call wrtvrm
	inc hl
	djnz cz1
cz2:	ld a,' '
	jp wrtvrm

; --- The sound chip

gicini:
	ld hl,psginit
	ld bc,0E00h
gi1:	ld a,c
	out (PSGADR),a
	ld a,(hl)
	out (PSGWR),a
	inc hl
	inc c
	djnz gi1
	ld a,15
	out (PSGADR),a
	ld a,8Fh
	out (PSGWR),a
	xor a
	ld (MUSICF),a
	ld (PLYCNT),a
	ld hl,VCBA
	ld b,3
gi2:	push bc
	ld de,voice0
	ld b,37
gi4:	ld a,(de)
	ld (hl),a
	inc hl
	inc de
	djnz gi4
	pop bc
	djnz gi2
	ld hl,QUETAB		; three voices' queues of 128 bytes
	ld de,VOICAQ
	ld b,3
gi3:	xor a
	ld (hl),a
	inc hl
	ld (hl),a
	inc hl
	ld (hl),a
	inc hl
	ld (hl),7Fh
	inc hl
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	push hl
	ld hl,128
	add hl,de
	ex de,hl
	pop hl
	djnz gi3
	ret
psginit:
	db 55h,0,0,0,0,0,0,0B8h,0,0,0,0Bh,0,0
wrtpsg:
	di
	out (PSGADR),a
	push af
	ld a,e
	out (PSGWR),a
	ei
	pop af
	ret
rdpsg:
	out (PSGADR),a
	in a,(PSGRD)
	ret
; What a voice starts with, as VCBA has it: octave 4, notes of a quarter, 120 of those a minute, volume 8
voice0:	db 0,0,0,0,0,0,0,0,0,0,0,0,8,255,0,4,4,120,8,1
	ds 17,0

; Starts the next of PLAY's pieces, if there is one and nothing plays
strtms:
	ld a,(MUSICF)
	or a
	ret nz
	ld hl,PLYCNT
	ld a,(hl)
	or a
	ret z
	dec (hl)
	ld hl,1
	ld (VCBA),hl
	ld (VCBA+37),hl
	ld (VCBA+74),hl
	ld a,7
	ld (MUSICF),a
	ret

; Once a frame: the voices of PLAY that play. Their queues hold, for each note, how long it lasts (high byte first), its
; tone period (the same), its volume, and with 10h as that the envelope's period (low byte first) and shape. 0FFh is the piece's end
music:
	ld a,(MUSICF)
	or a
	ret z
	ld ix,VCBA
	ld c,0
mu1:	ld b,c
	inc b
	ld a,(MUSICF)
mu2:	rra
	djnz mu2
	call c,muvoice
	ld de,37
	add ix,de
	inc c
	ld a,c
	cp 3
	jr c,mu1
	ret
; Two cartridges end the sound of a frame with a jump here, to something that comes back
	org 10B9h
	ret

muvoice:
	ld l,(ix+0)
	ld h,(ix+1)
	dec hl
	ld a,h
	or l
	jr nz,mv1
	call takeq
	jr z,mv2		; (PLAY is still at work on the rest)
	inc a
	jr z,muend
	dec a
	ld h,a
	call takeq
	ld l,a
	call mv1
	call takeq
	ld e,a
	ld a,c
	add a,a
	inc a
	call wrtpsg
	call takeq
	ld e,a
	ld a,c
	add a,a
	call wrtpsg
	call takeq
	ld e,a
	bit 4,a
	jr z,mv3
	push de
	ld b,3
	ld d,11
mv4:	call takeq
	ld e,a
	ld a,d
	inc d
	call wrtpsg
	djnz mv4
	pop de
mv3:	ld a,c
	add a,8
	jp wrtpsg
mv2:	ld hl,1
mv1:	ld (ix+0),l
	ld (ix+1),h
	ret
muend:	ld e,0
	call mv3
	ld b,c
	inc b
	ld a,7Fh
mu3:	rlca
	djnz mu3
	ld hl,MUSICF
	and (hl)
	ld (hl),a
	ret nz
	jp strtms

; The next byte of queue C: Z when there's none
takeq:
	push hl
	push de
	push bc
	ld a,c
	call queue
	ld a,(hl)
	inc hl
	ld e,(hl)
	cp e
	jr z,tq1
	push hl
	ld a,e
	inc hl
	inc hl
	inc a
	and (hl)
	inc hl
	ld b,a
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld d,0
	add hl,de
	ld e,(hl)
	pop hl
	ld (hl),b
	or 1
	ld a,e
tq1:	pop bc
	pop de
	pop hl
	ret

beep:
	push hl
	push de
	push bc
	ld de,0055h
	xor a
	out (PSGADR),a
	ld a,e
	out (PSGWR),a
	ld a,1
	ld e,0
	call wrtpsg
	ld a,7
	ld e,0BEh
	call wrtpsg
	ld a,8
	ld e,7
	call wrtpsg
	ld bc,1400h
be1:	dec bc
	ld a,b
	or c
	jr nz,be1
	call gicini
	pop bc
	pop de
	pop hl
	ret

; Queue A's six bytes: where the next goes, and where it's taken from, one put back, the size less one, and where it is
queue:
	push bc
	ld b,a
	add a,a
	add a,b
	add a,a
	ld c,a
	ld b,0
	ld hl,(QUEUES)
	add hl,bc
	pop bc
	ret
; The bytes that are free in queue A
lftq:
	push de
	push bc
	call queue
	ld b,(hl)
	inc hl
	ld a,(hl)
	inc hl
	inc hl
	sub b
	dec a
	and (hl)
	ld l,a
	ld h,0
	pop bc
	pop de
	ret
; E to queue A: Z when it's full
putq:
	push bc
	call queue
	ld b,(hl)		; where it goes
	inc hl
	ld c,(hl)		; the next to be taken
	inc hl
	inc hl
	ld a,b
	inc a
	and (hl)
	cp c
	jr z,pq1
	push hl
	dec hl
	dec hl
	dec hl
	ld (hl),a
	pop hl
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld c,b
	ld b,0
	add hl,bc
	ld (hl),e
	or 1
pq1:	pop bc
	ret
getvcp:
	ld l,2
	jr gv1
getvc2:
	ld a,(VOICEN)
gv1:	push de
	ld de,VCBA
	ld h,0
	add hl,de
	ld de,37
	or a
	jr z,gv3
gv2:	add hl,de
	dec a
	jr nz,gv2
gv3:	pop de
	ret

; --- Joysticks, and what else goes in their ports

; Port 1's lines, or with A = 40h port 2's: 0 for pressed
joylines:
	push bc
	ld b,a
	di
	ld a,15
	out (PSGADR),a
	in a,(PSGRD)
	and 80h
	or 0Fh
	or b
	out (PSGWR),a
	ld a,14
	out (PSGADR),a
	in a,(PSGRD)
	ei
	pop bc
	ret
gtstck:
	dec a
	jp m,keystick
	jr z,gs1
	ld a,40h
gs1:	call joylines
	ld hl,joydirs
gs2:	and 0Fh
	ld e,a
	ld d,0
	add hl,de
	ld a,(hl)
	ret
keystick:
	ld a,8
	call snsmat
	rrca
	rrca
	rrca
	rrca
	ld hl,keydirs
	jr gs2
joydirs:	; by right, left, down and up, from the top bit, 0 for pressed
	db 0,5,1,0,3,4,2,3,7,6,8,7,0,5,1,0
keydirs:	; by right, down, up and left
	db 0,3,5,4,1,2,0,3,7,0,6,5,8,1,7,0

gttrig:
	dec a
	jp m,keytrig
	push de
	ld d,a
	rrca			; the port is bit 0, and the trigger bit 1
	ld a,0
	jr nc,gt1
	ld a,40h
gt1:	call joylines
	ld e,10h
	bit 1,d
	jr z,gt2
	ld e,20h
gt2:	and e
	pop de
gt3:	sub 1
	sbc a,a
	ret
keytrig:
	ld a,8
	call snsmat
	and 1
	jr gt3
gtpad:
	xor a
	ret
; Paddle A: 1, 3 to 11 are the lines of port 1, and 2 to 12 port 2's. A pulse at the port's pin 8 starts one of the
; paddle's, as long as it's turned
gtpdl:
	dec a
	ld e,a
	srl a
	ld b,a			; the line, from 0
	inc b
	ld a,80h
gp1:	rlca
	djnz gp1
	ld b,a
	ld hl,1F0Fh		; what's written for port 1: the pulse, and without it
	bit 0,e
	jr z,gp2
	ld hl,6F4Fh
gp2:	di
	ld a,15
	out (PSGADR),a
	in a,(PSGRD)
	and 80h			; (Kana's lamp)
	ld d,a
	or l
	out (PSGWR),a
	ld a,d
	or h
	out (PSGWR),a
	ld a,d
	or l
	out (PSGWR),a
	ld a,14
	out (PSGADR),a
	ld c,-1
gp3:	inc c
	ld a,c
	inc a
	jr z,gp4
	in a,(PSGRD)
	and b
	jr nz,gp3
gp4:	ei
	ld a,c
	ret
; --- The printer

lptstt:
	call HLPTS
	in a,(90h)
	and 2			; busy
	sub 1
	sbc a,a
	ret
lptout:
	call HLPTO
	push bc
	ld c,a
lo1:	call lptstt
	jr nz,lo2
	call breakx
	jr nc,lo1
	ld a,c
	pop bc
	ret
lo2:	ld a,c
	out (91h),a
	xor a			; the strobe
	out (90h),a
	cpl
	out (90h),a
	ld a,c
	pop bc
	or a
	ret
; The same with tabs as spaces, to every eighth column
outdlp:
	push af
	cp 9
	jr z,od1
	call column
	jr od2
od1:	ld a,' '
	call column
	ld a,(LPTPOS)
	and 7
	jr nz,od1
od2:	pop af
	ret
column:
	push hl
	ld hl,LPTPOS
	cp 13
	jr nz,cn1
	ld (hl),0
cn1:	cp 32
	jr c,cn2
	inc (hl)
cn2:	pop hl
	jp lptout
isflio:
	call HISFL
	push hl
	ld hl,(PTRFIL)
	ld a,h
	or l
	pop hl
	ret

; --- The cassette. A bit is a wave of the lower tone (0) or two of the higher (1): halves of waves are timed, and a byte is a
; 0, its bits from the lowest, and two 1s

stmotr:
	cp 255
	jr nz,sm1
	in a,(PORTC)
	and 10h			; (set while it's off)
sm1:	or a
	ld a,8
	jr nz,sm2
	inc a
sm2:	out (PPICTL),a
	ret
; How long until the tape's line changes, in turns of 41 clocks, to C: 255 for longer. E is the line, and is kept so
half:
	ld c,0
hf1:	inc c
	jr z,hf2
	in a,(PSGRD)
	xor e
	jp p,hf1
	ld a,e
	cpl
	ld e,a
	ret
hf2:	dec c
	ret

tapion:
	di
	ld a,8
	out (PPICTL),a
	ld a,14
	out (PSGADR),a
	ld b,1			; half a second, while the motor comes up to speed
	ld hl,0
to1:	dec hl
	ld a,h
	or l
	jr nz,to1
	djnz to1
	in a,(PSGRD)
	and 80h
	ld e,a
; A header is 1,024 halves that are all about as long
to2:	call breakx
	ret c
	call half		; (some of this one went by before)
	call half
	ld a,c
	cp 5
	jr c,to2
	cp 60
	jr nc,to2
	ld d,c			; as long as this one
	ld hl,1024
to3:	call half
	ld a,c
	sub d
	jr nc,to4
	neg
to4:	cp 4
	jr nc,to2
	dec hl
	ld a,h
	or l
	jr nz,to3
; Their length, from 256 more
	ld hl,0
	ld b,l
to5:	push bc
	call half
	ld b,0
	add hl,bc
	pop bc
	djnz to5
	ld a,h
	srl a
	add a,h
	inc a			; between one's and half as long again: longer is a 0's
	ld (LOWLIM),a
	ld a,h
	ld (WINWID),a
	ld a,e
	ld (PATWRK),a
	and a
	ret

tapin:
	ld a,14
	out (PSGADR),a
	in a,(PSGRD)
	and 80h
	ld e,a
	ld a,(LOWLIM)
	ld b,a
ti1:	call half		; the 0 it starts with
	ld a,c
	cp b
	jr nc,ti2
	jr ti1
ti2:	inc a
	jr nz,ti3
	call breakx
	ret c
	jr ti1
ti3:	call half
	ld d,8
	ld l,0
ti4:	call half
	ld a,c
	cp b
	jr nc,ti5
	call half
	call half
	call half
	scf
	jr ti6
ti5:	call half
	or a
ti6:	rr l
	dec d
	jr nz,ti4
	ld a,l
	or a
	ret
tapiof:
	push af
	ld a,9
	out (PPICTL),a
	pop af
	ei
	ret

tapoon:
	di
	push af
	ld a,8
	out (PPICTL),a
	ld hl,0			; half a second, for the motor
tn1:	dec hl
	ld a,h
	or l
	jr nz,tn1
	pop af
	or a			; HEADER is a short one's waves, by 256, and a long one has four times as many
	ld a,(HEADER)
	jr z,tn2
	add a,a
	add a,a
tn2:	ld c,a
	ld b,0
tn3:	call onewave
	djnz tn3
	dec c
	jr nz,tn3
	jp breakx
tapout:
	push af
	call zero
	pop af
	ld b,8
tt1:	rrca
	push af
	push bc
	call c,one
	pop bc
	pop af
	push af
	push bc
	call nc,zero
	pop bc
	pop af
	djnz tt1
	call one
	call one
	jp breakx
tapoof:
	push af
	push bc
	ld bc,0
tf1:	dec bc
	ld a,b
	or c
	jr nz,tf1
	pop bc
	ld a,9
	out (PPICTL),a
	pop af
	ei
	ret
one:
	call onewave
onewave:
	ld hl,(ONES)
	jr wave
zero:
	ld hl,(ZEROS)
; Low for L and high for H, in turns of 16 clocks. L is the lower of the two for what's done between waves, which is all
; in the low half: this fills that up
wave:
	ld a,(ix+0)
	ld a,(ix+0)
	ld a,l
wv1:	dec a
	jp nz,wv1
	ld a,0Bh
	out (PPICTL),a
	ld a,h
wv2:	dec a
	jp nz,wv2
	ld a,0Ah
	out (PPICTL),a
	ret

; --- Points on the graphic screens: CLOC and CMASK are where one is

; BC and DE to within the screen, carry when they were
; HL where byte L of voice A is
	org 1477h
	jp gv1

scalxy:
	push hl
	ld l,1			; (whether they were)
	ld a,b
	or a
	jr z,sx1
	ld l,0
	add a,a
	ld bc,255
	jr nc,sx1
	ld bc,0
sx1:	ld a,d
	or a
	jr z,sx2
	ld l,0
	add a,a
	ld de,191
	jr nc,sx3
	ld de,0
	jr sx3
sx2:	ld a,e
	cp 192
	jr c,sx3
	ld l,0
	ld e,191
sx3:	ld a,(SCRMOD)
	cp 3
	jr nz,sx4
	srl c			; a point of screen 3 is four across, and four down
	srl c
	srl e
	srl e
sx4:	rr l
	pop hl
	ret
mapxyc:
	push de
	push bc
	ld a,(SCRMOD)
	cp 3
	jr z,mapmlt
	ld d,c
	ld a,c
	and 7
	ld c,a
	ld b,0
	ld hl,bits
	add hl,bc
	ld a,(hl)
	ld (CMASK),a
	ld a,e
	rrca
	rrca
	rrca
	and 1Fh
	ld b,a
	ld a,d
	and 0F8h
	ld c,a
	ld a,e
	and 7
	or c
	ld c,a
	ld hl,(GRPCGP)
	add hl,bc
	ld (CLOC),hl
	pop bc
	pop de
	ret
; HL where the six bytes of queue A are, for a cartridge that calls it here
	org 1504h
	jp queue

mapmlt:
	ld a,c
	rrca
	ld a,0F0h
	jr nc,mm1
	ld a,0Fh
mm1:	ld (CMASK),a
	ld a,c
	add a,a
	add a,a
	and 0F8h
	ld l,a
	ld a,e
	and 7
	or l
	ld l,a
	ld a,e
	rrca
	rrca
	rrca
	and 7
	ld h,a
	ld bc,(MLTCGP)
	add hl,bc
	ld (CLOC),hl
	pop bc
	pop de
	ret
bits:	db 80h,40h,20h,10h,8,4,2,1
fetchc:
	ld a,(CMASK)
	ld hl,(CLOC)
	ret
storec:
	ld (CMASK),a
	ld (CLOC),hl
	ret
setatr:
	cp 16
	ccf
	ret c
	ld (ATRBYT),a
	ret
; HL where the colours for what's at HL are, on screen 2
coloradr:
	push de
	ld de,(GRPCGP)
	or a
	sbc hl,de
	ld de,(GRPCOL)
	add hl,de
	pop de
	ret
readc:
	push bc
	push hl
	call fetchc
	ld b,a
	call rdvrm
	ld c,a
	ld a,(SCRMOD)
	cp 3
	ld a,c
	jr z,rc2
	and b
	push af
	call coloradr
	call rdvrm
	ld c,a
	pop af
	ld a,c
	jr z,rc1
rc0:	rrca
	rrca
	rrca
	rrca
rc1:	and 0Fh
	pop hl
	pop bc
	ret
rc2:	bit 7,b
	jr nz,rc0
	jr rc1
setc:
	push hl
	push de
	push bc
	call fetchc
	ld b,a
	ld a,(ATRBYT)
	and 0Fh
	ld e,a
	add a,a
	add a,a
	add a,a
	add a,a
	ld d,a			; the colour, on the left in D and the right in E
	ld a,(SCRMOD)
	cp 3
	jr z,setmlc
	call rdvrm
	ld c,a			; the pattern, with the colours next
	push hl
	call coloradr
	call rdvrm
	push af
	and 0F0h
	cp d
	jr z,sc1
	pop af
	push af
	and 0Fh
	cp e
	jr z,sc2
; Neither colour's: the point's own, and what has the bit as it is there changes with it
	ld a,c
	or b
	inc a
	jr z,sc3
	pop af
	and 0Fh
	or d
	call wrtvrm
	jr sc4
sc3:	pop af			; all the others are set, so it's the other colour that nothing has
	and 0F0h
	or e
	call wrtvrm
	jr sc5
sc1:	pop af
sc4:	ld a,c
	or b
	jr sc6
sc2:	pop af
sc5:	ld a,b
	cpl
	and c
sc6:	pop hl
	call wrtvrm
	jr sc7
setmlc:
	call rdvrm
	ld c,a
	ld a,b
	cpl
	and c
	ld c,a
	ld a,d
	or e
	and b
	or c
	call wrtvrm
sc7:	pop bc
	pop de
	pop hl
	ret
nsetcx:
	ex de,hl
	call fetchc
	push af
	push hl
	ex de,hl
nx1:	ld a,h
	or l
	jr z,nx2
	push hl
	call setc
	call rightc
	pop hl
	dec hl
	jr nx1
nx2:	pop hl			; and back to where it was
	pop af
	jp storec
rightc:
	push hl
	call fetchc
	rrca
	jr nc,rg2
	call columns8
	jr rg3
rg2:	call mltmask
rg3:	call storec
	pop hl
	ret
; Eight points on
columns8:
	push de
	ld de,8
	add hl,de
	pop de
	ld a,(SCRMOD)
	cp 3
	ld a,80h
	ret nz
	ld a,0F0h
	ret
; On screen 3 a point is half a byte: from F0 turned once, 78, it's 0F
mltmask:
	push bc
	ld b,a
	ld a,(SCRMOD)
	cp 3
	ld a,b
	pop bc
	ret nz
	ld a,0Fh
	ret
leftc:
	push hl
	call fetchc
	rlca
	jr c,lc1
	push bc
	ld b,a
	ld a,(SCRMOD)
	cp 3
	ld a,b
	pop bc
	jr nz,lc2
	ld a,0F0h
	jr lc2
lc1:	push de
	ld de,-8
	add hl,de
	pop de
	ld a,(SCRMOD)
	cp 3
	ld a,1
	jr nz,lc2
	ld a,0Fh
lc2:	call storec
	pop hl
	ret
tdownc:
	push hl
	push de
	ld hl,(CLOC)
	ld de,(CGPBAS)
	or a
	sbc hl,de
	call mostrows
	add hl,de
	pop de
	pop hl
	ret c
downc:
	push hl
	push de
	ld hl,(CLOC)
	inc hl
	ld a,l
	and 7
	jr nz,dn1
	ld de,0F8h
	add hl,de
dn1:	ld (CLOC),hl
	pop de
	pop hl
	or a
	ret
; What's to add for a carry when HL is on the last row
mostrows:
	ld a,(SCRMOD)
	cp 3
	ld de,-1700h
	jr nz,mr1
	ld de,-500h
mr1:	ld a,l
	and 7
	cp 7
	ret z
	ld de,0
	ret
tupc:
	push hl
	push de
	ld hl,(CLOC)
	ld de,(CGPBAS)
	or a
	sbc hl,de
	ld a,h
	or a
	jr nz,tu1
	ld a,l
	and 7
tu1:	pop de
	pop hl
	scf
	ret z
upc:
	push hl
	push de
	ld hl,(CLOC)
	ld a,l
	and 7
	dec hl
	jr nz,up1
	ld de,-0F8h
	add hl,de
up1:	ld (CLOC),hl
	pop de
	pop hl
	or a
	ret
gtaspc:
	ld de,(ASPCT1)
	ld hl,(ASPCT2)
	ret
pntini:
	ld b,a
	ld a,(SCRMOD)
	cp 3
	ld a,b
	jr z,pi1		; (screen 3 can have a border of another colour)
	ld a,(ATRBYT)
pi1:	ld (BRDATR),a
	or a
	ret
; HL points to the right or left that aren't the border's colour, which are painted
scanr:
	ld hl,0
	ret
scanl:
	ld hl,0
	ret

; A character at GRPACX and GRPACY, on a graphic screen
grpprt:
	push hl
	push de
	push bc
	push af
	call convert
	jp nc,gx9
	jr z,gx0
	cp 13
	jp z,gx8
	cp 32
	jp c,gx9
gx0:	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	ld de,(CGPNT+1)
	add hl,de
	ld de,PATWRK
	ld b,8
gx1:	push bc
	push de
	ld a,(CGPNT)
	call rdslt
	ei
	pop de
	ld (de),a
	inc de
	inc hl
	pop bc
	djnz gx1
	ld a,(FORCLR)
	ld (ATRBYT),a
	ld bc,(GRPACX)
	ld de,(GRPACY)
	call scalxy
	jr nc,gx9
	call mapxyc
	ld hl,PATWRK
	ld b,8
gx2:	push bc
	push hl
	ld c,(hl)
	call fetchc
	push hl
	push af
	ld b,8
gx3:	rl c
	call c,setc
	call rightc
	djnz gx3
	pop af
	pop hl
	call storec
	call tdownc
	pop hl
	pop bc
	jr c,gx4
	inc hl
	djnz gx2
gx4:	ld hl,(GRPACX)
	call letter
	add hl,de
	ld (GRPACX),hl
	ld a,h
	or a
	jr z,gx9
gx8:	ld hl,0
	ld (GRPACX),hl
	ld hl,(GRPACY)
	call letter
	add hl,de
	ld a,l
	cp 192
	jr c,gx7
	ld hl,0
gx7:	ld (GRPACY),hl
gx9:	pop af
	pop bc
	pop de
	pop hl
	ret

; DE how wide and high a letter is, on the screen's 256 by 192
letter:
	ld de,8
	ld a,(SCRMOD)
	cp 3
	ret nz
	ld de,32
	ret

; --- Power on

initio:
	ld a,0Eh
	out (PPICTL),a
	call HINIP
	jp gicini

; Which slot has RAM at the top, before there's any to use: B is the primary, D the secondary register for it, and C 0
; while only 16 KB will do
cold:
	im 1
	ld a,82h
	out (PPICTL),a
	ld a,50h
	out (PORTC),a
	xor a
	out (SLTSEL),a
	out (0FFh),a
	inc a
	out (0FEh),a
	inc a
	out (0FDh),a
	inc a
	out (0FCh),a
	ld c,0
cd0:	ld b,0
cd1:	ld a,b
	rrca
	rrca
	out (SLTSEL),a
	ld hl,0FFFFh
	ld e,(hl)
	ld (hl),0F0h
	ld a,(hl)
	cp 0Fh
	jr nz,cd2
	ld (hl),0Fh
	ld a,(hl)
	cp 0F0h
	jr z,cd3
cd2:	ld (hl),e
	ld d,0
	ld ix,cd6
	jr ramhere
cd3:	ld d,0
cd4:	ld hl,0FFFFh
	ld (hl),d
	ld ix,cd5
	jr ramhere
cd5:	jr z,cdfound
	ld a,d
	add a,40h
	ld d,a
	jr nz,cd4
	ld hl,0FFFFh
	ld (hl),0
	jr cd7
cd6:	jr z,cdfound
cd7:	inc b
	ld a,b
	cp 4
	jr nz,cd1
	ld a,c
	xor 1
	ld c,a
	jr cd0
; Z when there's RAM in page 3, then to IX
ramhere:
	ld hl,0C000h
	ld a,c
	or a
	jr z,rh1
	ld hl,0E000h
rh1:	ld a,(hl)
	cpl
	ld (hl),a
	cp (hl)
	cpl
	ld (hl),a
	jr nz,rh2
	ld hl,0F380h
	ld a,(hl)
	cpl
	ld (hl),a
	cp (hl)
	cpl
	ld (hl),a
rh2:	jp (ix)

cdfound:
	ld sp,0F380h
	ld hl,0F380h
	push de
	push bc
	ld de,0F381h
	ld bc,0C7Eh
	ld (hl),0
	ldir
	ld hl,HOOKS
	ld de,HOOKS+1
	ld bc,HOOKEND-HOOKS-1
	ld (hl),0C9h
	ldir
	ld hl,workinit
	ld de,RDPRIM
	ld bc,workend-workinit
	ldir
	pop bc
	pop de
; Which primary slots have others in them
	ld hl,EXPTBL
	ld c,0
cx1:	push hl
	push de
	in a,(SLTSEL)
	ld d,a
	and 3Fh
	ld e,a
	ld a,c
	rrca
	rrca
	or e
	ld hl,0FFFFh
	out (SLTSEL),a
	ld b,(hl)
	ld (hl),0F0h
	ld a,(hl)
	cp 0Fh
	jr nz,cx2
	ld (hl),0Fh
	ld a,(hl)
	cp 0F0h
	jr nz,cx2
	ld a,b
	cpl
	ld (hl),a
	ld b,a
	ld a,d
	out (SLTSEL),a
	ld e,80h
	jr cx3
cx2:	ld (hl),b
	ld a,d
	out (SLTSEL),a
	ld e,0
	ld b,e
cx3:	ld a,e
	pop de
	pop hl
	ld (hl),a
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld (hl),b
	pop hl
	inc hl
	inc c
	ld a,c
	cp 4
	jr nz,cx1
; RAM for 8000 to BFFF: the same slot's before another's
	in a,(SLTSEL)
	rlca
	rlca
	and 3
	ld c,a
	ld hl,EXPTBL
	ld b,0
	add hl,bc
	ld a,(hl)
	or c
	ld c,a
	jp p,cr1
	ld a,d
	rrca
	rrca
	rrca
	rrca
	or c
	ld c,a
cr1:	ld a,c
	call ramlow
	jr z,cr4
	call firstslot
cr2:	push bc
	ld a,c
	call ramlow
	pop bc
	jr z,cr3
	call nextslot
	jr nz,cr2
	ld hl,0C000h
	jr cr5
cr3:	ld a,c
cr4:	ld a,c
	ld h,80h
	call enaslt
	ld hl,8000h
cr5:	ld (BOTTOM),hl
	ld hl,0F380h
	ld (HIMEM),hl
; Cartridges keep things of their own from about F0A0h to F380h, and some leave the
; stack where it is, so it starts below that
	ld sp,0F098h
; The chips, and the screen
	ld a,(EXPTBL)
	ld (CGPNT),a
	ld hl,font
	ld (CGPNT+1),hl
	call initio
	call inifnk
	in a,(VDPREG)
	call init32		; cartridges are started on screen 1, and some use what's left of it
	ei
; Every cartridge's own start
	call firstslot
sl1:	ld h,40h
	call cartridge
	ld h,80h
	call cartridge
	call nextslot
	jr nz,sl1
; Some only set this hook, to be called when all the others have started
	ld a,(HSTKE)
	cp 0C9h
	call nz,HSTKE
	ei
	jp nothing

; C the first slot, or the next after it: Z after the last
firstslot:
	ld a,(EXPTBL)
	ld c,a
	ret
nextslot:
	push hl
	push de
	bit 7,c
	jr z,ns1
	ld a,c
	add a,4
	ld c,a
	and 10h
	jr z,ns2
	ld a,c
	and 3
	ld c,a
ns1:	inc c
	ld a,c
	and 3
	jr z,ns3
	ld c,a
	ld e,a
	ld d,0
	ld hl,EXPTBL
	add hl,de
	ld a,(hl)
	or c
	ld c,a
ns2:	or 1
ns3:	pop de
	pop hl
	ret

; Z when slot A has RAM from 8000
ramlow:
	push bc
	ld c,a
	ld hl,8000h
	call ramat
	jr nz,rl1
	ld hl,0BF00h
	call ramat
rl1:	pop bc
	ret
ramat:
	push bc
	ld a,c
	call rdslt
	pop bc
	cpl
	ld e,a
	push de
	push bc
	ld a,c
	call wrslt
	pop bc
	push bc
	ld a,c
	call rdslt
	pop bc
	pop de
	cp e
	push af
	ld a,e
	cpl
	ld e,a
	push bc
	ld a,c
	call wrslt
	pop bc
	pop af
	ret

; What's at H00 in slot C starts, when it's a cartridge's
cartridge:
	ld l,0
	call slotword
	ld a,e
	cp 'A'
	ret nz
	ld a,d
	cp 'B'
	ret nz
	call slotword		; where it starts
	push de
	call slotword		; its statements
	push de
	call slotword		; its device
	push de
	call slotword		; a program in BASIC
	pop af
	pop hl
	pop hl
	push bc
	ld a,h
	or l
	jr z,ct9
	push hl
	pop ix
	ld b,c
	push bc
	pop iy
	call calslt
ct9:	pop bc
	ei
	ret
; DE from HL in slot C, and HL on
slotword:
	push bc
	ld a,c
	push bc
	call rdslt
	pop bc
	push af
	inc hl
	ld a,c
	call rdslt
	inc hl
	pop de
	ld e,d
	ld d,a
	pop bc
	ret

; Nothing took over
nothing:
	call initxt
	ld hl,hello
nt1:	ld a,(hl)
	inc hl
	or a
	jr z,nt2
	call chput
	jr nt1
nt2:	call inlin
	jr nt2
hello:	db "arqMSX open BIOS",13,10
	db "No BASIC in it yet",13,10,10,0

; What F380 starts as
workinit:
	out (SLTSEL),a		; RDPRIM
	ld e,(hl)
	jr wi1
	out (SLTSEL),a		; WRPRIM
	ld (hl),e
wi1:	ld a,d
	out (SLTSEL),a
	ret
	out (SLTSEL),a		; CLPRIM
	ex af,af'
	call CLPRIM+12
	ex af,af'
	pop af
	out (SLTSEL),a
	ex af,af'
	ret
	jp (ix)
	dw fcerr,fcerr,fcerr,fcerr,fcerr,fcerr,fcerr,fcerr,fcerr,fcerr
	db 37,29,37,24,14	; (an international MSX has 37 columns, for televisions)
	dw 0,0,0800h,0,0
	dw 1800h,2000h,0,1B00h,3800h
	dw 1800h,2000h,0,1B00h,3800h
	dw 0800h,0,0,1B00h,3800h
	db 1,1,1,0
	db 0,0E0h,0,0,0,0,0,0,0,0FFh
	db 15,4,4
	jp 0
	jp 0
	db 15
	dw QUETAB
	db 255,1,50
	dw KEYBUF,KEYBUF
	db 83,92,38,45,15
	db 37,45,14,22,31
	db 83,92,38,45,15
	dw 256,256
	db 58
workend:
fcerr:	ret

	ds 1BBFh-$,0FFh		; (where MSXs have it: some programs don't ask)
font:
	include "font.asm"

; Two of BASIC's sums that cartridges use: HL times DE, and the remainder of DE by HL
	ds 3193h-$,0FFh
	push bc
	ld b,h
	ld c,l
	ld hl,0
	ld a,16
ml1:	add hl,hl
	sla c
	rl b
	jr nc,ml2
	add hl,de
ml2:	dec a
	jr nz,ml1
	pop bc
	ret
	ds 323Ah-$,0FFh
	ld a,h
	or l
	ret z
	push bc
	ld a,d
	push af			; (the remainder has the sign of what's divided)
	call negde
	ex de,hl
	ld a,d
	call negde
	ld b,h
	ld c,l
	ld hl,0
	ld a,16
rm1:	sla c
	rl b
	adc hl,hl
	or a
	sbc hl,de
	jr nc,rm2
	add hl,de
rm2:	dec a
	jr nz,rm1
	pop af
	pop bc
	ex de,hl
	call negde
	ex de,hl
	ret
; DE without the sign that A's top bit is
negde:	rlca
	ret nc
	xor a
	sub e
	ld e,a
	sbc a,a
	sub d
	ld d,a
	ret
	include "play.asm"
	ds 8000h-$,0FFh
