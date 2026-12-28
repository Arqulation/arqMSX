; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; MSX-DOS 2's kernel: paths, what's found in directories, and what's done with that
	local

; The byte at HL as the program has it, which can be where this ROM is
uget:	ld a,h
	and 0C0h
	cp 40h
	ld a,(hl)
	ret nz
	push hl
	push de
	push bc
	ld de,UCH
	ld bc,1
	call RAMLDI
	pop bc
	pop de
	pop hl
	ld a,(UCH)
	ret

; Carry when A can't be in a name
term:	push hl
	push bc
	cp 21h
	jr c,te1
	cp 0FFh
	scf
	jr z,te1
	ld hl,terms
	ld bc,terme-terms
	cpir
	scf
	jr z,te1
	or a
te1:	pop bc
	pop hl
	ret
terms:	db ":;.,=+\<>|/[]",22h,7Fh
terme:
; Carry when A is the first half of a letter of two bytes
half:	cp 80h
	ccf
	ret nc
	cp 0A0h
	ret c
	cp 0E0h
	ccf
	ret nc
	cp 0FDh
	ret

; NAME and IFLAG from what's at HL, which ends up behind it
item:	push bc
	push de
	push hl
	ld hl,NAME
	ld b,11
im0:	ld (hl),' '
	inc hl
	djnz im0
	pop hl
	xor a
	ld (IFLAG),a
	call uget
	cp '.'
	jr nz,im2
	inc hl
	call uget
	cp '.'
	jr z,im3
	call term
	jr nc,im4
im3:	push af
	ld a,'.'
	ld (NAME),a
	ld a,48h
	ld (IFLAG),a
	pop af
	cp '.'
	jr nz,im1
	inc hl
	ld (NAME+1),a
	ld a,0C8h
	ld (IFLAG),a
	jr im1
im2:	ld de,NAME
	ld bc,808h
	call ipart
	call uget
	cp '.'
	jr nz,im1
	inc hl
im4:	ld a,(IFLAG)
	or 10h
	ld (IFLAG),a
	ld de,NAME+8
	ld bc,310h
	call ipart
im1:	pop de
	pop bc
	ret
ipart:	call uget
	call term
	ret c
	inc hl
	push af
	ld a,(IFLAG)
	or c
	ld (IFLAG),a
	pop af
	cp '*'
	jr z,ip3
	cp '?'
	jr z,ip2
	call half
	jr nc,ip1
	call istore
	call uget
	or a
	ret z
	inc hl
	jr ip4
ip1:	call upper
ip4:	call istore
	jr ipart
ip2:	call ambig
	jr ip4
ip3:	call ambig
	ld a,b
	or a
	jr z,ipart
	ld a,'?'
	call istore
	jr ip3
istore:	inc b
	dec b
	ret z
	ld (de),a
	inc de
	dec b
	ret
ambig:	push hl
	ld hl,IFLAG
	set 5,(hl)
	pop hl
	ret
allnam:	push bc			; any name
	push hl
	ld hl,NAME
	ld b,11
aa1:	ld (hl),'?'
	inc hl
	djnz aa1
	pop hl
	pop bc
	ret

; The drive in front of what's at HL: A is 1 for A, or the default's
drvpart:
	call uget
	or a
	jr z,dq1
	inc hl
	call uget
	dec hl
	cp ':'
	jr nz,dq1
	call uget
	call upper
	sub 40h
	inc hl
	inc hl
	ret
dq1:	ld a,(DEFDRV)
	inc a
	ret
drvpart2:
	call drvpart
; IY and the disk of drive A
pickdrv:
	ld (DRVN),a
	or a
	jr z,pk1
	push hl
	push bc
	push de
	call select
	jr c,pk1
	call medium
	pop de
	pop bc
	pop hl
	ret
pk1:	ld a,0DBh
	jp fail

; What the path at DE says: IY the drive, DCLUS the directory, NAME and IFLAG the last item, WPATH the directory's name
walk:	ld h,d
	ld l,e
	call drvpart
	call pickdrv
walk2:	call uget
	cp '\'
	jr nz,wk1
	inc hl
	push hl
	ld hl,0
	ld (DCLUS),hl
	pop hl
	xor a
	ld (WPATH),a
	jr wk2
