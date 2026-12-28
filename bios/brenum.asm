; arqMSX's open BIOS: BASIC's RENUM, in the sub-ROM where there is one. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Carry when the numbers can't be

	local
	chunk
renumber:
	ld hl,(RSTEP)
	ld a,h
	or l
	scf
	ret z
	ld de,(RFROM)		; those before it have to stay below the new ones
	call fndlin
	push bc
	ld de,(RNEW)
	call fndlin
	pop hl
	push hl
	or a
	sbc hl,bc
	jr z,rn3b
	jr nc,rn15
rn3b:	pop hl
	push hl
	ld de,(RNEW)
rn4b:	ld a,(hl)		; and there's to be a number for each
	inc hl
	or (hl)
	jr z,rn5b
	dec hl
	call nextline
	push hl
	ld hl,(RSTEP)
	add hl,de
	ex de,hl
	pop hl
	jr nc,rn4b
rn15:	pop hl
	scf
	ret
; The numbers in the program: each one that's there becomes what it'll be
rn5b:	ld hl,(TXTTAB)
rn6b:	ld a,(hl)
	inc hl
	or (hl)
	jp z,rn10
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld (DATLIN),de
rn7b:	ld a,(hl)
	cp 0Eh
	jr z,rn8c
	call skiptok
	jr nz,rn7b
	inc hl
	jr rn6b
rn8c:	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	push hl
	ld a,d
	or e
	jr z,rn9b
	call fndlin
	jr nc,rn9c
	ld hl,(RFROM)
	ex de,hl
	rst 20h
	jr c,rn9b		; (one that stays)
	ld h,b
	ld l,c			; how many from the first on
	ld de,(RNEW)
	ld bc,(RFROM)
	push hl
	push de
	ld d,b
	ld e,c
	call fndlin
	pop de
	ld h,b
	ld l,c
	pop bc
rn11:	or a
	sbc hl,bc
	add hl,bc
	jr z,rn12
	call nextline
	push hl
	ld hl,(RSTEP)
	add hl,de
	ex de,hl
	pop hl
	jr rn11
rn12:	pop hl
	ld (hl),d
	dec hl
	ld (hl),e
	inc hl
	push hl
rn9b:	pop hl
	inc hl
	jr rn7b
rn9c:	push hl
	if INSUB
	ld ix,1B0h
	call bmain
	else
	call renerr
	endif
	pop hl
	jr rn9b
; And then the lines' own
rn10:	pop hl
	ld de,(RNEW)
rn13:	ld a,(hl)
	inc hl
	or (hl)
	jr z,rn14
	dec hl
	push hl
	inc hl
	inc hl
	ld (hl),e
	inc hl
	ld (hl),d
	pop hl
	call nextline
	push hl
	ld hl,(RSTEP)
	add hl,de
	ex de,hl
	pop hl
	jr rn13
rn14:	or a
	ret
nextline:
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ret
; The program's jumps have their lines' numbers again, not their addresses. DE and BC stay
	chunk
numbers:
	ld hl,PTRFLG
	bit 0,(hl)
	ret z
	ld (hl),0
	push bc
	push de
	ld hl,(TXTTAB)
nb1:	ld a,(hl)
	inc hl
	or (hl)
	jr z,nb5
	inc hl
	inc hl
	inc hl
nb2:	ld a,(hl)
	cp 0Dh
	jr z,nb3
	call skiptok
	jr nz,nb2
	inc hl
	jr nb1
nb3:	ld (hl),0Eh
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	push hl
	ld hl,3
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	pop hl
	ld (hl),d
	dec hl
	ld (hl),e
	inc hl
	inc hl
	jr nb2
nb5:	pop de
	pop bc
	ret
