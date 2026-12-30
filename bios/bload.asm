; arqMSX's open BIOS: BASIC's programs, memory and records in files, and the disk's directory. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later

; --- Tape. Each part starts with 10 bytes that say what it is and 6 letters: D3h a program, D0h memory, EAh text
	local
	chunk
tapname:
	push af
	ld a,1
	call ctapon
	pop af
	ld b,10
tn1:	push af
	call ctapo
	pop af
	djnz tn1
	ld hl,FILNAM
	ld b,6
tn2:	ld a,(hl)
	inc hl
	call ctapo
	djnz tn2
	jp XTAPOOF
; Goes on to one of kind A with FILNAM's name, or any when it has none
tapfind:
	ld (FRFLAG+1),a
tf1:	call ctapin
tf5:	ld b,10
tf2:	call ctapi
	ld hl,FRFLAG+1
	cp (hl)
	jr nz,tf1
	djnz tf2
	ld hl,FILNM2
	ld b,6
tf3:	call ctapi
	ld (hl),a
	inc hl
	djnz tf3
	call XTAPIOF
	ld hl,FILNAM
	ld a,(hl)
	cp ' '
	jr z,tf6
	ld de,FILNM2
	ld b,6
tf4:	ld a,(de)
	cp (hl)
	inc de
	inc hl
	jr nz,tf7
	djnz tf4
tf6:	ld hl,foundmsg
	jr tapsay
tf7:	ld hl,skipmsg
	call tapsay
	jr tf1
; Only when it was typed
tapsay:	ld de,(CURLIN)
	ld a,d
	and e
	inc a
	ret nz
	call prt3
	ld hl,FILNM2
	ld b,6
ts1:	ld a,(hl)
	inc hl
	rst 18h
	djnz ts1
	jp crlf
