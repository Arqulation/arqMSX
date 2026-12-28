; arqMSX's open BIOS: points, boxes, letters and copies on screens 5 to 8, for an MSX2's main ROM and its sub-ROM
; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

; On these CLOC is a point's column and CMASK its line

; Carry when BC and DE are on the screen, and they're brought there when they aren't
scalbig:
	push hl
	ld l,1
	bit 7,b
	jr z,sg1
	ld bc,0
	ld l,0
sg1:	push hl
	call wideh
	dec hl
	or a
	sbc hl,bc
	jr nc,sg2
	add hl,bc
	ld b,h
	ld c,l
	pop hl
	ld l,0
	push hl
sg2:	pop hl
	bit 7,d
	jr z,sg3
	ld de,0
	ld l,0
sg3:	ld a,d
	or a
	jr nz,sg4
	ld a,e
	cp 212
	jr c,sg5
sg4:	ld de,211
	ld l,0
sg5:	rr l
	pop hl
	ret
	chunk 0
mapbig:
	ld (CLOC),bc
	ld a,e
	ld (CMASK),a
	ret
; Where the point is, for a command of 1 by 1
pointat:
	ld hl,(CLOC)
	ld (BLK),hl
	ld (BLK+4),hl
	ld a,(CMASK)
	ld l,a
	ld a,(ACPAGE)
	ld h,a
	ld (BLK+2),hl
	ld (BLK+6),hl
	xor a
	ld (BLK+13),a
	ret
	chunk 0
setbig:
	push hl
	push bc
	call pointat
	ld a,(ATRBYT)
	ld (BLK+12),a
	ld a,(LOGOPR)
	and 0Fh
	or 50h
	ld (BLK+14),a
	call adapt10
	call sendblk
	pop bc
	pop hl
	ret
	chunk 0
readbig:
	push hl
	push bc
	call pointat
	ld a,40h
	ld (BLK+14),a
	ld hl,BLK
	call command
	call cmdwait
	ld a,7
	call vdpsta
	ld b,a
	call is10
	ld a,b
	jr nz,re2
	bit 3,b			; (a point of the picture around it has none of the 16)
	ld a,0FFh
	jr z,re2
	ld a,b
	rrca
	rrca
	rrca
	rrca
	and 0Fh
re2:	pop bc
	pop hl
	ret
	chunk 0
rightbig:
	push hl
	ld hl,(CLOC)
	inc hl
	jr rb1
leftbig:
	push hl
	ld hl,(CLOC)
	dec hl
rb1:	ld (CLOC),hl
	pop hl
	ret
	chunk 0
; Down and up: carry when there's nothing further
tdownbig:
	ld a,(CMASK)
	cp 211
	ccf
	ret c
downbig:
	ld a,(CMASK)
	inc a
	ld (CMASK),a
	or a
	ret
	chunk 0
tupbig:
	ld a,(CMASK)
	or a
	scf
	ret z
upbig:
	ld a,(CMASK)
	dec a
	ld (CMASK),a
	or a
	ret
; HL points to the right
nsetbig:
	ld a,h
	or l
	ret z
	push hl
	call pointat
	pop hl
	ld (BLK+8),hl
	ld hl,1
	ld (BLK+10),hl
fillbox:
	ld a,(ATRBYT)
	ld (BLK+12),a
	xor a
	ld (BLK+13),a
	ld a,(LOGOPR)
	and 0Fh
	or 80h
	ld (BLK+14),a
drawbox: call adapt10
	jp topage

	if INSUB=0
	chunk 0
nvbxfl:	push ix
	ld ix,0CDh
	jp subrom
nvbxln:	push ix
	ld ix,0C9h
	jp subrom
	endif
	if INSUB
; From BC and DE to GXPOS and GYPOS, filled
nvbxfl:
	ld hl,(GXPOS)
	call between
	ld (BLK+4),bc
	ld (BLK+8),hl
	ld b,d
	ld c,e
	ld hl,(GYPOS)
	call between
	ld (BLK+6),bc
	ld (BLK+10),hl
	jr fillbox
	chunk 0
; BC the lesser of BC and HL, and HL how many there are to the other
between:
	or a
	sbc hl,bc
	jr nc,bw1
	add hl,bc
	push bc
	ld b,h
	ld c,l
	pop hl
	or a
	sbc hl,bc
