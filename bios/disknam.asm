; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; BASIC's names with MSX-DOS 2's directories. The name goes on without its path, and with a letter that says both the
; drive and in which of the kernel's two places the directory is: two, for COPY has two names
	local
NMFIB	equ STBUF+64
FILFOR	equ 0F72Eh		; BASIC's FRDEV: turbo.asm puts there 0FEh for FILES, 0FDh where a directory is no file
; H.PARD: E letters at HL
pardh:	ld a,(DOS2)
	or a
	ret z
	ld a,e
	or a
	jr nz,pd1
	ld a,(FILFOR)
	cp 0FEh
	ld e,56
	jp z,sterr
	ld e,0
	ret
pd1:	push bc
	ld (NMAT),hl
	ld a,e
	cp 63
	jr c,pd2
	ld e,62
pd2:	ld a,e
	ld (NMLEN),a
	ld a,(FILFOR)
	cp 0FCh
	jp z,pdnew
	ld b,e			; a device's isn't a file
	ld c,0
pd3:	ld a,(hl)
	inc hl
	cp ':'
	jr z,pd4
	inc c
	djnz pd3
	jr pd5
pd4:	dec c
	jp nz,pd20
pd5:	ld a,(FILFOR)
	ld (NMFOR),a
	xor a
	ld (FILFOR),a
	call nmcopy
	call lastit
	call itemok
	ld a,(hl)
	or a
	jr z,pd9		; (only a directory)
pd6:	ld a,(hl)
	inc hl
	cp '*'
	jr z,pd9
	cp '?'
	jr z,pd9
	or a
	jr nz,pd6
	ld bc,1040h
	call nmfind
	or a
	jr nz,pd7
	ld a,(NMFOR)
	cp 0FDh
	jr z,pd9
	ld c,a
	ld a,(NMFIB+14)
	and 10h
	jr z,pd9
	ld a,c
	cp 0FEh
	ld e,73
	jp nz,sterr
	ld hl,(NMAT)		; FILES of a directory
	ld a,(NMLEN)
	ld e,a
	ld d,0
	add hl,de
	ld (NMITEM),hl
	call nmcopy
	ld a,'\'
	ld (de),a
	inc de
	jr pd11
pd7:	cp 0D7h
	jr z,pd9
	cp 0D8h
	jr z,pd9
	cp 0D9h
	jp nz,kernerr
