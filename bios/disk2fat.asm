; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; MSX-DOS 2's kernel: a disk's FAT, which is in the kernel's segment, directories in directories, and the RAM disk
	local

; BC bytes from HL to DE, one of them in the segment and the other in page 3. As LDIR leaves HL and DE
segcpy:	push af
	ld a,i
	push af
	di
	in a,(0FEh)
	ld (SEGSAV),a		; (the stack can be in page 2 itself)
	ld a,(D2SEG)
	out (0FEh),a
	ldir
	ld a,(SEGSAV)
	out (0FEh),a
	pop af
	jp po,sy1
	ei
sy1:	pop af
	ret
; The byte in the segment at HL, and A to it
segbyt:	push de
	push bc
	push hl
	ld de,UCH
	ld bc,1
	call segcpy
	pop hl
	pop bc
	pop de
	ld a,(UCH)
	ret
segput:	push de
	push bc
	push hl
	ld (UCH),a
	ex de,hl
	ld hl,UCH
	ld bc,1
	call segcpy
	pop hl
	pop bc
	pop de
	ret

; A drive's number in tables with room for eight: HL its current directory's cluster
cwdp:	ld a,(iy+0)
	add a,a
	add a,CWDC and 255
	ld l,a
	ld a,0
	adc a,CWDC>>8
	ld h,a
	ret
; To the root
cwdroot: call cwdp
	xor a
	ld (hl),a
	inc hl
	ld (hl),a
	call cwdtxt
	xor a
	jp segput
cwdset:	ld a,(FSLOT)
	or a
	jr z,cws2
	push hl
	ld hl,(DIRO)
	dec a
	jr z,cws1
	ld hl,(DIRO+2)
cws1:	ld (DCLUS),hl
	pop hl
	or a
	ret
cws2:	push hl
	call cwdp
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld (DCLUS),hl
	pop hl
	or a
	ret
; HL what's known of its FAT
fstat:	ld a,(iy+0)
	cp 2
	jr c,sy2
	ld a,2
sy2:	add a,D2TWO and 255
	ld l,a
	ld a,0
	adc a,D2TWO>>8
	ld h,a
	ret
fatp:	ld l,(iy+19)
	ld h,(iy+20)
	ret

; Reads the FAT when the disk may be another one. What's still to be written there is taken to be the same disk's
medium:	call fstat
	bit 0,(hl)
	ret nz
	ld a,(iy+0)
	cp 7
	ret z
	bit 1,(hl)
	jr z,me1
	inc a			; the line that says it was changed is read once
	ld b,a
	ld a,(FDRCHG)
	cpl
	ld c,a
	ld a,(D2CHG)
	or c
	ld (D2CHG),a
	rrca
	rrca
	rrca
me0:	rrca
	djnz me0
	rrca
	ret nc
me1:	push hl
	ld hl,0
	ld (FRESH),hl
	ld a,(iy+0)
	ld bc,0
	push iy
	pop hl
	push iy
	call dskchg
	pop iy
	pop hl
	ld a,(iy+0)
	ld b,a
	inc b
	ld a,0F7h
me2:	rlca
	djnz me2
	ld b,a
	ld a,(D2CHG)
	and b
	ld (D2CHG),a
	push hl
	bit 1,(hl)
	jr z,me3
	ld a,(DSDRV)
	cp (iy+0)
	jr nz,me4
	ld a,0FFh
	ld (DSDRV),a
me4:	ld a,(BSDRV)
	cp (iy+0)
	jr nz,me5
	ld a,0FFh
	ld (BSDRV),a
me5:	call cwdroot
me3:	xor a
	call fatio
	pop hl
	set 1,(hl)
	or a
	ret
; HL where the text of the drive's current directory is, in the segment
cwdtxt:	ld l,0
	ld h,(iy+0)
	srl h
	rr l
	srl h
	rr l
	ld a,h
	add a,SCWD>>8
	ld h,a
	ret

; The first FAT to the segment, or both from there when A is 1. It goes by way of the buffer
fatio:
	ld e,(iy+8)
	ld d,(iy+9)
	ld c,1
	or a
	jr z,fo1
	ld c,(iy+10)
fo1:	ld b,(iy+16)
	call fatp
fo2:	push bc
	push de
	push af
	or a
	jr z,fo3
	ld de,(SECBUF)
	ld bc,512
	call segcpy
	jr fo4
