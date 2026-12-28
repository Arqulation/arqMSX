; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; MSX-DOS 2's kernel: the mapper's routines, which are in memory, and how it all starts
	local

mapcode:
	phase MAPCOD
	jp extb			; (from 7F09h)
allseg:	push hl
	push de
	ld c,a
	ld a,b
	and 70h
	cp 10h			; (only another mapper)
	jr z,as2
	ld a,(MAPVAR+1)
	ld e,a
	ld d,0
	ld hl,SEGTAB
	ld a,c
	or a
	jr nz,as3
as1:	ld a,(hl)
	or a
	jr z,as5
	inc hl
	inc d
	dec e
	jr nz,as1
as2:	scf
	jr as9
as3:	add hl,de
as4:	dec hl
	dec e
	ld a,(hl)
	or a
	jr z,as6
	ld a,e
	or a
	jr nz,as4
	jr as2
as5:	ld a,(PROC)
	inc a
	ld (hl),a
	ld a,d
	ld hl,MAPVAR+4
	jr as7
as6:	ld (hl),0FFh
	ld a,e
	ld hl,MAPVAR+3
as7:	inc (hl)
	ld hl,MAPVAR+2
	dec (hl)
	ld e,a
	ld a,b
	or a
	jr z,as8
	ld a,(MAPVAR)
as8:	ld b,a
	ld a,e
	or a
as9:	pop de
	pop hl
	ret
freseg:	push hl
	push de
	ld e,a
	ld a,(MAPVAR+1)
	dec a
	cp e
	jr c,as9
	ld d,0
	ld hl,SEGTAB
	add hl,de
	ld a,(hl)
	or a
	jr z,as2
	ld (hl),d
	inc a
	ld hl,MAPVAR+4
	jr nz,fs1
	dec hl
fs1:	dec (hl)
	ld hl,MAPVAR+2
	inc (hl)
	or a
	jr as9
rdseg:	di
	push hl
	push bc
	ld b,a
	res 6,h
	set 7,h
	ld a,(P2SEG)
	ld c,a
	ld a,b
	out (0FEh),a
	ld b,(hl)
	ld a,c
	out (0FEh),a
	ld a,b
	pop bc
	pop hl
	ret
wrseg:	di
	push hl
	res 6,h
	set 7,h
	out (0FEh),a
	ld (hl),e
	ld a,(P2SEG)
	out (0FEh),a
	pop hl
	ret
calls:	exx
	ex af,af'
	pop hl
	ld d,(hl)
	inc hl
	ld c,(hl)
	inc hl
	ld b,(hl)
	inc hl
	push hl
	push bc
	pop ix
	jr cg1
calseg:	exx
	ex af,af'
	push iy
	pop de
cg1:	push ix
	pop hl
	call getph
	push hl
	push af
	ld a,d
	call putph
	ex af,af'
	exx
	call cgix
	exx
	ex af,af'
	pop af
	pop hl
	call putph
	ex af,af'
	exx
	ret
cgix:	jp (ix)
putph:	bit 7,h
	jr nz,pu1
	bit 6,h
	jr nz,putp1
putp0:	ld (P0SEG),a
	out (0FCh),a
	ret
putp1:	ld (P1SEG),a
	out (0FDh),a
	ret
pu1:	bit 6,h
	ret nz
putp2:	ld (P2SEG),a
	out (0FEh),a
putp3:	ret
getph:	bit 7,h
	jr nz,ge1
	bit 6,h
	jr nz,getp1
getp0:	ld a,(P0SEG)
	ret
getp1:	ld a,(P1SEG)
	ret
ge1:	bit 6,h
	jr nz,getp3
getp2:	ld a,(P2SEG)
	ret
getp3:	ld a,(P3SEG)
	ret
; EXTBIO
extb:	push af
	ld a,d
	or a
	jr z,ex2
	cp 4
	jr nz,ex1
	ld a,e
	dec a
	jr z,ex3
	dec a
	jr z,ex4
ex1:	pop af
	ret
ex2:	or e
	jr nz,ex1
	ld a,b			; which devices there are
	push bc
	push de
	ld e,4
	call 14h
	pop de
	pop bc
	inc hl
	jr ex1
ex3:	pop af
	ld a,(MAPVAR)
	ld hl,MAPVAR
	ret
ex4:	pop af
	ld a,(MAPVAR)
	ld b,a
	ld a,(MAPVAR+2)
	ld c,a
	ld hl,MAPJMP
	ld a,(MAPVAR+1)
	ret
; F37Dh, with IX for those that have something there. And what CP/M calls its BIOS
bdos2:	ld (FNIX),ix
	push ix
	push iy
	rst 30h
bd2slt:	db 0
	dw 7F03h		; (bdosg)
	pop iy
	pop ix
	ld ix,(FNIX)		; (the same but after 1Bh)
	ret
bdos3:	ld (FNIX),ix
	push ix
	push iy
	rst 30h
bd3slt:	db 0
	dw 7F06h		; (bdosh)
	pop iy
	pop ix
	ld ix,(FNIX)		; (the same but after 1Bh)
	ret