; The last item goes, and the directory is where all of its files would be
pd9:	call nmcopy
	call lastit
	push hl
	ld de,STBUF
	or a
	sbc hl,de
	ld de,(NMAT)
	add hl,de
	ld (NMITEM),hl
	pop de
	ld a,(NMFOR)
	cp 0FEh
	jr z,pd11
	dec de			; (without a path there's nothing to do)
	ld a,(de)
	inc de
	cp '\'
	jp nz,pd20
pd11:	call nmdir
	or a
	jr z,pd12
	cp 0D7h
	jp nz,kernerr
pd12:	ld de,(DCLUS)
	ld a,(NMFOR)
	cp 0FEh
	jr z,pd15
	ld a,(DRVN)		; is it the drive's current one? Then it's as if it hadn't been said
	add a,a
	add a,(CWDC-2) and 255
	ld l,a
	ld a,0
	adc a,(CWDC-2)>>8
	ld h,a
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	or a
	sbc hl,de
	ld c,0
	jr z,pd17
pd15:	call dirplc
	jr nz,pd16
	ld a,(DRVN)
	ld hl,NMLAST
	cp (hl)
	jr z,pd17		; the same as the last one's
pd16:	ld a,(DIRNEW)		; or the other place
	xor 1
	ld (DIRNEW),a
	call dirplc
	ld (hl),d
	dec hl
	ld (hl),e
	ld a,(DRVN)
	ld (NMLAST),a
pd17:	ld a,(DRVN)
	add a,c
	add a,'A'-1
	ld hl,STBUF
	ld (hl),a
	inc hl
	ld (hl),':'
	inc hl
	ex de,hl
	ld hl,(NMAT)		; what's left of it
	ld a,(NMLEN)
	ld c,a
	ld b,0
	add hl,bc
	ld bc,(NMITEM)
	or a
	sbc hl,bc
	ld b,h
	ld c,l
	ld a,c
	push bc
	ld hl,(NMITEM)
	or a
	jr z,pd14
	ldir
pd14:	pop bc
	ld a,c
	add a,2
	ld e,a
	ld hl,STBUF
	pop bc
	ret
pd20:	ld hl,(NMAT)
	ld a,(NMLEN)
	ld e,a
	pop bc
	ret
; NAME's new name has no drive and no directory
pdnew:	ld b,e
pn1:	ld a,(hl)
	inc hl
	cp ':'
	jr z,pn2
	cp '\'
	jr z,pn2
	djnz pn1
	jr pd20
pn2:	ld e,56
	jp sterr
; The place that was used last: HL behind its first byte, C what goes with the drive, and Z when it's DE's
dirplc:	ld hl,DIRO
	ld a,(DIRNEW)
	ld c,8
	or a
	jr z,dp1
	inc hl
	inc hl
	ld c,16
dp1:	ld a,(hl)
	inc hl
	cp e
	ret nz
	ld a,(hl)
	cp d
	ret
; Error 56 for letters and lengths that it can't have, at HL
itemok:	push hl
	ld bc,0C00h		; B how many can still come, C 0 before the dot
	ld a,(hl)
	or a
	jr z,io9
	cp '.'			; (. and .. are directories)
	jr z,io9
io1:	ld a,(hl)
	inc hl
	or a
	jr z,io9
	cp '.'
	jr nz,io2
	ld a,c
	or a
	jr nz,pn2
	ld bc,401h
	jr io1
io2:	cp '<'
	jr z,pn2
	cp '>'
	jr z,pn2
	cp '|'
	jr z,pn2
	cp 7Fh
	jr z,pn2
	inc a
	jr z,pn2
	djnz io1
	jr pn2
io9:	pop hl
	ret
; The name to STBUF, with a 0; DE is where that is
nmcopy:	ld hl,(NMAT)
	ld a,(NMLEN)
	ld c,a
	ld b,0
	ld de,STBUF
	ldir
	xor a
	ld (de),a
	ret
; HL where the last item in STBUF starts
lastit:	ld hl,STBUF
	ld a,(STBUF+1)
	cp ':'
	jr nz,la1
	inc hl
	inc hl
la1:	ld d,h
	ld e,l
la2:	ld a,(hl)
	inc hl
	or a
	jr z,la3
	cp '\'
	jr nz,la2
	jr la1
la3:	ex de,hl
	ret
; Any file of the directory in STBUF, up to DE: DCLUS, DRVN and WPATH are that one's then
nmdir:	ld hl,anyf
	ld bc,4
	ldir
	ld bc,1640h
	call nmfind
	ld hl,(WHOLE)		; (the directory's name only)
	ld (hl),0
	ret
nmfind:	push ix
	push iy
	ld ix,NMFIB
	ld (FNIX),ix
	ld de,STBUF
	call gate
	pop iy
	pop ix
	ret
anyf:	db "*.*",0
; H.FILE: the drive and the directory of the files that come
fileh:	ld a,(FILFOR)
	cp 9
	jr nc,fh1
	ld de,STBUF
	call nmdir
fh1:	ld a,(DRVN)
	add a,'A'-1
	call nmout
	ld a,':'
	call nmout
	ld a,'\'
	call nmout
	ld hl,WPATH
fh2:	ld a,(hl)
	or a
	jr z,fh3
	call nmout
	inc hl
	jr fh2
fh3:	ld a,13
	call nmout
	ld a,10
nmout:	push hl
	push de
	push bc
	push ix
	push iy
	ld ix,18h
	call 159h
	pop iy
	pop ix
	pop bc
	pop de
	pop hl
	ret