wk1:	call cwdset
	push hl
	call cwdtxt
	ld de,WPATH
	ld bc,64
	call segcpy
	pop hl
wk2:	call item
	call uget
	cp '\'
	jr nz,wk3
	inc hl
	call enter
	jr wk2
wk3:	call wbase
	or a
	ret z
ipath:	ld a,0D9h
	jp fail
; WHOLE is where the last item goes. A stays
wbase:	push hl
	push af
	ld hl,WPATH
wb1:	ld a,(hl)
	or a
	jr z,wb2
	inc hl
	jr wb1
wb2:	ld (WHOLE),hl
	pop af
	pop hl
	ret
; The directory NAME becomes the one that's looked in
enter:	ld a,(IFLAG)
	and 0F8h
	jr z,ipath
	bit 5,a
	jr nz,ipath
	bit 6,a
	jr z,en1
	push hl
	ld hl,(DCLUS)
	ld a,h
	or l
	pop hl
	jr z,nodir
	ld a,(IFLAG)
	rlca
	ret nc
en1:	push hl
	push de
	push bc
	call lookany
	jr c,nodir
	push hl
	ld de,11
	add hl,de
	bit 4,(hl)
	jr z,nodir
	ld de,15
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld (DCLUS),de
	pop hl
	call wbase
	ld a,(IFLAG)
	rlca
	jr c,en2
	call wadd
	jr en4
en2:	ld hl,(WHOLE)		; the last one goes
	ld de,WPATH
en3:	or a
	sbc hl,de
	add hl,de
	jr z,en5
	dec hl
	ld a,(hl)
	cp '\'
	jr nz,en3
en5:	ld (hl),0
en4:	pop bc
	pop de
	pop hl
	ret
nodir:	ld a,0D6h
	jp fail
lookany:
	ld a,8
look:	ld (HIDDEN),a
	xor a
	ld (INDEX),a
	jp lookup
; The entry at HL's name is what WPATH ends with, from WHOLE on
wadd:	push hl
	ld de,(WHOLE)
	ld hl,WPATH
	or a
	sbc hl,de
	jr z,wa1
	ld a,'\'
	ld (de),a
	inc de
wa1:	pop hl
	push hl
	push de
	ld hl,14
	add hl,de
	ld de,WPATH+66
	or a
	sbc hl,de
	pop de
	pop hl
	ld a,0D8h
	jp nc,fail
; The 11 letters at HL as a text at DE, with a dot. HL stays
fmtnam:	push hl
	push bc
	ld b,8
	call fmtprt
	ld a,(hl)
	cp ' '
	jr z,fm1
	ld a,'.'
	ld (de),a
	inc de
	ld b,3
	call fmtprt
fm1:	xor a
	ld (de),a
	pop bc
	pop hl
	ret
fmtprt:	ld a,(hl)
	inc hl
	cp ' '
	jr z,fm2
	ld (de),a
	inc de
fm2:	djnz fmtprt
	ret

; The entry that DE's path or file's block says: HL and A. Carry when it's a device, A as DEVICE has it
target:	ld h,d
	ld l,e
	call uget
	inc a
	jr nz,tg1
	call fibin
	ld a,(FIBB+14)
	rlca
	ld a,(FIBB+26)
	ret c
	call fibdrv
	ld a,(FIBB+29)
	call dirent
	jr c,nofil
	ld a,(FIBB+29)
	or a
	ret
tg1:	call walk
	call device
	ret c
	call plain
	call lookany
	ret nc
nofil:	ld a,0D7h
	jp fail
; NAME has to be a name without a ?
plain:	ld a,(IFLAG)
	and 0F8h
	jr nz,pl1
	ld a,(FNBC)
	cp 43h			; (to open that is to find nothing)
	jr z,nofil
	jp ipath
pl1:
	bit 5,a
	ret z
ifnm:	ld a,0DAh
	jp fail
; FIBB is the program's block at HL, and its drive and directory
fibin:	ld de,FIBB
	ld bc,64
	jp copy
fibdrv:	ld a,(FIBB+25)
	call pickdrv
	ld hl,(FIBB+27)
	ld (DCLUS),hl
	ret

