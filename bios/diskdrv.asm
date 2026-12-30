; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; The driver, as the MSX Technical Data Book (3.5) has it

; A the drive, B sectors from DE on, to or from HL, C the kind of disk, carry to write. Carry and A when it goes wrong,
; with B those that are left
dskio:	ld (DVDRV),a
	sbc a,a
	ld (DVRW),a
	ld (DVPTR),hl
	ld (DVSECT),de
	ld a,b
	ld (DVLEFT),a
	ld a,c
	ld (DVMEDIA),a
	ld a,(DVDRV)
	cp 2
	ld a,12
	ccf
	ret c
dk2:	ld a,(DVLEFT)
	ld b,a
	or a
	ret z
	call sector
	jr c,dk3
	ld hl,(DVPTR)
	inc h
	inc h
	ld (DVPTR),hl
	ld hl,(DVSECT)
	inc hl
	ld (DVSECT),hl
	ld hl,DVLEFT
	dec (hl)
	jr dk2
dk3:	ld b,a
	ld a,(DVLEFT)
	ld c,a
	ld a,b
	ld b,c
	scf
	ret

; One sector. Those that are in page 1, where this ROM is, go by way of the buffer
sector:	ld hl,(DVPTR)
	ld (DVAT),hl
	ld bc,512
	call inpage1
	jr nc,sc1
	ld de,(SECBUF)
	ld (DVAT),de
	ld a,(DVRW)
	or a
	jr z,sc1
	ld hl,(DVPTR)
	ld bc,512
	call RAMLDI
sc1:	call place
	ld a,8
	ret c
	ld a,6
sc2:	ld (DVTRY),a
	call attempt
	jr nc,sc4
	ld b,a
	or a			; (it's protected)
	scf
	ret z
	cp 2			; (or there's none)
	scf
	ret z
	ld a,(DVTRY)
	cp 4
	jr nz,sc3
	call lost
sc3:	dec a
	jr nz,sc2
	ld a,b
	scf
	ret
sc4:	ld a,(DVRW)
	or a
	ret nz
	ld hl,(DVPTR)
	ld de,(DVAT)
	or a
	sbc hl,de
	ret z
	ld hl,(DVPTR)
	ex de,hl
	ld bc,512
	call RAMLDI
	or a
	ret

; Forgets where the head is
lost:	push af
	push hl
	call trackp
	ld (hl),0FFh
	pop hl
	pop af
	ret
trackp:	ld a,(DVDRV)
	ld hl,TRACK
	add a,l
	ld l,a
	ret

; The sector's track, side and number on it: nine or eight on a track, on one side or both. Carry when it's past the end
place:	ld a,(DVMEDIA)
	ld bc,(DVSECT)
	ld de,9
	ld h,d
	ld l,d
	bit 1,a
	jr z,pl1
	dec e
pl1:
	if TURBO
	ld a,(DOS2)
	or a
	jr nz,pl5
	endif
	call HDIVID
pl5:	ld h,b
	ld l,c
	ld b,d
	ld c,e
	ld de,0
	or a
pl2:	sbc hl,bc
	jr c,pl3
	inc de
	jr pl2
pl3:	add hl,bc
	ld a,l
	inc a
	ld (DVSECN),a
	xor a
	ld (DVSIDE),a
	ld a,(DVMEDIA)
	rrca
	jr nc,pl4
	srl d
	rr e
	ld a,0
	adc a,a
	ld (DVSIDE),a
pl4:	ld a,e
	ld (DVTRK),a
	ld a,d
	or a
	scf
	ret nz
	ld a,e
	cp 84
	ccf
	ret

	if TURBO
	include "diskfdc.asm"
	else
	include "diskwd.asm"
	endif

; Whether drive A's disk has been changed: B is 1 when not, 0 when it isn't known, and then HL's parameters are read again
dskchg:	push hl
	ld e,a
	ld d,0
	ld hl,FRESH
	add hl,de
	ld a,(hl)
	pop hl
	ld b,1
	or a
	ret nz
	push hl
	push bc
	ld a,e
	ld de,1
	ld hl,(SECBUF)
	or a
	call dskio
	pop bc
	pop hl
	ret c
	push hl
	ld hl,(SECBUF)
	ld b,(hl)
	pop hl
	call getdpb
	ld b,0
	or a
	ret

; The parameters at HL for a disk whose FAT starts with B
getdpb:	ld a,b
	cp 0F8h
	jr nc,gd1
	ld a,0F9h
gd1:	and 7
	push hl
	ld hl,media
	ld de,18
	jr z,gd3
	ld b,a
gd2:	add hl,de
	djnz gd2
gd3:	pop de
	inc de
	ld bc,18
	ldir
	or a
	ret
; 80 tracks and 9 or 8 sectors, on one side or both; and 40 tracks
; the kind, a sector's bytes, the entries in one (less 1, and how many bits that is), the sectors in a cluster (less 1, and
; its bits and 1), the first FAT's sector, how many FATs, the entries, the data's first sector, the last cluster, a FAT's
; sectors, the directory's first
media:	db 0F8h,0,2,15,4,1,2,1,0,2,112
	dw 12,355
	db 2
	dw 5
	db 0F9h,0,2,15,4,1,2,1,0,2,112
	dw 14,714
	db 3
	dw 7
	db 0FAh,0,2,15,4,1,2,1,0,2,112
	dw 10,316
	db 1
	dw 3
	db 0FBh,0,2,15,4,1,2,1,0,2,112
	dw 12,635
	db 2
	dw 5
	db 0FCh,0,2,15,4,0,1,1,0,2,64
	dw 9,352
	db 2
	dw 5
	db 0FDh,0,2,15,4,1,2,1,0,2,112
	dw 12,355
	db 2
	dw 5
	db 0FEh,0,2,15,4,0,1,1,0,2,64
	dw 7,314
	db 1
	dw 3
	db 0FFh,0,2,15,4,1,2,1,0,2,112
	dw 10,316
	db 1
	dw 3

; Carry when any of the BC bytes at HL are in page 1. Those registers stay
inpage1:
	ld a,h
	sub 40h
	cp 40h
	ret c
	add a,40h
	cp 40h
	ret nc
	push hl
	add hl,bc
	dec hl
	ld a,h
	pop hl
	cp 40h
	ccf
	ret
; BC bytes from HL to DE, wherever they are
copy:	ld a,b
	or c
	ret z
	call inpage1
	jp c,RAMLDI
	ex de,hl
	call inpage1
	ex de,hl
	jp c,RAMLDI
	ldir
	ret
