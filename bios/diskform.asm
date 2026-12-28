; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Formatting: 80 tracks of nine sectors on one side or both, a boot sector that starts MSX-DOS, the FATs and the directory

choice:	ld hl,sides
	ret
sides:	db "1 - Single sided",13,10,"2 - Double sided",13,10,0

; D the drive, A the choice. Carry when it goes wrong, and A how
dskfmt:	dec a
	cp 2
	ld b,a
	ld a,12
	ccf
	ret c
	ld a,d
	cp 2
	ccf
	ld a,12
	ret c
	ld a,b
	add a,0F8h
	ld (DVMEDIA),a
	ld a,d
	ld (DVDRV),a
	ld hl,0FFFFh		; whatever was known of the disk isn't true anymore
	ld a,l
	ld (DSDRV),a
	ld (BSDRV),a
	inc hl
	ld (FRESH),hl
	xor a
	ld (BSDIRT),a
	ld (DSDIRT),a
	ld (DVTRK),a
	ld a,d
	push iy
	call selnum
	jr c,fm1
	call fatp
	ld (hl),0
	dec hl
	ld (hl),0
fm1:	pop iy
fm2:	xor a
	ld (DVSIDE),a
fm3:	call onetrk
	ret c
	ld a,(DVMEDIA)
	and 1
	jr z,fm4
	ld hl,DVSIDE
	ld a,(hl)
	xor 1
	ld (hl),a
	jr nz,fm3
fm4:	ld hl,DVTRK
	inc (hl)
	ld a,(hl)
	cp 80
	jr c,fm2
; The boot sector, with what's different for one side
	ld hl,first
	ld de,(SECBUF)
	push de
	ld bc,firste-first
	ldir
	ld bc,512-(firste-first)
	call fm8
	pop ix
	if TURBO
	call volnum
	endif
	ld c,2
	ld a,(DVMEDIA)
	ld (ix+21),a
	rrca
	jr c,fm5
	ld (ix+19),0D0h		; 720 sectors
	ld (ix+20),2
	ld (ix+22),c
	ld (ix+26),1
	jr fm6
fm5:	inc c
fm6:	ld de,0
	call fm9
	ret c
; Two FATs of C sectors, and seven of nothing for the directory
	ld b,2
fm7:	push bc
	call blank
	ld hl,(SECBUF)
	ld a,(DVMEDIA)
	ld (hl),a
	inc hl
	ld (hl),0FFh
	inc hl
	ld (hl),0FFh
	pop bc
	push bc
	call fm9
	call nc,blank
	pop bc
	ret c
	push bc
	dec c
	call many
	pop bc
	ret c
	djnz fm7
	ld c,7
many:	push bc
	call fm9
	pop bc
	ret c
	dec c
	jr nz,many
	or a
	ret
blank:	push de
	ld de,(SECBUF)
	ld bc,512
	call fm8
	pop de
	or a
	ret
; BC zeros at DE
fm8:	xor a
	ld (de),a
	inc de
	dec bc
	ld a,b
	or c
	jr nz,fm8
	ret
; The buffer to sector DE, and DE is the next
fm9:	push de
	ld a,(DVMEDIA)
	ld c,a
	ld b,1
	ld hl,(SECBUF)
	ld a,(DVDRV)
	scf
	call dskio
	pop de
	inc de
	ret

	if TURBO
; One track
onetrk:	call gotrk
	ret c
	ld hl,(SECBUF)		; each sector's track, side, number and size
	ld b,9
	ld c,1
ft1:	ld a,(DVTRK)
	ld (hl),a
	inc hl
	ld a,(DVSIDE)
	ld (hl),a
	inc hl
	ld (hl),c
	inc hl
	ld (hl),2
	inc hl
	inc c
	djnz ft1
	ld hl,(SECBUF)
	ld a,i
	push af
	di
	ld a,4Dh
	call fput
	call unit
	ld a,2
	call fput
	ld a,9
	call fput
	ld a,50h
	call fput
	ld a,0E5h
	call fput
	ld de,FDRMSR
	ld bc,36*256+1
	jp atw1			; the rest is as with a sector
	else
