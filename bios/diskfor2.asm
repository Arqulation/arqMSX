; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; MSX-DOS 2: FORMAT, and a disk's number
	local
; 67h: what it can be formatted as, formatting (1 and 2), and a new boot sector
format2: ld a,b
	or a
	jr nz,fz1
	ld a,(DEFDRV)
	inc a
fz1:	ld b,a
	dec a
	ld d,a
	ld hl,DRIVES
	cp (hl)
	ld a,(D2A)
	jp nc,fz6
	or a
	jr nz,fz2
	ld hl,sides
	ld a,(ROMSLT)
	ld b,a
	xor a
	jp fz9
fz2:	push de			; (what's to be written goes there first, and nothing's known of it afterwards)
	push af
	ld d,0FFh
	ld c,5Fh
	call gate
	pop af
	pop de
	cp 0FEh
	jr nc,fz4
	call dskfmt
	jr nc,fz8
fz3:	ld hl,fzerr
fz5:	cp (hl)
	inc hl
	ld b,a
	ld a,(hl)
	inc hl
	jr z,fz9
	ld a,b
	jr fz5
fzerr:	db 0,0F8h,2,0FCh,12,8Bh,4,0F9h,6,0F5h,8,0F7h,10,0F6h,14,0F6h,16,0F6h
fz4:	push af
	ld a,d
	ld (DVDRV),a
	ld a,0F9h
	ld (DVMEDIA),a
	ld de,0
	or a
	call bootio
	jr c,fz7
	pop af
	inc a
	jr nz,fza
	ld hl,first
	ld de,(SECBUF)
	push de
	ld bc,11
	ldir
	pop ix
	push ix
	pop hl
	ld de,1Eh
	add hl,de
	ex de,hl
	ld hl,first+1Eh
	ld bc,firste-first-1Eh
	ldir
	call volnum
fza:	ld de,0
	scf
	call bootio
	jr c,fz3
fz8:	xor a
	jp fz9
fz7:	pop bc
	jr fz3
fz6:	ld c,a			; not a drive, or the RAM disk
	ld a,b
	cp 8
	ld a,0DBh
	jr nz,fz9
	ld a,(RAMDS)
	or a
	ld a,0DBh
	jr z,fz9
	inc c
	dec c
	ld a,0F0h
	jr z,fz9
	ld a,8Bh
fz9:	ld (LASTER),a
	or a
	ret
bootio:	push af
	ld a,(DVMEDIA)
	ld c,a
	ld b,1
	ld hl,(SECBUF)
	pop af
	ld a,(DVDRV)
	jp dskio
; A number for the boot sector at IX
volnum:	ld hl,(0FC9Eh)
	ld a,r
	and 7Fh
	ld (ix+27h),a
	ld (ix+28h),l
	ld (ix+29h),h
	ld a,r
	and 7Fh
	ld (ix+2Ah),a
	ret
