; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; MSX-DOS 2's kernel: files by their handles, processes, and devices
	local

; HL where the process's handle B is in its table
hmapp:	ld a,(PROC)
	ld h,a
	ld l,0
	srl h
	rr l
	srl h
	rr l
	ld a,b
	add a,l
	ld l,a
	ld a,h
	add a,SMAP>>8
	ld h,a
	ret
; HL file A in the segment. A stays
filp:	push bc
	ld h,a
	ld l,0
	srl h
	rr l
	srl h
	rr l
	ld bc,SFIL
	add hl,bc
	pop bc
	ret
; HREC and FCB for handle B. DE stays, and BC
hfind:	ld a,b
	cp 64
	ld a,0C3h
	jp nc,fail
	call hmapp
	ld (HMAP),hl
	call segbyt
	cp 0FFh
	ld a,0C2h
	jp z,fail
	ld a,(UCH)
	ld (HFIL),a
	push de
	push bc
	call filp
	ld de,HREC
	ld bc,64
	call segcpy
	pop bc
	pop de
	ld a,(HSTAT)
	and 2
	ld a,0BAh
	ret z
	ld a,(FNBC)
	cp 45h			; (it can be closed)
	ld a,0BAh
	jp nz,fail
	ret
; And the disk's: IY, DCLUS
hdisk:	push hl
	push de
	push bc
	ld hl,HFCB
	ld de,FCB
	ld bc,37
	ldir
	call usefcb
	ld a,0DBh
	jp c,fail
	ld a,(FCB)
	ld (DRVN),a
	ld hl,(FTIME)
	ld (DCLUS),hl
	pop bc
	pop de
	pop hl
	ret
hsave:	push hl
	push de
	push bc
	ld a,(HDEV)
	or a
	jr nz,hs1
	ld hl,FCB
	ld de,HFCB
	ld bc,37
	ldir
hs1:	ld a,(HFIL)
	call filp
	ex de,hl
	ld hl,HREC
	ld bc,64
	call segcpy
	pop bc
	pop de
	pop hl
	ret
; The lowest handle that's free is for file HFIL: B
hnew:	ld b,0
hn1:	call hmapp
	call segbyt
	inc a
	jr z,hn2
	inc b
	ld a,b
	cp 64
	jr c,hn1
	ld a,0C4h
	jp fail
hn2:	ld a,(HFIL)
	jp segput
; HFIL a file's place that's free
fnewf:	ld b,64
	xor a
nf1:	ld (HFIL),a
	call filp
	call segbyt
	or a
	ret z
	ld a,(HFIL)
	inc a
	djnz nf1
	ld a,0C4h
	jp fail

; Carry when entry A of DCLUS on IY's drive is an open file's. All else stays
isopen:	push hl
	push de
	push bc
	ld (HNUM),a
	ld b,64
	ld hl,SFIL