; The name behind CSAVE and CLOAD
tapspec:
	call fspec
	push hl
	ld a,(FRDEV+1)
	or a
	jr nz,tp1
	ld hl,FILNAM+6		; (it was taken for a disk's)
	ld (hl),' '
tp1:	pop hl
	jp chrgot
csavestt:
	call tapspec
	jr z,cs1
	call combyt
	dec a
	cp 2
	jp nc,fcer
	call setbaud
cs1:	push hl
	call numbers
	ld a,0D3h
	call tapname
	xor a
	call ctapon
	ld hl,(TXTTAB)
cs2:	ld de,(VARTAB)
	rst 20h
	jr nc,cs3
	ld a,(hl)
	inc hl
	call ctapo
	jr cs2
cs3:	ld b,7
cs4:	xor a
	call ctapo
	djnz cs4
	pop hl
	jp XTAPOOF
cloadstt:
	sub 91h			; CLOAD? compares
	ld (FRFLAG),a
	jr nz,cd1
	rst 10h
cd1:	ld a,' '
	ld (FILNAM),a
	call chrgot
	call nz,tapspec
	ld a,(FRFLAG)
	or a
	call nz,scratch
	ld a,0D3h
	call tapfind
	call ctapin
	ld hl,(TXTTAB)
cd2:	ld c,10			; until there are ten 0s
cd3:	call ctapi
	ld b,a
	ld a,(FRFLAG)
	or a
	jr z,cd6
	ld (hl),b
	ld de,(STKTOP)
	dec d
	rst 20h
	jp nc,cdomer
cd4:	inc hl
	ld a,b
	or a
	jr nz,cd2
	dec c
	jr nz,cd3
	call XTAPIOF
	jp cloaded
cd6:	ld a,b
	cp (hl)
	jr z,cd4
	ld de,(VARTAB)		; (what's behind the program can be anything)
	rst 20h
	jr nc,cd4
	call XTAPIOF
	jp verr
cdomer:	call XTAPIOF
	call scratch
	jp omerr
; A program's in: where it ends, and Ok or on with it
loaded:	ld a,(FRFLAG)
	or a
	jp z,ready
	push af
	call links
endat:	inc hl
	ld (VARTAB),hl
	pop af
	cp 2
	jr z,runit
loadrc:	call runc
				; (the screen stays as it is, and so do the keys that wait: a program may have typed them)
	jp okmain
runit:	ld a,80h		; (the files that were to be closed are)
	ld (NLONLY),a
	call runc
	xor a
	ld (NLONLY),a
	jp newstt

; --- LOAD, MERGE, RUN and SAVE
	chunk
file0:	xor a
	jp fileix
runfile:
	call fnamed0
	ld a,2
	jr z,ld2
	call wantR
	jr ld1
loadstt:
	call fnamed0
	ld a,1
	jr z,ld2
	call wantR
ld1:	ld a,2			; ,R: it runs, and files stay open
	ld (FRFLAG),a
	jr ld3
mergestt:
	call fnamed0
	ld a,3
ld2:	ld (FRFLAG),a
	call closeall
ld3:	call file0
	call closef
	ld b,1
	call openf
	ld hl,NLONLY		; (now they do)
	set 7,(hl)
	ld a,(FRFLAG)
	cp 3
	call nz,scratch
	push ix			; a cartridge's device says it's a stored program: puts it there itself, and goes on at 6B9Ch
	pop hl
	ld bc,7
	add hl,bc
	bit 7,(hl)
	jr z,ld9
	ld a,(FRFLAG)		; which takes what's on the stack: Z for MERGE, and carry when it's to run
	xor 3
	rrca
	push af
	sbc a,a
	ld (RUNFLG),a		; (the name's been used)
	call HBINL
	call file0		; (the hook can be in another slot, and IX is lost then)
	pop af
ld9:	call getc
	jp c,ld8
	inc a
	jr nz,ldtext
	ld a,(FRFLAG)
	cp 3
	jp z,badmode
	ld a,(ix+4)
	or a
	jp nz,ioerr
	ld c,33
	call fcbat
	ld (hl),1
	inc hl
	ld (hl),0
	ld hl,(STKTOP)
	ld de,(TXTTAB)
	dec h
	or a
	sbc hl,de
	push hl
	ld b,27h
	call dio
	pop de
	rst 20h
	jr nz,ld4
	call unload
	call scratch
	jp omerr
ldbin:	ld (VARTAB),hl		; HL is behind it
ld4:	call unload
	jp loaded
unload:	call file0
	call closef
	call noptr
	xor a
	ld (NLONLY),a
	ret
ldtext:	call ungetc
ld5:	call file0
	call rdline		; (nothing may be on the stack: storeline's end empties it)
	jp c,ld8
	ld hl,BUF
	call spaces
	or a
	jr z,ld5
	call isdigit
	jr nc,ld7
	call linget
	push de
	ld a,(hl)
	cp ' '
	jr nz,ld6
	inc hl
ld6:	call crunch
	pop de
	call storeline
	jr ld5
ld7:	call unload
	ld hl,0FFFFh		; (it's not in a line)
	ld (CURLIN),hl
	jp dirinf
ld8:	call unload
	ld a,(FRFLAG)
	cp 2
	jp z,runit
	jp ready
fnamed0:
	call fspec
fname1:
	ld a,(FRDEV+1)
	or a
	ld a,(FILNAM)
	jr nz,fz1
	cp ' '
	jp z,badname
fz1:	jp chrgot
wantR:	rst 8
	db ','
	rst 8
	db 'R'
	ret
savestt:
	call fnamed0
	ld a,(FRDEV+1)
	jr z,sv1
	rst 8
	db ','
	rst 8
	db 'A'
	ld a,1
sv1:	ld (FRFLAG),a
	push hl
	call file0
	call closef
	ld b,2
	call openf
	ld a,(FRFLAG)
	or a
	jr nz,sv3
	push ix
	call numbers
	pop ix
	ld hl,(TXTTAB)
	dec hl
	ld (hl),0FFh		; what it starts with
	push hl
	ex de,hl
	ld hl,(VARTAB)
	or a
	sbc hl,de
	call dwrite
	pop hl
	ld (hl),0
	jr nz,svfull
savedone:	ld (ix+0),4		; (nothing at its end)
	call closef
	pop hl
	ret
svfull:	jp diskfull
sv3:	ld (PTRFIL),ix
	ld hl,(TXTTAB)
sv4:	ld a,(hl)
	inc hl
	ld b,(hl)
	inc hl
	ld c,a
	or b
	jr z,sv5
	push bc
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	call listline
	call crlf
	pop hl
	jr sv4
sv5:	call toscreen
	call file0
	call closef
	jp ready		; (it's a list: a program ends there)
dwrite:	ld b,26h
	jp dio

; --- BLOAD and BSAVE: FEh, and where it starts, ends and is run
	chunk
; An address behind a comma: DE
comadr:	rst 8
	db ','
	jp frmqnt
; A disk's file has something from 8000h on, but for the video memory, and never less than a byte
bsgood:	ld a,(FRDEV+1)
	or a
	ret nz
	ld hl,(FREND)
	ld de,(FRBEG)
	rst 20h
	jp c,fcerr
	ld a,(FRFLAG)
	or a
	ret nz
	or d
	ret m
	jp fcerr
bsavestt:
	call fnamed0
	call comadr
	ld (FRBEG),de
	ld (FREXE),de
	call chrgot
	call comadr
	ld (FREND),de
	call chrgot
	ld a,0
	jr z,bs2
	rst 8
	db ','
	cp 'S'
	jr nz,bs1
	rst 10h
	ld a,1
	jr bs2
bs1:	call frmqnt
	ld (FREXE),de
	xor a
bs2:	ld (FRFLAG),a
	push hl
	or a
	call z,howmuch		; (no file when that's wrong)
	call bsgood
	ld a,0FEh
	ld (FRHEAD),a
	call file0
	call closef
	ld a,(FRDEV+1)
	or a
	jr nz,bstape
	ld b,2
	call openf
	ld de,FRHEAD
	ld hl,7
	call dwrite
	jr nz,bsfull
	ld a,(FRFLAG)
	or a
	jr nz,bs3
	call howmuch
	call dwrite
	jr nz,bsfull
	jp savedone
bsfull:	jp diskfull
bs3:	ld hl,(FRBEG)
bs4:	ld hl,(FREND)		; from the video memory
	ld bc,(FRBEG)
	or a
	sbc hl,bc
	jp c,savedone
	inc hl
	ld a,h
	or l
	jr nz,bs5
	dec hl			; (all 64 KB: the last byte's on its own)
bs5:	push hl
	call vbuf
	pop bc
	call lesser
	push hl
	push de
	ld hl,(FRBEG)
	call RVADDR
	pop hl
	pop de
	push de
	push hl
	call vcount
bs6:	ini
	jp nz,bs6
	dec a
	jr nz,bs6
	call vnext
	pop de
	pop hl
	push af
	call dwrite
	jr nz,bsfull
	pop af
	jp z,savedone		; (it went round)
	jr bs4
bstape:	inc a
	jp nz,badmode
	ld a,(FRFLAG)
	or a
	jp nz,fcer
	ld a,0D0h
	call tapname
	xor a
	call ctapon
bsnotr:
	ld hl,FRHEAD+1
	ld b,6
bs7:	ld a,(hl)
	inc hl
	call ctapo
	djnz bs7
	call howmuch
	ld b,h
	ld c,l
	ex de,hl
bs8:	ld a,(hl)
	inc hl
	call ctapo
	dec bc
	ld a,b
	or c
	jr nz,bs8
	pop hl
	jp XTAPOOF
bsnote:
; DE where it starts and HL how much it is
howmuch:
	ld de,(FRBEG)
	ld hl,(FREND)
	or a
	sbc hl,de
	jp c,fcer
	inc hl
	ret
howmuch2:
	ld de,(FRBEG)
	ld hl,(FREND)
	or a
	sbc hl,de
	inc hl
	ret
bloadstt: jp 6EC6h
blname:	call fname1
	ld de,0
	ld (FROFF),de
	ld a,0
	jr z,bl2
	rst 8
	db ','
	ld b,1
	cp 'R'
	jr z,bl1
	inc b
	cp 'S'
	jr nz,bl3
bl1:	rst 10h
	ld a,b
	jr z,bl2
	push af
	rst 8
	db ','
	pop af
	jr bl4b
bl3:	xor a
bl4b:	push af
	call frmqnt
	ld (FROFF),de
	pop af
bl2:	ld (FRFLAG),a
	push hl
	call file0
	call closef
	ld a,(FRDEV+1)
	or a
	jp nz,bltape
	ld b,1
	call openf
	ld de,FRHEAD
	ld hl,7
	call dread
	ld a,(FRHEAD)
	cp 0FEh
	jp nz,badmode
	call bloff
	ld a,(FRFLAG)
	cp 2
	jr z,bl4
	call howmuch2		; (one that ends before it starts goes on to the file's end)
	call dread
blend:	call file0
	call closef
	ld a,(FRFLAG)
	dec a
blgo:	pop hl
	ret nz
	push hl			; (where it goes on is right under its return: some programs change it)
	ld hl,blret
	push hl
	call blregs
	jp (hl)
blret:	ld a,(EXPTBL)		; (some come back with their own slot in page 1)
	pop hl
	ret
dread:	ld b,27h
	jp dio
; Everything's further on by the offset
bloff:	ld b,3
bloffb:	ld hl,FRBEG
bo1:	push bc
	ld e,(hl)
	inc hl
	ld d,(hl)
	push hl
	ld hl,(FROFF)
	add hl,de
	ex de,hl
	pop hl
	ld (hl),d
	dec hl
	ld (hl),e
	inc hl
	inc hl
	pop bc
	djnz bo1
	ld hl,(FREXE)
	ld (0FCBFh),hl
	ret
bl4:	call howmuch2		; to the video memory: HL is how much is left
bl5:	push hl
	call vbuf
	push de
	call dread
	pop de
	ld a,h
	or l
	pop bc
	jp z,blend
	ld a,b			; (not more than there is)
	or c
	jp z,blend
	push bc
	call lesser
	push hl
	push de
	ld hl,(FRBEG)
	if MSX2
	ld a,(SCRMOD)		; 16 KB that go round, or all of it
	cp 4
	jr nc,bl9
	ld a,(MODE)		; (a program can say that they don't)
	and 8
	jr nz,bl9
	res 7,h
	res 6,h
	ld (FRBEG),hl		; (so they never seem to be at 64 KB's end)
bl9:
	endif
	call WVADDR
	pop hl
	pop de
	push de
	call vcount
bl8:	outi
	jp nz,bl8
	dec a
	jr nz,bl8
	pop de
	call vnext
	pop hl
	if MSX2
	jp z,blend		; (it went round)
	endif
	or a
	sbc hl,de
	jp z,blend
	jr bl5
	chunk
; The lesser of HL and BC in HL
lesser:	or a
	push hl
	sbc hl,bc
	pop hl
	ret c
	ld h,b
	ld l,c
	ret
	chunk
; DE bytes for INI and OUTI: B and A
vcount:	ld a,d
	ld b,e
	ld c,VDPDAT
	inc b
	dec b
	ret z
	inc a
	ret
; DE further on in the video memory, Z when that's round
vnext:	ld hl,(FRBEG)
	add hl,de
	ld (FRBEG),hl
	ld a,h
	or l
	ret
bltape:	inc a
	jp nz,badmode
	ld a,(FRFLAG)
	cp 2
	jp z,fcer
	ld a,0D0h
	call tapfind
	call ctapin
blnotr:				; (a turbo R doesn't come here, nor at bsnotr: turbo.asm has something there)
	ld hl,FRHEAD+1
	ld b,6
bt1:	call ctapi
	ld (hl),a
	inc hl
	djnz bt1
	ld b,2			; (what a tape starts at stays)
	call bloffb
	call howmuch
	ld b,h
	ld c,l
	ex de,hl
bt2:	call ctapi
	ld (hl),a
	inc hl
	dec bc
	ld a,b
	or c
	jr nz,bt2
	call XTAPIOF
	jp blend
blnote:

; --- Records
	chunk
; Error 5 without a disk system
ckdisk:	push af
	call isdisk
	jp nz,fcer
	pop af
	ret
fieldstt:
	call ckdisk
	call fopen
	cp 4
	jp nz,badmode
	push hl
	call bufst
	ld (FRBEG),hl		; where the next one is, and how much is left
	ld c,14
	call diskat
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld (FREND),de
	pop hl
fd1:	call chrgot
	ret z
	rst 8
	db ','
	call getb
	push af
	call chrgot
	rst 8
	db 'A'
	rst 8
	db 'S'
	call ptrnew
	call wantstr
	pop af
	push hl
	ld (de),a
	inc de
	ld hl,(FRBEG)
	ex de,hl
	ld (hl),e
	inc hl
	ld (hl),d
	ld c,a
	ld b,0
	ex de,hl
	add hl,bc
	ld (FRBEG),hl
	ld hl,(FREND)
	or a
	sbc hl,bc
	ld (FREND),hl
	pop hl
	jr nc,fd1
	ld e,50
	jp error
; GET and PUT [#]n[,record]
getstt:
	if MSX2
	call isdate
	jp nc,getdate
	endif
	ld a,27h
	db 1			; (over the next)
putrec:	ld a,26h
	push af
	call fopen
	cp 4
	jp nz,badmode
	call chrgot
	jr z,gr1
	rst 8
	db ','
	call frmqnt
	ld a,d
	or e
	jp z,fcer
	dec de
	push hl
	ld c,33
	call fcbat
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	ld (hl),0
	pop hl
gr1:	pop af
	push hl
	ld b,a
	call bufst
	ex de,hl
	ld hl,1
	push bc
	call dio
	pop bc
	jr z,gr4
	ld a,b
	cp 26h
	jp z,diskfull
	ld a,h			; (part of one is enough)
	or l
	jp z,pastend
gr4:	ld (ix+5),0
	ld (ix+6),0
	pop hl
	ret
; LSET and RSET
rsetstt: scf
	jr ls0
lsetstt: or a
ls0:	call ckdisk
	push af
	call ptrnew
	call wantstr
	push de
	call chrgot
	rst 8
	db TEQ
	call frmevl
	pop de
	pop af
	push hl
	push af
	call frestr
	ld c,(hl)		; HL and C what's to go in, DE and B where
	inc hl
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,(de)
	ld b,a
	inc de
	push hl
	ex de,hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	pop hl
	ld a,b
	sub c
	jr nc,ls1
	ld c,b
	xor a
ls1:	ld b,a
	pop af
	call c,lspad
	inc c
ls2:	dec c
	jr z,ls3
	ld a,(hl)
	ld (de),a
	inc hl
	inc de
	jr ls2
ls3:	call lspad
	pop hl
	ret
lspad:	inc b
lp1:	dec b
	ret z
	ld a,' '
	ld (de),a
	inc de
	jr lp1

; --- The disk
	chunk
lfilesstt:
	ld a,1
	ld (PRTFLG),a
filesstt:
	call ckdisk
	ld a,' '
	ld (FILNAM),a
	ld de,0
	ld (FRDEV),de
	call chrgot
flname:	call nz,fspec
	push hl
	ld a,(FRDEV+1)
	or a
	jp nz,fcer
	ld hl,FILNAM
	ld a,(hl)
	cp ' '
	jr nz,fl2
	ld b,11
fl1:	ld (hl),'?'
	inc hl
	djnz fl1
fl2:	call file0
	call closef
	call mkfcb
	ld de,(NULBUF)
	ld c,1Ah
	call bdos
	ld c,11h
	call fcbdo
	jp nz,notfnd
flhead:	ld a,(TTYPOS)		; (the screen's, for the printer too)
	or a
	call nz,crlf
fl3:	call breakkey
	ld hl,(NULBUF)
	inc hl
	ld b,8
	call flput
	ld a,(hl)
	cp ' '
	jr z,fl4
	ld a,'.'
fl4:	rst 18h
	ld b,3
	call flput
	ld a,(PRTFLG)		; another one behind it when there's room
	or a
	ld a,' '
	jr nz,fl7
	call outcol
	add a,13
	ld hl,LINLEN
	cp (hl)
	ld a,' '
	jr nc,fl8
	jr fl5
fl7:	rst 18h
fl8:	call crlf
	jr fl6
fl5:	rst 18h
fl6:	ld c,12h
	call fcbdo
	jr z,fl3
	call toscreen
	pop hl
	ret
flput:	ld a,(hl)
	inc hl
	rst 18h
	djnz flput
	ret
killstt:
	call fondisk
	push hl
	call file0
	call closef
	call mkfcb
	call ckopen
	ld c,13h
kl1:	call fcbdo
	pop hl
	ret z
	jp notfnd
namestt:
	call fondisk
	rst 8
	db 'A'
	rst 8
	db 'S'
	call keepname
	ld bc,(FRDEV)
	push bc
nmsec:	call fondisk
	pop bc
	call nmdrive
	call swapname
	push hl
	call file0
	call closef
	call mkfcb
	call ckopen
	ld c,17
	call fcbat
	ex de,hl
	ld hl,FILNM2
	call fcbname
	ld c,17h
	call fcbdo
	pop hl
	ret z
	call mkfcb
	ld c,0Fh
	call fcbdo
	jp nz,notfnd
	jp exists
; FILNAM to FILNM2, and one for the other
keepname:
	push hl
	ld hl,FILNAM
	ld de,FILNM2
	ld bc,11
	ldir
	pop hl
	ret
; COPY "from" [TO "to"]
copystt:
	if MSX2
	cp '('
	jp z,copybox
	call isalpha
	jr nc,cy0
	push hl			; an array, or a string
	call arrname
	pop hl
	ld a,(VALTYP)
	cp 3
	jp nz,copybox
cy0:
	endif
	if MSX2
	ld (CPTEXT),hl
	endif
	call fondisk
	call keepname
	ld bc,(FRDEV)
	push bc
	ld a,0			; (to where one is, when nothing's said)
	ld (FRDEV),a
	jr z,cy1
	if MSX2
	ld a,(hl)
	cp ','
	jp z,cypict
	endif
	rst 8
	db TTO
	if MSX2
	cp '('
	jp z,cypict
	call isalpha
	jr nc,cy0b
	push hl
	call arrname
	pop hl
	ld a,(VALTYP)
	cp 3
	jp nz,cypict
cy0b:
	endif
	call fspec
	ld a,(FRDEV+1)
	or a
	jp nz,fcer
	ld a,(FILNAM)
	cp ' '
	jr nz,cy1
	push hl
	call swapname
	call keepname
	pop hl
	if MSX2
	jr cy1
cypict:	pop bc			; it's a picture: from the start again
	ld hl,(CPTEXT)
	jp copybox
	endif
cy1:	pop bc
	push hl
	call cystart
cyall:	call cynext		; (? and * can be in either name: one file after another)
	jr c,cyend
	call file0
	call closef
	ld b,1
	call openf
	call swapname
	ld a,(CYTO)
	ld (FRDEV),a
	ld hl,CYFILE
	ld de,CYKEEP
	ld bc,9
	push hl
	ldir
	pop ix
	ld b,2
	call openf
cy2:	call file0
	ld hl,-600
	add hl,sp
	ld de,(STREND)
	or a
	sbc hl,de
	jp c,omerr
	call dread
	ld a,h
	or l
	jr z,cy3
	ld de,(STREND)
	ld ix,CYFILE
	call dwrite
	jr z,cy2
	jp diskfull
cy3:	ld ix,CYFILE
	ld (ix+0),4
	call closef
	ld hl,CYKEEP
	ld de,CYFILE
	ld bc,9
	ldir
	jr cyall
cyend:	pop hl
	ret
; A file without a buffer, with its FCB in BUF: its 9 bytes are in KBUF, where the statement can be, and are put back
CYFILE	equ BUF-265
CYKEEP	equ BUF+37
CYNAME	equ BUF+46		; both names as they were given, the drives, and how many files are done
CYFROM	equ CYNAME+22
CYTO	equ CYFROM+1
CYDONE	equ CYTO+1
CYFCB	equ BUF		; (all of these at its start: the third part has its stack at the end, and others' interrupts are on it)
CYDMA	equ BUF+72
CYANY	equ CYDONE+1		; not 0 once there was one

; DSKF(n), DSKI$(d,s) and DSKO$ d,s
	chunk
dskffn:	call ckdisk
	call dacbyte
	ld e,a
	ld c,1Bh
	call bdos
	inc a
	jp z,baddrv
	jp makint
dskifn:
	rst 8
	db '('
	call dskarg
	call chrgot
	rst 8
	db ')'
	push hl
	ld b,2Fh
	call dsksec
	call nostr
	pop hl
	ret
dskostt:
	call dskarg
	push hl
	ld b,30h
	call dsksec
	pop hl
	ret
dskarg:	call ckdisk
	call getb
	push af
	call chrgot
	rst 8
	db ','
	call frmqnt
	pop af
	or a
	jr z,da1
	dec a
da1:	ld (FRDEV),a
	ret
dsksec:	push de
	push bc
	ld de,(0F351h)
	ld c,1Ah
	call bdos
	pop bc
	pop de
	ld a,(FRDEV)
	ld l,a
	ld h,1
	ld c,b
	call bdos
	or a
	ret z
	ld e,69
	jp error

; --- When BASIC starts with a disk: errors are its own, and AUTOEXEC.BAS runs
	chunk
diskgo:	call isdisk
	ret nz
	ld hl,diskmsg
	call prt3
	ld hl,diskerr
	ld (0F327h),hl
	ld hl,0F327h		; (a disk's own start can have put others there)
	ld (0F323h),hl
	inc hl
	inc hl
	ld (0F325h),hl
	ld hl,0FD09h
	ld a,(hl)
	ld (hl),2		; (once)
	cp 3
	jr z,dg1
	dec a
	ret nz
	ld hl,autoname
	ld de,FILNAM
	ld bc,11
	ldir
	ld hl,0
	ld (FRDEV),hl
	call file0
	call mkfcb
	ld c,0Fh
	call fcbdo
	ret nz
	jr dg4
dg1:	ld hl,BUF		; from MSX-DOS: the name's there
	ld b,-1 and 0FFh
	push hl
dg2:	inc b
	ld a,(hl)
	inc hl
	or a
	jr z,dg3
	cp 13
	jr nz,dg2
	dec hl
	ld (hl),0
dg3:	pop hl
	ld a,b
	or a
	ret z
	call bufstr
	ld hl,ENDPRG		; (nothing behind it)
	inc hl
	call fspec1
dg4:	ld a,2
	jp ld2
autoname: db "AUTOEXECBAS"
	chunk 0
; MSX-DOS's kernel couldn't read or write: C says why. Its ROM's in page 1
diskerr:
	ld a,c
	and 0FEh
	ld e,68
	jr z,de1
	ld e,70
	cp 2
	jr z,de1
	dec e
de1:	push de
	ld a,(EXPTBL)
	ld h,40h
	call enaslt
	ei
	pop de
	jp error
	chunk
