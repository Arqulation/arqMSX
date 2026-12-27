; arqMSX's open BIOS: BASIC's program text, a token at a time. The sub-ROM's RENUM has this too. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

	local
	chunk
; Line DE: C and Z when it's there, at BC, and the one after it is at HL. Else BC is where it would be; Z at the end
fndlin:	ld hl,(TXTTAB)
fndfrom:
	ld b,h
	ld c,l
	ld a,(hl)
	inc hl
	or (hl)
	dec hl
	ret z
	inc hl
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	rst 20h
	ld h,b
	ld l,c
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ccf
	ret z
	ccf
	ret nc
	jr fndfrom
; Over one thing in a program, whatever its bytes: Z and nothing done at the line's end
	chunk
skiptok:
	ld a,(hl)
	or a
	ret z
	inc hl
	cp 0FFh
	jr z,st1
	cp TREM
	jr z,st5
	cp TDATA
	jr z,todata
	cp '"'
	jr z,st4
	cp 20h
	jr nc,st9
	cp 0Bh
	jr c,st9
	cp 0Fh
	jr z,st1
	jr c,st2
	cp 1Ch
	jr z,st2
	jr c,st9
	cp 1Dh
	jr z,st3
	cp 1Fh
	jr nz,st9
	inc hl
	inc hl
	inc hl
	inc hl
st3:	inc hl
	inc hl
st2:	inc hl
st1:	inc hl
st9:	or a
	ret
st4:	ld a,(hl)
	or a
	jr z,st8
	inc hl
	cp '"'
	jr nz,st4
	jr st9
st5:	ld a,(hl)
	or a
	jr z,st8
	inc hl
	jr st5
st8:	inc a
	ret
; HL to the statement's end, over strings
todata:	ld a,(hl)
	or a
	jr z,st8
	cp ':'
	jr z,st8
	inc hl
	cp '"'
	jr nz,todata
td1:	ld a,(hl)
	or a
	jr z,st8
	inc hl
	cp '"'
	jr nz,td1
	jr todata

