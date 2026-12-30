; arqMSX's open BIOS: power on, until there's RAM. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Which slot has RAM at the top, before there's any to use: B is the primary, D the secondary register for it, and C 0
; while only 16 KB will do
	if MSX2
xcold:
	endif
	im 1
	ld a,82h
	out (PPICTL),a
	ld a,50h
	out (PORTC),a
	xor a
	out (SLTSEL),a
	out (0FFh),a
	inc a
	out (0FEh),a
	inc a
	out (0FDh),a
	inc a
	out (0FCh),a
	ld c,0
cd0:	ld b,0
cd1:	ld a,b
	rrca
	rrca
	out (SLTSEL),a
	ld hl,0FFFFh
	ld e,(hl)
	ld (hl),0C0h		; (slot 0's own can be expanded: this stays where it is)
	ld a,(hl)
	cp 3Fh
	jr nz,cd2
	ld (hl),40h
	ld a,(hl)
	cp 0BFh
	jr z,cd3
cd2:	ld (hl),0F0h		; (a RET P that a program runs into)
	ld d,0
	ld ix,cd6
	jr ramhere
	part
cd3:	ld d,0
cd4:	ld hl,0FFFFh
	ld (hl),d
	ld ix,cd5
	jr ramhere
cd5:	jr z,cdfound
	ld a,d
	add a,40h
	ld d,a
	jr nz,cd4
	ld hl,0FFFFh
	ld (hl),0
	jr cd7
	part
cd6:	jr z,cdfound
cd7:	inc b
	ld a,b
	cp 4
	jr nz,cd1
	ld a,c
	xor 1
	ld c,a
	jr cd0
; Z when there's RAM in page 3, then to IX
ramhere:
	ld hl,0C000h
	ld a,c
	or a
	jr z,rh1
	ld hl,0E000h
rh1:	ld a,(hl)
	cpl
	ld (hl),a
	cp (hl)
	cpl
	ld (hl),a
	jr nz,rh2
	ld hl,0F380h
	ld a,(hl)
	cpl
	ld (hl),a
	cp (hl)
	cpl
	ld (hl),a
rh2:	jp (ix)
	part

cdfound:
	ld sp,0F380h
	ld hl,0F380h
	push de
	push bc
	ld de,0F381h
	ld bc,0C7Eh
	ld (hl),0
	ldir
	ex af,af'
	ld (0FD99h),a
	ld hl,HOOKS
	ld de,HOOKS+1
	ld bc,HOOKEND-HOOKS-1
	ld (hl),0C9h
	ldir
	if MSX2
	in a,(SLTSEL)		; (it's in the third part)
	push af
	and 0CFh
	out (SLTSEL),a
	endif
	ld hl,workinit
	ld de,RDPRIM
	ld bc,workend-workinit
	ldir
	if MSX2
	pop af
	out (SLTSEL),a
	endif
	ld a,(2Ch)
	and 0F0h
	jr nz,cd8
	ld a,39			; (in Japan)
	ld (LINL40),a
	ld a,7
	ld (BDRCLR),a
cd8:
	pop bc
	pop de
; Which primary slots have others in them
	ld hl,EXPTBL
	ld c,0
cx1:	push hl
	push de
	in a,(SLTSEL)
	ld d,a
	and 3Fh
	ld e,a
	ld a,c
	rrca
	rrca
	or e
	ld hl,0FFFFh
	out (SLTSEL),a
	ld b,(hl)
	ld (hl),0C0h
	ld a,(hl)
	cp 3Fh
	jr nz,cx2
	ld (hl),40h
	ld a,(hl)
	cp 0BFh
	jr nz,cx2
	ld a,b
	cpl
	ld (hl),a
	ld b,a
	ld a,d
	out (SLTSEL),a
	ld e,80h
	jr cx3
	part
cx2:	ld (hl),b
	ld a,d
	out (SLTSEL),a
	ld e,0
	ld b,e
cx3:	ld a,e
	pop de
	pop hl
	ld (hl),a
	push hl
	inc hl
	inc hl
	inc hl
	inc hl
	ld (hl),b
	pop hl
	inc hl
	inc c
	ld a,c
	cp 4
	jr nz,cx1
