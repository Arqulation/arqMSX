; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; The driver's own part for a WD2793, with the registers where Philips has them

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
