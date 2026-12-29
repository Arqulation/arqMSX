; arqMSX's open BIOS: BASIC's CALL, whose statements are the cartridges' own. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; A cartridge at 4000h says at 4004h where its statements are. It's called with the name in PROCNM and HL behind it, and
; comes back with carry when that isn't one of them, else with HL where the program goes on

PROCNM	equ 0FD89h
	local
; What FD22h has the address of, for one who has another ROM in place of this one's first half
	chunk 4000h
bascall:
	push hl
	ld hl,(0FD22h)
	ex (sp),hl
	ret
	chunk
callstt:
	ld a,(hl)
	cp '_'
	jr z,cl1
	cp 0CAh
	jr nz,cl2
cl1:	rst 10h
cl2:	ld de,PROCNM
	ld b,16
	call chrgot
	jp z,synerr
cl3:	ld a,(hl)
	or a
	jr z,cl4
	cp ':'
	jr z,cl4
	cp '('
	jr z,cl4
	call upper
	ld (de),a
	inc de
	inc hl
	djnz cl3
	jp synerr
cl4:	dec de			; (what's behind the name isn't of it: TURBO ON (...) )
	ld a,(de)
	cp ' '
	jr z,cl4
	inc de
	xor a
	ld (de),a
	push hl
	ld de,SLTATR+1
	ld bc,2000h		; the slot, the primary one's in bits 2 and 3 for now, and in B how many pages are left
cl5:	ld a,(de)
	and 20h
	jp z,cl6
	pop hl
	push hl
	push de
	push bc
	call clslot
	pop bc
	push bc
	push hl
	ld hl,4004h
	bit 0,b
	jr z,cl8
	ld h,80h
cl8:	jp cl9
	chunk
cl9:	push af
	call rdslt
	ld e,a
	pop af
	push af
	push de
	inc hl
	call rdslt
	pop de
	ld d,a
	pop af
	pop hl
	push de
	pop ix
	push af
	pop iy
	ld b,0			; (some take it for that)
	call calslt
	ei
	pop bc
	pop de
	jp nc,cl7
cl6:	inc de			; the next page, or the next slot's
	dec b
	bit 0,b
	jp nz,cl5
	jp cla
	chunk
cla:	inc de
	inc de
	inc c
	ld a,b
	or a
	jp nz,cl5
	if MSX2
	pop hl			; the RAM disk's?
	ld ix,20Fh
	call extrom
	ret nc
	endif
	jp synerr
cl7:	pop af
	ret
; C as a slot's number, in A
clslot:	push hl
	ld a,c
	rrca
	rrca
	and 3
	ld e,a
	ld d,0
	ld hl,EXPTBL
	add hl,de
	ld a,(hl)
	and 80h
	or e
	ld e,a
	ld a,c
	and 3
	rlca
	rlca
	or e
	pop hl
	ret
