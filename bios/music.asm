; arqMSX's open BIOS: MSX-MUSIC's ROM, for the FM chip (YM2413). Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; The calls that programs make (4110h to 4122h) and the music they play with them. What's in neither ASCII's nor Yamaha's
; books was found by playing tunes on a real one and looking at what the chip was sent.
	include "work.asm"
FMADR	equ 7Ch			; the chip's ports
FMDAT	equ 7Dh
SLTWRK	equ 0FD09h		; two bytes for each page of each slot: this one's say where the memory is that INIOPL was given
EXPTAB	equ 0FCC1h

; The memory a program gives, 160 bytes, from IX
TIMES	equ 0			; how often the tune is still to be played, FFh for ever, 0 when it has ended: what TSTBGM returns
TUNE	equ 1
DRUMS	equ 3			; 1: the first part is the rhythm, and voices 7 to 9 are for it
KEYS	equ 4			; the chip's register 0Eh
DPTR	equ 5			; the rhythm's part (0: ended), and frames until its next beat
DCOUNT	equ 7
VOICE	equ 16			; nine voices of 10 bytes, from the chip's first
; a voice, from IY
PTR	equ 0			; its part (0: none, or ended)
COUNT	equ 2			; frames until the next note
GATE	equ 4			; frames until this one's key is let go before that, 0: it isn't
HOW	equ 6			; bit 0: a key is down that's to be let go, bit 1: legato
LEN	equ 7			; of eight parts of a note, how many the key is down for
R20	equ 8			; the chip's registers 2xh and 3xh for it
R30	equ 9

	org 4000h
	db "AB"
	dw 0,statement,0,0,0,0,0
	ds 4018h-$,0
	db "APRLOPLL"		; built in, and its ports always answer: what programs look for
	ds 4110h-$,0C9h
	jp wrtopl
	jp iniopl
	jp mstart
	jp mstop
	jp rddata
	jp opldrv
	jp tstbgm