; FIBB from the entry at HL, number A, and to the program's block
tofib:	ld (FIBB+29),a
	push hl
	ld de,FIBB+1
	ld a,0FFh
	ld (FIBB),a
	push hl
	ld bc,11
	add hl,bc
	bit 3,(hl)
	pop hl
	jr z,tf1
	ld bc,11		; the disk's name, with its spaces
	ldir
	xor a
	ld (de),a
	jr tf2
tf1:	push hl
	push de
	ld hl,FIBB+1
	ld bc,13
	call clear
	pop de
	pop hl
	call fmtnam
tf2:	pop hl
	push hl
	ld de,11
	add hl,de
	ld a,(hl)
	ld (FIBB+14),a
	add hl,de
	ld de,FIBB+15
	ld bc,10
	ldir
	ld a,(iy+0)
	inc a
	ld (FIBB+25),a
	ld (FIBB+26),a
	ld hl,(DCLUS)
	ld (FIBB+27),hl
	ld a,(INDEX)
	ld (FIBB+42),a
	pop hl
	ld hl,NAME		; (with its ?s)
	call wadd
fibout:	ld hl,FIBB
	ld de,(FNIX)
	ld bc,64
	jp copy
; A block for device A
devfib:	push af
	ld hl,FIBB
	ld bc,64
	call clear
	pop af
	ld (FIBB+26),a
	ld a,0FFh
	ld (FIBB),a
	ld a,80h
	ld (FIBB+14),a
	ld a,(DRVN)
	ld (FIBB+25),a
	ld hl,NAME+8		; its name alone
	ld bc,3
	ld a,' '
	call fill
	ld hl,NAME
	ld de,FIBB+1
	call fmtnam
	jr fibout

; Where to look, from DE, and HL when that's a block: NAME, DCLUS and so on. Carry when it's a device
where:	push hl
	ld h,d
	ld l,e
	call uget
	inc a
	jr z,wh1
	pop hl
	call walk
	jr wh2
wh1:	call fibin
	ld a,(FIBB+14)
	and 90h
	cp 10h
	ld a,0CFh
	jp nz,fail
	call fibdrv
	ld hl,(FIBB+19)
	ld (DCLUS),hl
	call wbase
	pop hl
	call item
	call uget
	or a
	jp nz,ifnm
wh2:	ld a,(IFLAG)
	and 0F8h
	jp z,allnam
	jp device

dfirst:	ld a,b
	and 8
	ld (FIBB+41),a
	jr z,ft0
	call where3
	jr ft1
ft0:	push bc
	call where
	pop bc
	jp c,devfib
	ld a,b
	ld (FIBB+41),a
ft1:	ld hl,NAME
	ld de,FIBB+30
	ld bc,11
	ldir
	xor a
ft2:	ld (INDEX),a
	ld a,(FIBB+41)
	bit 3,a
	jr nz,ft4
	cpl
	and 16h
	or 8
	ld (HIDDEN),a
	call lookup
ft3:	jp nc,tofib
	ld hl,FIBB+1		; what's not there has a block too, with its drive
	ld bc,29
	call clear
	ld a,(DRVN)
	ld (FIBB+25),a
	call fibout
	jp nofil
ft4:	call label
	jr ft3
; The disk's name from entry INDEX on: HL and A, and carry when there's none. INDEX is behind it
label:	ld a,(INDEX)
	call dirent
	ret c
	ld a,(hl)
	or a
	scf
	ret z
	ld a,(INDEX)
	ld c,a
	inc a
	ld (INDEX),a
	ld a,(hl)
	cp 0E5h
	jr z,label
	push hl
	ld de,11
	add hl,de
	bit 3,(hl)
	pop hl
	jr z,label
	ld a,c
	or a
	ret
; WHERE for a disk's name: a drive and up to 11 letters
where3:	push hl
	call uget
	ld h,d
	ld l,e
	call uget
	inc a
	jr z,wv1
	pop af
	call drvpart
	call pickdrv
	jr wv2
wv1:	call fibin
	call fibdrv
	pop hl
wv2:	push hl
	ld hl,NAME
	ld bc,11
	ld a,' '
	call fill
	pop hl
	ld de,NAME
	ld b,11
wv3:	call uget
	cp ' '
	jr c,wv4
	call volterm
	jr z,wv4
	call upper
	ld (de),a
	inc de
	inc hl
	djnz wv3
