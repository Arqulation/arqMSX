; arqMSX's open BIOS: BASIC's files, on disk, tape, screen and printer. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; A file has 9 bytes and a buffer of 256, and with a disk an FCB of MSX-DOS's after it. Of the 9: what it's open for (0 closed,
; 1 input, 2 output, 4 records), where MSX-DOS's FCB is, the device (0 a disk), whether the buffer's to be filled first,
; and where in it. IX is the file here

CDISK	equ 0
CCAS	equ 0FFh
CLPT	equ 0FEh
CCRT	equ 0FDh
CGRP	equ 0FCh
CMEM	equ 0FBh		; (the MSX2 has a RAM disk)
FRDEV	equ PARM1+70		; what the name says: the drive, and the device
FRREC	equ PARM1+72		; a record's length
FRFLAG	equ PARM1+74
FRHEAD	equ PARM1+76		; a binary file's first 7 bytes
FRBEG	equ FRHEAD+1
FREND	equ FRHEAD+3
FREXE	equ FRHEAD+5
FROFF	equ PARM1+84
BDOSF	equ 0F37Dh
FCBS	equ 0F345h		; a disk's ROM has FCBs for BASIC's files: how many, and where
FCBASE	equ 0F353h
XTAPION	equ 0E1h
XTAPIN	equ 0E4h
XTAPIOF	equ 0E7h
XTAPOON	equ 0EAh
XTAPOUT	equ 0EDh
XTAPOOF	equ 0F0h
	local
	chunk
badnum:	ld e,52
	db 1			; (LD BC,: over the next one)
notfnd:	ld e,53
	db 1
isopen:	ld e,54
	db 1
pastend: ld e,55
	db 1
badname: ld e,56
	db 1
dirinf:	ld e,57
	db 1
notopen: ld e,59
	db 1
badmode: ld e,61
	db 1
baddrv:	ld e,62
	db 1
exists:	ld e,65
	db 1
diskfull: ld e,66
	db 1
manyf:	ld e,67
	db 1
ioerr:	ld e,19
	db 1
verr:	ld e,20
	jp error
; Z with a disk
isdisk:	ld a,(BDOSF)
	cp 0C3h
	ret
bdos:	push ix
bdos1:	call BDOSF
	pop ix
	ret

; --- Names
; The one at HL to FILNAM, and FRDEV
	chunk
fspec:	call frmevl
fspec1:	push hl
	call frestr
	ld b,(hl)
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	ex de,hl
	ld e,b
	call hpard
	ld b,e
	ex de,hl
	push de
	push bc
	ld c,0
	inc b
fs1:	dec b
	jr z,fs4
	ld a,(de)
	inc de
	cp ':'
	jr z,fs2
	inc c
	jr fs1
fs4:	pop bc			; no device in it
	pop de
	call isdisk
	ld hl,CDISK*256
	jr z,fs5
	ld hl,CCAS*256
	jr fs5
fs2:	pop hl
	pop hl			; its start
	dec b
	push de
	ld a,c
	dec a
	jr z,fs7
	push bc
	cp 2
	jr nz,fsx
	ld de,devices
fs3:	ld a,(de)
	or a
	jr z,fsx
	ld c,a
	inc de
	push hl
	ld b,3
	scf
fs6:	push af
	ld a,(hl)
	call upper
	ex de,hl
	sub (hl)
	ex de,hl
	inc hl
	inc de
	jr z,fs8
	pop af
	or a
	push af
fs8:	pop af
	djnz fs6
	pop hl
	jr nc,fs3
	ld h,c
	ld l,0
	pop bc
	jr fs9
fsx:	pop bc
	push bc
	call devfind		; a cartridge's?
	jp c,badname
	ld h,a
	ld l,0
	pop bc
	jr fs9
fs7:	ld a,(hl)
	call upper
	sub 'A'-1
	jp z,baddrv
drvmax:	ld l,a			; (a turbo R's can have a directory with it)
	ld h,CDISK
	call isdisk
	jp nz,badname
drvmany: ld a,(0F347h)		; how many there are
	cp l
	jp c,baddrv
fs9:	pop de
fs5:	ld (FRDEV),hl
	ld a,h
	push de
	ld hl,FILNAM
	push af
	ld de,11
fsa:	ld (hl),' '
	inc hl
	dec e
	jr nz,fsa
	pop af
	pop hl
	ld de,FILNAM
	inc b
	if MSX2
	cp CMEM
	jr z,fsd
	endif
	ld c,11			; as they are: what a disk makes of them is fcbname's (and a tape's only has the first 6 letters)
