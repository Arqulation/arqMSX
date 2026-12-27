; arqMSX's open BIOS: calls and memory in other slots, for the main ROM and an MSX2's sub-ROM
; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

; --- Slots. A slot is E000SSPP: its primary, and its secondary with E

rdslt:
	di
	call slbits
	bit 7,b
	jr nz,rdsub
rdpri:
	call newreg
	ld b,a
	ld a,h
	cp 40h
	ld a,b
	jp c,rdlow
	out (SLTSEL),a
	ld e,(hl)
	ld a,d
	out (SLTSEL),a
	ld a,e
	ret
	part
rdlow:
	call RDPRIM
	ld a,e
	ret
rdsub:
	push hl
	call subset
	ex (sp),hl
	call rdpri
	ex (sp),hl
	ld b,a
	call subput
	pop hl
	ld a,b
	ret
	part

wrslt:
	di
	push de
	call slbits
	bit 7,b
	jr nz,wrsub
	call newreg
	pop bc
	ld e,c
	jr wrpri
wrpri:
	ld b,a
	ld a,h
	cp 40h
	ld a,b
	jp c,WRPRIM
	out (SLTSEL),a
	ld (hl),e
	ld a,d
	out (SLTSEL),a
	ret
	part
wrsub:
	push hl
	call subset
	ex (sp),hl
	call newreg
	pop bc
	ex (sp),hl
	ld e,l
	ex (sp),hl
	push bc
	call wrpri
	ex (sp),hl
	call subput
	pop hl
	pop de
	ret
	part

callf:
	ex (sp),hl
	push af
	push de
	ld a,(hl)
	push af
	pop iy
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	push de
	pop ix
	pop de
	pop af
	ex (sp),hl
	jp calslt
	part

calslt:
	di
	exx
	ex af,af'
	push iy
	pop af
	push ix
	pop hl
	call slbits
	bit 7,b
	jr nz,calsub
	call newreg
	ld e,a
	ld a,d
	push af
	ld a,e
	exx
	jp CLPRIM
	part
calsub:
	call subset
	push hl
	call newreg
	ld hl,calback
	push hl
	ld e,a
	ld a,d
	push af
	ld a,e
	exx
	jp CLPRIM
calback:
	ex af,af'
	exx
	pop hl
	ld a,i			; interrupts stay as what was called left them: programs wait for one after a call
	di
	push af
	in a,(SLTSEL)
	ld d,a
	call subput
	pop af
	jp po,cb1
	ei
cb1:	exx
	ex af,af'
	ret
	part

enaslt:
	di
	call slbits
	bit 7,b
	jr z,enapri
	push hl
	call subset
	pop hl
enapri:
	call newreg
	if INRAM			; (for MSX-DOS: page 0 can go, and AF' isn't used, which programs keep something in)
	out (SLTSEL),a
	ret
	else
	ld b,a
	ld a,h
	cp 40h
	ld a,b
	jr c,enalow
	out (SLTSEL),a
	ret
	part
enalow:
	ex af,af'
	ld a,b
	jp CLPRIM+8
	endif

; What those use comes after them: with MSX-DOS there are programs that load something over the first of all this, and
; call ENASLT then
; For slot A and address HL: B the slot, C the address's part of the slot register, E the slot's bits in it
slbits:
	ld b,a
	ld a,h
	rlca
	rlca
	and 3
	ld e,a
	ld d,0
	push hl
	ld hl,masks
	add hl,de
	ld c,(hl)
	ld a,b
	and 3
	ld e,a
	ld hl,fours
	add hl,de
	ld a,(hl)
	and c
	ld e,a
	pop hl
	ret
	part
masks:	db 3,0Ch,30h,0C0h
fours:	db 0,55h,0AAh,0FFh

; Puts L in the secondary slot register of the primary slot that H has in its top two bits, with the rest of the slot
; register in H too, and notes it. D is the slot register as it is. The stack isn't there while it does
subput:
	call subwr
	push de
	push hl
	ld a,h
	rlca
	rlca
	and 3
	ld e,a
	ld d,0
	ld a,l
	ld hl,SLTTBL
	add hl,de
	ld (hl),a
	pop hl
	pop de
	ret
	part

; The secondary slot of B, for the part C of the register. HL is what subput takes to put it back
subset:
	ld a,b
	rrca
	rrca			; the primary in the top two bits, the secondary in the low two
	ld h,a
	push de
	push hl
	and 3
	ld e,a
	ld d,0
	ld hl,fours
	add hl,de
	ld a,(hl)
	pop hl
	pop de
	and c
	ld l,a
	in a,(SLTSEL)
	ld d,a
	xor h
	and 3Fh
	xor h
	ld h,a
	call subrd
	ld a,c
	cpl
	and b
	or l
	ld l,a
	call subput
	ld l,b
	ret
	part
; D the slot register, A as it is with E's slot in the part C
newreg:
	in a,(SLTSEL)
	ld d,a
	ld a,c
	cpl
	and d
	or e
	ret

calbas:
	ld iy,(EXPTBL-1)
	jp calslt

rslreg:
	in a,(SLTSEL)
	ret
wslreg:
	out (SLTSEL),a
	ret
