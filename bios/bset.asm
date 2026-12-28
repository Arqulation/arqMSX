; arqMSX's open BIOS: BASIC's statements for an MSX2: COLOR=, COLOR SPRITE, SET, GET DATE and TIME, and COPY with pictures
; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; What needs the program's text or variables is here, and the rest is the sub-ROM's

CPB	equ PARM1+16		; COPY: SX, SY, DX, DY, NX, NY, the colour, the direction and the operation
CPFROM	equ PARM1+31		; what from and what to: 0 the screen, 1 an array, 2 a file
CPTO	equ PARM1+32
CPARR	equ PARM1+33		; the array's bytes, and how many
CPLEN	equ PARM1+35
CPROWS	equ PARM1+37		; how many lines there's room for at once
CPBUF	equ PARM1+38
CPDY	equ PARM1+40
CPTEXT	equ PARM1+42
CPB2	equ 0F562h		; (where the sub-ROM wants it)

	local
	chunk
; COLOR alone is COLOR=NEW
colornew:
	push hl
	ld ix,141h
	call extrom
	pop hl
	ret
; COLOR=NEW, RESTORE or (number, red, green, blue)
colorset:
	rst 10h
	cp '('
	jr z,ce1
	ld ix,141h
	cp 94h
	jr z,ce0
	ld ix,145h
	cp 8Ch
	jp nz,synerr
ce0:	push hl
	call extrom
	pop hl
	rst 10h
	ret
ce1:	rst 10h
	call getb
	cp 16
	jp nc,fcer
	push hl
	push af
	ld ix,149h
	call extrom		; what it is now: B red and blue, C green
	ld a,b
	ld hl,CPB
	rrca
	rrca
	rrca
	rrca
	and 7
	ld (hl),a
	inc hl
	ld (hl),c
	inc hl
	ld a,b
	and 7
	ld (hl),a
	pop af
	ld (CPB+3),a
	pop hl
	ld de,CPB
	ld b,3
ce2:	call chrgot
	cp ')'
	jr z,ce4
	rst 8
	db ','
	cp ','
	jr z,ce3
	cp ')'
	jp z,synerr
	push bc
	push de
	call getb
	cp 8
	jp nc,fcer
	pop de
	pop bc
	ld (de),a
ce3:	inc de
	djnz ce2
ce4:	call chrgot
	rst 8
	db ')'
	push hl
	ld hl,CPB
	ld a,(hl)
	add a,a
	add a,a
	add a,a
	add a,a
	inc hl
	ld e,(hl)
	inc hl
	or (hl)
	inc hl
	ld d,(hl)
	ld ix,14Dh
	call extrom
	pop hl
	ret

	chunk
; COLOR SPRITE(n)=colour, and COLOR SPRITE$(n)=16 of them
colorspr:
	ld a,(SCRMOD)
	cp 4
	jp c,fcer
	rst 10h
	sub '$'
	push af
	jr nz,cr1
	rst 10h
cr1:	call chrgot
	rst 8
	db '('
	call getb
	cp 32
	jp nc,fcer
	ld (SPN),a
	rst 8
	db ')'
	rst 8
	db TEQ
	pop af
	jr z,cr2
	call getb
	or a
	jp m,fcer
	push hl
	call spritecolor
	pop hl
	ret
cr2:	call frmevl
	push hl
	call frestr
	ld b,(hl)
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	push de
	push bc
	call sprcolors
	pop bc
	pop de
	ld a,b
	or a
	jr z,cr5
	cp 17
	jr c,cr3
	ld b,16
cr3:	push bc
	ld a,(de)
	call WVRAM
	pop bc
	inc hl
	inc de
	djnz cr3
cr5:	pop hl
	ret

	chunk
setstt:	cp 0C5h			; SCREEN
	jr z,se1
	cp 0C0h			; BEEP
	jr z,se2
	call isdate
	jp nc,setdate
	cp 'A'
	jp z,se3
	cp 'T'
	jp z,se4
	cp 'S'
	jp z,setscroll
	call wordis
	db "P",0
	cp 'A'
	jp z,se5
	call wordis		; PROMPT
	db "ROMPT",0
	call frmevl
	ld a,2
	jp se7
se1:	rst 10h
	push hl
	ld ix,206h
se1b:	call extrom
	pop hl
	ret
