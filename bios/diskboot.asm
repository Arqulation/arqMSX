; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; The disk's ROM: how it starts, what it leaves in memory, and the start of a disk

; The slot this is in: what's at 4000h
slotof:
	ld a,(ROMSLT)
	ret
topof:	ld hl,(DOSTOP)
	ret
whereami:
	in a,(SLTSEL)
	rrca
	rrca
	and 3
	ld c,a
	ld b,0
	ld hl,EXPTBL
	add hl,bc
	ld a,(hl)
	and 80h
	or c
	ret p
	ld c,a
	inc hl
	inc hl
	inc hl
	inc hl			; SLTTBL
	ld a,(hl)
	and 0Ch
	or c
	ret

; (A cartridge with a drive's ROM of its own comes first: then the drives are that one's, and these aren't there)
init:	ld a,(DRVTBL)
	or a
	ret nz
	call whereami
	ld (DRVTBL+1),a
	ld e,a
	ld a,2
	ld (DRVTBL),a		; (one with CTRL, see below)
; The work area
	ld hl,DPBA
	ld bc,RESIDE-DPBA
	call clear
	ld hl,resident
	ld de,RESIDE
	ld bc,resid2-resident
	ldir
	ld hl,DMA
	ld bc,FREEHK-DMA
	call clear
	ld a,0C9h
	ld bc,FCB-FREEHK
	call fill
	push hl
	call hookslt
	pop hl
	ld bc,ERRHAN-FCB
	call clear
	ld hl,defaults
	ld de,ERRHAN
	ld bc,BDOS+3-ERRHAN
	ldir
	call whereami
	ld (ROMSLT),a
	ld (ENTRYF+1),a
	ld hl,media+18
	ld de,DPBA+1
	ld bc,18
	push hl
	push bc
	ldir
	pop bc
	pop hl
	ld de,DPBB+1
	ldir
	ld a,1
	ld (DPBB),a
	ld hl,FATA
	ld (DPBA+19),hl
	ld hl,FATB
	ld (DPBB+19),hl
	ld a,0FFh
	ld (DSDRV),a
	ld (BSDRV),a
	ld (TRACK),a
	ld (TRACK+1),a
	ld (DRIVE),a
	ld hl,80h
	ld (DMA),hl
	ld hl,821h		; the first of 1984
	ld (DAY),hl
	call ctrl
	call z,single
	ld hl,(DSKLOW)		; (BASIC's files' FCBs only go below it when BASIC starts)
	ld (HIMEM),hl
	ld a,(ROMSLT)		; SLTWRK says where the drives' part of the work area starts: there's a loader that looks
	ld l,a
	and 3
	add a,a
	add a,a
	ld h,a
	ld a,l
	rrca
	rrca
	and 3
	add a,h
	add a,a
	add a,a
	inc a
	add a,a
	ld l,a
	ld h,0
	ld de,SLTWRK
	add hl,de
	ld de,DVWORK
	ld (hl),e
	inc hl
	ld (hl),d
	ld a,1			; EXTBIO can be called, and what's after it
	ld (HOKVLD),a
	ld hl,EXTBIO
	ld bc,15
	ld a,0C9h
	call fill
	ld a,(EXPTBL)
	ld hl,2Dh
	call 0Ch
	ei
	ld (HASRTC),a
; The hooks: the start of a disk where BASIC would run something, the driver, and the frames
	ld hl,HTIMI
	ld de,OLDTIM
	ld bc,5
	ldir
	ld hl,HTIMI
	ld de,tick
	call hook
	ld hl,HPHYD
	ld de,dskioe
	call hook
	ld hl,HFORM
	ld de,format
	call hook
; Those that Disk BASIC has are this ROM's as well, though BASIC does all of it itself: programs look there for the slot
	ld hl,0FDEFh		; (from H.DSKO on)
	ld de,dskhooks
	ld b,56
hk1:	ld a,b
	and 7
	jr nz,hk2
	ld a,(de)
	inc de
	ld c,a
hk2:	sla c
	push de
	push bc
	push hl
	ld de,nohook
	call c,hook
	pop hl
	ld bc,5
	add hl,bc
	pop bc
	pop de
	djnz hk1
	if TURBO
	ld hl,0FEB2h		; (H.PARD and H.FILE)
	ld de,pardh
	call hook
	ld hl,0FE7Bh
	ld de,fileh
	call hook
	endif
	ld hl,HRUNC
	ld de,boot
hook:	di
	ld (hl),0F7h
	inc hl
	ld a,(ROMSLT)
	ld (hl),a
	inc hl
	ld (hl),e
	inc hl
	ld (hl),d
	inc hl
	ld (hl),0C9h
	ei
nohook:	ret
clear:	xor a
fill:	ld (hl),a
	ld d,h
	ld e,l
	inc de
	dec bc
	ldir
	inc hl
	ret

; ERRHAN to F37Fh, as it starts
defaults:
	dw ERRDEF,BRKDEF,rerror,rbreak
	ds OLDNAM-BRKDEF-2
	ds ENTRYF-OLDNAM
	db 0F7h,0
	dw entry
	db 0C9h
	ds BOOTF-ENTRYF-5
	ds DRIVES-BOOTF
	db 2,0
	dw LOWEST,DOSEND,SECBU,DATBU,DIRBU,0,DPBA,DPBB
	ds INA8-DPBLST-4
	in a,(SLTSEL)
	ret
	jp rtorom
	jp rtoram
	jp rldir
	jp rnoaux
	jp rnoaux+3
	jp rnoaux+3
	jp rnoaux+3
	jp ENTRYF

; What's in memory at F1C9h: MSXDOS.SYS prints with the first, and copies with the second
resident:
	phase RESIDE
rprint:	call rtoram
	ld a,(de)
	inc de
	call rtorom
	sub '$'
	ret z
	jr rpr2
	ds RESIDE+16-$
rldir:	call rtoram
	ldir
	jp rtorom
	ds RESIDE+25-$
rjump:	call rtoram		; F1E2h: a jump with the RAM there
	jp 0
rpr2:	add a,'$'
	call outch
	jr rprint
rtorom:	push af
	ld a,(ROMSLT)
	jp rslot
rtorom2	equ $-2
rtoram:	push af
	ld a,(RAMAD1)
	jp rslot
rtoram2	equ $-2
rnoaux:	ld a,1Ah
	ret
	ret
rerror:	ld c,2			; what's done about an error, and about Ctrl-C, when nobody says
	ret
rbreak:	call rtorom
	jp nobasic
	dephase
resid2:	phase SLOTC
	include "diskslot.asm"
	jr rsl5
	ds HDIVID-$
	db 0C9h,0C9h,0C9h
rsl5:
	include "diskslo2.asm"
	dephase
resend:

hookslt:
	ld hl,resid2
	ld de,SLOTC
	ld bc,resend-resid2
	ldir
	ld hl,SLOTC
	ld (rtorom2),hl
	ld (rtoram2),hl
	ret
; BASIC's memory ends below HL, and below its files' FCBs, which are where they are on other disks' ROMs
fcbroom:	ld a,FCBMOST
	ld (FCBS),a
	ld de,-37*FCBMOST
	add hl,de
	ld (FCBASE),hl
	ld de,-25
	add hl,de
	ld (HIMEM),hl
	ret
; Z with one drive
onedrv:	ld a,(DRIVES)
	dec a
	ret
; Z while CTRL is held
ctrl:	di
	in a,(0AAh)
	and 0F0h
	or 6
	out (0AAh),a
	ex (sp),hl
	ex (sp),hl
	in a,(0A9h)
	ei
	and 2
	ret
; CTRL at the start: no second drive. Its FAT and its parameters go, and what's below them moves up
single:	ld a,1
	ld (DRVTBL),a
	ld (DRIVES),a
	ld hl,ondrv
	ld de,DSKLOW
	ld bc,ondrve-ondrv
	ldir
	ld hl,DPBA
	ld de,DPBB
	ld bc,19
	ldir
	xor a
	ld (DPBB),a
	ld hl,FATA+21
	ld (DPBB+19),hl
	ld hl,DPBA
	ld bc,21
	jp clear

; Where BASIC would run something, after all cartridges: the disk in drive A starts, by the book's steps
boot:	di
	ld sp,0C200h
	ld a,0C9h		; (it's done with this hook: programs call one that's empty to find out where they are)
	ld (HRUNC),a
	ei
	ld a,(BOOTED)		; (once)
	cp 4
	jr z,bt6
	or a
	jp nz,nobasic
	inc a
	ld (BOOTED),a
bt6:
	ld hl,RAMAD0		; where each page's RAM is: a boot sector can ask for it there
	ld de,0
bt2:	push hl
	push de
	ld h,d
	ld l,e
	call findram
	pop de
	pop hl
	jr nc,bt5
	ld a,0FFh		; none
bt5:	ld (hl),a
	inc hl
	ld a,d
	add a,40h
	ld d,a
	cp 0C0h
	jr nz,bt2
	call pageC
	ld (hl),a
	call lateone
	xor a
	ld b,1
	ld c,0F9h
	ld de,0
	ld hl,(DIRBUF)
	or a
	call 0FFA7h		; (dskio, by its hook: programs that come back from CALL SYSTEM have theirs there)
	if TURBO
	jp c,fastnone
	else
	jp c,nodisk
	endif
	ld a,0FFh		; (which has no part of the directory now)
	ld (DSDRV),a
	ld hl,(DIRBUF)
	ld de,0C000h
	ld bc,100h
	ldir
	ld a,(0C000h)
	cp 0EBh
	jr z,bt1
	cp 0E9h
	if TURBO
	jr z,bt1
	call fastcpu
	jp nobasic
	else
	jp nz,nobasic
	endif
; (Its FAT isn't looked at yet. A boot sector that reads others gets them as an F9h disk has them, whatever the FAT says)
bt1:
	if TURBO
	call fastdisk
	endif
	ld hl,BOOTED
	ld a,(hl)
	ld (hl),1
	cp 4			; (CALL SYSTEM)
	jr z,todos
	ld hl,ERRHAN
	ld de,TOROM
	xor a
	call 0C01Eh
; It didn't take over: MSX-DOS, when there's RAM in all four parts
todos:
	ld hl,RAMAD0
	ld b,3
bt4:	ld a,(hl)
	inc a
	jp z,nobasic
	inc hl
	djnz bt4
	di
	ld a,(RAMAD2)
	ld h,80h
	call 24h
	ld hl,(DSKLOW)		; where they go: programs that stay in memory have what's above
	ld de,-DOSRLN-DOSGAP
	add hl,de
	if TURBO
	ld a,(DOS2)
	or a
	jr z,bt5a
	ld hl,(DATBUF)		; (MSX-DOS 2 has its data in its segment, and there's room)
bt5a:
	endif
	push hl
	ex de,hl
	ld hl,dosrm
	ld bc,DOSRLN
	ldir
	pop de
	push de
	ld b,0
bt3:	ld a,(hl)		; the words in it that are addresses, by how far one is from the next
	inc hl
	or a
	jr z,btb
	push hl
	ld l,a
	ld h,b
	add hl,de
	ld e,l
	ld d,h
	pop hl
	ex (sp),hl		; (where they went, and the list)
	ld a,(de)
	add a,l
	ld (de),a
	inc de
	ld a,(de)
	adc a,h
	ld (de),a
	dec de
	ex (sp),hl
	jr bt3
btb:	pop de
	push hl			; (what page 0 has is next)
	if TURBO
	ld a,(DOS2)
	or a
	jr z,bt5b
	ld hl,DOSST1		; what's below them is the directory's buffer: the interrupt's stack is the kernel's, behind what that
	add hl,de		; has on it when it calls a program
	ld (hl),INTSTK and 255
	inc hl
	ld (hl),INTSTK>>8
	ld hl,DOSST2
	add hl,de
	ld (hl),INTSTK and 255
	inc hl
	ld (hl),INTSTK>>8
bt5b:
	endif
	push de
	ld hl,DOSRSL		; the disks' own is there too, so that the hooks are free
	add hl,de
	ld (rtorom2),hl
	ld (rtoram2),hl
	ld hl,SLOTC
	ld bc,resend-resid2
	ld a,0C9h
	call fill
	ld a,(RAMAD0)
	ld h,0
	call 24h
	ld hl,0
	ld bc,100h
	call clear
	pop de
	pop hl
vt1:	ld a,(hl)
	inc hl
	or a
	jr z,vt2
	ld c,a
	ld b,0
	ld a,0C3h
	ld (bc),a
	inc bc
	ld a,(hl)
	inc hl
	add a,e
	ld (bc),a
	inc bc
	ld a,(hl)
	inc hl
	adc a,d
	ld (bc),a
	jr vt1
vt2:
	if TURBO
	ld a,(DOS2)		; (its interrupt has another stack)
	or a
	jr nz,vt5
	endif
	ld hl,-DOSWRG		; WRSLT goes lower
	add hl,de
	ld (15h),hl
	ex de,hl
	ld c,DOSWRS		; (B is 0 since vt1)
	ldir
vt5:	ld hl,dosub
	ld de,3Bh
	ld c,dosube-dosub
	ldir
	ld hl,(DSKLOW)
	ld de,-28Ch
	add hl,de
	ld (DOSTOP),hl
	if TURBO
	or a			; (DOS2 still)
	jr z,vt3
	ld hl,(DSKLOW)
	ld (DOSTOP),hl
	ld c,0FFh
	call gate		; MSXDOS2.SYS isn't on it: it can still have a program of its own
	ei
vt3:
	endif
	ld hl,ERRHAN
	ld de,TOROM
	ld a,1
	ld (DOSRAN),a
	dec a
	scf
	call 0C01Eh
vt4:	xor a			; (it isn't on this disk)
	ld (DOSRAN),a
	call hookslt
	jp nobasic

dosub:	phase 3Bh
lowrd:	out (SLTSEL),a
	ld a,(0FFFFh)
	ld b,a
	ld a,d
	out (SLTSEL),a
	ld a,b
	cpl
	ld b,a
	ret
	ds 48h-$		; (where dosslots.asm has it)
lowwr:	ld a,h
	out (SLTSEL),a
	ld a,l
	ld (0FFFFh),a
	ld a,d
	out (SLTSEL),a
	ret
	dephase
dosube:

; The slot of what's at C000h
pageC:	in a,(SLTSEL)
	rlca
	rlca
	and 3
	ld c,a
	ld b,0
	push hl
	ld hl,EXPTBL
	add hl,bc
	ld a,(hl)
	and 80h
	jr z,pc1
	or c
	ld c,a
	inc hl
	inc hl
	inc hl
	inc hl
	ld a,(hl)
	rlca
	rlca
	rlca
	rlca
	and 0Ch
pc1:	or c
	pop hl
	ret

; A the slot with RAM at HL, C set when none has: first where the RAM at C000h is
findram:
	ld a,h
	or l
	jr nz,fr0
	ld l,10h
fr0:	call pageC
	call isram
	jr z,fr4
	ld c,0
fr1:	ld b,0
	push hl
	ld hl,EXPTBL
	add hl,bc
	ld a,(hl)
	pop hl
	and 80h
	or c
fr2:	push bc
	call isram
	pop bc
	jr z,fr4
	bit 7,a
	jr z,fr3
	add a,4
	bit 4,a
	jr z,fr2
fr3:	inc c
	ld a,c
	cp 4
	jr nz,fr1
	scf
	ret
fr4:	or a
	ret
; Z when slot A has RAM at HL. A and HL stay
isram:	push hl
	ld b,a
	push bc
	call 0Ch
	pop bc
	pop hl
	ld c,a
	cpl
	ld e,a
	call isr2
	push bc
	push hl
	ld a,b
	call 0Ch
	pop hl
	pop bc
	xor c
	ld d,a
	ld e,c
	push de
	call isr2
	pop de
	ei
	inc d
	ld a,b
	ret
isr2:	push bc
	push hl
	ld a,b
	call 14h
	pop hl
	pop bc
	ret

; Three disks' loaders start BASIC here themselves, with a program of their own or without one
	ds 5B92h-$
	jp nodisk
	ds 5BA0h-$
	jp ownprog
; What one drive's work area has where two would have the second's (see single)
ondrv:	dw LOWEST+ONEUP,DOSEND+ONEUP,SECBU+21,DATBU+21,DIRBU+21,0,DPBB,0
ondrve:
; A cartridge that wants to start late does it now, in BASIC, and the disk doesn't (but for CALL SYSTEM)
lateone: ld a,(BOOTED)
	cp 4
	ret z
	ld a,(0FEDAh)
	cp 0C9h
	ret z
	pop hl
	jp nobasic
	ds 5C60h-$		; (they have the hooks for this ROM's slot turned off first: ours can stay)
	ret

; What MSX-DOS has in page 0 instead of the main ROM, from dosslots.asm: as if it were at 0, the words in it that are
; addresses, and what page 0 jumps to. build.sh makes it
	include "dosslots.inc"

; CALL SYSTEM and CALL FORMAT: carry when PROCNM's another. HL is where BASIC goes on
statement:
	push hl
	ld de,sysname
	call isproc
	jr z,callsys
	call isproc
	jr z,callfmt
	if TURBO
	call isproc
	pop hl
	jp z,pausest
	call pcmname
	push hl
	call isproc
	pop hl
	jp z,playst
	push hl
	call isproc
	pop hl
	jp z,recst
	ld bc,stats
scan1:	push hl
	push bc
	call isproc
	pop bc
	pop hl
	jr z,scan2
	inc bc
	inc bc
	ld a,(de)
	or a
	jr nz,scan1
	scf
	ret
scan2:	ld a,(bc)
	inc bc
	ld ixl,a
	ld a,(bc)
	ld ixh,a
	jp (ix)
stats:	dw chdrv,chdirs,mkdirs,rmdirs,ramst
	else
	pop hl
	endif
	scf
	ret
	if TURBO
; PCM PLAY and PCM REC are the names too
pcmname: push hl
	push de
	ld de,PROCNM
	ld hl,PROCNM+3
	ld bc,pcmst
pn1:	ld a,(bc)
	inc bc
	or a
	jr z,pn2
	ex de,hl
	cp (hl)
	inc hl
	ex de,hl
	jr z,pn1
	jr pn4
pn2:	ld a,(hl)
	cp ' '
	inc hl
	jr z,pn2
	dec hl
pn3:	ld a,(hl)
	ld (de),a
	inc hl
	inc de
	or a
	jr nz,pn3
pn4:	pop de
	pop hl
	ret
pcmst:	db "PCM",0
	endif
callfmt:
	pop hl
	push hl
	call format
	pop hl
	or a
	ret
callsys:
	ld a,(DOSRAN)
	or a
	jr nz,cz1
	ld e,5
	ld ix,406Fh		; (BASIC's error)
	jp 159h
cz1:	ld a,4
	ld (BOOTED),a
	jp boot
isproc:	ld hl,PROCNM		; Z when it's what DE has; DE's behind that
	ld c,0
ir1:	ld a,(de)
	cp (hl)
	jr z,ir2
	inc c
ir2:	inc de
	inc hl
	or a
	jr nz,ir1
	ld a,c
	or a
	ret
sysname: db "SYSTEM",0,"FORMAT",0
	if TURBO
	db "PAUSE",0,"PCMPLAY",0,"PCMREC",0
	db "CHDRV",0,"CHDIR",0,"MKDIR",0,"RMDIR",0,"RAMDISK",0,0
	endif
	if TURBO
; The R800 with the ROMs in RAM, for BASIC without a disk and for a disk that has a volume's number. Others are older and
; have the Z80
fastnone:
	call fastcpu
	jr nodisk
fastdisk:
	ld hl,0C020h
	ld de,volid
	ld b,6
fvol1:	ld a,(de)
	cp (hl)
	ret nz
	inc de
	inc hl
	djnz fvol1
fastcpu:
	ld a,82h
	call 180h
	ld c,0FEh		; and MSX-DOS 2's kernel
	jp gate
volid:	db "VOL_ID"
	endif
nodisk:	ld a,2			; (BASIC looks for AUTOEXEC.BAS when it's 1)
	ld (BOOTED),a
nobasic:
	ld a,(DOSRAN)
	or a
	ld hl,(DSKLOW)		; (programs that stay in memory have lowered it: BASIC's memory and MSX-DOS's end there)
	jr z,nb9
	push hl
	ld hl,SLOTC		; the disks' own slot code goes back to the hooks when nobody has any
	ld bc,resend-resid2
nb6:	ld a,(hl)
	cp 0C9h
	jr nz,nb7
	inc hl
	dec bc
	ld a,b
	or c
	jr nz,nb6
	call hookslt
	pop hl
	push hl
	jr nb8
nb7:	pop hl
	push hl
	if TURBO
	ld a,(DOS2)
	or a
	jr nz,nb8		; (it isn't there)
	endif
	ld de,DOSRSL-DOSRLN-DOSGAP	; (if not it stays right below)
	add hl,de
nb8:	call fcbroom
	pop hl
	ld de,-28Ch
	add hl,de
	ld (DOSTOP),hl
	jr nb5
nb9:	call fcbroom
nb5:	ld a,(0)		; from MSX-DOS, BASIC can have been given a program's name: that's at 80h, after its length
	cp 0C3h
	jr nz,nb3
	ld hl,80h
	ld a,(hl)
	or a
	jr z,nb3
	ld b,a
	ld de,BUF
nb1:	inc hl
	ld a,(hl)
	cp ' '
	jr nz,nb2
	djnz nb1
nb2:	ld a,b
	dec a
	cp 40
	jr nc,nb3
nb4:	ld a,(hl)
	inc hl
	ld (de),a
	inc de
	djnz nb4
	xor a
	ld (de),a
	ld a,3
	ld (BOOTED),a
nb3:	ld a,(0)
	cp 0C3h
	jr nz,nb10
	ld a,(EXPTBL)		; the BIOS is in page 0 again, by what's there: some programs have no more than that
	ld h,0
	call 24h
nb10:	ld ix,1B3h
	jp bios
