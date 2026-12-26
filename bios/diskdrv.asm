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
place:	ld hl,(DVSECT)
	ld a,(DVMEDIA)
	ld c,9
	bit 1,a
	jr z,pl1
	dec c
pl1:	ld de,0
	ld b,0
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

; The head to DVTRK and DVSIDE: carry when it can't, else C 4 when it has to settle
gotrk:
	call spin
	ret c
	call trackp
	ld a,(hl)
	cp 0FFh
	jr nz,at1
	ld (hl),0
	xor a			; to track 0
	call seek
	bit 2,a
	jr nz,at0
	ld (hl),0FFh
	ld a,6
	scf
	ret
at0:	xor a
at1:	ld (FDCTRK),a
	ld b,a
	ld a,(DVSIDE)
	ld (FDSIDE),a
	ld a,(DVTRK)
	ld c,0
	cp b
	jr z,at2
	ld (FDCDAT),a
	ld (hl),a
	ld a,10h		; to there
	call seek
	ld c,4			; and the head has to settle
at2:	or a
	ret

; Tries it once
attempt:
	call gotrk
	ret c
	ld a,(DVSECN)
	ld (FDCSEC),a
	ld hl,(DVAT)
	ld a,i
	push af
	di
	ld de,FDLINE
	ld a,(DVRW)
	or a
	jr nz,atw
	ld a,80h
	or c
	call command
atr1:	ld a,(de)
	rlca
	jr nc,atr2
	rlca
	jr c,atr1
	jr at3
atr2:	ld a,(FDCDAT)
	ld (hl),a
	inc hl
	jr atr1
atw:	ld a,0A0h
	or c
	call command
atw1:	ld a,(de)
	rlca
	jr nc,atw2
	rlca
	jr c,atw1
	jr at3
atw2:	ld a,(hl)
	ld (FDCDAT),a
	inc hl
	jr atw1
at3:	ld a,(FDCCMD)
	ld c,a
	pop af
	jp po,at4
	ei
at4:	ld a,240
	ld (MOTOR),a
	ld a,(DVRW)		; (when it reads, bits 5 and 6 aren't about what's wrong)
	or a
	ld a,c
	jr nz,at7
	and 9Fh
at7:	and 0FCh
	jr nz,at5
	ld a,(DVDRV)
	ld hl,FRESH
	add a,l
	ld l,a
	ld (hl),120
	or a
	ret
at5:	rlca			; the book's numbers for what's wrong
	ld b,2
	jr c,at6
	rlca
	ld b,0
	jr c,at6
	rlca
	ld b,10
	jr c,at6
	rlca
	ld b,8
	jr c,at6
	rlca
	ld b,4
	jr c,at6
	ld b,12
at6:	ld a,b
	scf
	ret

; A command, and the time until its status counts
command:
	ld (FDCCMD),a
	ld b,8
cm1:	djnz cm1
	ret
; One that moves the head; A its status
seek:	call command
sk1:	ld a,(FDLINE)
	and 40h
	jr nz,sk1
	ld a,(FDCCMD)
	ret

; The drive is chosen and turns: carry and 2 when there's no disk in it
spin:	ld a,(DVDRV)
	ld hl,DRIVE
	cp (hl)
	ld (hl),a
	ld b,a
	jr nz,sp1
	ld a,(MOTOR)
	or a
	jr z,sp1
	ld a,(FDCCMD)
	rlca
	jr nc,sp3
sp1:	ld a,240
	ld (MOTOR),a
	ld a,b
	or 80h
	ld (FDDRV),a
	ld hl,2800h		; (not half a second: some programs look for a file on a drive that's empty)
sp2:	ld a,(FDCCMD)
	rlca
	jr nc,sp3
	ex (sp),hl
	ex (sp),hl
	ex (sp),hl
	ex (sp),hl
	dec hl
	ld a,h
	or l
	jr nz,sp2
	ld (MOTOR),a
	ld a,b
	ld (FDDRV),a
	ld a,2
	scf
	ret
sp3:	ld a,240
	ld (MOTOR),a
	or a
	ret

motoroff:
	xor a
	ld (MOTOR),a
	ld a,(DRIVE)
	and 3
	ld (FDDRV),a
	ret

; Every frame: the motor stops when it's had nothing to do for four seconds. A disk can't have been changed within two
tick:	push af
	ld hl,FRESH
	ld a,(hl)
	or a
	jr z,tk1
	dec (hl)
tk1:	inc hl
	ld a,(hl)
	or a
	jr z,tk2
	dec (hl)
tk2:	ld hl,MOTOR
	ld a,(hl)
	or a
	jr z,tk3
	dec (hl)
	call z,motoroff
tk3:	pop af
	jp OLDTIM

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