se2:	rst 10h			; (the sound, the loudness: what isn't given stays)
	jp z,moerr
	push hl
	ld c,2Ah
	ld ix,1F5h
	call extrom
	pop hl
	ld b,a
	call chrgot
	cp ','
	jr z,sb1
	call sbnum
	add a,a
	add a,a
	ld c,a
	ld a,b
	and 3
	or c
	ld b,a
sb1:	push bc
	call argnext
	pop bc
	jr z,sb2
	jp c,moerr
	call sbchk
	ld c,a
	ld a,b
	and 0Ch
	or c
	ld b,a
sb2:	ld a,b
	push hl
	ld c,2Ah
	ld ix,1F9h
	jr se1b
	chunk
; SET SCROLL across,down,mask,pages: an MSX2+'s. What isn't given stays
setscroll:
	call isplus
	jp c,synerr
	call wordis
	db "SCROLL",0
	call chrgot
	jp z,moerr
	ld b,0
sl1:	cp ','
	jr z,sl2
	push bc
	call getint
	pop bc
	push bc
	push hl
	ld ix,022Ah
	call extrom
	pop hl
	pop bc
	jp c,fcer
sl2:	call chrgot
	ret z
	rst 8
	db ','
	inc b
	bit 2,b
	jr z,sl1
	jp synerr
	chunk
sbnum:	push bc
	call getb
	pop bc
	ld a,e
sbchk:	dec a
	cp 4
	ret c
sebad:	jp fcer
se3:	call wordis
	db "ADJUST",0
	rst 8
	db '('
	call getint
	ld a,d
	push de
	rst 8
	db ','
	call getint
	rst 8
	db ')'
	pop bc
	push hl
	ld d,c
	ld ix,209h
	call extrom
	pop hl
	jr c,sebad
	ret
se4:	call wordis
	db "TITLE",0
	call chrgot
	cp ','
	jr z,titlec
	call frmevl
	xor a
se7:	push af
	push hl
	call frestr
	ld b,(hl)
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	pop hl
	pop af
	push hl
	ex de,hl
	ld ix,203h
	call extrom
	pop hl
; A colour behind it, 1 to 4
titlec:	call argnext
	ret z
	call sbchk
	push hl
	ld c,2Bh
	ld ix,1F9h
	jp se1b
; SET PAGE shown,used
se5:	inc hl
	ld a,(hl)
	cp 'G'
	jr nz,se10
	call wordis
	db "GE",0
	ld de,(DPPAGE)
	ld (CPB),de
	call chrgot
	jp z,moerr
	cp ','
	jr z,se5b
	call getb
	ld (CPB),a
se5b:	call argnext
	jr z,se6
	jr c,se6
	ld (CPB+1),a
se6:	ld a,(SCRMOD)
	ld c,4
	sub 5
	jp c,fcer
	cp 2
	jr c,se6b
	ld c,2
se6b:	ld de,(CPB)
	ld a,d
	cp c
	jp nc,fcer
	ld a,e
	cp c
	jp nc,fcer
	push hl
	ld a,(DPPAGE)
	cp e
	ld (DPPAGE),de
	ld ix,13Dh
	call nz,extrom
	pop hl
	jp chrgot
se10:	jp fcer			; (PASSWORD)

; What's in the text has to be the word behind the call, which can have tokens. A what follows
wordis:	call chrgot
	ex (sp),hl
wi1:	ld a,(hl)
	inc hl
	or a
	jr z,wi2
	ex (sp),hl
	ld c,a
	ld a,(hl)
	call upper
	cp c
	jp nz,synerr
	inc hl
	ex (sp),hl
	jr wi1
wi2:	ex (sp),hl
	jp chrgot
; No carry for DATE or TIME: C is 0 or 1 and HL behind it. A stays, and HL, when it's neither
isdate:	call chrgot
	ld c,1
	cp 0CBh
	jr z,id1
	cp 'D'
	scf
	ret nz
	call wordis
	db "DATE",0
	ld c,0
	or a
	ret
id1:	rst 10h
	or a
	ret
setdate:
	push bc
	call frmevl
	push hl
	call frestr
	ld a,(hl)
	cp 8
	jp nz,synerr
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	pop hl
	pop bc
	push de
	call alarm
	pop de
	push hl
	ex de,hl
	ld ix,1FDh
	call extrom
	pop hl
	jp c,synerr
	ret
; GET DATE and GET TIME, after isdate
getdate:
	push bc
	call ptrnew
	ld a,(VALTYP)
	cp 3
	jp nz,tmerr
	pop bc
	push de
	call alarm
	pop de
	push hl
	push de
	ld a,8
	call makestr
	ld h,d
	ld l,e
	ld ix,200h
	call extrom
	pop de
	push de
	call putstr
	pop de
	ld a,3
	call assign
	pop hl
	ret
; ,A for the alarm: C has 2 more
alarm:	call chrgot
	ret z
	rst 8
	db ','
	rst 8
	db 'A'
	set 1,c
	ret

; --- COPY with a picture: from the screen, an array or a file, to the screen, an array or a file
	chunk
cpoint:	call coord		; a point off the screen is at its edge
	jp JSCALXY
copybox:
	xor a
	ld (LGOP),a
	ld (CPB+13),a
	ld (CPFROM),a
	call chrgot
	cp '('
	jr nz,cb3
	call cpoint
	ld (CPB),bc
	ld (CPB+2),de
	call chrgot
	rst 8
	db 0F2h			; (-)
	call cpoint
	push hl
	push de
	ld hl,CPB
	ld a,4
	call cspan
	pop bc
	ld a,8
	call cspan
	pop hl
	call pageof
	ld (CPB+3),a
	jr cb5
cb3:	call isarr		; an array or a file, and perhaps which way
	ld (CPFROM),a
	call argmay
	jr z,cb4
	jr c,cb4
	cp 4
	jp nc,fcer
	add a,a
	add a,a
	ld (CPB+13),a
cb4:	call chrgot
cb5:	rst 8
	db TTO
	ld b,a
	xor a
	ld (CPTO),a
	ld a,b
	cp '('
	jr nz,cb6
	call cpoint
	ld (CPB+4),bc
	ld (CPB+6),de
	call pageof
	ld (CPB+7),a
	call chrgot
	call nz,operarg
	jr cb7
cb6:	call isarr
	ld (CPTO),a
cb7:	push hl
	ld a,(LGOP)
	ld (CPB+14),a
	ld a,(SCRMOD)
	cp 5
	jp c,fcer
	ld a,(CPTO)
	ld b,a
	ld a,(CPFROM)
	add a,a
	add a,a
	or b
	jr z,cbvv
	dec a
	jr z,cbva
	dec a
	jp z,cbvf
	sub 2
	jr z,cbav
	sub 2
	jr z,cbaf
	sub 2
	jp z,cbfv
	dec a
	jp nz,fcer
; A file to an array
	ld b,1
	call cbopen
	ld de,(CPARR)
	ld hl,(CPLEN)
	call dread
	jr cbdone
cbaf:	ld b,2
	call cbopen
	ld de,(CPARR)
	ld hl,(CPLEN)
	call dwrite
	jp nz,diskfull
cbdone:	call file0
	jp savedone
; The screen to the screen
cbvv:	ld ix,191h
	call cbgo
	pop hl
	ret
; The screen to an array
cbva:	ld hl,(CPB+10)
	call pbytes
	ld bc,4
	add hl,bc
	jp c,fcer
	ex de,hl
	ld hl,(CPLEN)
	or a
	sbc hl,de
	jp c,fcer
	ld hl,(CPARR)
	ld (CPB+4),hl
	ld ix,199h
	jr cbgo2
; An array to the screen
cbav:	ld hl,(CPARR)
	ld (CPB),hl
	ld ix,195h
cbgo2:	call cbgo
	pop hl
	ret
cbgo:	ld hl,CPB
	ld de,CPB2
	push de
	ld bc,15
	ldir
	pop hl
	jp extrom

; Bit A of the direction, and how far from HL's word to BC, in the word 8 on. HL is the next word
cspan:	push af
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	push hl
	ld h,b
	ld l,c
	or a
	sbc hl,de
	jr nc,sp1
	ex de,hl
	ld hl,0
	or a
	sbc hl,de
	pop de
	pop af
	push de
	ld de,CPB+13
	ex de,hl
	or (hl)
	ld (hl),a
	ex de,hl
	jr sp2
sp1:	pop de
	pop af
	push de
sp2:	ex de,hl
	inc de
	pop hl
	push hl
	ld bc,6
	add hl,bc
	ld (hl),e
	inc hl
	ld (hl),d
	pop hl
	ret
; A the page behind a comma, or the one that's in use
pageof:	call argmay
	jr z,pg1
	ret nc
pg1:	ld a,(ACPAGE)
	ret
; As argnext, but Z too when no comma comes next
argmay:	call chrgot
	cp ','
	jp z,argnext
	xor a
	ret
; An array, or a file's name: A is 1 or 2. An array's bytes are in CPARR and CPLEN then
isarr:	call chrgot
	call isalpha
	jr nc,ia1
	push hl
	ld a,1
	ld (SUBFLG),a
	call getname
	xor a
	ld (SUBFLG),a
	ld a,(VALTYP)
	cp 3
	jr z,ia0
	pop de
	push hl
	call findarray
	jp c,fcer
	ld a,(hl)
	ex de,hl
	dec hl
	inc de
ia2:	inc de
	inc de
	dec hl
	dec hl
	dec a
	jr nz,ia2
	ld (CPARR),de
	ld (CPLEN),hl
	pop hl
	call chrgot
	ld a,1
	ret
ia0:	pop hl
ia1:	call fnamed0
	ld a,(FRDEV+1)
	or a
	jp nz,fcer
	ld a,2
	ret
cbopen:	push bc
	call file0
	call closef
	pop bc
	jp openf

; HL = the bytes of HL lines of the picture
pbytes:	ld a,h
	or a
	jp nz,fcer
	ld b,l
	ld hl,0
	ld a,b
	or a
	ret z
	ld de,(CPB+8)
	xor a
by1:	add hl,de
	adc a,0
	djnz by1
	ld c,a
	ld a,(SCRMOD)
	cp 8
	ld a,c
	ret z			; (too many for 8 can't be)
	ld de,1			; 2 points in a byte
	ld b,1
	ld a,(SCRMOD)
	cp 6
	jr nz,by2
	ld e,3			; 4
	inc b
by2:	ld a,c
	add hl,de
	adc a,0
by3:	rra
	rr h
	rr l
	or a
	djnz by3
	ret

; Between the screen and a file, a part at a time: as many lines as there's memory for, but always whole bytes
cbfv:	ld b,1
	call cbopen
	ld de,CPB+8		; its size is at its start
	ld hl,4
	call dread
	call plines
	ld hl,(CPB+6)
	ld (CPDY),hl
cf1:	call cpart
	jr z,cbend
	push hl
	call pbytes
	ld de,(CPBUF)
	inc de
	inc de
	inc de
	inc de
	call dread
	pop de
	ld hl,(CPBUF)
	ld (CPB),hl
	ld bc,(CPB+8)
	ld (hl),c
	inc hl
	ld (hl),b
	inc hl
	ld (hl),e
	inc hl
	ld (hl),d
	push ix
	push de
	ld de,(CPDY)
	ld (CPB+6),de
	ld ix,195h
	call cbgo
	pop de
	ld hl,(CPDY)
	call onward
	ld (CPDY),hl
	pop ix
	jr cf1
cbend:	jp cbdone
cbvf:	ld b,2
	call cbopen
	ld de,CPB+8
	ld hl,4
	call dwrite
	jr nz,cffull
	call plines
	ld hl,(CPB+2)
	ld (CPDY),hl
cf2:	call cpart
	jr z,cbend
	ld de,(CPB+10)
	ld (CPB+10),hl
	push de
	push hl
	push ix
	ld hl,(CPDY)
	ld (CPB+2),hl
	ld hl,(CPBUF)
	ld (CPB+4),hl
	ld ix,199h
	call cbgo
	pop ix
	ld hl,(CPB+10)
	call pbytes
	ld de,(CPBUF)
	inc de
	inc de
	inc de
	inc de
	call dwrite
	pop de
	pop hl
	ld (CPB+10),hl
	jr nz,cffull
	ld hl,(CPDY)
	call onward
	ld (CPDY),hl
	jr cf2
cffull:	jp diskfull
; HL is DE lines further on, up or down
onward:	ld a,(CPB+13)
	and 8
	jr nz,ow1
	add hl,de
	ret
ow1:	or a
	sbc hl,de
	ret
; The next part's plines: HL, and Z when there's nothing left. CPB+10 has what's left after it
cpart:	ld hl,(CPB+10)
	ld a,h
	or l
	ret z
	ld a,(CPROWS)
	ld e,a
	ld d,0
	or a
	sbc hl,de
	jr nc,pt1
	add hl,de
	ex de,hl
	ld hl,0
pt1:	ld (CPB+10),hl
	ex de,hl
	or 1
	ret
; CPBUF and CPROWS
plines:	ld hl,(STREND)
	ld (CPBUF),hl
	ex de,hl
	ld hl,-600
	add hl,sp
	or a
	sbc hl,de
	jp c,omerr
	push hl
	ld hl,4			; four lines are always whole bytes
	call pbytes
	ld a,h
	or l
	jp z,fcer
	ex de,hl
	pop hl
	ld b,0
ln1:	or a
	sbc hl,de
	jr c,ln2
	inc b
	ld a,b
	cp 60
	jr c,ln1
ln2:	ld a,b
	or a
	jp z,omerr
	add a,a
	add a,a
	ld (CPROWS),a
	ret
