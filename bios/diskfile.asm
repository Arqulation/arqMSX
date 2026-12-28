; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; MSX-DOS's kernel: the disk, its FAT and directory, and the files. IY is always the drive's parameters (the DPB)

; Every function that has to do with a disk is called by way of this: what comes after the call is where it is. A is what
; it gives back, and then L too, with H and B 0
filefn:	ex (sp),hl
	ld (FNDE),de
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ex (sp),hl
	ld (FNHL),hl
	pop hl
	push ix
	push iy
	ld (FNSP),sp
	ld bc,fnback
	push bc
	jp (hl)
fnback:	ld l,a
fnbac2:	ld h,0
fnbac3:	ld b,0
	ld c,b
	pop iy
	pop ix
	ret

; MSX-DOS takes HL and BC as they come from a function that says so; from the others it's A it hands on
inregs:	push af
	xor a
	if KERNEL2
	ld (REDRES),a
	else
	ld (DOSRES),a
	endif
	pop af
	ret

; --- The disk

; Drive A of an FCB (0 the default, 1 A) becomes IY. Carry when there's no such
select:	and 7Fh			; (bit 7 is for files that are hidden)
	jr nz,sl1
	ld a,(DEFDRV)
	inc a
sl1:	dec a
selnum:	push hl
	if KERNEL2
	cp 8
	jr nc,sl3
	push af
	xor a
	ld (FSLOT),a
	pop af
	cp 7
	jr z,sl2
	endif
	ld hl,DRIVES
	cp (hl)
	pop hl
	ccf
	ret c
	ld iy,(DPBLST)
	or a
	ret z
	ld iy,(DPBLST+2)
	or a
	ret
	if KERNEL2
sl3:	pop hl
	scf
	ret
sl2:	pop hl			; the RAM disk
	ld iy,DPBH
	ld a,(RAMDS)
	sub 1
	ret
	endif
; The drive of the FCB, with its disk's FAT in memory
; The same for an FCB's: with 48h or 50h more, it's in a directory that BASIC's name had
	if KERNEL2
selfcb:	push af
	and 60h
	cp 40h
	jr nz,slf1
	pop af
	push af
	and 1Fh
	jr z,slf1
	dec a
	cp 24
	jr nc,slf1
	cp 8
	jr c,slf1
	push bc
	ld c,a
	rrca
	rrca
	rrca
	and 3
	ld b,a
	ld a,c
	and 7
	call selnum
	ld a,b
	ld (FSLOT),a
	pop bc
	inc sp
	inc sp
	ld a,(iy+0)
	ret
slf1:	pop af
	and 0Fh			; (no more counts: there are programs that say it with a letter)
	jp select
	else
selfcb	equ select
	endif
usefcb:	ld a,(FCB)
use:	call selfcb
	ret c
	if KERNEL2
	call medium
	ret c
	jp cwdset
	include "disk2fat.asm"
	else
; Reads the FAT when the disk may be another one. What's still to be written there is taken to be the same disk's
medium:	call fatp
	dec hl
	ld a,(hl)
	dec a
	ret z
	inc hl
	ld a,(hl)
	cp 0F8h
	jr nc,me0
	ld hl,0			; none was read yet: nor is it known what kind of disk it is
	ld (FRESH),hl