bios2:	push ix
	push iy
	rst 30h
bi2slt:	db 0
	dw 7F00h
	pop iy
	pop ix
	ret
	ds SEGTAB-$
	dephase
mapend:
mapjs:	dw allseg,freseg,rdseg,wrseg,calseg,calls,putph,getph,putp0,getp0,putp1,getp1,putp2,getp2,putp3,getp3

; Everything as it is before a disk starts. Nothing happens when there are fewer than eight segments
init2:	call segs
	ret c
	push af
	ld hl,D2A0
	ld bc,D2VEND-D2A0
	call clear
	ld hl,mapcode
	ld de,MAPCOD
	ld bc,mapend-mapcode
	ldir
	ld hl,mapjs
	ld de,MAPJMP
	ld b,16
in1:	ld a,0C3h
	ld (de),a
	inc de
	ldi
	inc bc
	ldi
	inc bc
	djnz in1
	pop af
	ld (MAPVAR+1),a
	sub 10
	ld (MAPVAR+2),a		; the first four, the last four, which an R800 can have the ROMs in, and two for this
	ld l,a
	ld h,0
	ld de,SEGTAB+4
	add hl,de
	ld b,6
in2:	ld (hl),0FFh
	inc hl
	djnz in2
	add a,4
	ld (D2SEG),a
	ld hl,SEGTAB
	ld b,4
in3:	ld (hl),0FFh
	inc hl
	djnz in3
	ld a,10
	ld (MAPVAR+3),a
	ld a,(RAMAD3)
	ld (MAPVAR),a
	ld a,3
	ld hl,P0SEG
in4:	ld (hl),a
	inc hl
	dec a
	jp p,in4
	ld a,(ROMSLT)
	ld (bd2slt),a
	ld (bd3slt),a
	ld (bi2slt),a
	ld hl,D2A0
	ld (DSKLOW),hl
	ld (HIMEM),hl		; (MSXDOS2.SYS goes right below)
	ld a,0F7h
	ld (EXTBIO),a
	ld a,(ROMSLT)
	ld (EXTBIO+1),a
	ld hl,7F09h		; (Kanji BASIC takes the slot and the address out of the hook, to go on there)
	ld (EXTBIO+2),hl
	ld hl,bdos3
	ld (BDOS+1),hl
	ld hl,bdos2		; (MSXDOS2.SYS's own)
	ld (0F37Bh),hl
	ld hl,bios2
	ld (0F378h),hl
; The drives' FATs go to the segment, and its tables are empty
	ld hl,SFATA
	ld (DPBA+19),hl
	ld hl,SFATB
	call onedrv
	jr nz,in5
	ld hl,SFATA
in5:	ld (DPBB+19),hl
	ld hl,ramdpb
	ld de,DPBH
	ld bc,21
	ldir
	ld a,(D2SEG)
	out (0FEh),a
	ld hl,8000h
	ld bc,4000h
	call clear
	ld hl,SMAP
	ld bc,PROCS*64
	ld a,0FFh
	call fill
	ld a,1
	out (0FEh),a
	call standard
	ld a,23h
	ld (DOS2),a
	ld (VERIFY),a
	ld a,5
	ld (BUFN),a
	ret
; How many segments there are in the memory's slot, 64 at most: A, and carry when there are too few
segs:	di
	in a,(0FEh)
	push af
	xor a
	out (0FEh),a
	ld hl,0BFFFh
	ld b,(hl)
	ld a,8
sg1:	ld c,a
	out (0FEh),a
	ld d,(hl)
	ld a,b
	cpl
	ld (hl),a
	xor a
	out (0FEh),a
	ld a,(hl)
	ld e,a
	ld a,c
	out (0FEh),a
	ld (hl),d
	xor a
	out (0FEh),a
	ld (hl),b
	ld a,e
	cp b
	ld a,c
	jr nz,sg2
	add a,a
	cp SEGMAX
	jr nz,sg1
sg2:	ld c,a
	pop af
	out (0FEh),a
	ei
	ld a,c
	cp 16
	ret

; MSXDOS2.SYS from the root of the disk that starts, where MSX-DOS programs are. It comes back when there's none
sysname2: db "A:\MSXDOS2.SYS",0
load2:	push ix
	push iy
	ld (FNSP),sp
	ld hl,sysname2
	ld de,PBUF
	ld bc,15
	ldir
	xor a
	ld (FNA),a
	ld de,PBUF
	call fopen		; (it comes back from here when there's none)
	push bc
	ld hl,(DOSTOP)
	ld de,-0B00h
	add hl,de
	ld de,100h
	call fread
	pop bc
	call fclose
	xor a
	ld (80h),a
	ld h,a
	ld l,a
	ld (SYSERR),hl
	ld (SYSEND),hl
	inc a
	ld (BOOTDR),a
	ld (DOSRAN),a
	ld hl,STACK2
	ld (SYSSTK),hl
	ld sp,0C1F8h
	ei
	ld hl,100h
	jp ggone
