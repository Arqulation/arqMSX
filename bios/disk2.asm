; arqMSX's open BIOS: MSX-DOS 2's kernel, in a turbo R's drive's ROM. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Written from the MSX-DOS 2 Function Specification and Program Interface Specification. It's the ROM's second bank: the
; first starts a disk, and has what MSX-DOS 1 is called by
	include "work.asm"
	include "diskwork.asm"
	include "disk2wrk.asm"

	org 4000h
	ds 4010h-$
; A function: C is which, A (D2A) and the others as they were called with
disp2:	ld (FNBC),bc
	ld a,c
	cp 40h
	jr nc,dp2
	cp 31h
	jr z,dp3
	jr nc,none2
	push hl
	ld l,a
	ld h,0
	add hl,hl
	push de
	ld de,functions
	add hl,de
	pop de
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,(D2A)
	ex (sp),hl
	ret
none2:	xor a
	ld b,a
	ld a,0DCh
	ret
dp2:	cp 71h
	jr c,dp3
	cp 0FEh
	jp z,init2
	jp nc,load2
	ld a,0DCh
	ld (LASTER),a
	ret
; The new ones all start here. What they give back is in the registers, but for A, which is the error
dp3:	push ix
	push iy
	ld (FNSP),sp
	ld (FNDE),de
	ld (FNHL),hl
	ld hl,dp6
	push hl
	ld hl,dparm
	sub 40h
	jr c,dp5
	push de
	add a,a
	ld e,a
	ld d,0
	ld hl,functions2
	add hl,de
	pop de
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
dp5:	push hl
	ld a,(D2A)
	ld (FNA),a
	ld hl,(FNHL)
	ld bc,(FNBC)
	ret
dp6:	xor a
dp7:	ld (LASTER),a
	push af
	push hl
	push bc
	call redset
	pop bc
	pop hl
	pop af
	pop iy
	pop ix
	or a
	ret
; An error: A is which
fail:	ld sp,(FNSP)
	jr dp7
functions:
	dw nobas2,none,none,none,none,none,none,none		; (diskred.asm has 01h to 0Bh)
	dw none,none,none,none,version,diskreset,setdrive,open
	dw close,find,findnext,delete,seqread,seqwrite,create,rename
	dw login2,getdrive,setdma,diskinfo,none,none,none,none
	dw none,rndread,rndwrite,filesize,setrandom,none,blkwrite,blkread
	dw rndwrite0,none2,getdate,setdate,gettime,settime,setverify2,absread
	dw abswrite
functions2:
	dw dfirst,dnext,dnew,fopen,fcreate,fclose,fensure,fdup		; 40h
	dw fread,fwrite,fseek,fioctl,ftest,fdelete,frename,fmove
	dw fattr,fftime,hdelete,hrename,hmovef,dhattr,hftime,getdta	; 50h
	dw getverify,getcd,chdir,parse,pfile,chkchr,dwpath,fflush
	dw fork,join,termin,defab,defer2,geterr,explain,formatd	; 60h
	dw ramdisk,buffers,assign,dgenv,dsenv,dfenv,dskchk,dosver
	dw redirect						; 70h
; Where handles 0 and 1 go: bits 0 and 1 of REDIR when that isn't the keyboard or the screen
redset:	ld a,(FNBC)
	cp 70h
	ret z
	ld bc,1*256
	call redbit
	ld b,0
	call redbit
	ld a,c
	ld (REDIR),a
	ret
; C with the bit for handle B behind it
redbit:	call hmapp
	call segbyt
	sla c
	cp 0FFh
	ret z
	call filp
	inc hl
	inc hl
	call segbyt
	inc a
	ret z			; (the device CON)
	inc c
	ret
none:	xor a
	ld b,a
	ld l,a
	ld h,a
	ret
nobasic:
nobas2:	xor a			; (function 0: as if it were 62h with no error)
	ld b,a
	jp endprg
login2:	ld a,(DRIVES)
	ld b,a
	xor a
lg1:	scf
	rla
	djnz lg1
	ld hl,RAMDS
	ld b,(hl)
	inc b
	dec b
	jr z,lg2
	set 7,a
lg2:	ld l,a
	ld h,0
	ld b,h
	ret
setverify2:
	ld a,e
	or a
	jr z,sv1
	ld a,0FFh
sv1:	ld (VERIFY),a
	xor a
	ld l,a
	ret
	include "diskdrv.asm"
	include "diskfile.asm"
	include "diskcon.asm"
	include "disk2dir.asm"
	include "disk2hnd.asm"
	include "disk2env.asm"
onedrv:	ld a,(DRIVES)
	dec a
	ret
clear:	xor a
fill:	ld (hl),a
	ld d,h
	ld e,l
	inc de
	dec bc
	ldir
	inc hl
	ret
; Disk BASIC's hooks from H.DSKO on, a bit each
dskhooks: db 0B5h,0BFh,0F7h,03Fh,03Bh,080h,002h
kend:	ds 7900h-$,0FFh
	include "disktick.asm"
	include "disk2map.asm"
	org 7F60h
	include "diskgate.asm"
	ds 7FF0h-$,0FFh
	ds 8000h-$,0FFh