fsb:	dec b
	jr z,fs0
	inc c			; (what's over 8 goes on in the second part, and what's over that is left out)
	dec c
	jr z,fs0
	ld a,(hl)
	inc hl
	cp '.'
	jr z,fsbd
	ld (de),a
	inc de
	dec c
	jr fsb
fsbd:	ld a,c
	cp 11
	jp z,badname		; (nothing before it)
	ld c,3
	cp c
	jp c,badname		; (a second one, or too late)
	ld de,FILNAM+8
	jr fsb
	if MSX2
fsd:	ld c,11			; (what's over 8 goes on in the second part)
fsc:	dec b
	jr z,fs0
	ld a,(hl)
	inc hl
	cp ' '
	jr z,fsc
	jp c,badname
	cp '.'
	jr z,fsdot
	cp '*'
	jr z,fsstar
	call upper
	inc c
	dec c
	jr z,fsc
	ld (de),a
	inc de
	dec c
	jr fsc
fsdot:	ld de,FILNAM+8
	ld c,3
	jr fsc
fsstar:	ld a,c
	sub 3
	jr c,fss1
	jr z,fss1
	ld c,a
fss1:	inc c
fse:	dec c
	jr z,fsc
	ld a,'?'
	ld (de),a
	inc de
	jr fse
	endif
fs0:	ld a,(FRDEV+1)
	or a
	call z,nmcheck
	pop hl
	jp chrgot
devices:
	db CCAS,"CAS",CLPT,"LPT",CCRT,"CRT",CGRP,"GRP"
	if MSX2
	db CMEM,"MEM"
	endif
	db 0
; Cartridges can take what they know off a name of E letters at HL, and look 3 places down the stack for who has it
hpard:	call 0FEB2h
	ret
; One that has to have a name
fnamed:	call fspec
	ld a,(FILNAM)
	cp ' '
	jp z,badname
	jr fs0b
; The same for a disk only
fondisk: call fnamed
	ld a,(FRDEV+1)
	or a
	jp nz,fcer
fs0b:	jp chrgot

; --- Numbers
; HL file A
fileat:	ld hl,MAXFIL
	cp (hl)
	jr z,fa1
	jp nc,badnum
fa1:	ld l,a
	ld h,0
	add hl,hl
	push de
	ld de,(FILTAB)
	add hl,de
	pop de
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ret
fileix:	push hl
	call fileat
	push hl
	pop ix
	pop hl
	ld a,(ix+0)
	or a
	ret
; IX the one whose number's at HL, with or without a #
fnum:	call chrgot
	cp '#'
	jr nz,fu1
	rst 10h
fu1:	call getb
	jr fileix
fopen:	call fnum
	ret nz
	jp notopen
; DAC's
fdac:	call dacbyte
	call fileix
	ret nz
	jp notopen

; --- MSX-DOS
; HL records to or from DE, by function B: A isn't 0 when that's not all, HL is how many
	chunk
dio:	push hl
	push bc
	ld c,1Ah
	call bdos
	pop bc
	pop hl
	ld c,b
fcbdo:	ld e,(ix+1)
	ld d,(ix+2)
	call bdos
	or a
	ret
; Its FCB, for what's in FRDEV and FILNAM: the disk's ROM has some, 37 bytes each, for the first files. A file without a
; buffer has its own.
	chunk
mkfcb:	ld a,ixh
	ld hl,CYFILE+265
	cp (CYFILE)/256
	jr z,mk4
	if MSX2
	ld hl,0F577h		; (COPY's with a picture is there: programs have code of their own in file 0's buffer)
	cp (CPFILE)/256
	jr z,mk4
	endif
	ld hl,(FILTAB)
	ld e,(hl)
	inc hl
	ld d,(hl)
	push ix
	pop hl
	or a
	sbc hl,de
	ld de,265
	ld a,0FFh
mk2:	inc a
	sbc hl,de
	jr nc,mk2
	ld hl,FCBS
	cp (hl)
	jp nc,badnum
	ld hl,(FCBASE)
	ld de,37
	inc a
mk3:	dec a
	jr z,mk4
	add hl,de
	jr mk3
mk4:	ld (ix+1),l
	ld (ix+2),h
	ld a,(FRDEV)
	or a			; (the drive in use has its number: another file may say it)
	jr nz,mk5
	ld a,(0F247h)
	inc a
mk5:	ld (hl),a
	inc hl
	ex de,hl
	ld hl,FILNAM
	call fcbname
	ld b,25
	xor a
mf1:	ld (de),a
	inc de
	djnz mf1
	ret
; Error 64 when a file with the name in this one's FCB, IX, is open
	chunk
ckopen:	xor a
	ld (FRFLAG+1),a
ckopn2:	push ix
	ld l,(ix+1)
	ld h,(ix+2)
	ld a,(MAXFIL)
co1:	or a
	jr z,co5
	push af
	push hl
	call fileix
	ld a,(ix+0)
	dec a
	cp 8
	jr nc,co4
	ld a,(ix+4)
	or a
	jr nz,co4
	ld e,(ix+1)
	ld d,(ix+2)
	ld b,12
co2:	ld a,(de)
	cp (hl)
	jr z,co3
	ld a,(hl)
	cp '?'
	jr nz,co4
co3:	inc hl
	inc de
	djnz co2
	ld a,(FRFLAG+1)		; (54 when it's to open it again)
	or a
	ld e,64
	jr z,co6
	ld e,54
co6:	jp error
co4:	pop hl
	pop af
	dec a
	jr co1
co5:	pop ix
	ret
; HL where byte C of it is
fcbat:	ld b,0
	ld l,(ix+1)
	ld h,(ix+2)
	add hl,bc
	ret

; --- Open and close
; B is what for: 1, 2, 4, or 8 for more at its end
	chunk
openf:	ld a,b
	ld (FRFLAG+1),a
	push ix
	pop hl
	ld b,9
	xor a
of1:	ld (hl),a
	inc hl
	djnz of1
	inc a
	ld (ix+5),a
	ld a,(FRDEV+1)
	ld (ix+4),a
	or a
	jp nz,ofdev
	ld a,(FILNAM)
	cp ' '
	jp z,badname
	call mkfcb
	ld c,1
	call fcbat
	ld b,11
of2:	ld a,(hl)		; one file, not all that are like it
	inc hl
	cp '?'
	jp z,badname
	djnz of2
	call ckopn2
	ld a,(FRFLAG+1)
	cp 2
	jr z,of3
	ld c,0Fh
	call fcbdo
	jr z,of4
	ld a,(FRFLAG+1)
	cp 4
	jp nz,notfnd
of3:	ld c,16h
	call fcbdo
	jp nz,manyf
of4:	ld c,14
	call fcbat
	ld de,(FRREC)
	ld a,(FRFLAG+1)
	cp 4
	jr z,of5
	ld de,1
of5:	ld (hl),e
	inc hl
	ld (hl),d
	cp 8
	jr nz,of9
	inc hl			; at the end: but in front of what marks it
	push hl
	ld c,33
	call fcbat
	ex de,hl
	pop hl
	ld bc,4
	ldir
	ld c,33
	call fcbat
	push hl
	ld a,(hl)
	inc hl
	or (hl)
	inc hl
	or (hl)
	pop hl
	jr z,of8
	call decrr
	ld de,(NULBUF)
	ld hl,1
	ld b,27h
	call dio
	ld hl,(NULBUF)
	ld a,(hl)
	cp 1Ah
	jr nz,of8
	ld c,33
	call fcbat
	call decrr
of8:	ld a,2
of9:	ld (ix+0),a
	ret
decrr:	ld a,(hl)
	dec (hl)
	inc hl
	or a
	jr z,decrr
	ret
ofdev:
	call cartdev
	jr nc,ofd1
	ld a,(FRFLAG+1)
	ld (ix+0),a
	xor a
	call devio
	ld a,(FRFLAG+1)
	cp 8
	jr z,of8
	jr of9
ofd1:	ld a,(ix+4)
	if MSX2
	cp CMEM
	ld a,0
	jp z,memdo
	ld a,(ix+4)
	endif
	inc a
	ld a,(FRFLAG+1)
	jr z,ofcas
	cp 1			; the screen and the printer only take
	jp z,badname
	cp 8
	jp z,badname
	jr of8
ofcas:	cp 1
	jr z,oftape
	cp 2
	jp nz,badname
	ld a,0EAh
	call tapname
	jr of8
oftape:	ld a,0EAh
	call tapfind
	ld a,1
	jr of9

; IX closes
closef:	ld a,(ix+0)
	or a
	ret z
	call cartdev
	ld a,2
	jr nc,cf1
	call devio
	jr cf9
cf1:	cp (ix+0)
	jr nz,cf5
	ld a,(ix+4)
	if MSX2
	cp CMEM
	jr z,cf3
	endif
	inc a
	cp 2
	jr nc,cf9		; (only disk and tape have more to do)
	ld a,1Ah
	call putc
	ld a,(ix+4)
	or a
	jr z,cf3
cf2:	ld a,(ix+6)		; a tape's last part is as long as the others
	or a
	jr z,cf9
	ld a,1Ah
	call putc
	jr cf2
cf3:	ld c,(ix+6)
	ld b,0
	ld a,c
	or a
	call nz,wblock
cf5:	ld a,(ix+4)
	or a
	jr nz,cf8
	ld c,10h
	call fcbdo
cf8:
	if MSX2
	cp CMEM
	ld a,1
	call z,memdo
	endif
cf9:	ld (ix+0),0
	ret
closeall:
	ld a,(NLONLY)
	rlca
	ret c
	push hl
	push de
	push bc
	push ix
	ld a,(MAXFIL)
ca1:	push af
	call fileix
	call closef
	pop af
	dec a
	jp p,ca1
	pop ix
	pop bc
	pop de
	pop hl
	ret
closestt:
	jr z,closeall
cl1:	call fnum
	push hl
	call closef
	pop hl
	call chrgot
	ret z
	rst 8
	db ','
	jr cl1

	chunk
; For programs: file A, on the device D, for what's in E
openfor:
	push hl
	push de
	call fileix
	pop bc
	ld l,b			; (the drives have the lowest numbers)
	ld h,b
	ld a,b
	cp 9
	ld a,0
	jr nc,of11
	ld h,a
	jr of12
of11:	ld l,a
of12:	ld (FRDEV),hl
	ld b,c
	push ix
	call openf
	pop hl
	ld (PTRFIL),hl
	pop hl
	ret
; OPEN "name" [FOR INPUT, OUTPUT or APPEND] AS [#]n [LEN=m]
	chunk
openstt:
	call fspec
	ld b,4
	cp 82h
	jr nz,op3
	rst 10h
	ld b,1
	cp 85h
	jr z,op2
	inc b
	cp 9Ch			; (OUT and PUT)
	jr nz,op1
	rst 10h			; (there can be a space)
	cp 0B3h
	jp nz,synerr
	jr op2
op1:	ld b,8
	rst 8
	db 'A'
	rst 8
	db 'P'
	rst 8
	db 'P'
	cp 81h			; (and END)
	jp nz,synerr
op2:	rst 10h
op3:	push bc
	rst 8
	db 'A'
	rst 8
	db 'S'
	ld de,(FRDEV)
	push de
	call fnum
	jp nz,isopen
	ld a,e
	or a
	jp z,badnum
	pop de
	ld (FRDEV),de
	ld de,256
	ld (FRREC),de
	call chrgot
	jr z,op4
	rst 8
	db 0FFh
	rst 8
	db 92h
	rst 8
	db TEQ
	call posint
	ld a,d
	or e
	jp z,fcer
	dec de
	ld a,d
	or a
	jp nz,fcer
	inc de
	ld (FRREC),de
op4:	pop bc
	push hl
	call openf
	ld a,(ix+4)
	or a
	jr nz,op5
	ld a,(ix+0)
	dec a
	jr nz,op5
	call getc		; (LOC says what's been read, and that much is at once)
	call nc,ungetc
op5:	call noptr
	pop hl
	ret
; A cartridge's device leaves its file there
noptr:	ld hl,0
	ld (PTRFIL),hl
	ret

; --- A character at a time
; A to the file that PRINT has. All stays
	chunk
fileout:
	push hl
	push de
	push bc
	push ix
	push af
	ld ix,(PTRFIL)
	call putc
	pop af
	pop ix
	pop bc
	pop de
	pop hl
	ret
putc:	ld c,a
	call cartdev
	ld a,6
	jp c,devio
	ld a,(ix+4)
	if MSX2
	cp CMEM
	jr z,pc3
	endif
	inc a
	cp 2
	jr c,pc3
	cp CLPT+1
	ld a,c
	jp z,outdlp
	ld a,(ix+4)
	cp CCRT
	ld a,c
	jp z,0A2h
	ld a,(SCRMOD)		; (a picture to print in)
	cp 2
	jp c,fcer
	ld a,c
	jp 8Dh
pc3:	call bufat
	ld (hl),c
	inc (ix+6)
	ret nz
	ld bc,256
; The buffer's first BC bytes go
wblock:	ld a,(ix+4)
	or a
	jr nz,wb2
	ld a,(ix+0)
	cp 4
	ld e,50
	jp z,error
	call bufst
	ex de,hl
	ld h,b
	ld l,c
	ld b,26h
	call dio
	ret z
	jp diskfull
wb2:
	if MSX2
	cp CMEM
	ld a,2
	jp z,memdo
	endif
	xor a
	call ctapon
	call bufst
	ld b,0
wb3:	ld a,(hl)
	inc hl
	call ctapo
	djnz wb3
	jp XTAPOOF
bufat:	ld e,(ix+6)
	ld d,0
	jr bf1
bufst:	ld de,0
bf1:	push ix
	pop hl
	add hl,de
	ld de,9
	add hl,de
	ret
ctapon:	push ix
	call XTAPOON
	pop ix
	ret nc
	jp ioerr
ctapo:	push hl
	push de
	push bc
	push ix
	call XTAPOUT
	pop ix
	pop bc
	pop de
	pop hl
	ret nc
	jp ioerr
ctapin:	push ix
	call XTAPION
	pop ix
	ret nc
	jp ioerr
ctapi:	push hl
	push de
	push bc
	push ix
	call XTAPIN
	pop ix
	pop bc
	pop de
	pop hl
	ret nc
	jp ioerr
; A the next one, carry at the end. The others stay
getc:	push hl
	push de
	push bc
	bit 0,(ix+5)
	call nz,refill
	call bufat
	ld a,(hl)
	cp 1Ah
	scf
	jr z,gc1
	inc (ix+6)
	jr z,gc3
	call cartdev		; (one at a time)
	jr nc,gc2
gc3:	ld (ix+5),1
gc2:	ld a,(hl)
	or a
gc1:	pop bc
	pop de
	pop hl
	ret
; The next one that isn't 0
getcn:	call getc
	ret c
	ret nz
	jr getcn
; The last one, A, is still to come. (A 0 isn't, as on a real one: OPEN and EOF lose it)
ungetc:	or a
	ret z
	dec (ix+6)
	ld (ix+5),0
	ret
refill:	ld (ix+5),0
	ld (ix+6),0
	call bufst
	call cartdev
	jr nc,rf4
	ld a,8
	call devio
	ld (hl),a
	ret nc
	ld (hl),1Ah
	ret
rf4:
	ld a,(ix+4)
	or a
	jr nz,rf2
	push hl
	ex de,hl
	ld hl,256
	ld b,27h
	call dio
	pop de
	ld a,h
	or a
	ret nz
	add hl,de
	ld (hl),1Ah
	ret
rf2:
	if MSX2
	cp CMEM
	ld a,3
	jp z,memdo
	endif
	push hl
	call ctapin
	pop hl
	ld b,0
rf3:	call ctapi
	ld (hl),a
	inc hl
	djnz rf3
	jp XTAPIOF

	if MSX2
	chunk
; The RAM disk does A with IX's file
memdo:	push hl
	push de
	push bc
	push ix
	push ix
	pop hl
	ld ix,20Ch
	call extrom
	pop ix
	pop bc
	pop de
	pop hl
	ret
	endif
; --- What PRINT, INPUT and the functions do with one
	chunk
prfile:	call fopens
	dec a
	jp z,badnum
	ld (PTRFIL),ix
	call chrgot
	ret z
	rst 8
	db ','
	ret
; One that's read or written in a row
fopens:	call fopen
	cp 4
	jp z,badmode
	ret
rdfile:	call fopens
	cp 2
	jp z,badnum
	ret
infile:	call rdfile
in1:	call chrgot
	ret z
	rst 8
	db ','
	push ix
	call ptrnew
	pop ix
	push hl
	push de
	push ix
	ld a,(VALTYP)
	push af
	call rditem
	pop af
	push af
	cp 3
	jr z,in2
	ld c,0
	ld hl,BUF
	call getitem		; (what's no number is 0)
	jr in3
in2:	call bufstr
in3:	pop af
	pop ix
	pop de
	push ix
	call assign
	pop ix
	pop hl
	jr in1
; The B letters in BUF as a string
bufstr:	ld hl,DSCTMP
	ld (hl),b
	inc hl
	ld (hl),BUF and 0FFh
	inc hl
	ld (hl),BUF/256
	jp putstr
; One of type A to BUF
rditem:	ld d,a
	ld hl,BUF
	ld bc,0			; C the quote, when there is one
ri1:	call getcn
	jp c,pastend
	cp ' '
	jr z,ri1
	cp 10
	jr z,ri1		; (an empty line is one that's empty)
	cp '"'
	jr nz,ri2
	ld a,d
	cp 3
	ld a,'"'
	jr nz,ri2
	ld c,a
ri3:	call getcn
	jr c,ri9
ri2:	inc c
	dec c
	jr nz,ri4
	cp ','
	jr z,ri9
	cp 10
	jr z,ri3
	cp 13
	jr z,rilf
	cp ' '
	jr nz,ri5
	ld a,d
	cp 3
	ld a,' '
	jr z,ri5
ri6:	call getcn		; what's behind it and in front of the next
	jr c,ri9
	cp ' '
	jr z,ri6
	cp ','
	jr z,ri9
	cp 13
	jr z,rilf
	call ungetc
	jr ri9
ri4:	cp c
	jr z,ri6
ri5:	ld (hl),a
	inc hl
	inc b
	ld a,b
	inc a
	jr nz,ri3
	jr ri9
rilf:	call eatlf
ri9:	ld (hl),0
	ret
eatlf:	call getc
	ret c
	cp 10
	jp nz,ungetc
	ret
linefile:
	call rdfile
	call chrgot
	rst 8
	db ','
	push ix
	call ptrnew
	pop ix
	call wantstr
	push hl
	push de
	call rdline
	jp c,pastend
	call bufstr
	pop de
	ld a,3
	call assign
	pop hl
	ret
; A line to BUF, B its length. Carry at the end
rdline:	ld hl,BUF
	ld b,0
	call getcn
	ret c
	jr rl2
rl1:	call getcn
	jr c,rl9
rl2:	cp 13
	jr z,rl3
	ld (hl),a
	inc hl
	inc b
	ld a,b
	inc a
	jr nz,rl1
	jr rl9
rl3:	call eatlf
rl9:	ld (hl),0
	or a
	ret
; INPUT$(n,#file): A how many, HL at the comma
infilefn:
	push af
	rst 10h
	call fopens
	cp 2
	jp z,pastend
	call chrgot
	rst 8
	db ')'
	pop af
	push hl
	push af
	call makestr
	pop af
	or a
	jr z,if2
	ld b,a
if1:	call getc
	jp c,pastend
	ld (de),a
	inc de
	djnz if1
if2:	call putstr
	pop hl
	ret
eoffn:	ld b,14
	call dvfn
	cp 1
	jr z,eo1
	ld a,(ix+4)
	or a
	jp z,badmode
	jp fcer
eo1:	call getc
	ld hl,-1
	jr c,eo2
	inc hl
	call ungetc
eo2:	jp makint
locfn:	ld b,10
	call dvfn
	ld c,33
	call diskat
lo2:	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	jp fnword
diskat:	ld a,(ix+4)
	or a
	jp z,fcbat
	if MSX2
	cp CMEM
	jp nz,fcer
	pop hl			; LOF and LOC are done with then
	ld a,c
	jp memdo
	else
	jp fcer
	endif
loffn:	ld b,12
	call dvfn
	ld c,16
	call diskat
	ld a,(hl)
	inc hl
	ld e,(hl)
	inc hl
	ld b,(hl)
	ld l,a
	ld h,e
	jp filelen
