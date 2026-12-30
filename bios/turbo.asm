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
	db 3,1			; (1: with MIDI)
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
pcput:	inc ixh			; (the sign's)
	dec ixh
	jp m,pcp3
	ld (hl),a
	ret
; The MIDI's timer has a hook of its own, before the one for every interrupt. What's there answers it
tkeyi:	in a,(0E9h)
	and 80h
	call nz,HMDTM
	call HKEYI
	jp keyhkd
fondk2:	ld a,0FDh
	ld (FRDEV),a
	jp fnamed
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
; pressed, and then EHL is how far it came. A 0 and a count are as many 80h (0: 256), as recording has silence with bit 2 set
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
	xor a
	out (0A4h),a		; (the counter's from the last level written)
	ld iyh,a		; no resting level yet
pcloop:	ld a,b
	or c
	or d
	jr z,pcend
	ld a,ixl
	or a
	jp nz,pcr
	call pcget
	or a
	ld iyh,1
	jr nz,pcp1
	call pcstep
	ld a,1			; (the last one alone is one)
	call nz,pcget
	ld iyh,a
	ld a,80h
pcp1:	call pctick
	out (0A4h),a
	dec iyh
	jr z,pcp2
	call breakx
	ld a,80h
	jr nc,pcp1
	jr pcbrk
pcp2:	ld a,b
	or c
	or d
	jr z,pcend
pcnext:	call pcstep
	call breakx
	jr nc,pcloop
pcbrk:	ld a,2
	scf
	jr pcstop
pcend:	xor a
pcstop:	push af
	xor a
	out (0A5h),a
	pop af
	ei
	ret
; On to the next one: Z when there's none
pcstep:	inc hl
	ld a,h
	or l
	jr nz,pc6
	inc e
pc6:	ld a,b
	or c
	jr nz,pc7
	dec d
pc7:	dec bc
	ld a,b
	or c
	or d
	ret
pcp3:	out (VDPDAT),a
	ret
pcget:	ld a,ixh
	or a
	ld a,(hl)
	ret p
	in a,(VDPDAT)
	ret
; Until the counter's got to the rate: 4 of it are where it was
pctick:	push af
ptk1:	in a,(0A4h)
	and 3
	inc a
	cp iyl
	jr c,ptk1
	dec a
	push bc
	ld b,a
ptk2:	in a,(0A4h)
	and 3
	cp b
	jr z,ptk2
	pop bc
	pop af
	ret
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
	ds scalxy-$		; (and here)
	org turbroom
; Silence is 80h, or a 0 and how long it is
pcr:	call pcconv
pcr1:	cp 80h
	jr nz,pcr2
	ld a,ixh
	and 4
	ld a,80h
	jr nz,pcr3
pcr2:	call pcput
	jp pcnext
pcr3:	xor a
	call pcput
	call pcstep
	jp z,pcend
	xor a
pcr4:	inc a
	jr z,pcr2
	ex af,af'
	call breakx
	jp c,pcbrk
	call pcconv
	cp 80h
	jr nz,pcr5
	ex af,af'
	jr pcr4
pcr5:	ex af,af'
	call pcput
	call pcstep
	jp z,pcend
	ex af,af'
	jr pcr1
; A level, from the resting one, which is the first. It's found a bit at a time, from the highest
pcconv:	push bc
pcc1:	in a,(0A4h)		; (finding it takes about one of the counter)
	and 3
	inc a
	cp iyl
	jr c,pcc1
	ld a,1Dh
	out (0A5h),a
	ld bc,8000h
pcc2:	ld a,c
	or b
	out (0A4h),a
	in a,(0A5h)
	rlca
	jr nc,pcc3
	ld a,c
	or b
	ld c,a
pcc3:	srl b
	jr nz,pcc2
	ld a,0Ch
	out (0A5h),a
	ld a,iyh
	or a
	ld a,c
	jr nz,pcc4
	ld iyh,a
pcc4:	jp pcc5
	ds turbrend-$
	org tapiof
pcc5:	pop bc
	sub iyh
	jr c,pcc6
	add a,80h
	ret nc
	ld a,0FFh
	ret
pcc6:	add a,80h
	jr c,pcc7
	ld a,1
	ret
pcc7:	or a
	ret nz
	inc a
	ret
	ds tapioe-$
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
nmsec2:	ld a,0FCh
	ld (FRDEV),a
	jp fnamed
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
	ld h,CDISK
	ret
	ds bsnote-$
	org keyhk
	jp tkeyi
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
	org drvmany
	ds 7,0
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
