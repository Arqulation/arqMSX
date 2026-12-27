; arqMSX's open BIOS: the MSX2's RAM disk, MEM: to BASIC. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; It has blocks of 256 bytes in the RAM of 0000h to 7FFFh, each known by its address's upper half. The first three are its
; own: at 0000h a byte for each block, 0 when it's free, FFh for a file's last one and else the next one; at 0100h 32
; files' names of 11 letters, the first block, two bytes of length, and whether it's open.
; This is in the sub-ROM, and asks the main ROM's BASIC by the places that MSXs have some of its routines at

MEMBLK	equ 0FD0Ah		; how many blocks there are with those three, 0 for no RAM disk
MEMBYT	equ 0FD0Bh		; one byte of it on its way
MEMRUN	equ 0FD0Ch		; (21 bytes: what copies has to be out of its way)
MEMVEC	equ 0FD22h		; where in BASIC to call
MEMDIR	equ 0100h
MEMNUM	equ 32
MFMODE	equ PARM1+75		; (FRFLAG+1: what openf opens for)
MFNAME	equ FILNAM
MFNAM2	equ FILNM2
	local
; A what to do with the file at HL: 0 open, 1 close, 2 the first BC bytes of its buffer go, 3 it's filled, 16 LOF, 33 LOC
memfile:
	push hl
	pop ix
	ld e,a
	ld a,(MEMBLK)
	or a
	ld a,70
	jp z,mferr
	ld a,e
	or a
	jp z,mopen
	dec a
	jr z,mclose
	dec a
	jp z,mwrite
	dec a
	jp z,mread
	cp 13
	jr z,mlof
; LOC: how much has been read or written
	bit 0,(ix+0)
	jr z,mlof
	ld h,(ix+8)
	ld l,(ix+6)
	bit 0,(ix+5)
	jr nz,mfint
	dec h
	jr mfint
mlof:	call mentry
	ld de,12
	add hl,de
	call peekw
	ex de,hl
	bit 0,(ix+0)
	jr nz,mfint
	ld e,(ix+6)
	ld d,0
	add hl,de
mfint:	ld (DAC+2),hl
	ld a,2
	ld (VALTYP),a
	ret
mentry:	ld l,(ix+1)
	ld h,(ix+2)
	ret
mclose:	call mentry
	ld de,14
	add hl,de
	xor a
	jp poke

mopen:	ld a,(MFMODE)
	cp 4
	ld a,58
	jp z,mferr
	call mfind
	jr nz,mo5
	push hl
	ld de,14
	add hl,de
	call peek
	or a
	ld a,54
	jp nz,mferr
	pop hl
	ld a,(MFMODE)
	cp 2
	call z,mempty
	jr mo6
mo5:	ld a,(MFMODE)
	cp 2
	ld a,53
	jp nz,mferr
	ld hl,MEMDIR
	ld b,MEMNUM
mo1:	call peek
	or a
	jr z,mo2
	ld de,16
	add hl,de
	djnz mo1
	ld a,67
	jp mferr
mo2:	push hl
	ld de,MFNAME
	call mname
	xor a
	ld b,5
mo4:	call poke
	inc hl
	djnz mo4
	pop hl
mo6:	ld (ix+1),l
	ld (ix+2),h
	ld de,14
	add hl,de
	ld a,1
	call poke
	ld a,(MFMODE)
	ld (ix+0),a
	cp 8
	ret nz
; For more: what's in a last block that isn't full goes back to the buffer
	ld (ix+0),2
	call mentry
	ld de,11
	add hl,de
	call peek
	or a
	ret z
	ld c,a
	ld b,0			; the one before it
mo7:	call mlink
	inc a
	jr z,mo8
	dec a
	ld b,c
	ld c,a
	jr mo7
mo8:	ld (ix+7),c
	inc hl
	call peek
	or a
	ret z
	ld (ix+6),a
	xor a
	call poke
	push hl
	push bc
	ld h,c
	ld l,0
	call mbuf
	ld bc,256
	call mcopy
	pop bc
	pop hl
	ld (ix+7),b
	ld d,0
	call msetl
	ld c,b
	ld d,0FFh
	ld a,b
	or a
	jr nz,msetl
	dec hl			; (it was the only one)
	jp poke
; The next one after block C
mlink:	push hl
	ld h,0
	ld l,c
	call peek
	pop hl
	ret
; which becomes D
msetl:	push hl
	ld h,0
	ld l,c
	ld a,d
	call poke
	pop hl
	ret
mbuf:	push ix
	pop de
	push hl
	ld hl,9
	add hl,de
	ex de,hl
	pop hl
	ret

