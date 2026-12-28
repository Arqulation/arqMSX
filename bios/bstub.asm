; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
	chunk
; PUT: a sprite or a record
putstt:	cp 0C7h			; (SPRITE)
	jp z,putsprite
	if MSX2
	cp 'K'
	jp z,putkanji
	endif
pt1:	jp putrec
	if MSX2
	chunk
; PUT KANJI (x,y),code,colour,operation,mode
putkanji:
	inc hl
	ld a,(hl)
	dec hl
	call upper
	cp 'A'
	jp nz,pt1
	call wordis
	db "KANJI",0
	cp ','
	call nz,coord
	rst 8
	db ','
	jp z,moerr
	call getint
	push de
	ld a,(FORCLR)
	call colorarg
	call nz,operarg
	call argnext
	jr z,pk1
	jr nc,pk2
pk1:	xor a
pk2:	pop bc
	push hl
	ld ix,1BDh
	call extrom		; (carry: not on this screen, or no such mode)
	pop hl
	ret nc
	jp fcer
	endif
attrfn:	call 0FE1Ch		; (H.ATTR)

	if MSX2=0
setstt:
	endif
	jp fcer
; What others give BASIC
cmdstt:	call 0FE0Dh		; (H.CMD)
	jp fcer
iplstt:	call 0FE03h		; (H.IPL)
	jp fcer