fo3:
fo4:	pop af
	pop de
	push de
	push hl
	ld hl,(SECBUF)
	ld b,1
	call sectors
	pop hl
	or a
	jr nz,fo5
	push af
	ex de,hl
	ld hl,(SECBUF)
	ld bc,512
	call segcpy
	ex de,hl
	pop af
fo5:	pop de
	pop bc
	inc de
	djnz fo2
	dec c
	jr nz,fo1
	ret
flushf:	ld a,(iy+0)
	call selnum
	ret c
	call fstat
	bit 0,(hl)
	ret z
	res 0,(hl)
	ld a,(iy+0)
	cp 7
	ret z
	ld a,1
	jr fatio

; HL what cluster HL is followed by. DE stays
fatget:	push de
	push bc
	push hl
	ld d,h
	ld e,l
	srl d
	rr e
	add hl,de
	call fatp2
	ld de,FATW
	ld bc,2
	call segcpy
	pop hl
	srl l
	ld hl,(FATW)
	jr nc,fg1
	ld a,4
fg0:	srl h
	rr l
	dec a
	jr nz,fg0
fg1:	ld a,h
	and 15
	ld h,a
	pop bc
	pop de
	ret
fatp2:	ld e,(iy+19)
	ld d,(iy+20)
	add hl,de
	ret
; Cluster HL is followed by DE. All but A stay
fatset:	push hl
	push de
	push bc
	push de
	ld a,l
	ld d,h
	ld e,l
	srl d
	rr e
	add hl,de
	call fatp2
	pop bc
	push hl
	push af
	push bc
	ld de,FATW
	ld bc,2
	call segcpy
	pop bc
	pop af
	ld hl,FATW
	rrca
	jr c,fs1
	ld (hl),c
	inc hl
	ld a,(hl)
	and 0F0h
	or b
	ld (hl),a
	jr fs3
fs1:	ld a,4
fs2:	sla c
	rl b
	dec a
	jr nz,fs2
	ld a,(hl)
	and 15
	or c
	ld (hl),a
	inc hl
	ld (hl),b
fs3:	pop de
	ld hl,FATW
	ld bc,2
	call segcpy
	call fstat
	set 0,(hl)
	pop bc
	pop de
	pop hl
	ret

; The driver, or the RAM disk: A 1 to write, B sectors from DE on, HL. Carry and A as from the driver
physical:
	ld c,a
	ld a,(iy+0)
	cp 7
	jr z,ra1
	ld a,c
	rrca
	ld a,(iy+0)
	ld c,(iy+1)
	jp dskio