mwrite:	ld (ix+6),0
	push bc
	call mroom
	ld a,66
	jp nz,mferr
	ld d,0FFh
	call msetl
	ld d,c
	ld c,(ix+7)
	ld (ix+7),d
	ld a,c
	or a
	jr z,mw1
	call msetl
	jr mw2
mw1:	call mentry
	push de
	ld de,11
	add hl,de
	pop de
	ld a,d
	call poke
mw2:	pop bc
	push de
	call mentry
	ld de,12
	add hl,de
	call peekw
	push hl
	ld h,b
	ld l,c
	add hl,de
	ex de,hl
	pop hl
	ld a,d
	call poke
	dec hl
	ld a,e
	call poke
	pop hl
	ld l,0
	call mbuf
	ex de,hl
	jp mcopy
; Z, and C a block that's free
mroom:	ld a,(MEMBLK)
	ld c,a
mr1:	dec c
	ld a,c
	cp 2
	jr z,mr2
	call mlink
	or a
	jr nz,mr1
	ret
mr2:	or a
	ret

mread:	inc (ix+8)
	ld c,(ix+7)
	ld a,c
	inc a
	jr z,md3
	dec a
	jr z,md1
	call mlink
	jr md2
md1:	call mentry
	ld de,11
	add hl,de
	call peek
	or a
	jr nz,md2
	dec a
md2:	ld (ix+7),a
	inc a
	jr z,md3
	dec a
	ld h,a
	ld l,0
	ld c,a
	push bc
	call mbuf
	ld bc,256
	call mcopy
	pop bc
	call mlink
	inc a
	ret nz
	call mentry		; what marks the end's behind it
	ld de,12
	add hl,de
	call peek
	or a
	ret z
	ld e,a
	jr md4
md3:	ld e,0
md4:	ld d,0
	push de
	call mbuf
	pop hl
	add hl,de
	ld (hl),1Ah
	ret
; BC bytes from HL to DE, with the RAM that's at C000h at 0000h and 4000h too
mcopy:	push bc
	push de
	push hl
	ld hl,mrun
	ld de,MEMRUN
	ld bc,mrunend-mrun
	ldir
	in a,(SLTSEL)
	ld (MEMRUN+mrun4-mrun+1),a
	call mlow
	ld (MEMRUN+1),a
	ld a,d			; (MLOW leaves the primary slot in it)
	ld hl,EXPTBL
	ld c,a
	ld b,0
	add hl,bc
	bit 7,(hl)
	jr z,mk1
	ld a,(0FFFFh)
	cpl
	ld (MEMRUN+mrun3-mrun+1),a
	call mlow
	ld (MEMRUN+mrun2-mrun+1),a
	jr mk2
mk1:	ld hl,MEMRUN+mrunend-mrun	; nothing to switch: it goes behind
	ld (MEMRUN+mrun2-mrun+3),hl
	ld (MEMRUN+mrun3-mrun+3),hl
mk2:	pop hl
	pop de
	pop bc
	di
	call MEMRUN
	ei
	ret
; A with its lowest four bits twice the highest two, which D gets
mlow:	ld e,a
	rlca
	rlca
	and 3
	ld d,a
	add a,a
	add a,a
	or d
	ld d,a
	ld a,e
	and 0F0h
	or d
	push af
	ld a,d
	and 3
	ld d,a
	pop af
	ret
mrun:	ld a,0
	out (SLTSEL),a
mrun2:	ld a,0
	ld (0FFFFh),a
	ldir
mrun3:	ld a,0
	ld (0FFFFh),a
mrun4:	ld a,0
	out (SLTSEL),a
	ret
mrunend:

; A byte of it, and two to DE. The others stay
peek:	push hl
	push de
	push bc
	ld de,MEMBYT
	ld bc,1
	call mcopy
	pop bc
	pop de
	pop hl
	ld a,(MEMBYT)
	ret
poke:	push hl
	push de
	push bc
	push af
	ld (MEMBYT),a
	ex de,hl
	ld hl,MEMBYT
	ld bc,1
	call mcopy
	pop af
	pop bc
	pop de
	pop hl
	ret
peekw:	call peek
	ld e,a
	inc hl
	call peek
	ld d,a
	ret
; Z, and HL the file that has MFNAME's name
mfind:	ld hl,MEMDIR
	ld b,MEMNUM
mf1:	push hl
	push bc
	ld de,MFNAME
	ld b,11
mf2:	call peek
	ld c,a
	ld a,(de)
	cp c
	jr nz,mf3
	inc hl
	inc de
	djnz mf2
	pop bc
	pop hl
	ret
mf3:	pop bc
	pop hl
	ld de,16
	add hl,de
	djnz mf1
	ld a,h
	or a
	ret
; The one at HL is called what's at DE
mname:	ld b,11
mn1:	ld a,(de)
	call poke
	inc de
	inc hl
	djnz mn1
	ret
