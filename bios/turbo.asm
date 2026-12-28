; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; What a turbo R's main ROM has that an MSX2's hasn't. It has no cassette, so this goes where that one's routines are; build.sh
; makes a list of what's different of it. Written from the MSX turbo R handbook (1.2.3 and 1.2.4)
	include "open2.equ"

SUBCOPY	equ 0233h
S1990	equ 0E4h		; the register, and E5h what's in it: 6 has bit 5 for the Z80 and bit 6 for the ROMs instead of their copy
CPUSP	equ 0FFFDh		; the stack from one processor to the other, 0 when there's none

	org 1
	jp tpower
	org 2Dh
	db 3
	org 0E1h
	jp notape
	jp notape
	jp notape
	jp notape
	jp notape
	jp notape
	jp cpuret		; STMOTR does nothing
	org 180h
	jp chgcpu
	jp getcpu
	jp pcmply
	jp pcmrec

	org clsgap
; Each processor has registers of its own, and goes on where it was when it was changed for the other. The R800 is at 0 the
; first time. A program that starts all over there has the Z80 do it
tpower:	ld a,6
	out (S1990),a
	in a,(S1990+1)
	and 20h
	jr z,pw1
	xor a
	jp cold
pw1:	ld hl,(CPUSP)
	ld a,h
	or l
	jr nz,arrive
	out (SLTSEL),a		; (what tells it that it's that)
	ld a,60h
	out (S1990+1),a
	jr arrive

; A: 0 the Z80, 1 the R800, 2 the R800 with the ROMs' copy in RAM. Everything but AF is the same after it
chgcpu:	push hl
	push de
	push bc
	push ix
	push iy
	exx
	push hl
	push de
	push bc
	ex af,af'
	push af
	ex af,af'
	and 3
	ld c,60h
	jr z,chg1
	ld c,40h
	dec a
	jr z,chg1
	ld c,0
chg1:	di
	ld a,6
	out (S1990),a
	in a,(S1990+1)
	xor c
	and 20h
	ld a,c
	jr nz,chg2
	out (S1990+1),a
	jr chg3
chg2:	ld (CPUSP),sp
	out (S1990+1),a
arrive:	in a,(SLTSEL)
	or a
	jp z,cold
	im 1
	ld sp,(CPUSP)
	ld hl,0
	ld (CPUSP),hl
chg3:	pop af
	ex af,af'
	pop bc
	pop de
	pop hl
	exx
	pop iy
	pop ix
	pop bc
	pop de
	pop hl
	ei
	ret
	ds 777h-$		; (that's all there is)

	org stmotr
getcpu:	ld a,6
	out (S1990),a
	in a,(S1990+1)
	and 60h
	jr z,gc1		; both of them clear is 2
	cp 40h
	ld a,1
	ret z
	xor a
	ret
gc1:	ld a,2
	ret

notape:	scf
cpuret:	ret

; Once the slots are known: the ROMs into the last 64 KB of the memory, where they're read from when that's asked for
tcold:	call cold2
	ld a,0FCh
	ld hl,0
	call copy16
	ld a,0FDh
	call copy16
	ld a,0FEh
	out (0FEh),a
	ld ix,SUBCOPY
	call extrom
	ld a,(EXBRSA)
	ld h,40h
	call enaslt
	ld a,0FFh
	ld hl,4000h
	call copy16
	ld a,1
	out (0FEh),a
	ld a,(EXPTBL)
	ld h,40h
	jp enaslt
copy16:	out (0FEh),a
	ld de,8000h
	ld bc,4000h
	ldir
	ret

; Samples from the level a sound has (A4h) or to it, a rate's worth of the counter there after each other. A: bits 0 and 1 the
; rate, bit 7 the video memory; EHL or HL where, DBC or BC how many. Carry with 1 for a rate it can't do, or with 2 when STOP is
; pressed, and then EHL is how far it came
pcmply:	ld ixl,0
	jr pc1
pcmrec:	ld ixl,1
pc1:	ld ixh,a
	and 3
	jr nz,pc2
	call getcpu
	cp 2
	ld a,1
	scf
	ret nz
	xor a
pc2:	inc a
	ld iyl,a
	di
	ld a,ixh
	or a
	jp p,pc3
	ld a,ixl		; the video memory's address
	rrca
	rrca			; (40h to write)
	call pcadr
	di
	jr pc4
pc3:	ld d,0
	ld e,d
pc4:	ld a,ixl
	or a
	ld a,2			; heard, or listening through the filter
	jr z,pc5
	ld a,0Ch
pc5:	out (0A5h),a
	in a,(0A4h)
	ld iyh,a
pcloop:	ld a,b
	or c
	or d
	jr z,pcend
	ld a,ixl
	or a
	jr nz,pcr
	call pcget
	push af
	call pctick
	pop af
	out (0A4h),a
pcnext:	inc hl
	ld a,h
	or l
	jr nz,pc6
	inc e
pc6:	ld a,b
	or c
	jr nz,pc7
	dec d
pc7:	dec bc
	call breakx
	jr nc,pcloop
	ld a,2
	scf
	jr pcstop
pcend:	xor a
pcstop:	push af
	xor a
	out (0A5h),a
	pop af
	ei
	ret
pctick:	ld a,iyh		; until the counter's gone on by the rate
	add a,iyl
	ld iyh,a
	ld a,iyl
	cp 4			; (4 of it are where it was)
	jr nz,ptk2
ptk1:	in a,(0A4h)
	xor iyh
	and 3
	jr z,ptk1
ptk2:	in a,(0A4h)
	xor iyh
	and 3
	jr nz,ptk2
	ret
pcget:	ld a,ixh
	or a
	ld a,(hl)
	ret p
	in a,(VDPDAT)
	ret
; A level is found a bit at a time, from the highest
pcr:	call pctick
	ld a,1Dh
	out (0A5h),a
	push bc
	ld bc,8000h
pcr1:	ld a,c
	or b
	out (0A4h),a
	in a,(0A5h)
	rlca
	jr nc,pcr2
	ld a,c
	or b
	ld c,a
pcr2:	srl b
	jr nz,pcr1
	ld a,0Ch
	out (0A5h),a
	ld a,ixh
	or a
	ld a,c
	pop bc
	jp m,pcr3
	ld (hl),a
	jr pcnext
pcr3:	out (VDPDAT),a
	jr pcnext
; The video memory's address EHL, to read from or with 40h in A to write to
pcadr:	push bc
	ld c,a
	ld a,h
	rlca
	rlca
	and 3
	ld b,a
	ld a,e
	add a,a
	add a,a
	or b
	ld b,14
	push bc
	ld c,b
	ld b,a
	call wrtvdp
	pop bc
	ld a,l
	out (VDPREG),a
	ld a,h
	and 3Fh
	or c
	out (VDPREG),a
	pop bc
	ret
; MSX-DOS 2's directories: the disk's ROM takes them off a name (disknam.asm). It has to know what the name is for
flnm2:	push af
	ld a,0FEh
	ld (FRDEV),a
	pop af
	jp fspec
fondk2:	ld a,0FDh
	ld (FRDEV),a
	jp fnamed
nmsec2:	ld a,0FCh
	ld (FRDEV),a
	jp fnamed
	ds scalxy-$		; (and here)
; There's no tape: BLOAD and BSAVE stop with an error before what these have the place of
	org blnotr
; The disk's ROM for BASIC's third part: with the RAM back in page 2, for MSX-DOS 2 has its own there. HL is lost then
bdost:	ld a,(XSLOTS)
	or a
	jp z,BDOSF
	push af
	call xout
	call BDOSF
	pop hl
	push af
	ld a,h
	di
	ld (XSLOTS),a
	and 0CFh
	out (SLTSEL),a
	ei
	pop af
	ret
	ds blnote-$
	org bsnotr
flhd2:	ld a,(TTYPOS)
	or a
	call nz,crlf
	ld a,(0F313h)
	or a
	call nz,0FE7Bh		; H.FILE: whose files they are
	xor a
	ret
; A drive with a directory (see disk2wrk.asm) is one that programs don't have in their FCBs
turdrv:	cp 25
	jp nc,baddrv
	cp 9
	jr c,td1
	add a,40h
td1:	ld l,a
	ret
	ds bsnote-$
	org devices+1		; it doesn't know CAS:, nor these
	db 1
	org csavestt
	jp synerr
	org cloadstt
	jp synerr
	org motorstt
	jp synerr
	org bdos1
	call bdost
	org drvmax
	call turdrv
	ds 3,0
	org flname
	call nz,flnm2
	org fondisk
	call fondk2
	org nmsec
	call nmsec2
	org flhead
	call flhd2
	org cold2c
	call tcold