wv4:	ld hl,0
	ld (DCLUS),hl
	xor a
	ld (INDEX),a
	ld (WPATH),a
	jp wbase
dnext:	ld hl,(FNIX)
	call fibin
	ld a,(FIBB+14)
	rlca
	jp c,nofil
	call fibdrv
	ld hl,FIBB+30
	ld de,NAME
	ld bc,11
	ldir
	ld hl,(WHOLE)		; (none was looked for yet)
	ld a,h
	or a
	call z,wbase
	ld a,(FIBB+42)
	jp ft2

dnew:	bit 3,b
	jr z,fw0
	ld a,8
	ld (ENTR),a
	call where3
	ld a,(NAME)
	cp ' '
	jp z,ifnm
	call label
	jr nc,fw5
	call newent
	ld a,0D5h
	jp c,fail
fw5:	call mk6
	jp tofib
fw0:	push bc
	call where
	jr nc,fw1
	pop bc
	jp devfib
fw1:	ld hl,NAME		; its ?s are the letters of the name in the block
	ld de,PBUF
	ld bc,11
	ldir
	ld hl,(FNIX)
	inc hl
	call item
	ld hl,PBUF
	ld de,NAME
	ld b,11
fw2:	ld a,(hl)
	cp '?'
	jr z,fw3
	ld (de),a
fw3:	ld a,(de)
	cp '?'
	jp z,ifnm
	inc hl
	inc de
	djnz fw2
	ld a,(NAME)
	cp ' '
	jp z,ifnm
	ld hl,PBUF		; (as FNEXT looks for it)
	ld de,FIBB+30
	ld bc,11
	ldir
	pop bc
	call mkent
	jp tofib

; A new entry for NAME in DCLUS, with B's attributes, and bit 7 when there can't be one yet: HL and A
mkent:	ld a,b
	ld (ENTR),a
	call lookany
	jr c,mk5
	ld c,a			; there's one
	push hl
	ld de,11
	add hl,de
	ld b,(hl)
	pop hl
	bit 4,b
	ld a,0CCh
	jr nz,mkbad
	ld a,(ENTR)
	and 90h
	ld a,0CBh
	jr nz,mkbad
	bit 2,b
	ld a,0CDh
	jr nz,mkbad
	bit 0,b
	ld a,0D1h
	jr nz,mkbad
	ld a,c
	call isopen
	ld a,0CAh
	jr c,mkbad
	push bc
	push hl
	ld de,26
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	ex de,hl
	call fatdrop
	pop hl
	pop bc
	ld a,c
	jr mk6
mkbad:	push af			; the block is that of the one that's there
	ld a,(FNBC)
	cp 42h
	ld a,c
	call z,tofib
	pop af
	jp fail
mk5:	call newent
	jr nc,mk6
	ld hl,(DCLUS)
	ld a,h
	or l
	ld a,0D4h
	jp nz,fail
	inc a
	jp fail
mk6:	ld (PARENT),a
	push hl
	ex de,hl
	ld hl,NAME
	ld bc,11
	ldir
	ex de,hl
	ld a,(ENTR)
	and 7Fh
	or 20h
	bit 3,a
	jr nz,mk8
	ld a,(ENTR)
	bit 4,a
	jr nz,mk7
	or 20h
	and 27h
	jr mk8
mk7:	and 12h
mk8:	ld (hl),a
	inc hl
	ld bc,20
	call clear
	call stamp
	pop hl
	push hl
	call setstamp
	ld a,1
	ld (DSDIRT),a
	pop hl
	ld a,(ENTR)
	bit 4,a
	jr z,mk9
	ld hl,0
	call fatfree
	ld a,0D4h
	jr c,mkfull
	call zeroclus
	push hl
	ld hl,(DIRBUF)
	ld b,11
	ld a,' '