; and has nothing in it now
mempty:	push hl
	ld de,11
	add hl,de
	call peek
	ld b,3
mp1:	push af
	xor a
	call poke
	inc hl
	pop af
	djnz mp1
	or a
	jr z,mp3
mp2:	ld c,a
	call mlink
	ld d,0
	push af
	call msetl
	pop af
	inc a
	jr z,mp3
	dec a
	jr mp2
mp3:	pop hl
	ret

; --- CALL MEMINI, MFILES, MKILL and MNAME: PROCNM has the name, and HL's behind it. Carry when it's none of them
memcall:
	push hl
	ld hl,mcalls
mc1:	ld de,0FD89h
mc2:	ld a,(de)
	cp (hl)
	jr nz,mc3
	inc hl
	inc de
	or a
	jr nz,mc2
	ld e,(hl)
	inc hl
	ld d,(hl)
	pop hl
	ld bc,mcend
	push bc
	push de
	dec hl
	jp bnext
mcend:	or a
	ret
mc3:	ld a,(hl)
	inc hl
	or a
	jr nz,mc3
	inc hl
	inc hl
	ld a,(hl)
	or a
	jr nz,mc1
	pop hl
	scf
	ret
mcalls:	db "MEMINI",0
	dw memini
	db "MFILES",0
	dw mfiles
	db "MKILL",0
	dw mkill
	db "MNAME",0
	dw mrename
	db 0

; BASIC's own, by where MSXs have them
bnext:	ld ix,4666h		; CHRGTR
	jr bbasic
bprint:	push hl
	push de
	push bc
	ld ix,18h		; OUTDO
	call bmain
	pop bc
	pop de
	pop hl
	ret
mferr:	ld e,a
	ld ix,406Fh
