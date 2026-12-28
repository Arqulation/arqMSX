; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; What a turbo R's disk drive adds to BASIC, with MSX-DOS 2's kernel: CALL CHDRV("A:"), CHDIR("path"), MKDIR("path"),
; RMDIR("path") and RAMDISK([size][,variable]), which gives how large it is in KB
BLET	equ 0F7F6h
STBUF	equ 0F55Eh+128		; a name with a 0 behind it (in what a line's typed to)
	local
; HL is behind the name, and that's on the stack for a carry
chdrv:	call twokern
	call pathst
	ld de,(STBUF)
	ld a,(STBUF+2)
	or a
	jr nz,cv1
	ld a,d
	cp ':'
	jr nz,cv1
	ld a,e
	call upper
	sub 'A'
	jr c,cv1
	ld e,a
	push hl
	push de
	ld c,18h		; is it there?
	call kern
	pop de
	ld b,e
	inc b
cv2:	srl h
	rr l
	djnz cv2
	pop hl
	jr nc,cv1
	push hl
	ld a,e
	cp 8
	jr nc,cv1
	ld c,0Eh
	call kern
	pop hl
	or a
	ret
cv1:	ld e,62			; (no such drive)
	ld a,(STBUF)
	or a
	jp nz,sterr
	ld e,56
	jp sterr
chdirs:	ld c,5Ah
	jr dirst
mkdirs:	ld bc,1044h
	jr dirst
rmdirs:	ld c,4Dh
dirst:	call twokern
	push bc
	call pathst
	pop bc
	ld a,(STBUF)
	or a
	jr z,cv1
	push hl
	ld a,c
	cp 4Dh
	jr nz,ds1
	push bc			; (only a directory)
	xor a
	ld de,STBUF
	ld c,50h
	call kern
	pop bc
	or a
	jr nz,ds2
	bit 4,l
	ld a,0D7h
	jr z,ds2
ds1:	xor a
	ld de,STBUF
	call kern
	or a
ds2:	pop hl
	ret z
kernerr:			; the kernel's error A in BASIC
	ld hl,bascodes
ke1:	ld c,(hl)
	inc hl
	inc c
	jr z,ke2
	dec c
	cp c
	ld e,(hl)
	inc hl
	jr nz,ke1
	jr sterr
ke2:	ld e,69
sterr:	ld ix,406Fh
	jp 159h
bascodes:
	db 0D7h,53,0D6h,74,0DBh,62,0DAh,56,0D9h,56,0D8h,56,0CCh,73,0CBh,65,0D0h,65,0D5h,67,0D4h,66,0BCh,75,0F8h,68,0FCh,70
	db 0D3h,65,0D1h,60,0CAh,64,0CEh,56,0CFh,56,0CDh,65,0DEh,7,0FFh

ramst:	call twokern
	call pcopen
	call pcspace
	ld de,0FFFFh
	cp ','
	jr z,rs1
	ld ix,BVAL
	call 159h
	push hl
	ld ix,BINT
	call 159h
	pop hl
	ld de,(BLET+2)
	bit 7,d
	jr z,rs1
	ld e,5
	jr sterr
rs1:	push hl
	ld b,0FFh		; how large is it?
	ld a,d
	inc a
	jr z,rs5
	ld a,d
	or e
	ld b,a
	jr z,rs5
	ld hl,15		; the segments that it takes
	add hl,de
	ld b,4
rs3:	srl h
	rr l
	djnz rs3
	ld a,h
	or a
	ld b,l
	jr z,rs4
	ld b,0FEh
rs4:	ld a,b
	cp 0FFh
	jr nz,rs5
	dec b
rs5:	pop hl			; (nothing's done when what comes behind it is wrong)
	push hl
	push bc
	call pcspace
	pop bc
	cp ','
	jr z,rs6
	cp ')'
	jp nz,pcsyn
rs6:	ld c,68h
	call kern
	or a
	jp nz,kernerr
	pop hl
	push bc
	call pcspace
	pop bc
	cp ','
	jr nz,rs9
	push bc
	inc hl
	ld ix,BVAR
	call 159h
	pop bc
	push hl
	ld l,b
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	call letint
	pop hl
rs9:	jp pcclose
; HL to the variable at DE, of the kind that VALTYP says
letint:	push de
	ld (BLET+2),hl
	ld a,(0F663h)
	push af
	ld a,2
	ld (0F663h),a
	pop af
	cp 2
	jr z,li1
	cp 3
	ld e,13
	jp z,sterr
	push af
	cp 4
	ld ix,BSNG
	jr z,li2
	ld ix,BDBL
li2:	call 159h
	pop af
li1:	pop de
	cp 2
	ld hl,BLET+2
	jr z,li3
	ld hl,BLET
li3:	ld c,a
	ld b,0
	ldir
	or a
	ret
BSNG	equ 2FB2h
BINT	equ 2F8Ah		; DAC as a whole number

; ("text") at HL to STBUF, 64 letters at most
pathst:	call pcopen
	ld ix,BVAL
	call 159h
	push hl
	ld ix,67D0h		; FRESTR
	call 159h
	ld a,(hl)
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	ex de,hl
	ld de,STBUF
	cp 64
	jr c,ps1
	ld a,63
ps1:	or a
	jr z,ps2
	ld c,a
	ld b,0
	ldir
ps2:	xor a
	ld (de),a
	pop hl
	jp pcclose
; Without the kernel there are no such statements
twokern: ld a,(DOS2)
	or a
	ret nz
	pop af
	scf
	ret
; Function C of the kernel
kern:	push ix
	push iy
	call gate
	pop iy
	pop ix
	ret