mk1:	ld (hl),a
	inc hl
	djnz mk1
	ld (hl),10h
	ld hl,(DIRBUF)
	ld (hl),'.'
	call setstamp
	pop de
	push de
	ld hl,(DIRBUF)
	ld bc,26
	add hl,bc
	ld (hl),e
	inc hl
	ld (hl),d
	ld hl,(DIRBUF)
	ld de,32
	ex de,hl
	add hl,de
	ex de,hl
	push de
	ld bc,32
	ldir
	pop hl
	inc hl
	ld (hl),'.'
	ld de,25
	add hl,de
	ld de,(DCLUS)
	ld (hl),e
	inc hl
	ld (hl),d
	pop hl
	push hl
	call clsect
	ex de,hl
	ld hl,(DIRBUF)
	ld b,1
	ld a,1
	call sectors
	ld a,(PARENT)
	call dirent
	pop de
	push hl
	ld bc,26
	add hl,bc
	ld (hl),e
	inc hl
	ld (hl),d
	ld a,1
	ld (DSDIRT),a
	pop hl
mk9:	push hl
	call flush
	pop hl
	ld a,(PARENT)
	ret
mkfull:	push af
	ld a,(PARENT)
	call dirent
	ld (hl),0E5h
	call flush
	pop af
	jp fail
; STAMP's time and date to the entry at HL, which stays
setstamp:
	push hl
	ld de,22
	add hl,de
	ld de,(D2TMP2)
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	ld de,(D2TMP3)
	ld (hl),e
	inc hl
	ld (hl),d
	pop hl
	ret

; What's to be changed: as TARGET, but not . and .., and no file that's open. B is its attributes. A device is left as it is
change:	call target
	jr c,alldone
	ld c,a
	call isopen
	ld a,0CAh
	jp c,fail
nodots:	ld a,(hl)
	cp '.'
	ld a,0CEh
	jp z,fail
	push hl
	ld de,11
	add hl,de
	ld b,(hl)
	pop hl
	ld a,c
	ret