bbasic:	ld (MEMVEC),ix		; (in BASIC's half: the main ROM has to be there whole)
	ld ix,1B0h
bmain:	ld iy,(EXPTBL-1)
	call calslt
	ei
	ret
bwant:	cp c			; C has to be here
	jr z,bnext
	ld a,2
	jr mferr

memini:	ld de,32767
	jr z,mi1
	ld c,'('
	call bwant
	ld ix,542Fh		; FRMQNT
	call bbasic
	dec hl
	push de
	call bnext
	ld c,')'
	call bwant
	pop de
	bit 7,d
	ld a,6
	jr nz,mferr
mi1:	push hl
	push de
	ld a,(MEMBLK)
	or a
	jr z,mi3
	ld hl,MEMDIR+14
	ld b,MEMNUM
mi2:	call peek
	or a
	ld a,64
	jr nz,mferr
	ld de,16
	add hl,de
	djnz mi2
mi3:	pop de
	xor a
	ld (MEMBLK),a
	inc de
	ld a,d
	cp 4
	jr c,mi5
	ld hl,0
	call mtest
	jr nz,mi5
	ld h,40h
	call mtest
	jr nz,mi5
	ld a,d
	ld (MEMBLK),a
	push de
	call mslot
	pop de
	ld (0FD09h),a		; (whose RAM it is: programs look here)
	ld hl,0
	ld b,l
mi6:	xor a			; nothing in it
	call poke
	inc hl
	djnz mi6
	ld a,h
	cp 3
	jr nz,mi6
	dec d
	dec d
	dec d
	ld e,0
	call mnumber
	ld hl,mgiven
	jr mi7
mi5:	ld hl,mnone
mi7:	call mtext
	pop hl
	ret
; Z when there's RAM at HL
mtest:	ld a,5Ah
	call poke
	call peek
	cp 5Ah
	ret nz
	ld a,0A5h
	call poke
	call peek
	cp 0A5h
	ret
mslot:	in a,(SLTSEL)
	call mlow
	ld hl,EXPTBL
	ld e,d
	ld d,0
	add hl,de
	ld a,(hl)
	and 80h
	or e
	ret p
	ld b,a
	ld a,(0FFFFh)
	cpl
	call mlow
	ld a,d
	add a,a
	add a,a
	or b
	ret
mgiven:	db " bytes allocated",13,10,0
mnone:	db "No RAM disk",13,10,0
mleft:	db " bytes free",13,10,0
mtext:	ld a,(hl)
	or a
	ret z
	call bprint
	inc hl
	jr mtext
; DE
mnumber:
	ex de,hl
	ld de,mtens
	ld b,0
mu1:	ld a,(de)
	ld c,a
	inc de
	ld a,(de)
	inc de
	push de
	ld d,a
	ld e,c
	ld a,'0'-1
mu2:	inc a
	or a
	sbc hl,de
	jr nc,mu2
	add hl,de
	ld c,e
	pop de
	dec c			; the last one's always there
	jr z,mu3
	inc c
	cp '0'
	jr nz,mu3
	bit 0,b
	jr z,mu1
mu3:	ld b,1
	push af
	call bprint
	pop af
	ld a,c
	or a
	jr nz,mu1
	ret
mtens:	dw 10000,1000,100,10,1

mfiles:	push hl
	call mwanted
	ld hl,MEMDIR
	ld bc,MEMNUM*256
	ld d,0			; how many there are in this line
ml1:	call peek
	or a
	jr z,ml4
	inc d
	ld c,1
	push hl
	ld e,8
	call mlet
	push hl
	call peek
	pop hl
	cp ' '
	ld a,'.'
	jr nz,ml2
	ld a,' '
ml2:	call bprint
	ld e,3
	call mlet
	pop hl
	ld a,(LINLEN)
	ld e,a
	ld a,d			; 13 for each, and is there room for another?
	inc a
	push hl
	push bc
	ld b,a
	xor a
ml3:	add a,13
	djnz ml3
	pop bc
	pop hl
	dec a
	cp e
	jr z,ml3b
	jr nc,ml5
ml3b:	ld a,' '
	call bprint
	jr ml4
ml5:	ld d,0
	call mcrlf
ml4:	push de
	ld de,16
	add hl,de
	pop de
	djnz ml1
	dec c
	ld a,53
	jp nz,mferr
	ld a,d
	or a
	call nz,mcrlf
	ld a,(MEMBLK)
	ld c,a
	ld de,0
ml6:	dec c
	ld a,c
	cp 2
	jr z,ml7
	call mlink
	or a
	jr nz,ml6
	inc d
	jr ml6
ml7:	call mnumber
	ld hl,mleft
	call mtext
	pop hl
	ret
mlet:	call peek
	call bprint
	inc hl
	dec e
	jr nz,mlet
	ret
mcrlf:	ld a,13
	call bprint
	ld a,10
	jp bprint
mwanted:
	ld b,a
	ld a,(MEMBLK)
	or a
	ld a,b
	ret nz
	ld a,70
	jp mferr

mkill:	call mwanted
	ld c,'('
	call bwant
	call mspec
	ld c,')'
	call bwant
	push hl
	call mshut
	call mempty
	xor a
	call poke
	pop hl
	ret
mrename:
	call mwanted
	ld c,'('
	call bwant
	call mspec
	push hl
	ld hl,MFNAME
	ld de,MFNAM2
	ld bc,11
	ldir
	pop hl
	ld c,'A'
	call bwant
	ld c,'S'
	call bwant
	call mspec
	ld c,')'
	call bwant
	push hl
	call mfind
	ld a,65
	jp z,mferr
	ld hl,MFNAME		; the two change places
	ld de,MFNAM2
	ld b,11
mv1:	ld c,(hl)
	ld a,(de)
	ld (hl),a
	ld a,c
	ld (de),a
	inc hl
	inc de
	djnz mv1
	call mshut
	ld de,MFNAM2
	call mname
	pop hl
	ret
; HL the file, which there has to be and mustn't be open
mshut:	call mfind
	ld a,53
	jp nz,mferr
	push hl
	ld de,14
	add hl,de
	call peek
	pop hl
	or a
	ret z
	ld a,64
	jp mferr
; A name to MFNAME, and A what's behind it
mspec:	ld ix,4C64h		; FRMEVL
	call bbasic
	push hl
	ld ix,67D0h		; FRESTR
	call bbasic
	ld b,(hl)
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	push de
	ld hl,MFNAME
	ld de,MFNAME+1
	push bc
	ld (hl),' '
	ld bc,10
	ldir
	pop bc
	pop de
	inc b
	ld a,b
	cp 6			; MEM: can be in front of it
	jr c,mq1
	push de
	ld hl,mdev
mq0:	ld a,(hl)
	or a
	jr z,mq0b
	ld a,(de)
	call mupper
	cp (hl)
	inc de
	inc hl
	jr z,mq0
	pop de
	jr mq1
mq0b:	pop af
	ld a,b
	sub 4
	ld b,a
mq1:	ld hl,MFNAME
	ld c,11
mq2:	dec b
	jr z,mq4
	ld a,(de)
	inc de
	cp '.'
	jr z,mq3
	cp '*'
	jr z,mqbad
	cp ' '
	jr c,mqbad
	call mupper
	inc c
	dec c
	jr z,mq2
	ld (hl),a
	inc hl
	dec c
	jr mq2
mq3:	ld hl,MFNAME+8
	ld c,3
	jr mq2
mq4:	ld a,(MFNAME)
	cp ' '
	jr z,mqbad
	pop hl
	dec hl
	jp bnext
mqbad:	ld a,56
	jp mferr
mupper:	cp 'a'
	ret c
	cp 'z'+1
	ret nc
	sub 32
	ret
mdev:	db "MEM:",0