; One track. What it's made of is put down first, as how many of which byte
onetrk:	call gotrk
	ret c
	push bc
	ld de,(SECBUF)
	ld hl,tkhead
	ld bc,sectr-tkhead
	ldir
	xor a
ft1:	inc a
	push af
	push de
	ld hl,sectr
	ld bc,last-sectr
	ldir
	pop ix
	ld (ix+11),a
	ld a,(DVTRK)
	ld (ix+7),a
	ld a,(DVSIDE)
	ld (ix+9),a
	pop af
	cp 9
	jr c,ft1
	ld hl,last
	ld bc,laste-last
	ldir
	pop bc
	ld hl,(SECBUF)
	ld a,i
	push af
	di
	ld de,FDLINE
	ld a,0F0h
	or c
	ld b,(hl)
	inc hl
	ld c,(hl)
	inc hl
	push bc
	call command
	pop bc
ft2:	ld a,(de)
	rlca
	jr nc,ft3
	rlca
	jr c,ft2
	jp at3			; the rest is as with a sector
ft3:	ld a,c
	ld (FDCDAT),a
	djnz ft2
	ld b,(hl)
	inc hl
	ld c,(hl)
	inc hl
	jr ft2
; F5h and F6h are the marks' bytes, F7h the two of the checksum; 0 times is 256
tkhead:	db 80,4Eh,12,0,3,0F6h,1,0FCh,50,4Eh
sectr:	db 12,0,3,0F5h,1,0FEh,1,0,1,0,1,0,1,2,1,0F7h,22,4Eh
	db 12,0,3,0F5h,1,0FBh,0,0E5h,0,0E5h,1,0F7h,80,4Eh
last:	db 0,4Eh,0,4Eh,0,4Eh,0,4Eh	; (until the track is full)
laste:
	endif

; The first 256 bytes of a disk, which go to C000h
first:	phase 0C000h
	db 0EBh,0FEh,90h,"arqMSX  "
	dw 512
	db 2
	dw 1
	db 2
	dw 112,1440
	db 0F9h
	dw 3,9,2,0
	if TURBO
	jr bs0
	db "VOL_ID",0		; (MSX-DOS 2 knows a disk by the number behind it)
bsvol:	db 0,0,0,0
	ds 0C030h-$,0
bs0:
	endif
	ret nc
	ld (bs3+1),de
	ld (hl),bserr and 255
	inc hl
	ld (hl),bserr/256
bs1:	ld sp,(0F674h)
	ld de,bsfcb
	ld c,15
	call BDOS
	inc a
	jr z,bs3
	ld de,100h
	ld c,26
	call BDOS
	ld hl,1
	ld (bsfcb+14),hl
	ld h,3Fh
	ld de,bsfcb
	ld c,39
	call BDOS
	jp 100h
bs2:	ld de,bsmsg
	ld c,9
	call BDOS
	ld c,7
	call BDOS
	jr bs1
bs3:	call 0
	jp 4022h
bserr:	dw bs2
bsmsg:	db 13,10,"Disk error. A key tries it again",13,10,"$"
bsfcb:	db 0,"MSXDOS  SYS"
	ds 25,0
	dephase
firste:

; What FORMAT asks, and then it does it
format:	ld hl,which
	call text
	call answer
	and 0DFh
	sub 'A'
	ld hl,DRIVES
	cp (hl)
	jr nc,format
	ld d,a
	push de
fo1:	ld hl,sides
	call text
	ld hl,ask
	call text
	call answer
	sub '0'
	jr z,fo1
	cp 3
	jr nc,fo1
	push af
	ld hl,strike
	call text
	call answer
	pop af
	pop de
	call dskfmt
	ld hl,done
	jr nc,text
	ld hl,failed
	or a
	jr nz,text
	ld hl,protect
text:	ld a,(hl)
	or a
	ret z
	call outch
	inc hl
	jr text
answer:	call conin
	push af
	ld a,13
	call outch
	ld a,10
	call outch
	pop af
	ret
which:	db 13,10,"Which drive, A or B? ",0
ask:	db "? ",0
strike:	db "All that's on it will be gone. Strike a key when ready ",0
done:	db "Format complete",13,10,0
failed:	db "It can't be formatted",13,10,0
protect: db "Write protected",13,10,0