me0:	ld a,(iy+0)
	ld b,0
	ld c,(iy+1)
	push iy
	pop hl
	push iy
	call dskchg
	pop iy
	jr nc,me1
	ld c,a			; (what's wrong is dealt with where the FAT is read)
	jr me2
me1:	dec b
	jr nz,me2
	call fatp
	ld a,(hl)
	cp 0F8h			; (none was read yet)
	ret nc
me2:	ld a,(DSDRV)
	cp (iy+0)
	jr nz,me3
	ld a,0FFh
	ld (DSDRV),a
me3:	ld a,(BSDRV)
	cp (iy+0)
	jr nz,me4
	ld a,0FFh
	ld (BSDRV),a
me4:	call fatp
	ld e,(iy+8)
	ld d,(iy+9)
	ld b,(iy+16)
	xor a
	call sectors
	or a
	ret
fatp:	ld l,(iy+19)
	ld h,(iy+20)
	ret
	endif

; B sectors from DE on, A 1 to write. Everything else comes back as it was. When it goes wrong, whoever set ERRHAN
; says what's next: C 0 to leave it, 1 to try again, 2 to give up
sectors:
	push af
	push bc
	push de
	push hl
	push iy
	if KERNEL2
	call physical
	else
	rrca
	ld a,(iy+0)
	ld c,(iy+1)
	call dskio
	endif
	pop iy
	pop hl
	pop de
	pop bc
	jr c,se1
	pop af
	ret
se1:	ld c,a
	pop af
	push af
	push bc
	push de
	push hl
	push iy
	or c
	ld c,a			; what's wrong, and bit 0 when it was to be written
	if KERNEL2
	call diskerr
	else
	ld a,(iy+0)
	ld hl,(ERRHAN)
	ld e,(hl)
	inc hl
	ld d,(hl)
	ex de,hl
	call toprog
	ld a,c
	endif
	pop iy
	pop hl
	pop de
	pop bc
	cp 1
	jr z,se2
	jr nc,se3
	pop af
	ret
se2:	pop af
	jr sectors
se3:	pop af
giveup:	ld sp,(FNSP)
	pop iy
	pop ix
	if KERNEL2
	ld a,(LASTER)
	ld b,a
	ld a,9Dh
	jr endprg
break:	ld a,9Eh
	ld b,0
endprg:	ld hl,(SYSEND)		; MSXDOS2.SYS has its own way to end a program
	inc h
	dec h
	jp nz,ggone
	ld c,a
	ld hl,(BRKHAN)
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,c
	jp ggone
	else
break:
	if TURBO
	ld b,9Eh
	ld a,(DOS2)
	or a
	jp nz,redend
	endif
	ld hl,(BRKHAN)
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	push hl			; it can be in the RAM's page 1
	jp TORAM
; HL, which can be there too, and back to this ROM
toprog:	push hl
	ld hl,TOROM
	ex (sp),hl
	push hl
	jp TORAM
	endif

	if KERNEL2
	else
; HL what cluster HL is followed by. DE stays
fatget:	push de
	call fatat
	ld e,(hl)
	inc hl
	ld d,(hl)
	ex de,hl
	jr nc,fg1
	ld a,4
fg0:	srl h
	rr l
	dec a
	jr nz,fg0
fg1:	ld a,h
	and 15
	ld h,a
	pop de
	ret
; HL where it is in the FAT for cluster HL, carry when it's the upper 12 bits
fatat:	ld d,h
	ld e,l
	srl d
	rr e
	push af
	add hl,de
	ld e,(iy+19)
	ld d,(iy+20)
	add hl,de
	pop af
	ret
; Cluster HL is followed by DE. All but A stay
fatset:	push hl
	push de
	push bc
	ld b,d
	ld c,e
	call fatat
	jr c,fs1
	ld (hl),c
	inc hl
	ld a,(hl)
	and 0F0h
	or b
	ld (hl),a
	jr fs3
fs1:	ld a,4
fs2:	sla c
	rl b
	dec a
	jr nz,fs2
	ld a,(hl)
	and 15
	or c
	ld (hl),a
	inc hl
	ld (hl),b
fs3:	call fatp
	dec hl
	ld (hl),1
	pop bc
	pop de
	pop hl
	ret
	endif

; HL a free cluster, the end of a file now. Carry when the disk is full. It looks from cluster HL on, then from the first
fatfree:
	push de
	push bc
	ld c,(iy+14)
	ld b,(iy+15)
	dec bc			; as many as there are
	ld a,h
	or a
	jr nz,ff1
	ld a,l
	cp 2
	jr nc,ff1
	ld hl,1
ff1:	inc hl
	ld e,(iy+14)
	ld d,(iy+15)
	push hl
	ex de,hl
	or a
	sbc hl,de
	pop hl
	jr nc,ff2
	ld hl,2
ff2:	push hl
	call fatget
	ld a,h
	or l
	pop hl
	jr z,ff3
	dec bc
	ld a,b
	or c
	jr nz,ff1
	pop bc
	pop de
	scf
	ret
ff3:	ld de,0FFFh
	call fatset
	pop bc
	pop de
	or a
	ret

; Cluster HL and all that follow it are free
fatdrop:
	ld a,h
	or a
	jr nz,fd1
	ld a,l
	cp 2
	ret c
fd1:	ld a,h
	cp 0Fh
	jr nz,fd2
	ld a,l
	cp 0F8h
	ret nc
fd2:	push hl
	call fatget
	ex (sp),hl
	ld de,0
	call fatset
	pop hl
	jr fatdrop

; Writes what's still to be: the two buffers and both FATs
flush:	push iy
	call flushb
	call flushd
	ld iy,(DPBLST)
	call flushf
	ld iy,(DPBLST+2)
	call onedrv
	call nz,flushf
	pop iy
	ret
	if KERNEL2
	else
flushf:	call fatp
	ld a,(hl)
	cp 0F8h
	ret c			; (a program may have used that memory for something else)
	dec hl
	ld a,(hl)
	dec a
	ret nz
	ld (hl),a
	inc hl
	ld e,(iy+8)
	ld d,(iy+9)
	ld c,(iy+10)
fl1:	ld b,(iy+16)
	ld a,1
	call sectors
	push hl
	ld l,b
	ld h,0
	add hl,de
	ex de,hl
	pop hl
	dec c
	jr nz,fl1
	ret
	endif
flushd:	ld a,(DSDIRT)
	or a
	ret z
	xor a
	ld (DSDIRT),a
	ld a,(DSDRV)
	call selnum
	ret c
	ld de,(DSECT)
	ld hl,(DIRBUF)
	jr fl2
flushb:	ld a,(BSDIRT)
	or a
	ret z
	xor a
	ld (BSDIRT),a
	ld a,(BSDRV)
	call selnum
	ret c
	if KERNEL2
	call dload
	endif
	ld de,(BSECT)
	call datat
fl2:	ld b,1
	ld a,1
	jp sectors

; Sector DE in the data's buffer. When A is 1 all of it is going to be written, so it isn't read
getsect:
	push af
	ld hl,(BSECT)
	or a
	sbc hl,de
	jr nz,gs1
	ld a,(BSDRV)
	cp (iy+0)
	jr z,gs3
gs1:	push de
	push iy
	call flushb
	pop iy
	pop de
	ld a,0FFh
	ld (BSDRV),a
	pop af
	or a
	jr nz,gs2
	call datat
	ld b,1
	xor a
	call sectors
	if KERNEL2
	call nc,dsave
	endif
gs2:	ld (BSECT),de
	ld a,(iy+0)
	ld (BSDRV),a
	ret
gs3:	pop af
	if KERNEL2
; The data's sector, to SECBUF and back
dload:	push de
	push bc
	ld de,(SECBUF)
	ld hl,SDATA
	jr dsv1
dsave:	push de
	push bc
	ld hl,(SECBUF)
	ld de,SDATA
dsv1:	ld bc,512
	call segcpy
	pop bc
	pop de
datat:	ld hl,(SECBUF)
	ret
	else
	ret
datat:	ld hl,(DATBUF)
	ret
	endif

; --- The directory

; HL entry A, in its buffer. Carry when there's no such
dirent:
	if KERNEL2
	call dirsect
	ret c
	else
	cp (iy+11)
	ccf
	ret c
	push de
	push bc
	ld c,a
	rrca
	rrca
	rrca
	rrca
	and 15
	add a,(iy+17)
	ld e,a
	ld a,0
	adc a,(iy+18)
	ld d,a
	endif
	ld hl,(DSECT)
	or a
	sbc hl,de
	jr nz,de1
	ld a,(DSDRV)
	cp (iy+0)
	jr z,de2
de1:	push de
	push bc
	push iy
	call flushd
	pop iy
	pop bc
	pop de
	ld a,0FFh
	ld (DSDRV),a
	ld hl,(DIRBUF)
	ld b,1
	xor a
	call sectors
	ld (DSECT),de
	ld a,(iy+0)
	ld (DSDRV),a
de2:	ld a,c
	and 15
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	ld de,(DIRBUF)
	add hl,de
	pop bc
	pop de
	or a
	ret

; The next file of the name in NAME, from entry (INDEX) on: HL its entry and A its number, carry when there's no more
lookup:	ld a,(INDEX)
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
	jr z,lookup
	push hl
	ld de,11
	add hl,de
	ld a,(hl)
	pop hl
	ld b,a
	ld a,(HIDDEN)
	and b			; hidden, the system's, or the disk's name
	jr nz,lookup
	push hl
	ld de,NAME
	ld b,11
sr1:	ld a,(de)
	cp '?'
	jr z,sr2
	cp (hl)
	jr nz,sr3
sr2:	inc hl
	inc de
	djnz sr1
	pop hl
	ld a,c
	or a
	ret
sr3:	pop hl
	jr lookup

; The FCB comes from DE, and goes back there
fcbin:	ld hl,(FNDE)
	ld de,FCB
	ld bc,37
	jp copy
fcbout:	ld hl,FCB
	ld de,(FNDE)
	ld bc,37
	jp copy
; NAME is what's at HL in capitals, and the search starts anew. Z when there's a ? in it
toname:	ld de,NAME
	xor a
	ld (INDEX),a
	ld a,(FCB)
	rlca
	ld a,0Eh
	jr nc,tn0
	ld a,8
tn0:	ld (HIDDEN),a
	ld bc,0B00h
tn1:	ld a,(hl)
	call upper
	cp '?'
	jr nz,tn2
	inc c
tn2:	ld (de),a
	inc hl
	inc de
	djnz tn1
	ld a,c
	or a
	jr z,tn3
	xor a
	ret
tn3:	inc a
	ret
upper:	cp 'a'
	ret c
	cp 'z'+1
	ret nc
	sub 32
	ret

; A device's number when that's what NAME is, with carry
device:	ld hl,devices
	ld c,0FFh
dv1:	ld a,(hl)
	or a
	ret z
	push hl
	ld de,NAME
	ld b,3
dv2:	ld a,(de)
	cp (hl)
	jr nz,dv3
	inc hl
	inc de
	djnz dv2
	ld b,5
dv4:	ld a,(de)
	inc de
	cp ' '
	jr nz,dv3
	djnz dv4
	pop hl
	ld a,c
	scf
	ret
dv3:	pop hl
	inc hl
	inc hl
	inc hl
	dec c
	jr dv1
devices: db "CONAUXNULLSTPRN",0

; The FCB is that of the entry at HL, whose number is A
fromdir:
	ld (FDIR),a
	push hl
	ld de,22
	add hl,de
	if KERNEL2
	ld de,(DCLUS)
	ld (FTIME),de
	inc hl
	inc hl
	inc hl
	inc hl
	else
	ld de,FTIME
	ld bc,2
	ldir
	ld de,FDATE
	ld bc,2
	ldir
	endif
	ld de,FFIRST
	ld bc,2
	ldir
	ld de,FSIZE
	ld bc,4
	ldir
	pop hl
	ld hl,(FFIRST)
	ld (FLAST),hl
	ld hl,0
	ld (FREL),hl
	ld a,(iy+0)
	or 40h
	ld (FDEV),a
; and how many times 128 bytes there are, up to 128
	xor a
	ld (FRSIZE),a
	call in128
	ld a,b
	or d
	or e
	ld a,80h
	jr nz,fr9
	ld a,c
	cp 80h
	jr c,fr9
	ld a,80h
fr9:	ld (FRSIZE+1),a
	ret
; The size in 128 bytes: EDBC (E the highest)
in128:	ld hl,(FSIZE)
	ld bc,127
	add hl,bc
	ex de,hl
	ld hl,(FSIZE+2)
	ld bc,0
	adc hl,bc		; HLDE
	ld a,e
	rlca
	ld c,d
	rl c
	ld b,l
	rl b
	ld d,h
	rl d
	ld e,0
	rl e
	ret

; The date and time are now's in the FCB
stamp:	push hl
	call now
	if KERNEL2
	ld (D2TMP2),hl		; (the FCB's own have the directory it's in)
	ld (D2TMP3),de
	else
	ld (FDATE),de
	ld (FTIME),hl
	endif
	pop hl
	ret

nofile:	ld a,0FFh
	ret

open:	call filefn
	dw op1
op1:	call fcbin
	ld hl,FNAME
	call toname
	call seehid
	call device
	jp c,opdev
	call usefcb
	jp c,nofile
	call lookup
	jp c,nofile
	if KERNEL2
	call isdir
	jp nz,nofile
	endif
	call fromdir
op2:	call fcbout
	xor a
	ret
opdev:	ld (FDEV),a
	call stamp
	ld hl,0
	ld (FSIZE),hl
	ld (FSIZE+2),hl
	ld (FFIRST),hl
	ld (FLAST),hl
	ld (FREL),hl
	xor a
	ld (FRSIZE),a
	ld (FRSIZE+1),a
	jr op2

; Its directory entry as the FCB has it, when anything was written
close:	call filefn
	dw cl1
cl1:	call fcbin
	ld a,(FDEV)
	and 0C0h
	jr z,cl2
	xor a
	ret
cl2:	ld hl,FNAME
	call toname
	call usefcb
	jp c,nofile
	if KERNEL2
	ld hl,(FTIME)
	ld (DCLUS),hl
	call stamp
	endif
	ld a,(FDIR)
	call dirent
	jp c,nofile
	push hl
	ld de,NAME
	ld b,11
cl3:	ld a,(de)
	cp '?'
	jr z,cl4
	cp (hl)
	jr z,cl4
	pop hl
	jp nofile
cl4:	inc hl
	inc de
	djnz cl3
	pop hl
	call todir
	call flush
	xor a
	ret
; What the FCB says goes to the entry at HL
todir:
	if KERNEL2
	ld de,11
	add hl,de
	set 5,(hl)
	add hl,de
	ex de,hl
	ld hl,D2TMP2
	ld bc,2
	ldir
	ld hl,D2TMP3
	else
	ld de,22
	add hl,de
	ex de,hl
	ld hl,FTIME
	ld bc,2
	ldir
	ld hl,FDATE
	endif
	ld bc,2
	ldir
	ld hl,FFIRST
	ld bc,2
	ldir
	ld hl,FSIZE
	ld bc,4
	ldir
	ld a,1
	ld (DSDIRT),a
	ret

create:	call filefn
	dw cr1
cr1:	call fcbin
	ld hl,FNAME
	call toname
	jp z,nofile
	call anyfile
	call device
	jp c,opdev
	call usefcb
	jp c,nofile
	call lookup
	jr c,cr2
	if KERNEL2
	call isdir
	jp nz,nofile
	call isro		; (nor is one of the system's written over)
	and 5
	ld a,b
	jp nz,nofile
	endif
	ld (FDIR),a		; one that's there loses what's in it
	push hl
	ld de,26
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	ex de,hl
	call fatdrop
	pop hl
	jr cr5
cr2:
	if KERNEL2
	call newent
	jp c,nofile
	else
	ld b,0
cr3:	ld a,b
	call dirent
	jp c,nofile
	ld a,(hl)
	or a
	jr z,cr4
	cp 0E5h
	jr z,cr4
	inc b
	jr cr3
cr4:	ld a,b
	endif
	ld (FDIR),a
cr5:	push hl
	ex de,hl
	ld hl,NAME
	ld bc,11
	ldir
	ex de,hl
	ld bc,21
	call clear
	pop hl
	push hl
	call stamp
	ld de,0
	ld (FFIRST),de
	ld (FSIZE),de
	ld (FSIZE+2),de
	call todir
	call flush
	pop hl
	ld a,(FDIR)
	call fromdir
	jp op2

; MSX-DOS 2 opens hidden files too, and writes over them, but it says nothing of the system's
seehid:
	if KERNEL2
	push hl
	ld hl,HIDDEN
	res 1,(hl)
	pop hl
	endif
	ret
anyfile:
	if KERNEL2
	push af
	ld a,8
	ld (HIDDEN),a
	pop af
	endif
	ret
	if KERNEL2
; A the attributes of the entry at HL, and what A was in B
isro:	ld b,a
	push hl
	push de
	ld de,11
	add hl,de
	ld a,(hl)
	pop de
	pop hl
	ret
	endif
; Directories aren't files
nodirs:
	if KERNEL2
	push hl
	ld hl,HIDDEN
	set 4,(hl)
	pop hl
	endif
	ret
	if KERNEL2
isdir:	ld c,a			; NZ when the entry at HL is one. A stays
	push hl
	ld de,11
	add hl,de
	bit 4,(hl)
	pop hl
	ld a,c
	ret
	endif
delete:	call filefn
	dw dl1
dl1:	call fcbin
	ld hl,FNAME
	call toname
	call nodirs
	call usefcb
	jp c,nofile
	ld b,0FFh
dl2:	push bc
	call lookup
	pop bc
	jr c,dl3
	if KERNEL2
	push bc
	call isro
	pop bc
	rrca
	jr c,dl2
	endif
	ld (hl),0E5h
	ld a,1
	ld (DSDIRT),a
	ld de,26
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	ex de,hl
	call fatdrop
	ld b,0
	jr dl2
dl3:	push bc
	call flush
	pop af
	ret

; The new name is 16 bytes after the old one. A ? in it is the old one's letter
rename:	call filefn
	dw rn1
rn1:	call fcbin
	ld hl,FNAME
	call toname
	call nodirs
	call usefcb
	jp c,nofile
	ld b,0FFh
rn2:	push bc
	ld hl,FNAME
	call rnname
	call nodirs
	call lookup
	pop bc
	jr c,dl3
	ld (OLDNAM),a
	ld a,(INDEX)
	ld (OLDNAM+1),a
	push hl
	ex de,hl		; the new name goes to NAME
	ld hl,FNAME+16
	push de
	call rnname
	pop de
	ld hl,NAME
	ld b,11
rn3:	ld a,(hl)
	cp '?'
	jr nz,rn4
	ld a,(de)
	ld (hl),a
rn4:	inc hl
	inc de
	djnz rn3
	xor a
	ld (INDEX),a
	call device
	call nc,lookup
	pop hl
	jr nc,rnbad		; there's one of that name
	ld a,(OLDNAM)
	call dirent
	ex de,hl
	ld hl,NAME
	ld bc,11
	ldir
	ld a,1
	ld (DSDIRT),a
	ld a,(OLDNAM+1)
	ld (INDEX),a
	ld b,0
	jr rn2
rnbad:	ld b,0FFh
	jp dl3
; As toname, but the search goes on where it was
rnname:	ld a,(INDEX)
	push af
	call toname
	pop af
	ld (INDEX),a
	ret

; The first and the next that match: 33 bytes at the DMA address, the drive and the entry
find:	call filefn
	dw fi1
fi1:	call fcbin
	ld hl,FNAME
	call toname
	ld a,(FCB)
	call selfcb
	jp c,nofile
	call medium
	if KERNEL2
	call cwdset
	endif
	ld a,(HIDDEN)		; both in one byte
	add a,a
	add a,a
	add a,a
	or (iy+0)
	ld (NAMDRV),a
	if KERNEL2
	ld a,(FSLOT)
	ld (FNSLOT),a
	endif
	jr fi2
findnext:
	call filefn
	dw fn1
fn1:	ld hl,SEARCH
	ld de,NAME
	ld bc,13
	ldir
	ld a,(NAMDRV)
	ld c,a
	rrca
	rrca
	rrca
	and 0Eh
	ld (HIDDEN),a
	if KERNEL2
	ld a,(FNSLOT)
	add a,a
	add a,a
	add a,a
	ld b,a
	ld a,c
	and 7
	or b
	or 40h
	inc a
	call selfcb
	else
	ld a,c
	and 15
	call selnum
	endif
	jp c,nofile
	call medium
	if KERNEL2
	call cwdset
	endif
fi2:	call lookup
	push af
	push hl
	ld hl,NAME
	ld de,SEARCH
	ld bc,13
	ldir
	pop hl
	pop af
	jp c,nofile
	push hl
	ld a,(NAMDRV)
	and 15
	inc a
	ld (FCB),a
	ld hl,FCB
	ld de,(DMA)
	ld bc,1
	call copy
	pop hl
	push hl
	ld bc,32
	call copy
	pop ix
	ld e,(ix+28)		; it's made into an FCB: the attributes one further, and how many records there are
	ld d,(ix+29)
	ld c,(ix+30)
	ld b,(ix+31)
	ld (FSIZE),de
	ld (FSIZE+2),bc
	ld a,(ix+11)
	push af
	call in128
	ld a,d
	or b
	ld a,128
	jr nz,fi3
	cp c
	jr c,fi3
	ld a,c
fi3:	pop hl			; H the attributes
	ld l,0
	ld (NAME),hl
	ld h,a
	ld (NAME+2),hl
	ld hl,(DMA)
	ld de,12
	add hl,de
	ex de,hl
	ld hl,NAME
	ld bc,4
	call copy
	xor a
	ret

filesize:
	call filefn
	dw sz1
sz1:	call fcbin
	ld hl,FNAME
	call toname
	call seehid
	call usefcb
	jp c,nofile
	call lookup
	jp c,nofile
	ld de,28
	add hl,de
	ld de,FSIZE
	ld bc,4
	ld a,(FRAND+3)
	push af
	push hl
	ld hl,(FSIZE)
	ld (POS),hl
	ld hl,(FSIZE+2)
	ld (POS+2),hl
	pop hl
	ldir
	call in128
	ld (FRAND),bc
	ld a,d
	ld (FRAND+2),a
	pop af
	ld (FRAND+3),a
	ld hl,(POS)
	ld (FSIZE),hl
	ld hl,(POS+2)
	ld (FSIZE+2),hl
	call fcbout
	xor a
	ret

setrandom:
	call filefn
	dw st1
st1:	call fcbin
	call seqrec
	ld hl,(POS)
	ld (FRAND),hl
	ld a,(POS+2)
	ld (FRAND+2),a
	call fcbout
	xor a
	ret

; --- What's in the files

; POS is the record that the block and the record in it are
seqrec:	ld hl,(FBLOCK)
	ld a,(FRECO)
	add a,a
	srl h
	rr l
	rra
	ld d,l
	ld e,a
	ld l,h
	ld h,0
	ld (POS),de
	ld (POS+2),hl
	ret
; and the other way
recseq:	ld hl,(POS)
	ld a,(POS+2)
	ld e,a
	ld a,l
	and 7Fh
	ld (FRECO),a
	ld a,l
	add a,a
	ld a,h
	adc a,a
	ld l,a
	ld a,e
	adc a,a
	ld h,a
	ld (FBLOCK),hl
	ret

seqread:
	call filefn
	dw sq1
sq1:	xor a
	jr sq3
seqwrite:
	call filefn
	dw sq2
sq2:	ld a,1
sq3:	ld (WRITE),a
	call fcbin
	call seqrec
	call one128
	push af
	call seqrec
	pop af
	jr c,sq5
	ld hl,(POS)
	inc hl
	ld (POS),hl
	ld a,h
	or l
	jr nz,sq4
	ld hl,POS+2
	inc (hl)
sq4:	call recseq
	call fcbout
	xor a
	ret
sq5:	call fcbout
	xor a			; (Z whatever A says, as the real one: there's a program that looks at it)
	ld a,1
	ret

rndread:
	call filefn
	dw rr1
rr1:	xor a
	jr rr4
rndwrite:
	call filefn
	dw rr2
rr2:	ld a,1
	jr rr4
rndwrite0:
	call filefn
	dw rr3
rr3:	ld a,2
rr4:	ld (WRITE),a
	call fcbin
	ld hl,(FRAND)
	ld (POS),hl
	ld a,(FRAND+2)
	ld l,a
	ld h,0
	ld (POS+2),hl
	call recseq
	call one128
	jr c,sq5
	call fcbout
	xor a
	ret

; Record POS of 128 bytes. Carry when there's nothing, or no room
one128:	ld hl,1
	ld (RECS),hl
	ld bc,128
	call records
	ld a,h
	or l
	ret nz
	scf
	ret

blkread:
	call filefn
	dw bk1
bk1:	xor a
	jr bk3
blkwrite:
	call filefn
	dw bk2
bk2:	ld a,1
bk3:	ld (WRITE),a
	call fcbin
	ld hl,(FNHL)
	ld (RECS),hl
	ld bc,(FRSIZE)
	ld a,b
	or c
	jr nz,bk4
	ld bc,128
bk4:	ld hl,(FRAND)
	ld (POS),hl
	ld hl,(FRAND+2)
	ld a,b
	or a
	jr nz,bk5
	ld a,c
	cp 64
	jr c,bk6
bk5:	ld h,0			; (records of 64 bytes and more have a number of three bytes)
bk6:	ld (POS+2),hl
	call records
	push hl
	ld de,(FRAND)
	add hl,de
	ld (FRAND),hl
	jr nc,bk7
	ld hl,FRAND+2
	inc (hl)
	jr nz,bk7
	inc hl
	inc (hl)
bk7:	call fcbout
	pop hl
	ld de,(FNHL)
	or a
	push hl
	sbc hl,de
	pop hl
	pop bc			; (the return to fnback, as HL is how many)
	ld a,0
	jr z,bk8
	inc a
bk8:	call inregs
	ld b,h			; how many again, and the upper half of where it's now: programs count on BC
	ld c,l
	ld de,(FRAND+2)
	pop iy
	pop ix
	cp a			; (here too)
	ret

; RECS records of BC bytes from record POS on. HL is how many of them there were, the last filled up with zeros
records:
	push bc
	ld hl,(DMA)
	ld (PTR),hl
	ld de,(RECS)
	ld hl,0
	call mul		; as many bytes
	ld (LEFT),hl
	ld (LEFT+2),de
	pop bc
	push bc
	ld de,(POS)
	ld hl,(POS+2)
	call mul		; and where they are
	ld (POS),hl
	ld (POS+2),de
	ld a,(FDEV)
	and 80h
	jp nz,indevice
	call usefcb
	jr c,rcnone
	ld a,(WRITE)
	or a
	jr nz,rcwrite
; Reading: no more than there is
	ld hl,(FSIZE)
	ld de,(POS)
	or a
	sbc hl,de
	ex de,hl
	ld hl,(FSIZE+2)
	ld bc,(POS+2)
	sbc hl,bc
	jr c,rcnone
	ld a,h
	or l
	or d
	or e
	jr z,rcnone
	push hl
	push de
	ex de,hl
	ld bc,(LEFT)
	or a
	sbc hl,bc
	ex de,hl
	ld bc,(LEFT+2)
	sbc hl,bc
	pop de
	pop hl
	jr nc,rc1
	ld (LEFT),de
	ld (LEFT+2),hl
rc1:	ld hl,(LEFT)
	push hl
	ld hl,(LEFT+2)
	push hl
	call transfer
	pop de
	pop hl			; DEHL bytes, and the size of a record
	call undone
	pop bc
	call div		; HL records, DE bytes of another
	ld a,d
	or e
	ret z
	push hl
	push bc
	ld h,b
	ld l,c
	or a
	sbc hl,de
	ld b,h
	ld c,l
	call tozero
	pop bc
	pop hl
	inc hl
	ret
rcnone:	pop bc
	ld hl,0
	ret

; Writing
rcwrite:
	ld a,(FDEV)
	and 0BFh
	ld (FDEV),a
	call stamp
	ld a,(WRITE)
	cp 2
	call z,gap
	ld hl,(LEFT)
	ld de,(LEFT+2)
	ld a,h
	or l
	or d
	or e
	jr z,resize
	push hl
	push de
	call transfer
	call grow
	pop de
	pop hl
	call undone
	pop bc
	jp div
; No records: the file ends there, whether it was shorter or longer
resize:	ld hl,(POS)
	ld (FSIZE),hl
	ld de,(POS+2)
	ld (FSIZE+2),de
	ld a,h
	or l
	or d
	or e
	jr nz,rz1
	ld hl,(FFIRST)
	call fatdrop
	ld hl,0
	ld (FFIRST),hl
	ld (FLAST),hl
	ld (FREL),hl
	jr rcnone
rz1:	call posdec
	call sectno
	call cluster
	jr c,rcnone
	push hl
	call fatget
	call fatdrop
	pop hl
	ld de,0FFFh
	call fatset
	ld hl,(FFIRST)
	ld (FLAST),hl
	ld hl,0
	ld (FREL),hl
	jp rcnone
posdec:	ld hl,(POS)
	ld a,h
	or l
	dec hl
	ld (POS),hl
	ret nz
	ld hl,(POS+2)
	dec hl
	ld (POS+2),hl
	ret

; The size is where the last write ended, when that's further
grow:	ld hl,(FSIZE)
	ld de,(POS)
	or a
	sbc hl,de
	ld hl,(FSIZE+2)
	ld bc,(POS+2)
	sbc hl,bc
	ret nc
	ld (FSIZE),de
	ld (FSIZE+2),bc
	ret

; Zeros from the end of the file to POS
gap:	ld hl,(POS)
	ld de,(FSIZE)
	or a
	sbc hl,de
	ex de,hl
	ld hl,(POS+2)
	ld bc,(FSIZE+2)
	sbc hl,bc
	jr c,gp1
	ld a,h
	or l
	or d
	or e
	jr z,gp1
	ld bc,(LEFT)
	push bc
	ld bc,(LEFT+2)
	push bc
	ld (LEFT),de
	ld (LEFT+2),hl
	ld hl,(FSIZE)
	ld (POS),hl
	ld hl,(FSIZE+2)
	ld (POS+2),hl
	call transfer
	call grow
	pop hl
	ld (LEFT+2),hl
	pop hl
	ld (LEFT),hl
	ld hl,(DMA)
	ld (PTR),hl
gp1:	ld a,1
	ld (WRITE),a
	ret

; DEHL less what's in LEFT
undone:	ld bc,(LEFT)
	or a
	sbc hl,bc
	ex de,hl
	ld bc,(LEFT+2)
	sbc hl,bc
	ex de,hl
	ret

; DEHL is HLDE times BC
mul:	ld (MULV),de
	ld (MULV+2),hl
	ld hl,0
	ld d,h
	ld e,l
	ld a,16
ml1:	add hl,hl
	rl e
	rl d
	sla c
	rl b
	jr nc,ml2
	push bc
	ld bc,(MULV)
	add hl,bc
	ex de,hl
	ld bc,(MULV+2)
	adc hl,bc
	ex de,hl
	pop bc
ml2:	dec a
	jr nz,ml1
	ret
; HL is DEHL by BC, which stays, and DE what's left over
div:	ld a,d
	or e
	jr nz,dw0
	sbc hl,bc		; (a single record is what there mostly is)
	jr z,dw5
	add hl,bc
dw0:	ld (MULV),bc
	ld bc,0
	ld a,32
dw1:	add hl,hl
	rl e
	rl d
	rl c
	rl b
	push de
	push hl
	ld h,b
	ld l,c
	ld de,(MULV)
	jr c,dw2
	or a
	sbc hl,de
	jr nc,dw3
	pop hl
	jr dw4
dw2:	or a
	sbc hl,de
dw3:	ld b,h
	ld c,l
	pop hl
	inc l
dw4:	pop de
	dec a
	jr nz,dw1
	ld d,b
	ld e,c
	ld bc,(MULV)
	ret
dw5:	inc l
	ret

; BC zeros at PTR
tozero:	ld a,b
	or c
	ret z
	push bc
	ld hl,ZERO
	ld de,(PTR)
	ld bc,1
	call copy
	pop bc
	dec bc
	ld hl,(PTR)
	jp copy

; HL which of the file's clusters POS is in, and INCLUS the sector in that
sectno:	ld hl,(POS+1)
	ld a,(POS+3)
	rra
	rr h
	rr l			; by 512
	ld a,l
	and (iy+6)
	ld (INCLUS),a
	ld b,(iy+7)
	jr tr2
tr1:	srl h
	rr l
tr2:	djnz tr1
	ret

; LEFT bytes between POS in the file and PTR in memory. It ends early, with LEFT not 0, when the disk is full
transfer:
	ld hl,(LEFT)
	ld de,(LEFT+2)
	ld a,h
	or l
	or d
	or e
	ret z
	call sectno
	call cluster
	ret c
	ld (CLUST),hl
	dec hl
	dec hl
	ld b,(iy+7)
	jr tr4
tr3:	add hl,hl
tr4:	djnz tr3
	ld a,(INCLUS)
	or l
	ld l,a
	ld e,(iy+12)
	ld d,(iy+13)
	add hl,de
	ex de,hl		; DE the disk's sector
	ld a,(WRITE)
	cp 2
	jp z,part
	ld hl,(POS)
	ld a,h
	and 1
	or l
	jr nz,part
	ld hl,(LEFT+1)
	ld a,(LEFT+3)
	rra
	rr h
	rr l
	ld a,h
	or a
	ld a,l
	jr nz,tr5
	or a
	jp z,part
	jp p,tr6
tr5:	ld a,127
tr6:	ld c,a			; C whole sectors can go at once, as far as the clusters are in a row
	ld a,(INCLUS)
	ld b,a
	ld a,(iy+6)
	inc a
	sub b
	ld b,a			; B those that do
	ld hl,(CLUST)
tr7:	ld a,b
	cp c
	jr nc,tr8
	push de
	ld d,h
	ld e,l
	inc de
	call fatget
	or a
	sbc hl,de
	ex de,hl
	pop de
	jr nz,tr9
	ld a,b
	add a,(iy+6)
	inc a
	ld b,a
	ld (CLUST),hl
	push hl
	ld hl,(FREL)
	inc hl
	ld (FREL),hl
	pop hl
	jr tr7
tr8:	ld b,c
tr9:	ld hl,(CLUST)
	ld (FLAST),hl
	push bc
	push de
	push iy
	call flushb
	pop iy
	pop de
	pop bc
	ld a,(WRITE)
	or a
	jr z,tr10
	ld a,0FFh
	ld (BSDRV),a
	ld a,1
tr10:	ld hl,(PTR)
	call sectors
	ld a,b
	add a,a
	ld b,a
	ld c,0
	jr moved
; Part of a sector goes by way of the buffer
part:	ld hl,(POS)
	ld a,h
	and 1
	ld h,a
	ld b,h
	ld c,l			; BC where in it
	push bc
	ld hl,512
	or a
	sbc hl,bc
	ld b,h
	ld c,l
	ld hl,(LEFT+2)
	ld a,h
	or l
	jr nz,pt1
	ld hl,(LEFT)
	or a
	sbc hl,bc
	jr nc,pt1
	add hl,bc
	ld b,h
	ld c,l
pt1:	push bc			; and how many
	xor a
	call getsect
	pop bc
	pop hl
	ex de,hl
	call datat
	add hl,de
	ld de,(PTR)
	ld a,(WRITE)
	or a
	jr nz,pt2
	push bc
	call copy
	pop bc
	jr moved
pt2:	dec a
	ld a,1
	ld (BSDIRT),a
	push bc
	jr nz,pt3
	ex de,hl
	call copy
	jr pt4
pt3:	call clear2
pt4:
	if KERNEL2
	call dsave
	endif
	pop bc
moved:	ld hl,(PTR)
	add hl,bc
	ld (PTR),hl
	ld hl,(POS)
	add hl,bc
	ld (POS),hl
	jr nc,mv1
	ld hl,(POS+2)
	inc hl
	ld (POS+2),hl
mv1:	ld hl,(LEFT)
	or a
	sbc hl,bc
	ld (LEFT),hl
	jp nc,transfer
	ld hl,(LEFT+2)
	dec hl
	ld (LEFT+2),hl
	jp transfer
clear2:	ld (hl),0
	inc hl
	dec bc
	ld a,b
	or c
	jr nz,clear2
	ret

; The file's cluster HL (0 the first) becomes HL, and is the last one used. When there's none it's carry, or a new one
; when it's written to; carry when there's no room for that
cluster:
	ld de,(FFIRST)
	ld a,d
	or e
	jr nz,cu1
	ld a,(WRITE)
	or a
	scf
	ret z
	push hl
	ld hl,0
	call fatfree
	ex de,hl
	pop hl
	ret c
	ld (FFIRST),de
	ld (FLAST),de
	ld bc,0
	ld (FREL),bc
cu1:	push hl
	ld bc,(FLAST)
	ld a,b
	or c
	jr z,cu2
	push bc
	ld bc,(FREL)
	or a
	sbc hl,bc
	pop bc
	jr c,cu2
	ld d,b
	ld e,c
	jr cu3
cu2:	pop hl
	push hl
cu3:	ld a,h			; HL more from DE on
	or l
	jr z,cu7
	ex de,hl
	push hl
	call fatget
	ld a,h
	or a
	jr nz,cu4
	ld a,l
	cp 2
	jr nc,cu4
	ld a,(WRITE)		; a file can go on in cluster 0 or 1, but only to be read: there are games with one
	or a
	jr z,cu6
	jr cu5
cu4:	ld a,h
	cp 0Fh
	jr nz,cu6
	ld a,l
	cp 0F8h
	jr c,cu6
cu5:	ld a,(WRITE)
	or a
	scf
	jr z,cu8
	pop hl
	push hl
	call fatfree
	jr c,cu8
	pop bc
	push hl
	push de
	ex de,hl
	ld h,b
	ld l,c
	call fatset		; the last one is followed by the new one
	pop de
	pop hl
	jr cu9
cu6:	pop bc
cu9:	ex de,hl
	dec hl
	jr cu3
cu7:	pop hl
	ld (FREL),hl
	ld (FLAST),de
	ex de,hl
	or a
	ret
cu8:	pop hl
	pop hl
	ret

; --- Devices as files
indevice:
	ld a,(WRITE)
	or a
	jr nz,iv3
	ld a,(FDEV)
	inc a
	jp nz,rcnone		; only the keyboard has anything
	ld hl,(PTR)
	push hl
iv1:	call typed		; a line, of A letters at HL
	ld c,a
	ld b,0
	add hl,bc
	ld (hl),13
	inc hl
	ld (hl),10
	inc bc
	inc bc
	ld hl,(LEFT)
	or a
	sbc hl,bc
	jr nc,iv2
	add hl,bc
	ld b,h
	ld c,l
	ld hl,0
iv2:	ld (LEFT),hl
	push hl
	ld hl,(SECBUF)
	ld a,(hl)
	ld de,(PTR)
	cp 26			; Ctrl-Z ends it
	jr z,iv4
	call copy
	ld (PTR),de
	pop hl
	ld a,h
	or l
	jr nz,iv1
	push hl
iv4:	pop hl
	pop de
	ld hl,(PTR)
	or a
	sbc hl,de
	ld de,0
	pop bc
	jp div
iv3:	ld bc,(LEFT)
	ld a,b
	or c
	jr z,iv5
	dec bc
	ld (LEFT),bc
	ld hl,(PTR)
	ld de,NAME
	ld bc,1
	call copy
	ld (PTR),hl
	ld a,(FDEV)
	ld c,a
	ld a,(NAME)
	inc c
	jr z,iv6
	inc c
	jr z,iv3		; AUX
	inc c
	jr z,iv3		; NUL
	call print
	jr iv3
iv6:	call outch
	jr iv3
iv5:	pop bc
	ld hl,(RECS)
	ret

; --- What isn't about files
absread:
	call filefn
	dw ab1
ab1:	xor a
	jr ab3
abswrite:
	call filefn
	dw ab2
ab2:	ld a,1
ab3:	push af
	call flush
	ld a,(FNHL)
	call selnum
	jr c,ab4
	ld a,0FFh		; (to read, too: it can go to the directory's buffer, as BASIC's DSKI$ does)
	ld (BSDRV),a
	ld (DSDRV),a
	pop af
	push af
	or a
	jr z,ab5
	ld hl,0
	ld (FRESH),hl
ab5:	pop af
	ld de,(FNDE)
	ld bc,(FNHL)
	ld hl,(DMA)
	call sectors
	ld bc,(FNHL+1)		; (how many, here too)
	ld b,0
	pop hl			; (the return to fnback)
	ld hl,0
	xor a
	pop iy
	pop ix
	ret
ab4:	pop af
	jp nofile

diskreset:
	call filefn
	dw dr1
dr1:	call flush
	xor a
	ld (DEFDRV),a
	ld hl,80h
	ld (DMA),hl
	ret
sysreset:
	call filefn
	dw ys1
ys1:	call flush
	xor a
	ret

login:	ld hl,3
	ld b,h
	ld a,l
	ret
getdrive:
	ld a,(DEFDRV)
	ld l,a
	ret
setdrive:
	ld a,(DRIVES)
	ld l,a
	ld a,e
	if KERNEL2
	cp 7			; (the RAM disk)
	jr nz,sdr1
	ld a,(RAMDS)
	or a
	ld a,l
	ret z
	jr sdr2
sdr1:
	endif
	cp l
	ld a,l
	ret nc
sdr2:	ld a,e
	ld (DEFDRV),a
	ld a,l
	ret
setdma:	ld (DMA),de
	xor a
	ld l,a
	ret
version:
	ld hl,22h
	ld b,h
	ld a,l
	ret
setverify:
	ld a,e
	ld l,a
	ret

diskinfo:
	ld a,e
	push ix
	push iy
	ld (FNSP),sp
	if KERNEL2
	cp 9
	ccf
	call nc,use
	else
	call use
	endif
	pop bc
	pop bc
	ld a,0FFh
	ret c
	ld c,(iy+14)
	ld b,(iy+15)
	dec bc
	push bc
	ld de,0
	ld hl,2
nf1:	push hl
	call fatget
	ld a,h
	or l
	pop hl
	jr nz,nf2
	inc de
nf2:	inc hl
	dec bc
	ld a,b
	or c
	jr nz,nf1
	ex de,hl
	pop de
	ld a,(iy+6)
	inc a
	push iy
	pop ix
	ld c,(iy+19)
	ld b,(iy+20)
	push bc
	pop iy
	if KERNEL2
	ld (FNIX),ix
	ld b,2			; (MSXDOS2.SYS wants how many sectors in C, and gets the 512 from the block)
	ld c,a
	ret
	else
	ld bc,512
	jp inregs
	endif
