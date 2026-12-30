; arqMSX's open BIOS: an MSX2's sub-ROM
; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Its entries are those of the MSX2 Technical Handbook's appendix 1, and of its appendix 3 the ones without a disk
	include "work.asm"
	include "baswork.asm"
INSUB	equ 1
PARTS	equ 0
COPYAT	equ 0F562h
LGOP	equ 0FB02h
CPB	equ 0F6F8h		; (BASIC's COPY's, as bset.asm has them)
CPFROM	equ CPB+15
CPTO	equ CPB+16
CPARR	equ CPB+17
CPLEN	equ CPB+19
INRAM	equ 0

	org 0
	db "CD"
	dw 0,0,0,0,0
	jp rdslt		; 000C: these are the main ROM's
	db 0,0,0,0,0
	jp wrslt		; 0014
	db 0,0,0,0,0
	jp calslt		; 001C
	db 0
	jp compare		; 0020: HL and DE
	db 0
	jp enaslt		; 0024
	ds 38h-$,0
; An interrupt while this ROM is in is the main ROM's all the same
	push af
	push iy
	push ix
	ex af,af'
	push af
	exx
	push hl
	push de
	push bc
	exx
	ex af,af'
	ld iy,(EXPTBL-1)
	ld ix,0038h
	call calslt
	ex af,af'
	exx
	pop bc
	pop de
	pop hl
	exx
	pop af
	ex af,af'
	pop ix
	pop iy
	pop af
	ei
	ret
	ds 89h-$,0C9h
	jp grpbig		; 0089
	ds 0C9h-$,0C9h
	jp nvbxln		; 00C9
	db 0
	jp nvbxfl
	db 0
	jp chgmodk		; 00D1
	db 0
	jp initxtk
	db 0
	jp init32k
	db 0
	jp inigrpk
	db 0
	jp inimltk		; 00E1
	db 0
	jp settxt
	db 0
	jp sett32
	db 0
	jp setgrp
	db 0
	jp setmlt		; 00F1
	db 0
	jp clrspr
	db 0
	jp calpat
	db 0
	jp calatr
	db 0
	jp gspsiz		; 0101
	db 0
	jp letterat
	db 0
	jp nwrvrm
	db 0
	jp nrdvrm
	db 0
	jp chgclr		; 0111
	db 0
	jp clsanyk
	db 0
	ds 11Dh-$,0C9h
	jp dspfnk
	db 0
	ds 12Dh-$,0C9h
	jp wrtvdp
	db 0
	jp vdpst0		; 0131
	db 0
	ds 13Dh-$,0C9h
	jp setpag
	db 0
	jp iniplt		; 0141
	db 0
	jp rstplt
	db 0
	jp getplt
	db 0
	jp setplt
	db 0
	ds 17Dh-$,0C9h
	jp beep
	db 0
	jp prompt		; 0181
	db 0
	ds 191h-$,0C9h
	jp bltvv
	db 0
	jp bltvm
	db 0
	jp bltmv
	db 0
	jp bltvd
	db 0
	jp bltdv
	db 0
	jp bltmd
	db 0
	jp bltdm
	db 0
	jp gtpad		; 01AD
	db 0
	jp gtpdl		; 01B1: ours
	ds 1B5h-$,0C9h
	jp chgmdp
	db 0
	ds 1BDh-$,0C9h
	jp knjprt
	db 0
	ds 1F5h-$,0C9h
	jp redclk
	db 0
	jp wrtclk
	db 0
; These are for our own BASIC
	jp setclock		; 01FD
	jp getclock		; 0200
	jp setname		; 0203
	jp setscreen		; 0206
	jp setadjust		; 0209
	jp memfile		; 020C
	jp memcall		; 020F
	jp renumber		; 0212
	jp getscreen		; 0215
	jp startscr		; 0218
	jp askprompt		; 021B
	jp numbers		; 021E
	jp adapt10		; 0221
	jp noscroll		; 0224
	jp modeset		; 0227
	jp setscroll		; 022A
	jp paintall		; 022D
	ret			; 0230
	nop
	nop
	ld hl,0			; 0233: itself to 8000h
	ld de,8000h
	ld bc,4000h
	ldir
	ret