bw1:	inc hl
	ret
	chunk 0
; And only its sides
nvbxln:
	push bc
	push de
	ld hl,(GYPOS)
	push hl
	ld (GYPOS),de
	call nvbxfl		; the line at DE
	pop de
	pop hl
	pop bc
	push bc
	push hl
	push de
	ld (GYPOS),de
	or a
	push hl
	sbc hl,de
	pop hl
	call nz,nvbxfl		; the other
	pop hl
	pop de
	pop bc
	ld (GYPOS),hl
; The two between them, without the corners
	push bc
	ld b,d
	ld c,e
	call between
	ex de,hl
	ld h,b
	ld l,c
	pop bc
	dec de
	dec de
	bit 7,d
	ret nz
	ld a,d
	or e
	ret z
	inc hl
	push de
	push hl
	push bc
	call upright
	pop bc
	pop hl
	pop de
	push hl
	ld hl,(GXPOS)
	or a
	sbc hl,bc
	pop hl
	ret z
	ld bc,(GXPOS)
; DE points down from BC and HL
upright:
	ld (BLK+4),bc
	ld (BLK+6),hl
	ld (BLK+10),de
	ld hl,1
	ld (BLK+8),hl
	jp fillbox

	endif
	if INSUB
	chunk 0
; PATWRK's 8 by 8 points at CLOC, in the two colors
quickly:
	call pointat
	ld hl,8
	ld (BLK+8),hl
	ld (BLK+10),hl
	ld a,(LOGOPR)
	and 0Fh
	or 0B0h
	ld (BLK+14),a
	ld de,(FORCLR)		; (E is the letter's, and D what's around it)
	call letter10
	ld hl,PATWRK
	ld a,(hl)
	add a,a
	ld a,e
	jr c,qk1
	ld a,d
qk1:	ld (BLK+12),a
	push hl
	push de
	ld hl,BLK
	call command
	ld b,0ACh		; register 44 again and again
	ld c,17
	call wrtvdp
	pop de
	pop hl
	di
	ld a,2
	out (VDPREG),a
	ld a,8Fh
	out (VDPREG),a
	ld c,(hl)
	inc hl
	sla c
	ld b,7
	jr qk3
qk2:	ld c,(hl)
	inc hl
	ld b,8
qk3:	in a,(VDPREG)
	rrca
	jr nc,qk9
	add a,a
	jp p,qk3
	ld a,e
	sla c
	jr c,qk4
	ld a,d
qk4:	out (VDPIND),a
	djnz qk3
	jr qk2
qk9:	xor a
	out (VDPREG),a
	ld a,8Fh
	out (VDPREG),a
	ei
	ret

	chunk 0
; Character A at GRPACX and GRPACY
grpbig:
	push hl
	push de
	push bc
	push af
	call convert
	jp nc,gb9
	jr z,gb0
	cp 13
	jp z,gb7
	cp 32
	jp c,gb9
gb0:	call letterat
	ld bc,(GRPACX)
	ld de,(GRPACY)
	call scalbig
	jp nc,gb9
	call mapbig
	call quickly
	ld a,(FORCLR)
	ld (ATRBYT),a
	ld hl,(GRPACX)
	ld de,8
	add hl,de
	ld (GRPACX),hl
	ex de,hl
	call wideh
	ex de,hl
	or a
	sbc hl,de
	jp c,gb9
gb7:	ld hl,0
	ld (GRPACX),hl
	ld hl,(GRPACY)
	ld de,8
	add hl,de
	ld a,l
	cp 212
	jr c,gb8
	ld hl,0
gb8:	ld (GRPACY),hl
gb9:	pop af
	pop bc
	pop de
	pop hl
	ret

	chunk 0
; The pattern of letter A to PATWRK
letterat:
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	ld de,(CGPNT+1)
	add hl,de
	ld de,PATWRK
	ld b,8
la1:	push bc
	push de
	ld a,(CGPNT)
	call rdslt
	ei
	pop de
	ld (de),a
	inc de
	inc hl
	pop bc
	djnz la1
	ret
	else
	chunk 0
grpbig:	push ix
	push hl
	push de
	push bc
	push af
	ld ix,89h
	call extrom
	pop af
	pop bc
	pop de
	pop hl
	pop ix
	ret
	endif
