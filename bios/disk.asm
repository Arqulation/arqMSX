; arqMSX's open BIOS: a floppy drive's ROM, with MSX-DOS's kernel. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Written from the MSX2 Technical Handbook (chapter 3) and the MSX Technical Data Book (3.4 and 3.5), whose names it keeps.
; Its drive is on a WD2793, with the registers where Philips has them (7FF8h).
	include "work.asm"
	include "diskwork.asm"
	include "disk2wrk.asm"

	org 4000h
	db "AB"
	dw init,statement,0,0,0,0,0
	jp dskioe		; 4010: the driver, for PHYDIO and those who call it here
	jp dskchge
	jp getdpb
	jp choice
	jp dskfmt
	jp motoroff
	jp nobasic		; 4022: a disk that isn't MSX-DOS's goes on in BASIC
	scf			; 4025
	jp format		; 4026
	jp motoroff		; 4029
	db 0
	jp slotof		; 402D: the slot this is in
	jp topof		; 4030: where MSX-DOS's memory ends
; CP/M's own entries end up here: is there a key (4034), the key (4078), and A to the screen (408F). All but A stay
	ds 4034h-$
	if TURBO
	jp keywt
	else
	push bc
	push de
	push hl
	call waits
	jr cpm
	endif
	if TURBO
	ds 4038h-$
	dw kernver		; (VER asks for it here)
	endif
	ds 4078h-$
	push bc
	push de
	push hl
	call key
cpm:	pop hl
	pop de
	pop bc
	ret
	ds 408Fh-$
	push bc
	push de
	push hl
	push af
	push ix
	push iy
	ld ix,CHPUT
	call bios
	pop iy
	pop ix
	pop af
	jr cpm

	if TURBO
	include "diskfor2.asm"
	endif
; Where MSXDOS.SYS goes for each function, with its registers as a program gave them
	org 041EFh
	jp version		; 0Ch
	org 0436Ch
	jp delete		; 13h
	org 04392h
	jp rename		; 17h
	org 04462h
	jp open		; 0Fh
; F568h has RUN" and a name: BASIC starts with that program
ownprog:
	ld hl,0F568h+4
	ld de,BUF
	ld b,39
ow1:	ld a,(hl)
	ld (de),a
	inc hl
	inc de
	or a
	jr z,ow2
	djnz ow1
	xor a
	ld (de),a
ow2:	ld a,3
	ld (BOOTED),a
	jp nobasic
	org 0456Fh
	jp close		; 10h
	org 0461Dh
	jp create		; 16h
	org 046BAh
	jp absread		; 2Fh
	org 04720h
	jp abswrite		; 30h
	org 04775h
	jp seqread		; 14h
	org 0477Dh
	jp seqwrite		; 15h
	org 04788h
	jp rndread		; 21h
	org 04793h
	jp rndwrite		; 22h
	org 047B2h
	jp blkread		; 27h
	org 047BEh
	jp blkwrite		; 26h
	org 047D1h
	jp rndwrite0		; 28h
	include "diskdrv.asm"
	include "diskform.asm"
	org 04FB8h
	jp find		; 11h
	org 05006h
	jp findnext		; 12h
	org 0501Eh
	jp filesize		; 23h
	org 0504Eh
	jp login		; 18h
	org 05058h
	jp setdma		; 1Ah
	org 0505Dh
	jp diskinfo		; 1Bh
	org 0509Fh
	jp diskreset		; 0Dh
	org 050A9h
	jp sysreset		; 00h
	org 050C4h
	jp getdrive		; 19h
	org 050C8h
	jp setrandom		; 24h
	org 050D5h
	jp setdrive		; 0Eh
	org 050E0h
	jp conline		; 0Ah
	org 053A7h
	jp conout		; 02h
	org 0543Ch
	jp constat		; 0Bh
	org 05445h
	jp conin		; 01h
	org 0544Eh
	jp coninq		; 08h
	org 05454h
	jp condir		; 06h
	org 05462h
	jp conraw		; 07h
	org 05465h
	jp lstout		; 05h
	org 0546Eh
	jp auxin		; 03h
	org 05474h
	jp auxout		; 04h
	org 0553Ch
	jp getdate		; 2Ah
	org 05552h
	jp setdate		; 2Bh
	org 055DBh
	jp gettime		; 2Ch
	org 055E6h
	jp settime		; 2Dh
	org 055FFh
	jp setverify		; 2Eh

; Whatever they were before, interrupts are on after each of these: there are programs that wait for one right away
dskioe:	call dskio
eiback:	ei
	ret
dskchge: call dskchg
	ei
	ret
; And F37Dh for all others: C the function
entry:	push hl
	ld hl,eiback
	ex (sp),hl
	ld a,c
	cp 31h
	jr nc,bd1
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
	ex (sp),hl
	ret
bd1:	xor a			; (HL stays: a program that asks for MSX-DOS 2 has its size there)
	ld b,a
	ret
none:	xor a
	ld b,a
	ld l,a
	ld h,a
	ret
functions:
	dw nobasic,conin,conout,auxin,auxout,lstout,condir,conraw
	dw coninq,RESIDE,conline,constat,version,diskreset,setdrive,open
	dw close,find,findnext,delete,seqread,seqwrite,create,rename
	dw login,getdrive,setdma,diskinfo,none,none,none,none
	dw none,rndread,rndwrite,filesize,setrandom,none,blkwrite,blkread
	dw rndwrite0,none,getdate,setdate,gettime,settime,setverify,absread
	dw abswrite
	include "diskboot.asm"
	include "diskfile.asm"
	include "diskcon.asm"
	if TURBO
	include "diskpcm.asm"
	include "diskstat.asm"
	include "diskred.asm"
; What CP/M calls its BIOS, for MSXDOS2.SYS: HL is 80h and three times which, C a letter
keywt:	push bc
	push de
	push hl
	call waits
	jp cpm
kernver: db "MSX-DOS kernel version 2.31",0
biosf:	ld a,l
	sub 80h
	jr z,bf1
	sub 3
	jr z,bf2
	sub 3
	jr z,bf3
	sub 3
	jr z,bf4
	sub 3
	jr z,bf5
	sub 3
	ld a,c
	jp z,0F374h
	jp 0F371h
bf1:	jp key
bf2:	ld a,c
	jp outch
bf3:	call waits
	ret z
bf5:	ld a,0FFh
	ret
bf4:	ld a,c
	jp print
	endif
; Disk BASIC's hooks from H.DSKO on, a bit each
dskhooks: db 0B5h,0BFh,0F7h,03Fh,03Bh,080h,002h
	ds 7900h-$,0FFh
	include "disktick.asm"
	if TURBO
	include "disknam.asm"
	endif
	if TURBO
	ds 7F00h-$,0FFh
	jp biosf
	jp bdosg		; 7F03h
	jp bdosh
	jp MAPCOD		; 7F09h: EXTBIO's
	ds 7F60h-$,0FFh
	include "diskgate.asm"
	endif
	if TURBO
	ds 7FF0h-$,0FFh		; (the drive's registers are behind these)
	else
	ds 7FF8h-$,0FFh
	endif
	ds 8000h-$,0FFh
