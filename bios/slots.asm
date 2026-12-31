; arqMSX's open BIOS: calls and memory in other slots, for the main ROM and an MSX2's sub-ROM
; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

; --- Slots. A slot is E000SSPP: its primary, and its secondary with E

rdslt:
	if INSUB
	ex af,af'
	ld a,h
	cp 40h
	jr c,rdmain
	ex af,af'
	endif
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
	if INSUB
; Where the sub-ROM is itself: the main ROM reads it, as this would be gone when both are in the same primary slot
rdmain:	push ix
	ld ix,0Ch
	ld de,rdmain1
	push de
	di
	in a,(SLTSEL)
	push af
	and 0FCh
	ld e,a
	ld a,(EXPTBL)
	and 3
	or e
	jp CLPRIM
rdmain1:
	pop ix
	ret
	endif
	low
rdlow:
	call RDPRIM
	ld a,e
	ret
rdsub:
	if MSX2
	if INSUB+INRAM
	else
	call isown
	jr nz,rdsub1
	ld c,b
	jp own
rdsub1:
	endif
	endif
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
	low
; Page 0 of slots 0-1 to 0-3, when this ROM is slot 0-0's: it would go from under itself, so page 1 does it. C is the slot,
; without its bit 7 to write, and E what's read or written. There's no stack meanwhile
	if MSX2
	if INSUB+INRAM
	else
	chunk 4000h
own:	in a,(SLTSEL)
	ld d,a
	and 30h
	out (SLTSEL),a
	ld a,(0FFFFh)
	cpl
	ld b,a
	and 0F3h
	ld (0FFFFh),a
	jp own1
	chunk 4000h
ownend:	ld a,b
	ld (0FFFFh),a
	ld a,d
	out (SLTSEL),a
	ld a,e
	ret
; Z when it's one of those, for slot B and what slbits says
	chunk 4000h
isown:	ld a,c
	cp 3
	ret nz
	ld a,b
	and c
	ret nz
	ld a,b
	and 0Ch
	sub 1
	sbc a,a
	ret
	endchunk
	endif
	endif

	if INRAM-1
	include "slotwr.asm"
	low
	include "callf.asm"
	if INSUB=0
	if MSX2
; BASIC's PAINT for the sub-ROM's 266Eh
calpaint: ld ix,59E3h
	endif
	endif
	endif
	low

calbas:	ld iy,(EXPTBL-1)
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
	low
calsub:
	call subset
	push hl
	push hl			; (Kanji BASIC counts on how deep it is from here: it changes where a hook returns to)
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
	pop hl
	pop hl
	ld a,i			; interrupts stay as what was called left them: programs wait for one after a call
	di
	push af
	in a,(SLTSEL)
	ld d,a
	call subput
	ld b,d			; (a disk's program lies over BASIC's stack, and an interrupt's registers get into it: these two are RET NZ and RET P there)
	ld c,0C0h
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
	low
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
	if INRAM
	else
enalow:
	ex af,af'
	ld a,b
	jp CLPRIM+8
	endif
	low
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
	low

	if MSX2
	if INSUB+INRAM
	else
	chunk 4000h
	endif
	endif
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
	low
	if MSX2
	if INSUB+INRAM
	else
	endchunk
	endif
	endif
; D the slot register, A as it is with E's slot in the part C
newreg:
	in a,(SLTSEL)
	ld d,a
	ld a,c
	cpl
	and d
	or e
	ret

rslreg:
	in a,(SLTSEL)
	ret
wslreg:
	out (SLTSEL),a
	ret