ra1:	push bc
	push de
	push hl
	ld a,d
	or e
	jr z,ra3		; (the first one isn't there)
	dec de
	ld a,e			; which of the disk's segments, and where in it
	rlca
	rlca
	rlca
	and 7
	ld b,a
	ld a,d
	add a,a
	add a,a
	add a,a
	or b
	ld l,a
	ld h,0
	ld a,e
	and 31
	add a,a
	add a,80h
	ld d,a
	ld e,0
	push de
	ld de,SRAMD
	add hl,de
	call segbyt
	pop de
	pop hl
	push hl
	ld b,a
	ld a,c
	or a
	jr z,ra2
	push bc
	push de			; written: it goes to the buffer first
	ld de,(SECBUF)
	ld bc,512
	call copy
	pop de
	pop bc
	ld a,b
	ld hl,(SECBUF)
	call ramcpy
	jr ra3
ra2:	ld a,b
	ex de,hl
	push de
	ld de,(SECBUF)
	call ramcpy
	pop de
	ld hl,(SECBUF)
	ld bc,512
	call copy
ra3:	pop hl
	inc h
	inc h
	pop de
	inc de
	pop bc
	djnz ra1
	or a
	ret
ramcpy:	push af
	ld a,i
	ld b,a
	pop af
	push af
	di
	in a,(0FEh)
	ld (SEGSAV),a
	pop af
	out (0FEh),a
	ld bc,512
	ldir
	ld a,(SEGSAV)
	out (0FEh),a
	ei
	ret

; What's done about a disk's error C (bit 0: it was to be written): C 0 to leave it, 1 to try again, 2 to give up
diskerr:
	ld a,c
	and 0FEh
	rrca
	push hl
	add a,diskers and 255
	ld l,a
	ld a,0
	adc a,diskers>>8
	ld h,a
	ld a,(hl)
	pop hl
	ld (LASTER),a
	ld hl,(FNSP)
	push hl
	ld hl,(SYSERR)
	ld a,h
	or a
	jr z,er1
	ld b,(iy+0)
	inc b
	ld a,c
	and 1
	or 8
	ld h,a
	ld a,c
	ex af,af'
	ld c,h
	ld hl,(SYSERR)
	ld a,(LASTER)
	call gprog
	ld c,a			; 1 is to give up, 2 to try again, 3 to leave it
	ld a,3
	sub c
	jr er2
er1:	ld a,(iy+0)
	ld hl,(ERRHAN)
	ld e,(hl)
	inc hl
	ld d,(hl)
	ex de,hl
	call gprog
	ld a,c
er2:	pop hl
	ld (FNSP),hl
	ret
diskers: db 0F8h,0FCh,0FAh,0F3h,0F9h,0FEh,0FDh,0FDh

; DE the sector with entry A of the directory in DCLUS, and C is A. Carry when there's no such; else DE and BC are on
; the stack
dirsect:
	pop hl
	ld (DSRET),hl
	ld hl,(DCLUS)
	inc h
	dec h
	jr nz,ds1
	inc l
	dec l
	jr nz,ds1
	cp (iy+11)
	jr ds5
ds1:	cp 0FFh
ds5:	ccf
	jr nc,ds0
	ld hl,(DSRET)
	jp (hl)
ds0:	push de
	push bc
	ld c,a
	ld hl,(DCLUS)
	ld a,h
	or l
	jr z,ds6
	ld a,c
	rrca
	rrca
	rrca
	rrca
	and 15			; which sector of it
	ld e,a
	ld b,(iy+7)
	jr ds3
ds2:	srl a
ds3:	djnz ds2
	ld b,a			; and which cluster
	inc b
	jr ds7
ds4:	call fatget
	call isend
	jr c,ds8
ds7:	djnz ds4
	call clsect
	ld a,(iy+6)
	and e
	ld e,a
	ld d,0
	add hl,de
	ex de,hl
ds9:	ld hl,(DSRET)
	or a
	jp (hl)
ds6:	ld a,c
	rrca
	rrca
	rrca
	rrca
	and 15
	add a,(iy+17)
	ld e,a
	ld a,0
	adc a,(iy+18)
	ld d,a
	jr ds9
ds8:	pop bc
	pop de
	ld hl,(DSRET)
	scf
	jp (hl)
; Carry when HL is no cluster
isend:	ld a,h
	or a
	jr nz,ie1
	ld a,l
	cp 2
	ret
ie1:	cp 0Fh
	ccf
	ret nc
	ld a,l
	cp 0F8h
	ccf
	ret
; HL the first sector of cluster HL
clsect:	push de
	dec hl
	dec hl
	ld b,(iy+7)
	jr cs3
cs2:	add hl,hl
cs3:	djnz cs2
	ld e,(iy+12)
	ld d,(iy+13)
	add hl,de
	pop de
	ret

; A free entry of the directory in DCLUS: A and HL. A directory that isn't the root gets longer when it has to. Carry when
; there's no room
newent:	ld b,0
ne1:	ld a,b
	call dirent
	jr c,ne2
	ld a,(hl)
	or a
	jr z,ne3
	cp 0E5h
	jr z,ne3
	inc b
	jr ne1
ne3:	ld a,b
	or a
	ret
ne2:	ld a,b
	inc a
	scf
	ret z
	ld hl,(DCLUS)
	ld a,h
	or l
	scf
	ret z
ne4:	ld d,h
	ld e,l
	call fatget
	call isend
	jr nc,ne4
	ld h,d
	ld l,e
	push de
	call fatfree
	pop de
	ret c
	push bc
	push hl
	ex de,hl
	call fatset
	pop hl
	call zeroclus
	pop bc
	jr ne1
; Nothing but zeros in cluster HL. HL stays
zeroclus:
	push hl
	push hl
	push iy
	call flushd
	pop iy
	ld a,0FFh
	ld (DSDRV),a
	ld hl,(DIRBUF)
	ld bc,512
	call clear
	pop hl
	call clsect
	ex de,hl
	ld b,(iy+6)
	inc b
zc1:	push bc
	ld hl,(DIRBUF)
	ld b,1
	ld a,1
	call sectors
	inc de
	pop bc
	djnz zc1
	pop hl
	ret
