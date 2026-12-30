; arqMSX's open BIOS: what an MSX2's main ROM has more than an MSX's
; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

	chunk 0
	include "video2.asm"
	include "points2.asm"

; --- The sub-ROM

; IX is where in it; for SUBROM what IX was is on the stack
subrom:
	call extrom
	pop ix
	ret
	chunk 0
extrom:
	push iy
	ex af,af'
	push af
	ld a,i			; (on again when they were, and when what's called has them so)
	push af
	exx
	push hl
	push de
	push bc
	exx
	ex af,af'
	ld iy,(EXBRSA-1)
	call calslt
	ex af,af'
	exx
	pop bc
	pop de
	pop hl
	exx
	pop af
	jp po,ex1
	ei
ex1:	pop af
	ex af,af'
	pop iy
	ret
	chunk 0
; An MSX2+'s note of whether it has been started already
rdres:	in a,(0F4h)
	cpl
	ret
	chunk 0
wrres:	cpl
	out (0F4h),a
	ret
	chunk 0
; Carry on screens 0 to 4
chknew:
	ld a,(SCRMOD)
	cp 5
	ret

; --- The points of screens 5 to 8 behind the entries that screens 2 to 4 have

scalxy2:
	call chknew
	jp nc,scalbig
	jp scalxy
	chunk 0
mapxyc2:
	call chknew
	jp nc,mapbig
	jp mapxyc
setc2:
	call chknew
	jp nc,setbig
	jp setc
readc2:
	call chknew
	jp nc,readbig
	jp readc
	chunk 0
nsetcx2:
	call chknew
	jp nc,nsetbig
	jp nsetcx
rightc2:
	call chknew
	jp nc,rightbig
	jp rightc
leftc2:
	call chknew
	jp nc,leftbig
	jp leftc
	chunk 0
upc2:
	call chknew
	jp nc,upbig
	jp upc
tupc2:
	call chknew
	jp nc,tupbig
	jp tupc
downc2:
	call chknew
	jp nc,downbig
	jp downc
	chunk 0
tdownc2:
	call chknew
	jp nc,tdownbig
	jp tdownc
; (these two have something in A)
grpprt2:
	push af
	call chknew
	jr nc,gr2
	pop af
	jp grpprt
gr2:	pop af
	jp grpbig
	chunk 0
setatr2:
	push af
	call chknew
	jr nc,sa2
	pop af
	jp setatr
sa2:	call is10
	jr nz,sa3
	pop af
	jp setatr
sa3:	pop af
	ld (ATRBYT),a
	or a
	ret

; The mouse and the light pen are the sub-ROM's
gtpad2:
	push ix
	ld ix,01ADh
	jp subrom

	chunk 0
; Where the character at column H, line L is with 80 columns
wideadr:
	ld b,a
	ld a,80
	sub b
	inc a
	srl a
	add a,h
	dec a
	ld e,a			; the column on the screen
	ld d,0
	ld h,d
	dec l
	push de
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl		; by 16
	ld d,h
	ld e,l
	add hl,hl
	add hl,hl		; by 64
	add hl,de
	pop de
	add hl,de
	ld de,(NAMBAS)
	add hl,de
	pop bc
	pop de
	ret

	chunk 0
; --- Power on

cold2:
	ld a,(EXPTBL)
	ld (MINROM),a
	call firstslot
c21:	ld a,c			; the sub-ROM starts with CD. It's not in slot 0, whose others can't take this one's place
	and 3
	jr z,c25
	ld hl,0
	push bc
	call slotword
	pop bc
	ld hl,4443h
	or a
	sbc hl,de
	jr z,c22
c25:	call nextslot
	jr nz,c21
	ld c,0
c22:	ld a,c
	ld (EXBRSA),a
	ld a,4			; 128 KB of video memory
	ld (MODE),a
	ld hl,vdpstart
	ld c,8
c23:	push hl
	ld b,(hl)
	push bc
	call wrtvdp
	pop bc
	pop hl
	inc hl
	inc c
	ld a,c
	cp 24
	jr nz,c23
	ld a,(002Dh)
	cp 2
	ld a,0FFh
	jr c,c24
	out (0F5h),a		; an MSX2+ turns on what it has inside, the Kanji ROM too
c24:
	ld a,(002Bh)		; 50 pictures a second or 60, as this ROM says of itself
	rlca
	rlca
	and 2
	ld b,a
	ld c,9
	call wrtvdp
	ld ix,0215h		; what SET SCREEN and SET ADJUST kept
	call extrom
	xor a
	ld (SCRMOD),a
	jp iniplt
; Registers 8 to 23
vdpstart: db 8,0,0,0,0,0,0,0,15,0,0,0,0,3Bh,5,0
	endchunk