compare:
	ld a,h
	cp d
	ret nz
	ld a,l
	cp e
	ret
	include "slots.asm"
	include "slotsub.asm"
	include "video.asm"
	include "pace.asm"
	include "multi.asm"
	include "video2.asm"
	include "points2.asm"
	include "paint2.asm"
	include "memdisk.asm"
TREM	equ 8Fh
TDATA	equ 84h
	include "kanji.asm"
	include "bskip.asm"
	include "brenum.asm"

; --- What the main ROM does

fnksb:	ld ix,00C9h
	jr inmain
dspfnk:	ld ix,00CFh
	jr inmain
beep:	ld ix,00C0h
	jr inmain
; Character 1 has the next, less 40h, as one of the first 32: Z only for those. (The main ROM's own, at 0ABh, has Z always)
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
cv2:	or 1
	ld a,b
	pop bc
	scf
	ret
prompt:	ld hl,(CSRY)
	dec h
	jr z,pm1
	ld a,13
	call putmain
	ld a,10
	call putmain
pm1:	ld a,'O'
	call putmain
	ld a,'k'
	call putmain
	ld a,13
	call putmain
	ld a,10
putmain:
	ld ix,00A2h
inmain:	ld iy,(EXPTBL-1)
	call calslt
	ei
	ret

chgmdp:
	call chgmod
	jp iniplt

; --- Copies. HL is where the numbers are, in the order of the chip's registers

bltvv:
	call toblk
	ld a,(BLK+14)
	and 0Fh
	or 90h
	ld (BLK+14),a
	ld hl,BLK
	call command
	or a
	ret
; The block that says what's copied, to BLK. It's always at COPYAT, where HL should be too: there are programs that have
; something else in HL. HL is that afterwards
toblk:
	push de
	push bc
	ld hl,COPYAT
	push hl
	ld de,BLK
	ld bc,15
	ldir
	pop hl
	pop bc
	pop de
	ret

; How many points of a screen are in a byte, as a shift in C, and what's one of them in B
perbyte:
	ld a,(SCRMOD)
	ld bc,0F02h
	cp 8
	jr nz,pr1
	ld bc,0FF08h
	ret
pr1:	cp 6
	ld bc,0F04h
	ret nz
	ld bc,0302h
	ret

; A picture in memory, its width and height first, to the screen
bltvm:
	call toblk
	push hl
	ld hl,(BLK)
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld c,(hl)
	inc hl
	ld b,(hl)
	inc hl
	ex (sp),hl		; (the block)
; One that's nothing, wider than the screen or higher isn't drawn
	ld a,d
	or e
	jr z,vmbad
	push hl
	push de
	call width
	pop de
	or a
	sbc hl,de
	pop hl
	jr c,vmbad
	ld a,b
	or a
	jr nz,vmbad
	ld a,c
	dec a
	cp 212
	jr nc,vmbad
	ld (BLK+8),de
	ld (BLK+10),bc
	push bc			; and the block's told the size
	ld bc,8
	add hl,bc
	pop bc
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	ld (hl),c
	inc hl
	ld (hl),b
	call perbyte
	ld a,(BLK+14)
	and 0Fh
	or 0B0h
	ld (BLK+14),a
; Past the right edge there's more of it than the chip takes
	ld hl,(BLK+4)
	ld a,(BLK+13)
	and 4
	jr nz,vmleft		; (past the left one when it goes that way)
	add hl,de
	push hl
	call width
	pop de
	or a
	jr vmover
vmleft:	inc hl
vmover:	sbc hl,de
	ex de,hl
	pop hl
	jr c,vclip
; The first point goes with the command, and the others each when the chip asks
	push bc
	call vthird
	call unpack
	pop bc
	push hl
	push bc
	push de
	call topoint
	pop de
	pop bc
	pop hl
	ld a,c
	cp 8
	jp z,vf1
	cp 4
	jp nz,vm2
	dec hl
	jp vg1
vmbad:	pop hl
	scf
	ret
; The first point's color, before the byte at HL is unpacked: on screen 6 it has the third's, but on a turbo R
vthird:	ld a,(hl)
	bit 1,c
	if TURBO
	jr z,vt3
	rlca
	rlca
	jr vt1
vt3:
	else
	jr nz,vt2
	ds 4,0
	endif
	bit 2,c
	jr z,vt1
	rrca
	rrca
vt2:	rrca
	rrca
vt1:	and b
	ld (BLK+12),a
	ret
; The command, and register 44 again and again from then on
topoint:
	ld hl,BLK
	call command
	ld b,0ACh
	ld c,17
	jp wrtvdp
; HL points across
width:
	ld a,(SCRMOD)
	and 7			; (6 and 7)
	cp 6
	ld hl,256
	ret c
	inc h
	ret
; DE is less than 0 by the points of a line that are off the screen
vclip:	push de
	ld e,0
	exx
	pop hl
	ld de,(BLK+8)
	ex de,hl
	add hl,de		; the points that are on it
	ld a,h
	or l
	jr z,vc9		; (none, or it all begins past the edge)
	bit 7,h
	jr nz,vc9
	ex de,hl
	xor a
	sub l
	ld l,a
	sbc a,a
	sub h
	ld h,a			; and those that aren't
	ld bc,(BLK+10)
	ld (BLK+8),de
	exx
	call vthird
	call getpt
	push hl
	push de
	push bc
	call topoint
	pop bc
	pop de
	pop hl
	exx
	push de
	jr vc2
vc1:	exx
	call tready
	jr nc,vc8
	call getpt
	out (VDPIND),a
	exx
vc2:	dec de
	ld a,d
	or e
	jr nz,vc1
	push hl
vc3:	exx
	call getpt
	exx
	dec hl
	ld a,h
	or l
	jr nz,vc3
	pop hl
	dec bc
	pop de
	ld a,b
	or c
	jr z,vc9
	push de
	inc de
	jr vc2
vc8:	pop de
vc9:	exx
	or a
	ret
; Carry when the chip's ready for a point, and none when it's done with the command
tready:
	ld a,2
	call vdpsta
	rlca
	ret c
	bit 1,a
	jr nz,tready
	or a
	ret
; A the next point: D is the byte, turned, and E how many of its bits are left
getpt:
	ld a,e
	or a
	jr nz,gp1
	ld d,(hl)
	inc hl
	ld e,8
gp1:	ld a,e
	sub c
	ld e,a
	push bc
	ld b,c
	ld a,d
gp2:	rlca
	djnz gp2
	ld d,a
	pop bc
	and b
	ret
; A byte a point: 64 of them at a time without interrupts
vf1:	call status2
	ld bc,4000h+VDPIND
vf2:	in a,(VDPREG)
	rrca
	jr nc,vm8
	add a,a			; (what the chip says of being ready is the sign now)
	jp p,vf2
	outi
	jp nz,vf2
	call status0
	jr vf1
; Two points a byte, from the second on
vg1:	call status2
	ld b,32
vg2:	in a,(VDPREG)
	rrca
	jr nc,vm8
	add a,a
	jp p,vg2
	ld a,(hl)
	inc hl
	and 0Fh
	out (VDPIND),a
vg3:	in a,(VDPREG)
	rrca
	jr nc,vm8
	add a,a
	jp p,vg3
	ld a,(hl)
	rrca
	rrca
	rrca
	rrca
	and 0Fh
	out (VDPIND),a
	djnz vg2
	call status0
	jp vg1
vm8:	call status0
	or a
	ret
; Four points a byte, D the byte turned and E how many of them are left
vm2:	ld e,3
vm3:	call status2
	ld b,16
vm4:	in a,(VDPREG)
	rrca
	jr nc,vm8
	add a,a
	jp p,vm4
	ld a,d
	rlca
	rlca
	ld d,a
	and 3
	out (VDPIND),a
	dec e
	jr nz,vm4
	ld d,(hl)
	inc hl
	ld e,4
	djnz vm4
	call status0
	jr vm3

; Status register 2 for as long as interrupts are off, and 0 again
status2:
	di
	ld a,2
	out (VDPREG),a
	ld a,8Fh
	out (VDPREG),a
	ret
status0:
	xor a
	out (VDPREG),a
	ld a,8Fh
	out (VDPREG),a
	ei
	ret
; A the first point of the byte at HL, for perbyte's B and C
unpack:
	ld d,(hl)
	inc hl
	ld a,d
	ld e,b
	ld b,c
uk2:	rlca
	djnz uk2
	ld d,a
	and e
	ret

; From the screen to memory
bltmv:
	call toblk
	ld hl,(BLK+4)
	ld de,(BLK+8)
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	ld de,(BLK+10)
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	push hl
	call perbyte
	push bc
	ld a,0A0h
	ld (BLK+14),a
	ld a,7
	call vdpsta		; (what's left from before)
	ld hl,BLK
	call command
	pop bc
	pop hl
	ld de,8			; D the byte, and E the bits it's short of
	push bc
vb1:	call status2
	in a,(VDPREG)
	rlca
	jr c,vb2
	ld c,a
	call status0
	bit 1,c
	pop bc
	push bc
	jr nz,vb1
	pop bc
	jr vb9
vb2:	ld a,7
	out (VDPREG),a
	ld a,8Fh
	out (VDPREG),a
	ex (sp),hl
	ex (sp),hl
	in a,(VDPREG)
	ld c,a
	call status0
	ld a,c
	pop bc
	and b
	push bc
	push af
	ld b,c
	ld a,d
vb3:	add a,a
	djnz vb3
	ld d,a
	pop af
	or d
	ld d,a
	pop bc
	ld a,e
	sub c
	ld e,a
	push bc
	jr nz,vb1
	ld (hl),d
	inc hl
	ld de,8
	jr vb1
vb9:	ld a,e
	cp 8
	ret z
	ld b,e			; the last byte's points are on its left
	ld a,d
vb10:	add a,a
	djnz vb10
	ld (hl),a
	or a
	ret
; Those with files, by BASIC's COPY: a file to the screen, the screen to a file, a file to memory and memory to a file. What and
; where is at COPYAT, with the address of a file's name in quotes. BC is what from and what to, as BASIC has them
bltvd:	ld bc,0200h
	jr bltscr
bltdv:	ld bc,0002h
bltscr:	ld a,(SCRMOD)
	cp 5
	ret c
	jr bltbas
bltmd:	ld bc,0201h
	jr bltbas
bltdm:	ld bc,0102h
bltbas:	push bc
	ld hl,COPYAT
	ld de,CPB
	ld bc,15
	ldir
	pop bc
	ld a,b
	ld (CPFROM),a
	ld a,c
	ld (CPTO),a
	ld a,(CPB+14)
	ld (LGOP),a
	ld hl,(CPB)
	ld de,(CPB+4)
	bit 1,b
	ld bc,(CPB+6)
	jr nz,bb1
	ex de,hl
	ld bc,(CPB+2)
bb1:	ld (CPARR),de
	push hl
	ld h,b
	ld l,c
	or a
	sbc hl,de
	inc hl			; (the last one's address is its own)
	ld (CPLEN),hl
	ld hl,CALBLT
	ld (0FD22h),hl
	pop hl
	ld ix,1B0h
	ld iy,(EXPTBL-1)
	call calslt
	or a
	ret

; --- The mouse and the light pen

	include "pads.asm"
pads2:
	sub 12
	jr c,np9		; no light pen
	ld b,10h		; what's written to the ports for the first
	ld c,0
	cp 4
	jr c,np1
	sub 4
	ld bc,6040h
np1:	or a
	jr z,mouse
	dec a
	ld hl,XSAVE
	jr z,np2
	ld hl,YSAVE
	dec a
	jr nz,np9
np2:	ld a,(hl)
	ret
np9:	xor a
	ret
; Its two numbers, a half of each at a time as pin 8 goes up and down
mouse:
	di
	ld a,15
	out (PSGADR),a
	in a,(PSGRD)
	and 80h
	or 0Fh
	or c
	ld c,a			; pin 8 down, and up with B's bit
	ld a,b
	and 30h
	ld b,a
	call half
	push af
	call halfdown
	pop de
	call join
	neg
	ld (XSAVE),a
	call half
	push af
	call halfdown
	pop de
	call join
	neg
	ld (YSAVE),a
	ei
	ld a,0FFh
	ret
; D's low half on the left and A's on the right
join:
	and 0Fh
	ld e,a
	ld a,d
	add a,a
	add a,a
	add a,a
	add a,a
	or e
	ret
half:	ld a,15
	out (PSGADR),a
	ld a,c
	or b
	jr hf1
halfdown:
	ld a,15
	out (PSGADR),a
	ld a,c
hf1:	out (PSGWR),a
	push bc
	ld b,25
hf2:	djnz hf2
	pop bc
	ld a,14
	out (PSGADR),a
	in a,(PSGRD)
	and 0Fh
	ret

; --- The clock

; Its register C, whose bits 4 and 5 are the block
redclk:
	call clkat
	in a,(CLKDAT)
	and 0Fh
	ret
wrtclk:
	push af
	call clkat
	pop af
	out (CLKDAT),a
	ret
; Where a date's and a time's digits are, 0FFh for what's between them
dateregs: db 12,11,0FFh,10,9,0FFh,8,7
timeregs: db 5,4,0FFh,3,2,0FFh,1,0
; C 0 for the date, 1 for the time and 2 more for the alarm: IX their registers, and B what's added to them. HL stays
clockset:
	ld ix,dateregs
	bit 0,c
	jr z,ck1
	ld ix,timeregs
ck1:	ld b,0
	bit 1,c
	ret z
	ld b,10h
	ret
; Z when the register's one the alarm doesn't have, or a mark between two. A is the register
noreg:	ld a,(ix+0)
	inc ix
	cp 0FFh
	ret z
	bit 4,b
	jr z,nr1
	cp 2
	jr c,nr2
	cp 9
	jr nc,nr2
nr1:	or b
	ld c,a
	or 1
	ret
nr2:	xor a
	ret
; From the 8 characters at HL. Carry when they aren't one
setclock:
	call clockset
	push hl
	push ix
	ld d,8
kc1:	call noreg
	ld a,(hl)
	inc hl
	jr z,kc2
	sub '0'
	cp 10
	ccf
	jr c,kc3
kc2:	dec d
	jr nz,kc1
	or a
kc3:	pop ix
	pop hl
	ret c
	ld a,1			; 24 hours
	ld c,1Ah
	call wrtclk
	ld d,8
kc4:	call noreg
	ld a,(hl)
	inc hl
	jr z,kc6
	sub '0'
	bit 4,b
	jr nz,kc5
	ld e,a
	ld a,c
	cp 12
	ld a,e
	jr nz,kc5
	sub 8			; from 1980 on
	jr nc,kc5
	add a,10
kc5:	call wrtclk
kc6:	dec d
	jr nz,kc4
	or a
	ret
getclock:
	bit 0,c
	ld e,'/'
	jr z,gk1
	ld e,':'
gk1:	call clockset
	ld d,8
gk2:	call noreg
	jr nz,gk3
	ld a,(ix-1)
	inc a
	ld a,e
	jr z,gk5
	ld a,'0'
	jr gk5
gk3:	call redclk
	ld (hl),a
	ld a,c
	cp 12
	ld a,(hl)
	jr nz,gk4
	add a,8
	cp 10
	jr c,gk4
	sub 10
gk4:	add a,'0'
gk5:	ld (hl),a
	inc hl
	dec d
	jr nz,gk2
	ret
; The title (A 0) or the prompt (A 2): B characters at HL
setname:
	ld c,30h
	call wrtclk
	ld d,6
sn1:	ld a,b
	or a
	jr z,sn2
	ld a,(hl)
	inc hl
	dec b
sn2:	inc c
	ld e,a
	call wrtclk
	ld a,e
	rrca
	rrca
	rrca
	rrca
	inc c
	call wrtclk
	dec d
	jr nz,sn1
	ret
; What the screen is like, for the next start
setscreen:
	ld c,20h
	ld a,0Ah
	call wrtclk
	ld a,(0FCB0h)		; (OLDSCR)
	inc c
	inc c
	inc c
	call wrtclk
	ld a,(0F3B0h)		; (LINLEN)
	inc c
	call wrtclk
	rrca
	rrca
	rrca
	rrca
	inc c
	call wrtclk
	ld hl,0F3E9h		; (FORCLR and the two after it)
	ld b,3
ss1:	ld a,(hl)
	inc hl
	inc c
	call wrtclk
	djnz ss1
	ld a,(CNSDFG)
	or a
	jr z,ss2
	ld a,1
ss2:	ld e,a
	ld a,(0F3DBh)		; (CLIKSW)
	or a
	jr z,ss3
	set 1,e
ss3:	ld a,(0F417h)		; (NTMSXP)
	or a
	jr z,ss4
	set 2,e
ss4:	ld a,(0F406h)		; (LOW)
	cp 53h
	jr z,ss5
	set 3,e
ss5:	ld a,e
	inc c
	jp wrtclk
; What SET SCREEN kept: into the work area
getscreen:
	ld c,20h
	call redclk
	cp 0Ah			; (what's there when it's been written)
	ret nz
	inc c
	call redclk
	ld b,a
	inc c
	call redclk
	add a,a
	add a,a
	add a,a
	add a,a
	or b
	ld b,a
	ld c,18
	call wrtvdp
	ld c,24h
	call redclk
	ld b,a
	inc c
	call redclk
	add a,a
	add a,a
	add a,a
	add a,a
	or b
	ld b,a
	call startmode
	ld hl,0F3AEh		; (LINL40, and LINL32 behind it)
	jr z,gs1
	inc hl
gs1:	ld (hl),b
	ld hl,0F3E9h		; (FORCLR and the two after it)
	ld c,26h
gs2:	call redclk
	ld (hl),a
	inc hl
	inc c
	ld a,c
	cp 29h
	jr nz,gs2
	call redclk
	ld e,a
	rr e			; (the keys' line is BASIC's: see startscr)
	ld hl,0F3DBh		; (CLIKSW)
	call gsflag
	ld hl,0F417h		; (NTMSXP)
	call gsflag
	rr e
	ret nc
	ld hl,0F401h		; (2400 baud's five to LOW)
	ld de,0F406h
	ld bc,5
	ldir
	ret
gsflag:	rr e
	sbc a,a
	ld (hl),a
	ret
; The screen BASIC starts with: Z for 0, else 1
startmode:
	ld c,20h
	call redclk
	cp 0Ah
	jr z,sm1
	ld a,(EXPTBL)
	ld hl,2Ch
	call rdslt
	ei
	and 0F0h		; in Japan it's 1
	sub 10h
	sbc a,a
	ret
sm1:	ld c,23h
	call redclk
	or a
	ret
startscr:
	ld c,20h
	call redclk
	cp 0Ah
	jr nz,ss9
	ld c,29h
	call redclk
	rrca
	jr c,ss9
	xor a
	jr ss7
ss9:	ld a,0FFh
ss7:	ld (CNSDFG),a
	call startmode
	ld ix,6Ch
	jr z,sm2
	ld ix,6Fh
sm2:	ld iy,(EXPTBL-1)
	call calslt
	xor a
	jr showname
; What SET PROMPT (A 2) or SET TITLE (A 0) kept, on a line. Z when there's none
askprompt: ld a,2
showname:
	ld e,a
	ld c,30h
	call redclk
	cp e
	jr nz,gn4
	inc c
	call redclk
	ld d,a
	inc c
	call redclk
	or d
	ret z
	ld c,30h
	ld b,6
gn2:	inc c
	call redclk
	ld d,a
	inc c
	call redclk
	add a,a
	add a,a
	add a,a
	add a,a
	or d
	call nz,gnout
	djnz gn2
	ld a,13
	call gnout
	ld a,10
	call gnout
	or a
	ret
gn4:	xor a
	ret
gnout:	push bc
	ld ix,18h		; OUTDO
	ld iy,(EXPTBL-1)
	call calslt
	pop bc
	ret
; The picture is D to the right and E down, -7 to 8. Carry when that's too far
setadjust:
	ld a,d
	add a,7
	cp 16
	ccf
	ret c
	ld a,e
	add a,7
	cp 16
	ccf
	ret c
	ld a,0Ah
	ld c,20h
	call wrtclk
	xor a
	sub d
	and 0Fh
	ld d,a
	inc c
	call wrtclk
	xor a
	sub e
	and 0Fh
	inc c
	call wrtclk
	add a,a
	add a,a
	add a,a
	add a,a
	or d
	ld b,a
	ld c,18
	call wrtvdp
	or a
	ret

clkat:
	ld a,13
	out (CLKADR),a
	ld a,c
	rrca
	rrca
	rrca
	rrca
	and 3
	or 8
	out (CLKDAT),a
	ld a,c
	and 0Fh
	out (CLKADR),a
	ret
	ds 266Eh-$,0FFh
; PAINT from BC and DE, in ATRBYT's color and up to BDRATR's. It isn't in the handbook, but BASIC's compiler calls it
	ld ix,CALPAINT
	jp inmain
	ds 3FFFh-$,0FFh
	db 0FFh