io1:	push bc
	push hl
	ld de,FIBB
	ld bc,48
	call segcpy
	pop hl
	ld bc,64
	add hl,bc
	pop bc
	ld a,(FIBB)
	or a
	jr z,io2
	ld a,(FIBB+2)
	or a
	jr nz,io2
	ld a,(FIBB+3)
	and 2
	jr nz,io2
	ld a,(FIBB+8)
	dec a
	cp (iy+0)
	jr nz,io2
	ld a,(HNUM)
	ld c,a
	ld a,(FIBB+8+25)
	cp c
	jr nz,io2
	push hl
	ld hl,(FIBB+8+22)
	ld de,(DCLUS)
	or a
	sbc hl,de
	pop hl
	jr nz,io2
	ld a,(HFIL2)		; (but not the handle's own)
	cp b
	jr z,io2
	scf
	jr io3
io2:	djnz io1
	or a
io3:	ld a,(HNUM)
	pop bc
	pop de
	pop hl
	ret

fopen:	ld a,(FNA)
	push af
	call target
	jr c,opend
	ld c,a
	push hl
	ld de,11
	add hl,de
	ld a,(hl)
	pop hl
	bit 4,a
	ld a,0CCh
	jp nz,fail
	ld a,c
; Entry A at HL gets a handle, and the mode's on the stack
openh:	push hl
	push af
	call clrrec
	pop af
	pop hl
	push hl
	call fromdir
	pop hl
	ld de,FNAME
	ld bc,11
	ldir
	ld a,(hl)
	ld (HATTR),a
	ld a,(DRVN)
	ld (FCB),a
	jr openr
; Device A
opend:	push af
	call clrrec
	pop af
	ld (HDEV),a
	ld a,20h
	ld (HSTAT),a
openr:	pop af
	and 7
	ld (HMODE),a
	ld a,1
	ld (HREF),a
	call fnewf
	call hnew
	jp hsave
clrrec:	ld hl,HREC
	ld bc,64
	jp clear

fcreate:
	bit 3,b
	ld a,0CFh
	jp nz,fail
	ld a,(FNA)
	push af
	push bc
	call walk
	call device
	pop bc
	jr c,opend
	push bc
	call plain
	pop bc
	call mkent
	call wadd
	ld a,(ENTR)
	bit 4,a
	ld a,(PARENT)
	jr z,openh
	pop af
	ld b,0FFh
	ret

fclose:	call hfind
	push hl
	ld a,0FFh
	ld hl,(HMAP)
	call segput
	pop hl
unref:	ld hl,HREF		; first it's gone, as a disk's error can end it all
	dec (hl)
	call hstore
	ld a,(HSTAT)
	bit 1,a
	ret nz
	jr ensur
hstore:	ld a,(HFIL)
	call filp
	ex de,hl
	ld hl,HREC
	ld bc,64
	jp segcpy
fensure:
	call hfind
ensur:	ld a,(HDEV)
	or a
	ret nz
	ld a,(HSTAT)
	bit 0,a
	ret z
	call hdisk
	call stamp
ensur2:	ld a,(FDIR)
	call dirent
	call todir
	call flush
	ld hl,HSTAT
	res 0,(hl)
	jp hsave

fdup:	call hfind
	call hnew
	ld hl,HREF
	inc (hl)
	push bc
	call hstore
	pop bc
	ret

fread:	push hl
	call hfind
	pop hl
	ld (HNLEFT),hl
	ld a,(HMODE)
	bit 1,a
	jr nz,accv
	ld a,(HDEV)
	or a
	jp nz,dread
	call hdisk
	ld (PTR),de
	call setpos
	xor a
	ld (WRITE),a
	ld (LEFT+2),a
	ld (LEFT+3),a
	ld de,(HPTR)		; no more than there is
	ld hl,(FSIZE)
	or a
	sbc hl,de
	ex de,hl
	ld bc,(HPTR+2)
	ld hl,(FSIZE+2)
	sbc hl,bc
	jr c,eof
	jr nz,rd1
	ld a,d
	or e
	jr z,eof
	ld hl,(HNLEFT)
	or a
	sbc hl,de
	jr c,rd1
	ld (HNLEFT),de
rd1:	ld hl,(HNLEFT)
	ld (LEFT),hl
	call transfer
advance:
	ld hl,(HNLEFT)
	ld de,(LEFT)
	or a
	sbc hl,de
	push hl
	ld de,(HPTR)
	add hl,de
	ld (HPTR),hl
	jr nc,av1
	ld hl,(HPTR+2)
	inc hl
	ld (HPTR+2),hl
av1:	call hsave
	pop hl
	ret
eof:	ld hl,(HNLEFT)
	ld a,h
	or l
	ret z
	ld a,0C7h
	ld hl,0
	jp fail
accv:	ld a,0C6h
none0:	ld hl,0
	jp fail
setpos:	ld hl,(HPTR)
	ld (POS),hl
	ld hl,(HPTR+2)
	ld (POS+2),hl
	ret

fwrite:	push hl
	call hfind
	pop hl
	ld (HNLEFT),hl
	ld a,(HMODE)
	rrca
	jr c,accv
	ld a,(HDEV)
	or a
	jp nz,dwrite
	ld a,(HATTR)
	rrca
	ld a,0D1h
	jp c,none0
	ld a,h
	or l
	ret z
	call hdisk
	ld (PTR),de
	call setpos
	ld (LEFT),hl
	ld hl,(HNLEFT)
	ld (LEFT),hl
	ld hl,0
	ld (LEFT+2),hl
	ld a,1
	ld (WRITE),a
	ld hl,HSTAT
	set 0,(hl)
	call transfer
	call grow
	ld hl,(LEFT)
	ld a,h
	or l
	jp z,advance
	call hsave
	ld a,0D4h
	ld hl,0
	jp fail

fseek:	push hl
	call hfind
	pop hl
	ld a,(FNA)
	or a
	ld bc,HZERO
	jr z,se1
	cp 1
	ld bc,HPTR
	jr z,se1
	cp 2
	ld bc,HFCB+16
	ld a,0B8h
	jp nz,fail
se1:	ld ix,0
	add ix,bc
	ld c,(ix+0)
	ld b,(ix+1)
	add hl,bc
	ld (HPTR),hl
	ex de,hl
	ld c,(ix+2)
	ld b,(ix+3)
	adc hl,bc
	ld (HPTR+2),hl
	ex de,hl
	push hl
	push de
	call hstore
	pop de
	pop hl
	ret

fioctl:	push de
	call hfind
	pop de
	ld a,(FNA)
	or a
	jr z,ic0
	dec a
	jr z,ic1
	dec a
	jr z,ic2
	dec a
	jp z,ic3
	dec a
	jr z,ic9
ibad:	ld a,0B8h
	jp fail
ic9:	ld de,0
	ld a,(HDEV)
	inc a
	ret nz
	ld a,(0F3B0h)
	ld e,a
	ld d,24
	ret
ic0:	ld d,0
	ld a,(HDEV)
	or a
	jr z,ic5
	ld c,a
	ld a,(HSTAT)
	and 60h
	or 80h
	ld e,a
	inc c
	ret nz
	or 3
	ld e,a
	ret
ic5:	call atend
	push af
	ld a,(HFCB)
	dec a
	ld e,a
	pop af
	ret nz
	set 6,e
	ret
; Z at a file's end
atend:	ld hl,(HPTR)
	ld de,(HFCB+16)
	or a
	sbc hl,de
	ld hl,(HPTR+2)
	ld de,(HFCB+18)
	sbc hl,de
	ld d,0
	jr c,ae1
	xor a
	ret
ae1:	or 1
	ret
ic1:	ld a,(HDEV)
	or a
	jr z,ibad
	ld a,e
	and 20h
	ld e,a
	ld a,(HSTAT)
	and 0DFh
	or e
	ld (HSTAT),a
	jp hstore
ic2:	ld de,0FFh
	ld a,(HDEV)
	or a
	ret z
	inc a
	ret nz
	call waits
	ld de,0FFh
	ret nz
	ld e,d
	ret
ic3:	ld de,0FFh
	ret

ftest:	push de
	call hfind
	pop de
	call target
	ld b,0
	ret c
	ld c,a
	ld a,(HDEV)
	or a
	ret nz
	ld a,(DRVN)
	ld hl,HFCB
	cp (hl)
	ret nz
	ld a,(HFCB+25)
	cp c
	ret nz
	ld hl,(HFCB+22)
	ld de,(DCLUS)
	or a
	sbc hl,de
	ret nz
	dec b
	ret

; Handle B's file: HL its entry, C its number and B its attributes. An error when it's also open otherwise. What was written
; is on the disk then
hentry:	call hfind
	ld a,(HDEV)
	or a
	jp nz,alldone
	call ensur
	call hdisk
	ld a,(HFIL)
	ld c,a
	ld a,64
	sub c
	ld (HFIL2),a
	ld a,(FDIR)
	call isopen
	push af
	xor a
	ld (HFIL2),a
	pop af
	jr nc,he1
	ld a,(FNBC)
	cp 52h
	ld a,0CAh
	jp nz,fail
	ld a,0FFh		; (a handle's gone even if its file can't be)
	ld hl,(HMAP)
	call segput
	ld hl,HREF
	dec (hl)
	call hstore
	ld a,0CAh
	jp fail
he1:	ld a,(FDIR)
	ld c,a
	call dirent
	push hl
	ld de,11
	add hl,de
	ld b,(hl)
	pop hl
	ret
hdelete:
	call hentry
	push bc
	push hl
	ld hl,HSTAT
	set 1,(hl)
	ld hl,HREF
	dec (hl)
	call hstore
	ld a,0FFh
	ld hl,(HMAP)
	call segput
	pop hl
	pop bc
	ld a,c
	call dirent
	jp remove
hrename:
	push hl
	call hentry
	ex (sp),hl
	push bc
	call newname
	pop bc
	pop hl
	call doname
	ld hl,NAME
	ld de,HFCB+1
	ld bc,11
	ldir
	jp hstore
hmovef:	push hl
	call hentry
	pop de
	call domove
	ld a,(NEWNUM)
	ld (HFCB+25),a
	ld hl,(NEWDIR)
	ld (HFCB+22),hl
	jp hstore
dhattr:	call hentry
	ld a,(FNA)
	or a
	jp z,isattr
	call doattr
	ld a,l
	ld (HATTR),a
	push hl
	call hstore
	pop hl
	ret
hftime:	call hentry
	ld a,(FNA)
	or a
	jp z,istime
	jp dotime

; A device that's read: the keyboard a line at a time, the others are at their end
dread:	inc a
	jr nz,dr9
	ld a,(HSTAT)
	bit 5,a
	jr z,dr5
	ld hl,(LLEN)
	ld a,h
	or l
	jr nz,dr2
	push de
	call typed
	ld c,a
	ld b,0
	push hl
	add hl,bc
	ld (hl),13
	inc hl
	ld (hl),10
	pop hl
	inc bc
	inc bc
	ld a,(hl)
	cp 26
	jr z,dr8
	ld (LLEN),bc
	ld de,SLINE
	ld (LPOS),de
	call segcpy
	ld a,10
	call outch
	pop de
	ld hl,(LLEN)
dr2:	ld bc,(HNLEFT)		; as much of it as is asked for
	or a
	sbc hl,bc
	jr nc,dr3
	add hl,bc
	ld b,h
	ld c,l
	ld hl,0
dr3:	ld (LLEN),hl
	push bc
	push de
	ld hl,(LPOS)
	ld de,(SECBUF)
	call segcpy
	ld (LPOS),hl
	pop de
	pop bc
	push bc
	ld hl,(SECBUF)
	call copy
	pop hl
	ret
dr5:	ld bc,(HNLEFT)
	push bc
dr6:	ld a,b
	or c
	jr z,dr7
	call key
	call uput
	inc de
	dec bc
	jr dr6
dr7:	pop hl
	ret
dr8:	pop de
dr9:	ld hl,HSTAT
	set 6,(hl)
	call hstore
	ld a,0C7h
	jp none0
; A to DE as the program has it. All stay
uput:	push af
	push hl
	push de
	push bc
	ld (UCH),a
	ld hl,UCH
	ld bc,1
	call copy
	pop bc
	pop de
	pop hl
	pop af
	ret

dwrite:	ld c,a
	push hl
	ex de,hl
dv1:	ld a,d
	or e
	jr z,dv9
	dec de
	call uget
	inc hl
	push hl
	push de
	push bc
	ld e,a
	cp 26			; (with letters it ends there)
	jr nz,dv7
	ld a,(HSTAT)
	bit 5,a
	jr nz,dv7
	pop bc
	pop de
	pop bc
	ld hl,(HNLEFT)
	or a
	sbc hl,de
	pop de
	ret
dv7:	inc c
	jr z,dv3
	inc c
	jr z,dv4
	inc c
	jr z,dv5
	call lstout
	jr dv5
dv3:	ld a,(HSTAT)
	bit 5,a
	jr z,dv6
	call conout
	jr dv5
dv6:	ld a,e
	call outch
	jr dv5
dv4:	call auxout
dv5:	pop bc
	pop de
	pop hl
	jr dv1
dv9:	pop hl
	ld hl,(HNLEFT)
	ret

; Handles 0 to 4
standard:
	ld hl,stdev
	ld b,5
sd1:	push bc
	push hl
	ld a,(hl)
	call opend4
	pop hl
	inc hl
	pop bc
	djnz sd1
	ret
opend4:	ld b,a
	ld a,4
	push af
	ld a,b
	jp opend
stdev:	db 0FFh,0FFh,0FFh,0FEh,0FBh

fork:	ld a,(PROC)
	inc a
	cp PROCS
	ld a,0DEh
	jp z,fail
	ld b,63
fk1:	push bc
	call hmapp
	call segbyt
	cp 0FFh
	jr z,fk2
	ld c,a
	call filp
	inc hl
	call segbyt
	bit 2,a
	ld a,0FFh
	jr z,fk2
	dec hl
	call segbyt
	inc a
	call segput
	ld a,c
fk2:	pop bc
	push af
	call hmapp
	ld de,64
	add hl,de
	pop af
	call segput
	dec b
	jp p,fk1
	ld hl,PROC
	inc (hl)
	ld b,(hl)
	ret

join:	ld a,b			; (0: the first one's own, too)
	ld e,a
	or a
	jr z,jo1
	ld a,(PROC)
	inc a
	cp e
	jr c,jo8
	jr z,jo8
jo1:	ld a,(PROC)
	push af
	push de
	ld b,64			; first the memory
	ld hl,SEGTAB
jo2:	ld a,(hl)
	inc a
	jr z,jo3
	dec a
	jr z,jo3
	dec a
	cp e
	jr c,jo3
	push hl
	push de
	push bc
	ld de,SEGTAB
	or a
	sbc hl,de
	ld a,l
	ld b,0
	call MAPJMP+3
	pop bc
	pop de
	pop hl
jo3:	inc hl
	djnz jo2
	pop de
	pop af
	ld d,a			; then the files of all from D down to E
jo4:	ld a,d
	ld (PROC),a
	inc a
	jr z,jo6
	dec a
	cp e
	jr c,jo6
	ld b,63
jo5:	push bc
	push de
	call hmapp
	call segbyt
	cp 0FFh
	call nz,joclose
	pop de
	pop bc
	dec b
	jp p,jo5
	dec d
	jr jo4
jo6:	ld a,e
	sub 1
	adc a,0
	ld (PROC),a
	ld a,(FNBC+1)
	or a
	jr nz,jo7
	call standard
jo7:	ld bc,(TERMC)
	ld hl,0
	ld (TERMC),hl
	ret
jo8:	ld a,0C5h
	jp fail
joclose:
	ld (HFIL),a
	ld (HMAP),hl
	call filp
	ld de,HREC
	ld bc,64
	call segcpy
	ld hl,(HMAP)
	ld a,0FFh
	call segput
	jp unref

termin:	ld a,b
	ld b,0
	jp endprg
