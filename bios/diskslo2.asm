; arqMSX's open BIOS: the rest of diskslot.asm. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
	cpl
	and 0F3h
	or l
	ld (0FFFFh),a
	ld l,a
	ld a,b
	and 3
	push de
	ld e,a
	ld d,0
	ld a,l
	ld hl,SLTTBL
	add hl,de
	pop de
	ld (hl),a
rsl2:	ld a,b
	and 3
	add a,a
	add a,a
	ld l,a
	ld a,c
	and 0F3h
	or l
	out (SLTSEL),a
rsl3:	pop af
	jp po,rsl1
	ei
rsl1:	pop hl
	pop bc
	pop af
	ret
rsl4:	push de
	ld a,b
	ld h,40h
	call 24h
	pop de
	jr rsl3