; WRTOPL: E to the chip's register A
wrtopl:	push af
	out (FMADR),a
	ld a,e			; (12 of the chip's clocks between the two, 84 after)
	call wait1
	out (FMDAT),a
	ex (sp),hl
	ex (sp),hl
	ex (sp),hl
	ex (sp),hl
	pop af
wait1:	ret

; IX: the memory, by this slot's word in SLTWRK
getwrk:	push af
	push bc
	push de
	push hl
	call entry
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	push hl
	pop ix
	pop hl
	pop de
	pop bc
	pop af
	ret

; HL: that word's address. Page 1 is in this slot now, whichever that is
entry:	in a,(0A8h)
	rrca
	rrca
	and 3
	ld c,a			; the primary slot
	ld b,0
	ld hl,EXPTAB
	add hl,bc
	bit 7,(hl)
	ld a,0
	jr z,en1
	inc hl			; its secondary slots are kept at FCC5h + slot
	inc hl
	inc hl
	inc hl
	ld a,(hl)
	and 0Ch			; page 1's, times 4
en1:	ld b,a
	ld a,c
	add a,a
	add a,a
	add a,a
	add a,a
	or b			; primary * 16 + secondary * 4, and page 1
	inc a
	add a,a
	ld c,a
	ld b,0
	ld hl,SLTWRK
	add hl,bc
	ret

; INIOPL: HL is memory for all this. HL comes back as what's behind it
iniopl:	push ix
	push iy
	push bc
	push de
	di
	push hl
	ex de,hl
	call entry
	ld (hl),e
	inc hl
	ld (hl),d
	pop hl
	push hl
	ld d,h
	ld e,l
	inc de
	ld bc,159
	ld (hl),0
	ldir
	pop ix
	ld hl,plain		; the program's own voice, until it says another
	call down8
	ld a,0Eh
	ld e,0
	call wrtopl
	inc a
	call wrtopl
	ld e,20h
in1:	inc a			; 10h to 18h
	call wrtopl
	cp 18h
	jr nz,in1
	ld a,20h
	ld e,7
in2:	call wrtopl
	inc a
	cp 29h
	jr nz,in2
	ld a,30h
	ld e,0B3h
in3:	call wrtopl
	inc a
	cp 39h
	jr nz,in3
	call first
	ld b,9
in4:	ld (iy+R20),7
	ld (iy+R30),0B3h
	ld de,10
	add iy,de
	djnz in4
	push ix
	pop hl
	ld de,160
	add hl,de
	pop de
	pop bc
	pop iy
	pop ix
	ei
	ret

; IY: the chip's first voice
first:	push de
	push ix
	pop iy
	ld de,VOICE
	add iy,de
	pop de
	ret

; MSTART: plays the tune at HL, A times (0: for ever)
mstart:	push af
	push bc
	push de
	push hl
	push ix
	push iy
	di
	call getwrk
	or a
	jr nz,ms1
	dec a
ms1:	ld (ix+TIMES),a
	ld (ix+TUNE),l
	ld (ix+TUNE+1),h
	ld a,(hl)		; nine parts' addresses, or seven with the rhythm first
	cp 14
	ld a,0
	jr nz,ms2
	inc a
ms2:	ld (ix+DRUMS),a
	dec a
	ld a,0Eh
	ld e,0
	call nz,wrtopl
	call begin
	pop iy
	pop ix
	pop hl
	pop de
	pop bc
	pop af
	ei
	ret

; The tune from its start, all keys up
begin:	bit 0,(ix+DRUMS)
	jr z,be1
	ld (ix+KEYS),20h
	ld hl,drumset		; the last three voices play the rhythm's sounds
be0:	ld a,(hl)
	or a
	jr z,be1
	inc hl
	ld e,(hl)
	inc hl
	call wrtopl
	jr be0
be1:	call top
be3:	res 5,(iy+R20)		; (nothing's sustained)
	call lower
	jr nz,be3
	call keysup
	ld (ix+DPTR+1),0
	ld l,(ix+TUNE)
	ld h,(ix+TUNE+1)
	call top
	bit 0,(ix+DRUMS)
	jr z,be2
	call part
	ld (ix+DPTR),e
	ld (ix+DPTR+1),d
	ld (ix+DCOUNT),1
	ld (ix+DCOUNT+1),0
	push hl
	push ix
	pop hl
	ld de,VOICE+60+R20
	add hl,de
	ld de,9
	ld (hl),5
	inc hl
	ld (hl),3
	add hl,de
	ld (hl),5
	inc hl
	ld (hl),33h
	add hl,de
	ld (hl),1
	inc hl
	ld (hl),33h
	pop hl
be2:	call part		; the parts are for the chip's last voice first
	ld (iy+PTR),e
	ld (iy+PTR+1),d
	ld (iy+COUNT),1
	ld (iy+COUNT+1),0
	ld (iy+GATE),0
	ld (iy+GATE+1),0
	ld (iy+HOW),0
	ld (iy+LEN),0
	call lower
	jr nz,be2
	ret

; DE: the address of the part that HL is at in the tune's table, 0 when it has none
part:	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld a,d
	or e
	ret z
	push hl
	ld l,(ix+TUNE)
	ld h,(ix+TUNE+1)
	add hl,de
	ex de,hl
	pop hl
	ret

drumset: db 0Eh,20h,16h,20h,17h,50h,18h,0C0h,26h,5,27h,5,28h,1,36h,3,37h,33h,38h,33h,0

; IY and C: the last voice that plays notes, and lower the one before it (Z: there's none)
top:	ld c,8
	bit 0,(ix+DRUMS)
	jr z,to1
	ld c,5
to1:	push hl
	push de
	push ix
	pop hl
	ld de,VOICE
	add hl,de
	ld a,c
	ld de,10
to2:	add hl,de
	dec a
	jr nz,to2
	push hl
	pop iy
	pop de
	pop hl
	ret
lower:	push de
	ld de,-10
	add iy,de
	pop de
	dec c
	ld a,c
	inc a
	ret

; All keys up
keysup:	call top
ku1:	call keyup
	call lower
	jr nz,ku1
	ret

keyup:	ld a,(iy+R20)
	and 0EFh
; A in the voice's register 2xh
set20:	ld (iy+R20),a
	ld e,a
	ld a,c
	or 20h
	jp wrtopl

; MSTOP
mstop:	push af
	push bc
	push de
	push hl
	push ix
	push iy
	call getwrk
	ld (ix+TIMES),0
	call silent
	pop iy
	pop ix
	pop hl
	pop de
	pop bc
	pop af
	ret

silent:	bit 0,(ix+DRUMS)
	jr z,keysup
	ld a,0Eh
	ld e,20h
	call wrtopl
	jr keysup

; TSTBGM: A is 0 when no tune is played
tstbgm:	push ix
	call getwrk
	ld a,(ix+TIMES)
	pop ix
	or a
	ret

; RDDATA: the 8 bytes of voice A (0 to 63) to HL
rddata:	push af
	push bc
	push de
	push hl
	ex de,hl
	call voiceat
	ld bc,8
	ldir
	pop hl
	pop de
	pop bc
	pop af
	ret

voiceat: and 3Fh
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	ld bc,voices
	add hl,bc
	ret

; The program's own voice from HL: the ROM's from its last byte
down8:	ld bc,7
	add hl,bc
	ld a,c
do1:	ld e,(hl)
	call wrtopl
	dec hl
	dec a
	jp p,do1
	ret

; OPLDRV: once a frame, from the interrupt
opldrv:	push af
	push bc
	push de
	push hl
	push ix
	push iy
	call getwrk
	ld a,(ix+TIMES)
	or a
	jr z,od9
	call frame
	jr nz,od9
	ld a,(ix+TIMES)		; it has ended
	inc a
	jr z,od1
	dec (ix+TIMES)
	jr z,od9
od1:	call begin
	call frame
od9:	pop iy
	pop ix
	pop hl
	pop de
	pop bc
	pop af
	ret

; A frame of all parts. Z when all have ended
frame:	xor a
	push af
	ld a,(ix+DPTR+1)
	or a
	jr z,fr1
	call drum
	jr z,fr1
	pop af
	inc a
	push af
fr1:	call top
fr2:	ld a,(iy+PTR+1)
	or a
	jr z,fr3
	push bc
	call note
	pop bc
	jr z,fr3
	pop af
	ld a,1
	push af
fr3:	call lower
	jr nz,fr2
	pop af
	or a
	ret

; A length at HL in DE: each FFh is 255 more
length:	ld de,0
le1:	ld a,(hl)
	inc hl
	push af
	add a,e
	ld e,a
	jr nc,le2
	inc d
le2:	pop af
	inc a
	jr z,le1
	ret

; The rhythm's part. Z when it has ended
drum:	ld l,(ix+DCOUNT)
	ld h,(ix+DCOUNT+1)
	dec hl
	ld a,h
	or l
	jr nz,dr9
	ld l,(ix+DPTR)
	ld h,(ix+DPTR+1)
dr1:	ld a,(hl)
	inc hl
	inc a
	jr z,dr8
	dec a
	jp m,dr3
	ld b,a			; 20h and the sounds' bits: they're struck
	and 1Fh
	ld c,a
	cpl
	and (ix+KEYS)
	and 1Fh
	ld e,a
	ld a,b
	and 20h
	or e
	ld e,a
	ld a,0Eh
	call wrtopl
	ld a,e
	or c
	ld e,a
	ld (ix+KEYS),a
	ld a,0Eh
	call wrtopl
	call length
	ld (ix+DPTR),l
	ld (ix+DPTR+1),h
	ex de,hl
dr9:	ld (ix+DCOUNT),l
	ld (ix+DCOUNT+1),h
	or 1
	ret
dr8:	ld (ix+DPTR+1),a
	ret
; A0h and the sounds' bits, and how loud
dr3:	ld b,a
	ld a,(hl)
	inc hl
	and 0Fh
	ld c,a
	push hl
	ld hl,dtab
dr4:	rr b
	jr nc,dr5
	push bc
	ld b,(hl)		; the register, and which half of it
	inc hl
	ld a,(hl)
	inc hl
	push hl
	ld l,a
	push ix
	ex (sp),hl
	pop de			; (E: where it's kept)
	ld d,0
	add hl,de
	bit 7,b
	ld a,c
	ld e,0F0h
	jr z,dr6
	rlca
	rlca
	rlca
	rlca
	ld e,0Fh
dr6:	ld c,a
	ld a,(hl)
	and e
	or c
	ld (hl),a
	ld e,a
	ld a,b
	and 3Fh
	call wrtopl
	pop hl
	pop bc
	jr dr7
dr5:	inc hl
	inc hl
dr7:	ld a,(hl)
	or a
	jr nz,dr4
	pop hl
	jp dr1
dtab:	db 0B7h,VOICE+70+R30,38h,VOICE+80+R30,0B8h,VOICE+80+R30,37h,VOICE+70+R30,36h,VOICE+60+R30,0

; A part with notes, on voice C. Z when it has ended
note:	ld l,(iy+GATE)
	ld h,(iy+GATE+1)
	ld a,h
	or l
	jr z,no1
	dec hl
	ld (iy+GATE),l
	ld (iy+GATE+1),h
	ld a,h
	or l
	call z,letgo
no1:	ld l,(iy+COUNT)
	ld h,(iy+COUNT+1)
	dec hl
	ld a,h
	or l
	jr nz,no9
	call letgo
	ld l,(iy+PTR)
	ld h,(iy+PTR+1)
no2:	ld a,(hl)
	inc hl
	cp 60h
	jp c,no5
	cp 80h
	jr c,no4
	inc a
	jr z,no8
	ld de,no2
	push de
	sub 81h
	jr z,suson
	dec a
	jr z,susoff
	dec a
	jr z,romv
	dec a
	jr z,ownv
	dec a
	jr z,legoff
	dec a
	jr z,legon
	dec a
	ret nz
	ld a,(hl)		; 86h
	inc hl
	and 7
	ld (iy+LEN),a
	ret
no8:	ld (iy+PTR+1),a
	ret
no9:	ld (iy+COUNT),l
	ld (iy+COUNT+1),h
	or 1
	ret

; How loud (60h to 6Fh) and the chip's instrument (70h to 7Fh)
no4:	bit 4,a
	jr nz,no3
	and 0Fh
	ld b,0F0h
	jr no6
no3:	rlca
	rlca
	rlca
	rlca
	and 0F0h
	ld b,0Fh
no6:	ld e,a
	ld a,(iy+R30)
	and b
	or e
	ld (iy+R30),a
	ld e,a
	ld a,c
	or 30h
	call wrtopl
	jr no2

suson:	ld a,(iy+R20)
	or 20h
	jp set20
susoff:	ld a,(iy+R20)
	and 0DFh
	jp set20
legoff:	res 1,(iy+HOW)
	ret
legon:	set 1,(iy+HOW)
	ret

romv:	ld a,(hl)
	inc hl
	push hl
	push bc
	call voiceat
	call down8
	pop bc
	pop hl
	ret
ownv:	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	push hl
	ex de,hl
	xor a
ow1:	ld e,(hl)
	inc hl
	call wrtopl
	inc a
	cp 8
	jr nz,ow1
	pop hl
	ret

; A key that's down goes up, unless its note is tied to the next
letgo:	bit 0,(iy+HOW)
	ret z
	res 0,(iy+HOW)
	jp keyup

; A note, 1 to 95 from the lowest C, or 0 for none, and its length
no5:	or a
	push af
	jr z,no7
	dec a
	ld b,-2
oct:	inc b
	inc b
	sub 12
	jr nc,oct
	add a,12
	push hl
	ld l,a
	ld h,0
	ld de,pitch
	add hl,de
	ld e,(hl)
	pop hl
	cp 7
	jr c,oc1
	inc b			; (the pitch's ninth bit)
oc1:	ld a,c
	or 10h
	call wrtopl
	ld a,(iy+R20)
	and 20h
	or 10h
	or b
	call set20
	bit 1,(iy+HOW)
	jr nz,no7
	set 0,(iy+HOW)
no7:	call length
	ld (iy+PTR),l
	ld (iy+PTR+1),h
	ld (iy+COUNT),e
	ld (iy+COUNT+1),d
	ld hl,0
	pop af
	jr z,ga9
	ld a,(iy+LEN)
	or a
	jr z,ga9
	ld b,a			; length * LEN / 8
ga1:	add hl,de
	djnz ga1
	ld b,3
ga2:	srl h
	rr l
	djnz ga2
	ld a,h			; (a frame at least)
	or l
	jr nz,ga9
	inc l
ga9:	ld (iy+GATE),l
	ld (iy+GATE+1),h
	or 1
	ret

; An octave from C, as in Yamaha's table for the chip (from G# on less 256)
pitch:	db 171,181,192,204,216,229,242,1,16,32,49,67

	include "musbasic.asm"
	include "voices.asm"
	ds 8000h-$,0FFh