alldone:	ld sp,(FNSP)		; (it's all done)
	jp dp6
dirty:	ld a,1
	ld (DSDIRT),a
	jp flush

fdelete:
	call change
; The entry at HL, number C, with B's attributes, goes
remove:	bit 0,b
	ld a,0D1h
	jp nz,fail
	push hl
	ld de,26
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	pop hl
	bit 4,b
	jr z,rm3
	push de
	push bc
	ld hl,(DCLUS)
	push hl
	ld (DCLUS),de
	ld b,2			; it has to be empty
rm1:	ld a,b
	call dirent
	jr c,rm2
	ld a,(hl)
	or a
	jr z,rm2
	inc b
	cp 0E5h
	jr z,rm1
	ld a,0D0h
	jp fail
rm2:	pop hl
	ld (DCLUS),hl
	pop bc
	pop de
	push de
	push bc
	call cwdp		; when one was in it, that's the root now
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	or a
	sbc hl,de
	call z,cwdroot
	pop bc
	pop de
	ld a,c
	call dirent
rm3:	ld (hl),0E5h
	ex de,hl
	call fatdrop
	jp dirty

frename:
	push hl
	call change
	ex (sp),hl
	push bc
	call newname
	pop bc
	pop hl
	jr doname
; The entry at HL, number C, gets the name in NAME, where a ? is what it was
doname:	push hl
	push bc
	ld de,NAME
	ld b,11
rn1:	ld a,(de)
	cp '?'
	jr nz,rn2
	ld a,(hl)
	ld (de),a
rn2:	inc hl
	inc de
	djnz rn1
	call lookany
	pop bc
	pop hl
	jr c,rn3
	cp c
	jr z,rn3
dupf:	ld a,0D3h
	jp fail
rn3:	ld a,c
	call dirent
	ex de,hl
	ld hl,NAME
	ld bc,11
	ldir
	jp dirty
newname:
	call item
	call uget
	or a
	jp nz,ifnm
	ld a,(IFLAG)
	and 0C8h
	cp 8
	jp nz,ifnm
	ret

fmove:	push hl
	call change
	pop de
; The entry at HL, number C and attributes B, goes to the directory that DE's path is
domove:	push bc
	push de
	ld de,PBUF
	ld bc,32
	ldir
	pop hl
	ld de,(DCLUS)
	ld (PARENT),de
	ld de,ipath		; (a drive isn't allowed, but one that isn't there is that first)
	push de
	inc hl
	call uget
	dec hl
	cp ':'
	jp z,drvpart2
	pop de
	call walk2
	call godir2
	pop bc
	bit 4,b			; not into itself
	call nz,inside
	ld hl,PBUF
	ld de,NAME
	push bc
	ld bc,11
	ldir
	call lookany
	jr nc,dupf
	call newent
	pop bc
	ld (NEWNUM),a
	ld a,0D5h
	jp c,fail
	ld de,(DCLUS)
	ld (NEWDIR),de
	ex de,hl
	ld hl,PBUF
	push bc
	ld bc,32
	ldir
	ld a,1
	ld (DSDIRT),a
	pop bc
	bit 4,b
	jr z,mv2
	ld hl,(DCLUS)		; its .. is another one now
	push hl
	ld hl,(PBUF+26)
	ld (DCLUS),hl
	ld a,1
	call dirent
	pop de
	push de
	push bc
	ld bc,26
	add hl,bc
	ld (hl),e
	inc hl
	ld (hl),d
	pop bc
	ld a,1
	ld (DSDIRT),a
	pop hl
mv2:	ld hl,(PARENT)
	ld (DCLUS),hl
	ld a,c
	call dirent
	ld (hl),0E5h
	jp dirty
; An error when DCLUS is in the directory at PBUF, or is that
inside:	push bc
	ld hl,(DCLUS)
	push hl
is1:	ld hl,(DCLUS)
	ld a,h
	or l
	jr z,is2
	ld de,(PBUF+26)
	sbc hl,de
	ld a,0D2h
	jp z,fail
	ld a,1
	call dirent
	jr c,is2
	ld de,26
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld (DCLUS),de
	jr is1
is2:	pop hl
	ld (DCLUS),hl
	pop bc
	ret
; DCLUS is the directory that DE's path is
godir:	call walk
godir2:
	ld a,(IFLAG)
	and 0F8h
	ret z
	call enter
	jp wbase

fattr:	call target
	jr c,fa9
	ld c,a
	ld a,(FNA)
	or a
	jr z,isattr
	ld a,c
	call isopen
	ld a,0CAh
	jp c,fail
doattr:	call setattr
	push af
	call dirty
	pop af
	ld l,a
	ret
isattr:	ld de,11
	add hl,de
	ld l,(hl)
	ret
fa9:	ld a,(FNA)
	or a
	ld hl,(FNHL)
	ret nz
	ld l,a
	ret
; The attributes in FNHL to the entry at HL
setattr:
	ld de,11
	add hl,de
	ld a,(FNHL)
	ld c,a
	bit 4,(hl)
	jr nz,sa0
	xor (hl)
	and 0D8h
	jr sa1
sa0:	xor (hl)
	and 0FDh
sa1:	ld a,0CFh
	jp nz,fail
	ld (hl),c
	ld a,c
	ret

fftime:	call target
	jr c,fa9
	ld c,a
	ld a,(FNA)
	or a
	jr z,istime
	ld a,c
	call isopen
	ld a,0CAh
	jp c,fail
dotime:	push hl
	ld hl,(FNIX)
	ld (D2TMP2),hl
	ld hl,(FNHL)
	ld (D2TMP3),hl
	pop hl
	call setstamp
	push hl
	call dirty
	pop hl
istime:	ld de,22
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ret

getcd:	ld a,b
	push de
	or a
	jr nz,gc1
	ld a,(DEFDRV)
	inc a
gc1:	call pickdrv
	call cwdtxt
	ld de,WPATH
	ld bc,64
	call segcpy
	call wbase
	pop de
wtext:	push de
	ld hl,WPATH
	ld bc,64
	call copy
	pop de
	ret
chdir:	call godir
	ld hl,(DCLUS)
	push hl
	call cwdp
	pop de
	ld (hl),e
	inc hl
	ld (hl),d
	call cwdtxt
	ex de,hl
	ld hl,WPATH
	ld bc,64
	jp segcpy
dwpath:	call wtext
	ld hl,(WHOLE)
	ld bc,WPATH
	or a
	sbc hl,bc
	jr z,wp1
	inc hl			; (what it ends with is behind a \)
wp1:	add hl,de
	ret

parse:	ld h,d
	ld l,e
	push bc
	ld c,0
	call uget
	or a
	jr z,pa0
	inc hl
	call uget
	dec hl
	cp ':'
	jr nz,pa0
	ld c,4
pa0:	call drvpart
	ld (DRVN),a
	pop af
	bit 3,a
	jr nz,pa6
	call uget
	cp '\'
	jr nz,pa1
	inc hl
	set 0,c
	set 1,c
pa1:	ld (D2TMP),hl
	push bc
	call item
	pop bc
	ld a,(IFLAG)
	and 0F8h
	jr z,pa3
	set 0,c
pa3:	call uget
	cp '\'
	jr nz,pa4
	set 1,c
	inc hl
	jr pa1
pa4:	ld a,(IFLAG)
	or c
	ld b,a
pa5:	ld a,(DRVN)
	ld c,a
	ex de,hl
	ld hl,(D2TMP)
	ret
pa6:	ld (D2TMP),hl		; a disk's name
pa7:	call uget
	cp ' '
	jr c,pa8
	call volterm
	jr z,pa8
	inc hl
	set 0,c
	set 3,c
	jr pa7
pa8:	ld b,c
	jr pa5
volterm: cp 0FFh
	ret z
	cp '/'
	ret z
	cp '|'
	ret z
	cp '<'
	ret z
	cp '>'
	ret z
	cp 7Fh
	ret

pfile:	push hl
	ex de,hl
	call item
	pop de
	push de
	push hl
	ld hl,NAME
	ld bc,11
	call copy
	pop de
	pop hl
	ld a,(IFLAG)
	ld b,a
	or a
	ret z
	inc b
	ret

; It's in D, and in C too
chkchr:	call chk0
	ld c,d
	ret
chk0:	ld a,d
	and 2
	ld a,e
	jr z,ck1
	ld a,d			; the second half
	and 9
	or 4
	ld d,a
	ld a,e
	or a
	jr z,ck4
	ret
ck1:	call half
	jr nc,ck2
	ld a,d
	and 9
	or 2
	ld d,a
	ret
ck2:	ld a,d
	and 9
	ld d,a
	rrca
	jr c,ck3
	ld a,e
	call upper
	ld e,a
ck3:	ld a,e
	bit 3,d
	jr nz,ck5
	call term
	ret nc
ck4:	set 4,d
	ret
ck5:	cp ' '
	jr c,ck4
	call volterm
	jr z,ck4
	ret

; 31h: what drive L's disk is like, 32 bytes at DE
dparm:	push de
	ld a,l
	or a
	jr nz,da1
	ld a,(DEFDRV)
	inc a
da1:	call pickdrv
	ld hl,FIBB
	ld bc,32
	call clear
	ld ix,FIBB
	ld a,(iy+0)
	inc a
	ld (ix+0),a
	ld (ix+2),2
	ld a,(iy+6)
	inc a
	ld (ix+3),a
	ld a,(iy+8)
	ld (ix+4),a
	ld a,(iy+10)
	ld (ix+6),a
	ld a,(iy+11)
	ld (ix+7),a
	ld a,(iy+1)
	ld (ix+11),a
	ld a,(iy+16)
	ld (ix+12),a
	ld l,(iy+17)
	ld h,(iy+18)
	ld (FIBB+13),hl
	ld l,(iy+12)
	ld h,(iy+13)
	ld (FIBB+15),hl
	ld l,(iy+14)
	ld h,(iy+15)
	inc hl
	ld (FIBB+17),hl
	call clsect		; how many sectors: up to the end of the last cluster
	ld (FIBB+9),hl
	call volid2
	pop de
	push de
	ld hl,FIBB
	ld bc,32
	call copy
	pop de
	ret
; The disk's number, when it has one
volid2:	ld hl,0FFFFh
	ld (FIBB+20),hl
	ld (FIBB+22),hl
	ld a,(iy+0)
	cp 7
	jr nz,vo1
	ld hl,201h
	ld (FIBB+20),hl
	ld hl,403h
	ld (FIBB+22),hl
	ret
vo1:	ld de,0
	ld hl,(SECBUF)
	ld b,1
	xor a
	call sectors
	ld hl,(SECBUF)
	ld de,20h
	add hl,de
	ld a,(hl)
	cp 'V'
	ret nz
	inc hl
	ld a,(hl)
	cp 'O'
	ret nz
	ld de,6
	add hl,de
	ld de,FIBB+20
	ld bc,4
	ldir
	ret
