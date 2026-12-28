; arqMSX's open BIOS: BASIC's files on devices that cartridges have. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; A cartridge says 6 bytes from its start where it does its devices, up to four. It's asked for a name in PROCNM with A FFh,
; and has carry when that isn't its own, or its number of 0 to 3. A file's device is then that with the cartridge's place
; times 4: 1 to CFh, as those that BASIC has itself are above and a disk is 0

	local
	chunk
; C letters at HL are a device's name: A which, or carry
devfind:
	ld a,c			; (none before the : isn't one either)
	dec a
	cp 15
	ccf
	ret c
	ld b,c
	ld de,PROCNM
dv1:	ld a,(hl)
	call upper
	ld (de),a
	inc hl
	inc de
	djnz dv1
	xor a
	ld (de),a
	ld hl,SLTATR
	ld bc,4000h
dv2:	bit 6,(hl)
	jr z,dv3
	push hl
	push bc
	ld d,c
	ld a,0FFh
	scf
	call devcall
	pop bc
	pop hl
	jr c,dv3
	or c
	ret
dv3:	inc hl
	ld a,c
	add a,4
	ld c,a
	djnz dv2
	scf
	ret
; Device D does A with what's in C, E and HL. What it has in A and F comes back
	chunk
devcall:
	push hl
	push bc
	push de
	push af
	ld a,d
	and 3
	ld (0FD99h),a
	ld a,d
	rrca
	rrca
	ld l,a
	and 3
	rrca
	rrca
	ld h,a			; its page
	ld a,l
	and 0Ch
	ld e,a
	ld a,d
	rlca
	rlca
	and 3
	ld c,a
	ld b,0
	ld a,l
	push hl
	ld hl,EXPTBL
	add hl,bc
	ld a,(hl)
	pop hl
	and 80h
	or e
	or c
	ld c,a			; its slot
	ld l,6
	call slotword
	push de
	pop ix
	ld b,c
	push bc
	pop iy
	pop af
	pop de
	pop bc
	pop hl
	call calslt
	ei
	ret
; Carry when IX's file is on one
cartdev:
	ld a,(ix+4)
	dec a
	cp 0CFh
	ret
; IX's file: its device does A, with C
devio:	push hl
	push de
	push bc
	push ix
	ld d,(ix+4)
	ld e,(ix+0)
	push ix
	pop hl
	call devcall
	pop ix
	pop bc
	pop de
	pop hl
	ret
; EOF, LOC, LOF and FPOS: IX the file, and A what it's open for. One on a cartridge's device is asked for by B, and then
; its answer's in DAC already and the function's done
	chunk
fposfn:	ld b,16
	call dvfn
	jp fcer
dvfn:	push bc
	call fdac
	pop bc
	call cartdev
	ld a,(ix+0)
	ret nc
	pop hl
	ld a,b
	jp devio
