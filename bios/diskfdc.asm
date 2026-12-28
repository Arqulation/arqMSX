; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; The driver's own part for the turbo R's controller, Toshiba's TC8566AF: NEC's uPD765A with registers for the drives

FDRCHG	equ 7FF1h		; bits 4 and 5 low: that drive's disk was changed
FDRDOR	equ 7FF2h		; the drive, bit 2 not to reset, bits 4 and 5 the motors
FDRTC	equ 7FF3h		; in twos, a value and that it's to be set; the first is the end of a transfer
FDRMSR	equ 7FF4h		; bit 7: it's ready for a byte, bit 6: one from it, bit 5: a sector's
FDRDAT	equ 7FF5h

; A to it
fput:	push af
fpu1:	ld a,(FDRMSR)
	and 0C0h
	cp 80h
	jr nz,fpu1
	pop af
	ld (FDRDAT),a
	ret
; A from it
fget:	ld a,(FDRMSR)
	and 0C0h
	cp 0C0h
	jr nz,fget
	ld a,(FDRDAT)
	ret
; The drive and side as commands have them
unit:	push hl
	ld hl,DVDRV
	ld a,(DVSIDE)
	add a,a
	add a,a
	or (hl)
	pop hl
	jr fput
; A millisecond, whichever processor it is: the system timer's high byte counts them
milli:	push bc
	in a,(0E7h)
	ld b,a
mi1:	in a,(0E7h)
	cp b
	jr z,mi1
	pop bc
	ret

; The head to DVTRK and DVSIDE: carry when it can't
gotrk:
	call spin
	ret c
	call trackp
	ld a,(hl)
	cp 0FFh
	jr nz,at1
	push hl
	ld a,7			; to track 0
	call fput
	xor a
	call fput2
	call arrived
	pop hl
	ld (hl),0FFh
	ld a,6
	ret c
	xor a
	ld (hl),a
at1:	ld b,a
	ld a,(DVTRK)
	cp b
	ret z
	ld (hl),a
	push af
	ld a,0Fh
	call fput
	call unit
	pop af
	call fput
	call arrived
	ld a,6
	ret c
	ld b,15			; and it has to settle
at2:	call milli
	djnz at2
	or a
	ret
fput2:	ld a,(DVDRV)
	jr fput
; Waits for the head to be there: carry when it isn't
arrived:	ld a,8
	call fput
	call fget
	cp 80h
	jr z,arrived		; (nothing to tell of yet)
	ld b,a
	call fget
	ld a,b
	and 20h
	jr z,arrived		; (that was about a drive that became ready)
	ld a,b
	and 0D0h
	ret z
	scf
	ret

; Tries it once
attempt:
	call gotrk
	ret c
	ld hl,(DVAT)
	ld a,i
	push af
	di
	ld a,(DVRW)
	or a
	ld a,46h
	jr z,atr0
	ld a,45h
atr0:	call fput
	call unit
	ld a,(DVTRK)
	call fput
	ld a,(DVSIDE)
	call fput
	ld a,(DVSECN)
	call fput
	ld a,2
	call fput
	ld a,(DVSECN)		; the last one on the track, to it
	call fput
	ld a,1Bh
	call fput
	ld a,0FFh
	call fput
	ld de,FDRMSR
	ld bc,2
	ld a,(DVRW)
	or a
	jr nz,atw1
atr1:	ld a,(de)
	rlca
	jr nc,atr1
	and 40h
	jr z,at3
	ld a,(FDRDAT)
	ld (hl),a
	inc hl
	djnz atr1
	dec c
	jr nz,atr1
	jr at3
atw1:	ld a,(de)
	rlca
	jr nc,atw1
	and 40h
	jr z,at3
	ld a,(hl)
	ld (FDRDAT),a
	inc hl
	djnz atw1
	dec c
	jr nz,atw1
at3:	ld a,3
	ld (FDRTC),a
	dec a
	ld (FDRTC),a
	call results
	pop af
	jp po,at4
	ei
at4:	ld a,240
	ld (MOTOR),a
	ld a,d
	and 0C8h
	jr nz,at5
	ld a,(DVDRV)
	ld hl,FRESH
	add a,l
	ld l,a
	ld (hl),120
	or a
	ret
at5:	bit 3,d			; the book's numbers for what's wrong
	ld a,2
	scf
	ret nz
	bit 1,e
	ld a,0
	scf
	ret nz
	bit 5,e
	ld a,4
	scf
	ret nz
	ld a,e
	and 5
	ld a,8
	scf
	ret nz
	ld a,12
	scf
	ret
; What it says at the end: D its ST0 and E its ST1
results:
	call fget
	ld d,a
	call fget
	ld e,a
	ld b,5
rs1:	call fget
	djnz rs1
	ret

; The drive is chosen and turns: carry and 2 when there's no disk in it
spin:	ld a,(DVDRV)
	ld hl,DRIVE
	cp (hl)
	ld (hl),a
	jr nz,sp1
	ld a,(MOTOR)
	or a
	jr nz,sp2
sp1:	ld a,(FDRUP)		; the first time, how fast its head goes and that it's without DMA
	cp 5Ah
	jr z,sp4
	xor a
	ld (FDRDOR),a
	ld a,4
	ld (FDRDOR),a
	ld a,5Ah
	ld (FDRUP),a
	ld a,3
	call fput
	ld a,0DFh
	call fput
	ld a,3
	call fput
sp4:	ld a,(DVDRV)
	or a
	ld a,14h
	jr z,sp5
	ld a,25h
sp5:	ld (FDRDOR),a
sp2:	ld a,240
	ld (MOTOR),a
	ld de,600		; milliseconds
sp3:	ld a,4
	call fput
	call fput2
	call fget
	and 20h
	ret nz
	call milli
	dec de
	ld a,d
	or e
	jr nz,sp3
	call motoroff
	ld a,2
	scf
	ret

motoroff:
	xor a
	ld (MOTOR),a
	ld a,(DRIVE)
	and 1
	or 4
	ld (FDRDOR),a
	ret
