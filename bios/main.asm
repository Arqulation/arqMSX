; arqMSX's open BIOS: an MSX's main ROM.
; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Written from ASCII's MSX Technical Data Book and MSX2 Technical Handbook, whose names it keeps.
	include "work.asm"
	include "baswork.asm"
INSUB	equ 0
PARTS	equ 1-MSX2		; (an MSX1's is made of parts, between the places in inner.asm)
INRAM	equ 0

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
	db 11h,11h,MSX2,0,0	; the letters, date and keyboard are the international ones; an MSX
	jp callf		; 0030
	db 0,0,0,0,0
	jp keyint		; 0038
	jp qinitio		; 003B (what starts with q: quiet, below)
	jp inifnk
	jp qdisscr
	jp qenascr
	if MSX2
	jp qwrtvdp
	else
	jp wrtvdp
	endif
	if MSX2
	jp rdvrm14
	else
	jp rdvrm
	endif
	if MSX2
	jp wrtvrm14
	else
	jp wrtvrm
	endif
	if MSX2
	jp qsetrd
	else
	jp setrd
	endif
	jp qsetwrt
	if MSX2
	jp fil14
	else
	jp filvrm
	endif
	if MSX2
	jp qldirmv
	jp qldirvm
	else
	jp ldirmv
	jp ldirvm
	endif
	jp chgmodk
	jp chgclr
	db 1			; (a cartridge that plays the first bytes of memory as music has its tempo here: not 0)
	jp nmi			; 0066
	jp clrspr
	jp initxtk
	jp init32k
	jp inigrpk
	jp inimltk
	jp settxt
	jp sett32
	jp setgrp
	jp setmlt
	jp calpat
	jp calatr
	jp gspsiz
	jp qgrpprt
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
	jp qiscntc
	jp iscntc
	jp beep			; 00C0
	jp clsk
	jp posit
	jp fnksb
	jp erafnk
	jp dspfnk
	jp totext
	jp gtstck
	jp gttrig
	if MSX2
	jp gtpad2
	else
	jp gtpad
	endif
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
	if MSX2
	jp rightc2
	else
	jp rightc
	endif
	if MSX2
	jp qleftc
	else
	jp leftcj
	endif
	if MSX2
	jp upc2
	else
	jp upc
	endif
	jp qtupc
	jp qdownc
	if MSX2
	jp tdownc2
	else
	jp tdownc
	endif
	if MSX2
	jp scalxy2
	else
	jp scalxy
	endif
	if MSX2
	jp mapxyc2
	else
	jp mapxyc
	endif
	jp qfetchc
	jp storec
	if MSX2
	jp setatr2
	else
	jp setatr
	endif
	if MSX2
	jp readc2
	else
	jp readc
	endif
	if MSX2
	jp setc2
	else
	jp setc
	endif
	if MSX2
	jp nsetcx2
	else
	jp nsetcx
	endif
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
	jp qphydio
	jp HFORM
	jp isflio
	jp outdlp
	jp getvcp
	if MSX2
	jp getvc2
	else
	jp getv2
	endif
	jp kilbuf
	jp calbas
	if MSX2
	jp subrom		; 015C
	jp extrom
	ret			; 0162
	nop
	nop
	jp chknew
	jp blankfrom
	jp bigfil
	jp nsetrd
	jp nstwrt
	jp nrdvrm
	jp nwrvrm
	endif
	if MSX2
	ds 17Ah-$,0C9h
	jp rdres		; an MSX2+'s
	jp wrres
	pop hl			; 0180: a turbo R's processor and sampled sound. A program that calls these on an MSX2 without asking
	ret			; first is taken out of what it was doing, and a game runs only for that
	nop
	pop hl
	ret
	nop
	pop hl
	ret
	nop
	pop hl
	ret
	nop
	endif
	ds 1B0h-$,0C9h
	jp bascall		; (for our sub-ROM)
	jp basgo		; (for our disk's ROM)

	if PARTS
	include "inner.asm"
	endif
	low
	include "slots.asm"
	low
	include "slotsub.asm"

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
	jp nz,synerr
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
	ret c
	ret z
	cp 9			; (a tab and a line feed are as good as a space)
	jr z,chrgtr
	cp 10
	jr z,chrgtr
	or a
	ret
	low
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
	jp outd0

; --- The interrupt

nmi:
	call HNMI
	retn
	low

keyint:	push af
	in a,(SLTSEL)
	and 30h
	jp z,kin
	pop af
keyint1:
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
keyhk:	call HKEYI
keyhkd:
	in a,(VDPREG)
	or a
	jp p,kiend
	call HTIMI		; (nothing more on the stack: some hooks leave by themselves, and one reads where the JP P goes)
	ei
	ld (STATFL),a
	ld hl,(INTCNT)		; (it always counts: programs wait by it)
	dec hl
	ld a,h
	or l
	call z,interval
	ld (INTCNT),hl
	ld hl,(JIFFY)
	inc hl
	ld (JIFFY),hl
	call collided
	call music
	ld b,13+3*MSX2		; (this, and the two like it below: as long as a real one's interrupt, which some games keep time by)
ki6:	djnz ki6
	ld hl,SCNCNT
	dec (hl)
	jp nz,kiend
	ld (hl),3-MSX2		; (at 50 Hz it's every frame)
	call is50
	jr nc,ki5
	ld (hl),1
ki5:
	call keyscan
	jp kiend
	low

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
	call triggers
	ld b,80
ks0:	djnz ks0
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
	ld hl,REPCNT
	ld (hl),13+7*MSX2
	call is50
	jr nc,ks5
	ld (hl),39-7*MSX2
; Nothing changed: what's held comes again, when the one before has been taken
ks5:	call bufempty		; (it waits for as long as there's a key nobody has read)
	ret nz
	ld hl,REPCNT
	dec (hl)
	ret nz
	ld (hl),1
	call is50
	jr nc,ks9
	ld (hl),3-MSX2
ks9:	ld b,25
ks10:	djnz ks10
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
	part

; Key A goes down: its row by 8, and its bit
; A cartridge calls this for nothing that lasts
	if PARTS=0
	org 44Eh
	ret
	endif
	part
; Carry for a machine with 50 frames a second
is50:	ld a,(ROMID)
	rlca
	ret
	low
keydown:
	ld c,a			; (one that takes the hook has the key from here)
	call HKEYC		; (which may have another key, or none, in A)
	cp 90
	ret nc
	ld e,a
	ld d,0
	ld a,(NEWKEY+6)
	ld c,a			; Shift, Ctrl, Graph, Caps and Code, 0 for down
	ld a,e
	cp 52
	jp z,kd1		; (Code)
	cp 48
	jr nc,kdspec
	jp kd1
	if PARTS
	low
	else
	chunk 0
	endif
kd1:	ld a,i
	push af
	in a,(0A8h)
	ld b,a
	and 0CFh
	di			; (a program's own routine for lines can be in page 2)
	out (0A8h),a
	jp xkey
	endchunk
	low
xkeyed:	ld a,b
	out (0A8h),a
	pop bc			; (they're on again if they were, and the carry stays)
	bit 2,c
	jr z,kd2
	ei
kd2:	ret nc
	ld a,e
	call keyput
	ld a,d
	or a
	ret z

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
	low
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
	low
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
	jp c,kd4		; Shift, Ctrl and Graph
	cp 58
	jr c,kdfunc
	cp 60
	jr z,kdstop
	cp 65
	jp nz,kd4
	bit 0,c
	jp nz,kd4
	ld a,12			; Shift with Home clears the screen
	jr keyput
	if PARTS
	low
	else
	chunk 4000h
	endif
kd4:	ld a,e
	cp 65
	jr z,kd4b
	cp 72
	call c,kdshift		; (which may leave another key in A, or drop the address it's to return to)
kd4b:	sub 58
	ret c
	ld hl,keyspecial
	ld e,a
	ld d,0
	add hl,de
	ld a,(hl)
	jp keyput
kdshift: ld c,a
	jp HKYEA
	if PARTS
	else
	endchunk
	endif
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
	cp 3
	ld hl,TRSTOP
	jp z,happened
	ret
	low
kdfunc:
	sub 53
	bit 0,c
	jr nz,kd6
	add a,5
kd6:	call keyevent
	ret c
	add a,a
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
	low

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
	low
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
	low

; Stop first and then Ctrl: a program may look at A, which has Stop's bit when nothing's down
breakx:
	in a,(PORTC)
	and 0F0h
	or 7
	out (PORTC),a
	in a,(KEYCOL)
	and 10h			; Stop is bit 4 of row 7
	ret nz
	in a,(PORTC)
	and 0F0h
	or 6
	out (PORTC),a
	in a,(KEYCOL)
	and 2			; and Ctrl bit 1 of row 6
	ret nz
	scf
	ret
	low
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
	ld l,7			; (as long as a real one takes: programs count how often they've asked)
ce1:	dec l
	jr nz,ce1
	call fnkshift
	call bufempty
	pop hl
	ld a,0			; (some look at A, and not at Z)
	ret z
	dec a
	ret
	low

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
	call fnkshift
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

	low
	include "video.asm"

; --- Text on the screen

chput:
	push hl
	push de
	push bc
	push af
	call HCHPU
	jp cutext
	nop
	nop
	pop af			; (5 behind the hook's return: one that wants letters in screen 2 as well goes on here)
	push af
	ld b,a
cu0:	push bc
	ld a,(CSRSW)
	or a
	call nz,eracsr
	pop bc
	ld a,b
	call putcsr
	nop
	nop
cu1:	pop af			; (17h behind the hook's return: a cartridge that prints by itself goes on here)
	pop bc
	pop de
	pop hl
	ret
	if PARTS
	low
	else
	chunk 4000h
	endif
cutext:	ld b,a
	ld a,(SCRMOD)
	cp 2
	jp nc,cu1
	jp cu0
	if PARTS
	else
	endchunk
	endif
	low
putcsr:	call putch
	call notecol
	ld a,(CSRSW)
	or a
	ret z
	jp dspcsr
	part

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
	low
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
	if MSX2
	ld a,(LINLEN)
	cp 41
	jp nc,wideadr
	endif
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
	low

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
	low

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
	part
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

posit:	jp setcur
	low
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
	low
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
	low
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
	low
lf1:	ld l,1
	jr delline
rubout:
	ld hl,(CSRY)
	call goleft
	ld hl,(CSRY)
	call textadr
	ld a,' '
	jp wrtvrm

; (ESC M and L put the cursor at the line's start too)
escm:	ld a,1
	ld (CSRX),a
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
	ld e,l
	dec e
	call copyline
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
	part
escl:	ld a,1
	ld (CSRX),a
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
	ld e,l
	inc e
	call copyline
	pop bc
	djnz il1
	pop hl
	jr blank
	low
; Line L's characters go to line E too, 40 at a time: LINWRK has no room for more, BOTTOM comes behind it
copyline:
	push hl
	ld h,1
	ld d,h
	ld a,(LINLEN)
co1:	push af
	cp 41
	jr c,co2
	ld a,40
co2:	ld c,a
	ld b,0
	push hl
	push de
	push bc
	call textadr
	ld de,LINWRK
	call ldirmv
	pop bc
	pop hl
	push hl
	call textadr
	ex de,hl
	ld hl,LINWRK
	call ldirvm
	pop de
	pop hl
	ld a,h
	add a,40
	ld h,a
	ld d,a
	pop af
	sub 40
	jr c,co3
	jr nz,co1
co3:	pop hl
	ret
	low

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
	low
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
	low
esline:	ld a,4
	ld (ESCCNT),a
	call lines
	call clamp
	ld (CSRY),a
	ret
escol:	xor a
	ld (ESCCNT),a
	ld a,(LINLEN)
	call clamp
	ld (CSRX),a
	ret
	part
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
	dw escl
	db "M"
	dw escm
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
	part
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
	low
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
	low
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
	low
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
	part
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
	low

totext:
	call HTOTE
	ld a,(SCRMOD)
	cp 2
	ret c
	ld a,(OLDSCR)
	if MSX2
	call chgmod
	jp iniplt		; (with the standard colours)
	else
	jp chgmod
	endif

; --- The function keys

; The end of an interrupt. Cartridges with a hook of their own jump here when they've done all there was
; to do, so it has to be where they know it to be, with IX on top of the stack
	if PARTS=0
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
	endif
	low


inifnk:
	ld a,i
	push af
	di
	in a,(SLTSEL)
	push af
	and 0CFh		; (the third part, where RAM is)
	out (SLTSEL),a
	call xinifnk
	pop af
	out (SLTSEL),a
	pop af
	ret po
	ei
	ret
	if PARTS
	low
	else
	chunk 4000h
	endif
; Which function keys go with Shift as it is now: 1 for F1 to F5, and 0 with Z for F6 to F10
shiftup: ld a,(NEWKEY+6)
	and 1
	ret
; Who waits for a key or asks for one gets the others on the screen when Shift has changed
fnkshift:
	ld a,(CNSDFG)
	or a
	ret z
	ld a,(SCRMOD)
	cp 2
	ret nc
	call shiftup
	push hl
	ld hl,FNKSWI
	cp (hl)
	pop hl
	ret z
	push hl
	push de
	push bc
	call dspfnk
	pop bc
	pop de
	pop hl
	ret
	if PARTS
	else
	endchunk
	endif
	low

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
df1:	ld a,(CRTCNT)
	ld l,a
	ld h,1
	push hl
	call blankfrom
	call shiftup
	ld (FNKSWI),a
	ld hl,FNKSTR
	jr nz,df3
	ld hl,FNKSTR+80
df3:	ld a,(LINLEN)
	inc a
	ld c,-1
df4:	inc c
	sub 5
	jr nc,df4
	ld a,c			; a fifth of the line each, less a space
	cp 2
	pop de
	ret c
	ld b,5
df5:	push bc
	push hl
	push de
	ld de,LINWRK
	ld b,c
	ld c,0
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
	inc c
	djnz df6
df8:	pop hl			; (where on the screen)
	push hl
	call textadr
	ex de,hl
	ld hl,LINWRK
	ld b,0
	ld a,c
	or a
	call nz,ldirvm
	pop de
	pop hl
	ld bc,16
	add hl,bc
	pop bc
	ld a,d
	add a,c
	ld d,a
	djnz df5
	ret
	low
erafnk:
	call HERAF
	xor a
	ld (CNSDFG),a
	ld a,(SCRMOD)
	cp 2
	ret nc
	push hl
	call erf1
	pop hl
	ret
erf1:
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
	part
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
	part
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
	part
instop:
	call toline
	ld a,13
	call chput
	ld a,10
	call chput
	xor a
	ld (TTYPOS),a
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
ie3:	call rdvrm		; one below 20h is two characters: 1, and its own and 40h. There's no 0
	inc hl
	or a
	jr z,ie3c
	cp 20h
	jr nc,ie3a
	add a,40h
	push af
	ld a,1
	call ie3p
	pop af
ie3a:	call ie3p
ie3c:	ld a,e
	cp (BUF+254) and 0FFh	; (what's behind 254 characters is lost)
	jr z,ie3b
	djnz ie3
ie3b:	pop hl
	jr z,ie4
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
	xor a
	ld (TTYPOS),a
	ret
	part
ie3p:	ld (de),a
	ld a,e
	cp (BUF+254) and 0FFh
	ret z
	inc de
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
	part
tl2:	ld (CSRY),hl
	ret
; What's under the cursor and after it in the line moves on by one, or back by one
; The key click's bit off
	if PARTS=0
	hole 0F74h
	ld a,0Eh
	out (PPICTL),a
	ret
	endif
	part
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
	part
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
	low

; --- The sound chip

gicini:
	push hl			; (all of them stay as they were: a cartridge goes on with them)
	push de
	push bc
	push af
	call gi0
	pop af
	pop bc
	pop de
	pop hl
	ret
gi0:	ld e,0B8h		; the voices are quiet: their notes and the envelope stay
	ld a,7
gi1:	out (PSGADR),a
	push af
	ld a,e
	out (PSGWR),a
	pop af
	ld e,0
	inc a
	cp 11
	jr nz,gi1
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
	ld hl,(QUEUES)		; three voices' queues of 128 bytes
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
	if MSX2
	ei
	endif
	ret
	low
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
	low
; What a voice starts with, as VCBA has it: octave 4, notes of a quarter, 120 of those a minute, volume 8
voice0:	db 0,0,0,0,0,0,0,0,0,0,0,0,0,0,0,4,4,120,88h,255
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
	low

; Once a frame: the voices of PLAY that play. Their queues hold, for each note, two bytes with
; how long it lasts, high one first, and in the top three bits how many bytes follow. Of those one with its top bit set is the
; volume, or 10h and the envelope's shape, and has the envelope's period behind it when bit 6 is set, high byte first; one
; without is the high byte of the tone's period, which has the low one next. 0FFh is the piece's end. Games fill them too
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
	if PARTS=0
	org 10B9h
	ret
	endif
	low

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
	ld b,a
	and 1Fh
	ld h,a
	call takeq
	ld l,a
	call mv1
	ld a,b
	rlca
	rlca
	rlca
	and 7
	ret z
	ld b,a
mv4:	call takeq
	ld e,a
	add a,a
	jr c,mv5
	ld a,c
	add a,a
	inc a
	call wrtpsg
	call takeq
	ld e,a
	ld a,c
	add a,a
	call wrtpsg
	dec b
	jr mv7
mv5:	push de
	jp p,mv6		; (bit 6, which the ADD put on top)
	call takeq
	ld e,a
	ld a,12
	call wrtpsg
	call takeq
	ld e,a
	ld a,11
	call wrtpsg
	dec b
	dec b
mv6:	pop de
	ld a,e
	and 1Fh
	ld e,a
	call mv3
	bit 4,e
	ld a,13
	call nz,wrtpsg
mv7:	dec b
	ret z
	jp p,mv4
	ret
mv3:	ld a,c
	add a,8
	jp wrtpsg
	low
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
	low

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
	ld e,a
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld d,0
	add hl,de
	ld a,e
	ld e,(hl)
	pop hl
	ld (hl),a
	or 1
	ld a,e
tq1:	pop bc
	pop de
	pop hl
	ret
	part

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
	low

; Queue A's six bytes: where the last one went, and where the last was taken from, one put back, the size less one, and where it is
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
	low
; E to queue A: Z when it's full
putq:
	push bc
	call queue
	ld a,(hl)		; the last that was put there
	inc hl
	ld c,(hl)		; the last that was taken
	inc hl
	inc hl
	inc a
	and (hl)
	cp c
	jr z,pq1
	ld c,a
	dec hl
	dec hl
	dec hl
	ld (hl),a
	inc hl
	inc hl
	inc hl
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld b,0
	add hl,bc
	ld (hl),e
	or 1
pq1:	pop bc
	ret
	low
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
	low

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
	low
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
	low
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
	low
keytrig:
	ld a,8
	call snsmat
	and 1
	jr gt3
; Paddle A: 1, 3 to 11 are the lines of port 1, and 2 to 12 port 2's. A pulse at the port's pin 8 starts one of the
; paddle's, as long as it's turned
	if MSX2
gtpdl:	push ix
	ld ix,1B1h
	jp subrom
	endif
	low
	include "pace.asm"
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
	low
	if PARTS
	chunk 4000h
	endif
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
	part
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
	part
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
	low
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
	part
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
	part

tapion:
	di
	ld a,8
	out (PPICTL),a
	ld a,14
	out (PSGADR),a
	in a,(PSGRD)
	and 80h
	ld e,a
; A header is 1,024 halves that are all about as long. (A real one doesn't wait for the motor first)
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
	part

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
	part
ti2:	inc a
	jr nz,ti3
	call breakx
	ret c
	jr ti1
ti3:	call half
	inc c			; (that was silence)
	jr z,ti1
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
	part
ti5:	call half
	or a
ti6:	rr l
	dec d
	jr nz,ti4
	ld a,l
	or a
	ret
	part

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
	part
tapout:
	push af
	call zero
	pop af
	ld b,8
tt1:	rrca
	push af
	call abit
	pop af
	djnz tt1
	call one
	call one
	jp breakx
	part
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
	part
abit:	jr nc,zero		; (the carry: none of this changes BC)
one:	ld hl,(ONES)
	nop
	nop
	call wave1
onewave:
	ld hl,(ONES)
	ld a,(ix+0)
	jr wave1
zero:
	ld hl,(ZEROS)
; Low for L and high for H, in turns of 16 clocks. L is the lower of the two for what's done between waves, which is all
; in the low half: this, and what's before it, fills that up
wave1:	ld a,(ix+0)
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
	if PARTS=0
	org 1477h
	jp gv1
	endif
	low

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
	low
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
	low
mapxyc:
	push de
	push bc
	ld a,(SCRMOD)
	cp 3
	jp z,mapmlt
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
	if PARTS=0
	org 1504h
	jp queue
	endif
	low

	low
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
	low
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
	low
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
	and 0Fh			; (first, so a colour that both are clears the point)
	cp e
	jr z,sc2
	pop af
	push af
	and 0F0h
	cp d
	jr z,sc1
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
	low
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
	low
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
	part
; All eight points of the byte at HL
allset:	push hl
	call coloradr
	ld a,(ATRBYT)
	and 0Fh			; (nothing's left of the other colour)
	call wrtvrm
	pop hl
	xor a
	jp wrtvrm
	chunk 0
nsetcx:
	ex de,hl
	call fetchc
	push af
	push hl
	ld a,(SCRMOD)
	cp 3
	jr nz,nx3		; there a byte has up to eight at once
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
	part
nx2:	pop hl			; and back to where it was
	pop af
	jp storec
nx3:	ld a,d
	or e
	jr z,nx2
	call fetchc
	ld b,0
	rlca
	jr nc,nx4
nx9:	ld a,e			; whole bytes, as long as there are eight more
	sub 8
	ld c,a
	ld a,d
	sbc a,0
	jr c,nx10
	ld d,a
	ld e,c
	call allset
	ld a,8
	add a,l
	ld l,a
	jr nc,nx9
	inc h
	jr nx9
	part
nx10:	ld (CLOC),hl
	ld a,d
	or e
	jr z,nx2
	ld b,0
nx4:	ld a,(CMASK)
	ld c,a
nx5:	ld a,b
	or c
	ld b,a
	dec de
	ld a,d
	or e
	jr z,nx7
	srl c
	jr nc,nx5
nx7:	ld a,b
nx6:	ld (CMASK),a
	call setc
nx8:	ld a,80h
	call columns8
	call storec
	jr nx3
	low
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
	low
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
	low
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
	low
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
	low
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
	part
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
	part
; HL points to the right or left that aren't the border's colour, which are painted
scanr:
	ld hl,0
	ret
scanl:
	ld hl,0
	ret

; A character at GRPACX and GRPACY, on a graphic screen
	if PARTS
	chunk 4000h
	endif
	include "multi.asm"
	part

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
	call gxroom
	ld hl,PATWRK
	ld b,8
gx2:	push bc
	push hl
	ld b,c
	ld c,(hl)
	call fetchc
	push hl
	push af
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
	if PARTS
	chunk 4000h
	endif

; DE how wide and high a letter is, on the screen's 256 by 192
letter:
	ld de,8
	ld a,(SCRMOD)
	cp 3
	ret nz
	ld de,32
	ret

; --- Power on

stkehook:
	ld a,(HSTKE)
	cp 0C9h
	ret z
	ld hl,(HIMEM)		; (one that stays there puts its stack at HL)
	ld bc,-2E0h
	add hl,bc
	jp HSTKE
	if MSX2
	chunk 4000h
	else
	part
	endif
; It comes back just after a frame's end: a loader may need all of the next to put its own interrupts in order, and a
; tape's end is at the same moment of a frame each time where nothing about it is mechanical
tapiof:
	push af
	ld a,9
	out (PPICTL),a
	pop af
	ei			; an interrupt that waits comes now, as loaders expect
	ret
; A program's in from the tape: the variables begin a byte further on than after one from a disk
cloaded: ld a,(FRFLAG)
	or a
	jp z,ready
	push af
	call links
	inc hl
	jp endat
	if MSX2
	ds tapiof+25-$		; (the turbo R has other things here)
	endif
tapioe:
; Programs call the BIOS a byte or two beside an entry, and so run the end of the one before's address as code; on a real
; MSX that's harmless. These are at addresses where it is so here too
	if MSX2
	quiet 4000h
qdownc:	jp downc2
	quiet 4000h
qtupc:	jp tupc2
	quiet 4000h
qsetrd:	jp setrd14
	quiet 4000h
qsetwrt: jp setwrt14
	quiet 4000h
qwrtvdp: jp wrtvdp
	quiet 4000h
qldirmv: jp ldirmv
	quiet 4000h
qldirvm: jp ldirvm
	else
	quiet 4000h
qdownc:	jp downc
	quiet 4000h
qtupc:	jp tupc
	quiet 4000h
qsetwrt: jp setwrt
	endif
	quiet 4000h
qinitio: jp initio
	quiet 4000h
qiscntc: jp iscntc
	quiet 4000h
qfetchc: jp fetchc
	quiet 4000h
qphydio: jp HPHYD
	quiet 4000h
	if MSX2
qgrpprt: jp grpprt2
	quiet 4000h
qleftc:	jp leftc2
	else
qgrpprt: jp grpjmp
	endif
	quiet 4000h
qdisscr: jp disscr
	quiet 4000h
qenascr: jp enascr
	if MSX2
	endchunk
	else
	low
	endif
initio:
	ld a,0Eh
	out (PPICTL),a
	call HINIP
	ld a,11
	out (PSGADR),a
	out (PSGWR),a
	jp gicini

; From the start once more, for programs: a mark at FD99h stays, by which a cartridge knows that it's the second time
warm:	ld a,(0FD99h)
	jr cold1
cold:	xor a
cold1:	di
	ex af,af'
	if MSX2
	xor a
	out (SLTSEL),a
	jp xcold		; (with nothing chosen yet the third part's at 8000h)
	else
	include "bcold.asm"
	endif
coldram:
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
	part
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
; USR's ten addresses: a disk's start can set them
	ld hl,USRTAB
	ld b,10
usr1:	ld (hl),fcerr and 0FFh
	inc hl
	ld (hl),fcerr/256
	inc hl
	djnz usr1
; The chips, and the screen
	ld a,(EXPTBL)
	ld (CGPNT),a
	ld hl,font
	ld (CGPNT+1),hl
	if MSX2
cold2c:	call cold2
	endif
	xor a
	out (PSGADR),a
	ld a,55h
	out (PSGWR),a
	ld a,15
	out (PSGADR),a
	ld a,8Fh
	out (PSGWR),a
	call initio
	call inifnk
	in a,(VDPREG)
	call init32a
	call shown1		; cartridges are started on screen 1, and some use what's left of it
	call basmem
	ld sp,0F098h
	ei
	halt			; a whole frame without the sprites from before: cartridges look at the video chip's status
	halt			; to tell an MSX2
	call is50		; and they start as far into one as on most real MSXs of the kind: some only work when their first
	if MSX2			; interrupt doesn't come right before another, or at a bad moment
	ld bc,2008
	jr c,lateas
	ld bc,1620
	else
	ld bc,1429
	jr c,lateas
	ld bc,842
	endif
lateas:	dec bc
	ld a,b
	or c
	jr nz,lateas
; Every cartridge's own start
	call firstslot
sl1:	ld h,40h
	call cartridge
	ld h,80h
	call cartridge
	call nextslot
	jr nz,sl1
; Some only set this hook, to be called when all the others have started
	call stkehook
	ei
	ld a,0C9h		; (a disk's start can set it once more: see basic)
	ld (HSTKE),a
	ld hl,(HIMEM)		; BASIC's memory: what programs take from there is where they put their stack
	ld bc,-218h		; (its buffers for two files)
	add hl,bc
	ld (MEMSIZ),hl
	ld bc,-200		; (and letters)
	add hl,bc
	ld (STKTOP),hl
	ld hl,(BOTTOM)
	inc hl
	ld (TXTTAB),hl
	inc hl
	inc hl
	ld (VARTAB),hl
	ld (ARYTAB),hl
	ld (STREND),hl
	call HRUNC		; a drive's ROM starts its disk where BASIC would begin with something
	ld hl,(VARTAB)		; (a cartridge with more of its program in RAM says here where that ends)
	ld (ROMVARS),hl
	ei
	jp basgo
	part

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
	part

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
	part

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
	ld b,0			; which of these it has: for CALL, and for BASIC as it starts
	ld a,d
	or e
	jr z,cart1
	set 7,b
cart1:	pop de
	ld a,d
	or e
	jr z,cart2
	set 6,b
cart2:	pop de
	ld a,d
	or e
	jr z,cart3
	set 5,b
cart3:	ld a,c
	and 3
	rlca
	rlca
	rlca
	rlca
	ld e,a
	ld a,c
	and 0Ch
	or e
	ld e,a
	ld a,h
	rlca
	rlca
	and 3
	or e
	ld e,a
	ld d,0
	ld hl,SLTATR
	add hl,de
	ld (hl),b
	ld (0F098h),hl		; (above the stack: a cartridge finds its own mark by it, and changes it)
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
	in a,(VDPREG)		; (no interrupt is left waiting: some turn them on with nothing there to take one)
	if MSX2=0
	ex de,hl		; (as a real one has them: there are cartridges that run into their own data at first)
	ld a,d
	and 0C0h
	ld h,a
	ld l,4
	ld b,0
	ld a,c
	endif
	call calslt
ct9:	pop bc
	ei
	ret
	part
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

	if MSX2
	chunk 0
turbroom: ds 113			; (a turbo R has some of its own here too)
turbrend:
	endif
; What F380 starts as
	if MSX2=0
	chunk 0
	endif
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
	if MSX2
	dw 0,0,0800h,0,0
	else
	dw 0,0,0800h,0,0
	endif
	dw 1800h,2000h,0,1B00h,3800h
	dw 1800h,2000h,0,1B00h,3800h
	dw 0800h,0,0,1B00h,3800h
	db 1,1,1,0
	if MSX2
	db 0,60h,0,0,0,0,0,0,0,0FFh
	else
	db 0,0E0h,0,0,0,0,0,0,0,0FFh
	endif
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

	hole 1BBFh		; (where MSXs have it: some programs don't ask)
font:
	include "font.asm"
	if PARTS
	include "inner2.asm"
	endif

	if MSX2
	include "main2.asm"
	endif

	chunk 4000h
; The Math-Pack's routines are in page 1, and a program that calls one may have its own memory there: those are called here,
; with the routine's address behind the call. The ROM comes in, and what was there goes back. All registers go both ways
inpage1:
	push hl			; room for two addresses
	push hl
	push hl
	push de
	push af
	push bc
	ld hl,12
	add hl,sp
	ld e,(hl)
	inc hl
	ld d,(hl)
	ex de,hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ex de,hl
	in a,(SLTSEL)
	ld (hl),a		; the slots now, and whether interrupts are on,
	ld a,i
	push af
	pop bc
	dec hl
	ld (hl),c
	dec hl
	ld (hl),high ip2	; for this, where the routine goes back to
	dec hl
	ld (hl),low ip2
	dec hl
	ld (hl),d		; and the routine
	dec hl
	ld (hl),e
	ld a,(EXPTBL)
	ld h,40h
	call enaslt
	pop bc
	pop af
	pop de
	pop hl
	ret
	chunk 4000h
ip2:	ex (sp),hl
	push af
	ld a,h
	out (SLTSEL),a
	bit 2,l
	jr z,ip3
	ei
ip3:	pop af
	pop hl
	ret
	chunk 4000h
gfoutb: call inpage1
	dw foutb
gfouto: call inpage1
	dw fouto
	include "bmathtab.asm"
	if PARTS
	low
	else
	chunk 2680h
	endif
; What's in the RST 18h
outd0:	push af
	call HOUTD
	call isflio
	jr nz,outd2
	ld a,(0F416h)
	or a
	jr nz,outd1
	pop af
	jp chput
notecol: push af
	ld a,(CSRX)
	dec a
	ld (TTYPOS),a
	pop af
	ret
outd1:	pop af
	jp outdlp
outd2:	pop af
	jp fileout
	include "bcalls.asm"
	include "bplaces.asm"
	include "play.asm"
	include "bmath.asm"
	include "bnumber.asm"
	include "bcore.asm"
	include "bskip.asm"
	chunk
	include "bflow.asm"
	include "bexpr.asm"
	include "bvars.asm"
	include "bprint.asm"
	if MSX2=0
	include "brenum.asm"
	endif
	include "bscreen.asm"
	include "bstub.asm"
	include "bthird.asm"
	include "bcall.asm"
	if MSX2
	include "bset.asm"
	endif
	include "bfiles.asm"
	include "bdevice.asm"
	include "bload.asm"
	if PARTS		; (there are programs that copy the BIOS to RAM, up to here)
	low
	else
	chunk 2680h
	endif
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
	part
kr3:	pop de
	ret
	part

	if MSX2=0
	low
	include "pads.asm"
	endif
	low

; The five triggers to TRGFLG, a bit each and 0 for pressed: space, then port 1's two in bits 4 and 5, and port 2's in 6 and
; 7. The three between are 0. Some programs look there. (With no EI, as the interrupt's in it)
triggers:
	xor a
	call joybits
	and 30h
	ld b,a
	ld a,40h		; (port 2 last: it stays the one that's chosen)
	call joybits
	rlca
	rlca
	and 0C0h
	or b
	ld b,a
	ld a,(NEWKEY+8)
	and 1
	or b
	ld hl,TRGFLG		; what's gone down since: for ON STRIG
	ld c,(hl)
	ld (hl),a
	cpl
	and c
	ret z
	ld c,a
	ld hl,TRSTRIG
	rrca
	call c,happened
	bit 4,c			; STRIG(1) and (2) are the ports' first triggers, (3) and (4) their second ones
	call tg1
	bit 6,c
	call tg1
	bit 5,c
	call tg1
	bit 7,c
tg1:	inc hl
	inc hl
	inc hl
	ret z
	jr happened
interval:
	ld hl,TRINT
	call happened
	ld hl,(INTVAL)
	ret
collided:
	ld a,(STATFL)
	and 20h
	ret z
	ld hl,TRSPR
	jr happened
; Function key A: carry when there's an ON KEY for it
keyevent:
	push af
	ld hl,TRPTBL
	ld e,a
	ld d,0
	add hl,de
	add hl,de
	add hl,de
	ld a,(hl)
	rra
	jr nc,kv1
	call happened
	pop af
	scf
	ret
kv1:	pop af
	or a
	ret
; An event for ON: HL is its place in TRPTBL
happened:
	ld a,(hl)
	and 5
	dec a
	ret nz
	ld a,(hl)
	or 4
	ld (hl),a
	and 2
	ret nz
	ld a,(ONGSBF)
	inc a
	ld (ONGSBF),a
	ret
joybits:
	ld c,a
	ld a,15
	out (PSGADR),a
	in a,(PSGRD)
	and 80h
	or 0Fh
	or c
	out (PSGWR),a
	ld a,14
	out (PSGADR),a
	in a,(PSGRD)
	ret

; What key E types, with C as above: E, and D if that isn't 0, with carry, or nothing. BASIC's program is away meanwhile, and so may
; the stack be: B says what was there
	hole 8000h
xkey:	ld a,(2Ch)
	and 0F0h
	ld d,a			; 0 in Japan
	ld a,e
	cp 52
	jp z,xkcode
	ld hl,keytabs
	bit 1,c			; (Ctrl leaves the others out)
	jr z,xk2
	ld hl,keytabs+96
	bit 2,c
	jr z,xk2
	ld a,d
	or a
	ld a,c
	jr nz,xk1
	ld a,(KANAST)		; (in Japan it stays on)
	cpl
xk1:	ld hl,keytabs+192
	and 10h
	jr z,xk2
	ld hl,keytabs
xk2:	ld a,e
	bit 0,c
	jr nz,xk3
	add a,48
xk3:	add a,l
	ld l,a
	jr nc,xk4
	inc h
xk4:	ld e,(hl)
	ld a,e
	or a
	jr z,xknone
	cp 5
	jr nc,xk5
	ld (KANAST),a		; an accent, for the next one
	jp xknone
xk5:	bit 1,c
	jr z,xkctrl
	bit 2,c
	jr nz,xk6
	sub 40h
	cp 20h
	jr nc,xkdone
	ld d,e
	ld e,1
	scf
	jp xkeyed
xkctrl:	cp 40h
	jr c,xk5a
	and 1Fh
	ld e,a
	jp xkdone
xk5a:	ld a,d
	or a
	jr z,xkdone		; (in Japan)
xknone:	and a
	jp xkeyed
xkdone:	ld d,0
	scf
	jp xkeyed
xk6:	ld a,(CAPST)
	or a
	jr z,xk9
	ld a,e
	cp 'a'
	jr c,xk7
	cp 'z'+1
	jr nc,xk7
	sub 20h
	ld e,a
	jr xk9
xk7:	ld a,d
	or a
	ld a,e
	jr nz,xk8
	cp 'A'			; In Japan Shift gives the small ones then, and the kana are the square ones
	jr c,xkdone
	cp 'Z'+1
	jr c,xkadd
	cp 86h
	jr c,xkdone
	cp 0A0h
	jr nc,xk7a
	cp 90h
	jr z,xkdone
xkadd:	add a,20h
	ld e,a
	jp xkdone
xk7a:	cp 0E0h
	jr c,xkdone
	sub 20h
	ld e,a
	jp xkdone
xk8:	cp 80h
	jr c,xk9
	ld hl,bigs
xk8a:	ld a,(hl)
	or a
	jr z,xk9
	inc hl
	cp e
	jr z,xk8b
	inc hl
	jr xk8a
xk8b:	ld e,(hl)
xk9:	ld a,d
	or a
	jr z,xkdone
	ld a,(KANAST)
	or a
	jr z,xkdone
	ld c,a
	xor a
	ld (KANAST),a
	ld hl,accents
xk10:	ld a,(hl)
	or a
	jr z,xkdone
	cp e
	jr z,xk11
	ld a,l
	add a,5
	ld l,a
	jr nc,xk10
	inc h
	jr xk10
xk11:	inc hl
	dec c
	jr nz,xk11
	ld a,(hl)
	or a
	jr z,xkdone
	ld e,a
	jp xkdone
; Code turns the kana on and off in Japan, and their light
xkcode:	ld a,d
	or a
	jp nz,xknone
	ld a,(KANAST)
	cpl
	ld (KANAST),a
	ld a,15
	out (PSGADR),a
	in a,(PSGRD)
	xor 80h
	out (PSGWR),a
	jp xknone
; The capitals of Code's letters, or those without their accent where there are none
bigs:	db 84h,8Eh,86h,8Fh,87h,80h,81h,9Ah,82h,90h,91h,92h,94h,99h,0A4h,0A5h,0B1h,0B0h,0B3h,0B2h,0B5h,0B4h,0B7h,0B6h,0B9h,0B8h
	db 83h,'A',85h,'A',0A0h,'A',88h,'E',89h,'E',8Ah,'E',8Bh,'I',8Ch,'I',8Dh,'I',0A1h,'I',93h,'O',95h,'O',0A2h,'O'
	db 96h,'U',97h,'U',0A3h,'U',98h,'Y',0
; A letter with each accent: ` ' ^ and "
accents:
	db 'a',85h,0A0h,83h,84h,'e',8Ah,82h,88h,89h,'i',8Dh,0A1h,8Ch,8Bh,'o',95h,0A2h,93h,94h,'u',97h,0A3h,96h,81h,'y',0,0,0,98h
	db 'A',0,0,0,8Eh,'E',0,90h,0,0,'O',0,0,0,99h,'U',0,0,0,9Ah,0
keytabs:
	include "keys.asm"

xinifnk:
	ld a,40h		; (the kana are where typewriters have them)
	ld (KANAMD),a
	ld hl,fnkinit
	ld de,FNKSTR
	ld bc,160
	ldir
	ld a,(2Ch)
	and 0F0h
	ret nz
	ld a,'7'		; (in Japan the edge of the screen is another blue)
	ld (FNKSTR+5*16+11),a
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
	if MSX2
	include "bcold.asm"
	jp coldram
	endif
	include "bfuncs.asm"
	include "bout.asm"
	include "bdraw.asm"
	include "bwords.asm"
	include "bcrunch.asm"
	include "bmsgs.asm"
	hole 0C000h
