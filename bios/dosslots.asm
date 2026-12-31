; arqMSX's open BIOS: what MSX-DOS has in page 0 instead of the main ROM: its slot routines, and the interrupt, which goes
; there. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; It's right below what programs that stay in memory have: build.sh makes it for two addresses to see what depends on that
	include "work.asm"
INRAM	equ 1
INSUB	equ 0
MSX2	equ 0
	include "diskwork.asm"
lowrd	equ 3Bh			; (dosub in diskboot.asm)
lowwr	equ 48h
	org RES
; WRSLT is first, as hardly a program for MSX-DOS uses it, and diskboot.asm puts it DOSWRG lower, but for MSX-DOS 2: the
; interrupt's stack is between it and the rest, as there are programs that have their stack right below where 38h jumps to.
; One has it 80h lower, and loads something up to just below that, and one has pictures up to 64h below it: they may lie
; over WRSLT, but not over what an interrupt needs. And one clears what's below DE00h when there are two drives, while MSX-DOS
; goes on: CALLF is after the interrupt
	include "slotwr.asm"
; The interrupt. As with the real one no
; more than a few registers go on the program's stack, and the rest on one of its own, which is there: some have little
; room, and one looks at what it never set, which is what was there before
dosint:	di			; (some programs come here by themselves, with interrupts on)
	push ix
	push iy
	push hl
	push de
	push bc
	push af
	ld hl,0
	add hl,sp
dst1:	ld de,dosint
	or a
	sbc hl,de
	ld a,h
	add hl,de
	inc a			; it's in here already: another one came while a hook had them on
	jr z,di1
dst2:	ld sp,dosint
di1:	push hl
	in a,(SLTSEL)
	push af
	and 0FCh
	ld h,a
	ld a,(EXPTBL)
	and 3
	or h
	out (SLTSEL),a
	call 38h
	di
	pop af
	out (SLTSEL),a
	pop hl
	ld sp,hl
	pop af
	pop bc
	pop de
	pop hl
	pop iy
	pop ix
	ei
	ret
	include "slots.asm"
	include "callf.asm"
; What slotsub.asm is for the ROMs. The register is that of the slot that's in page 3: when it's the same one, nothing has
; to go, and page 0, which has the rest of this, may be what changes
subrd:	ld b,a
	xor d
	and 0C0h
	ld a,b
	jp nz,lowrd
	ld a,(0FFFFh)
	cpl
	ld b,a
	ret
subwr:	ld a,h
	xor d
	and 0C0h
	jp nz,lowwr
	ld a,l
	ld (0FFFFh),a
	ret
wrpri:
	ld b,a
	ld a,h
	cp 40h
	ld a,b
	jp c,WRPRIM
	out (SLTSEL),a
	ld (hl),e
	ld a,d
	out (SLTSEL),a
	ret
rslt:
	include "diskslot.asm"
	include "diskslo2.asm"
rend:
; Where page 0 jumps to, after how long it is, and where the last part and the interrupt's stack are
	dw rend-RES,rslt-RES,dst1+1-RES,dst2+1-RES,dosint-RES
	db 0Ch
	dw rdslt
	db 14h
	dw wrslt
	db 1Ch
	dw calslt
	db 24h
	dw enaslt
	db 30h
	dw callf
	db 38h
	dw dosint
	db 0
