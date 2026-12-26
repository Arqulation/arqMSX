; Copyright (c) 2026 Magnominus
; SPDX-License-Identifier: GPL-2.0-or-later

; Where BASIC's statements are, by token from 81h. Some cartridges take PLAY's address from here. It's the only one yet
	ds 392Eh-$,0FFh
	rept 40h
	dw nobasic
	endm
	dw play			; 0C1h
	rept 17h
	dw nobasic
	endm
nobasic:
	ret

; PLAY: HL points at up to three strings in quotes, a voice's each, and at what follows them after. Each string becomes
; notes in its voice's queue (main.asm's music plays them), a voice after the other for as long as there's room, and
; PLAY is done when all of it is in there

; A voice's variables, from IX: its string's length and address, whether it's still being read, and what the notes to
; come are like
MLEFT	equ 2
MAT	equ 3
MBUSY	equ 5
MAMP	equ 12
MPER	equ 13
MOCT	equ 15
MLEN	equ 16
MTEMPO	equ 17
MSHAPE	equ 19

play:
	ei
	push ix
	ld ix,VCBA
	ld b,3
pl1:	ld (ix+MLEFT),0
	ld (ix+MBUSY),1
	call pspace
	cp 34
	jr nz,pl4
	inc hl
	ld (ix+MAT),l
	ld (ix+MAT+1),h
pl2:	ld a,(hl)
	or a
	jr z,pl4
	inc hl
	cp 34
	jr z,pl3
	inc (ix+MLEFT)
	jr pl2
pl3:	call pspace
pl4:	cp ','
	jr nz,pl5
	inc hl
pl5:	ld de,37
	add ix,de
	djnz pl1
	push hl
	ld b,0			; whether it's been told to start
pl6:	ld ix,VCBA
	ld c,0
pl7:	ld a,c
	ld (VOICEN),a
	push bc
	ld a,(ix+MBUSY)
	or a
	call nz,pvoice
	pop bc
	ld de,37
	add ix,de
	inc c
	ld a,c
	cp 3
	jr c,pl7
	ld a,b
	or a
	jr nz,pl8
	inc b
	ld hl,PLYCNT
	inc (hl)
pl8:	push bc
	di
	call strtms
	ei
	call breakx
	pop bc
	jr c,plbrk
	ld a,(VCBA+MBUSY)
	ld hl,VCBA+37+MBUSY
	or (hl)
	ld hl,VCBA+74+MBUSY
	or (hl)
	jr z,plend
	halt
	jr pl6
plbrk:	call gicini		; Ctrl and Stop
plend:	pop hl
	pop ix
	ret

pspace:	ld a,(hl)
	cp ' '
	ret nz
	inc hl
	jr pspace

; As much of a voice's string as there's room for
pvoice:
	ld a,(VOICEN)
	call lftq
	ld a,l
	cp 16
	ret c
	call pchar
	jr c,pv1
	call pcmd
	jr pvoice
pv1:	ld e,0FFh
	call pput
	ld (ix+MBUSY),0
	ret

pput:	ld a,(VOICEN)
	push hl
	call putq
	pop hl
	ret

; The string's next character, a capital: carry when it's at its end
pchar:	ld a,(ix+MLEFT)
	sub 1
	ret c
	ld (ix+MLEFT),a
	push hl
	ld l,(ix+MAT)
	ld h,(ix+MAT+1)
	ld a,(hl)
	inc hl
	ld (ix+MAT),l
	ld (ix+MAT+1),h
	pop hl
	cp ' '
	jr z,pchar
	cp 'a'
	ccf
	ret nc
	cp 'z'+1
	ret nc
	sub 32
	or a
	ret
; And back to it
pback:	push hl
	ld l,(ix+MAT)
	ld h,(ix+MAT+1)
	dec hl
	ld (ix+MAT),l
	ld (ix+MAT+1),h
	pop hl
	inc (ix+MLEFT)
	ret

; A number in DE: carry when there's none
pnum:	ld de,0
	call pdigit
	ret c
pn1:	push hl
	ld h,d
	ld l,e
	add hl,hl
	add hl,hl
	add hl,de
	add hl,hl
	ld e,a
	ld d,0
	add hl,de
	ex de,hl
	pop hl
	call pdigit
	jr nc,pn1
	or a
	ret
pdigit:	call pchar
	ret c
	sub '0'
	jr c,pd1
	cp 10
	ccf
	ret nc
pd1:	call pback
	scf
	ret

; A command, A. What isn't one is passed over
pcmd:
	cp 'A'
	ret c
	cp 'H'
	jp c,pnote
	cp 'N'
	jp z,pnumber
	cp 'R'
	jp z,prest
	ld hl,pcmds
	ld b,6
pc1:	cp (hl)
	inc hl
	jr z,pc2
	inc hl
	inc hl
	djnz pc1
	ret
pc2:	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	push hl
	call pnum
	ret nc
	pop hl			; (without its number it does nothing)
	ret
pcmds:	db 'O'
	dw poct
	db 'L'
	dw plen
	db 'T'
	dw ptempo
	db 'V'
	dw pvol
	db 'M'
	dw pmod
	db 'S'
	dw pshape
poct:	ld a,e
	dec a
	cp 8
	ret nc
	ld (ix+MOCT),e
	ret
plen:	ld a,e
	dec a
	cp 64
	ret nc
	ld (ix+MLEN),e
	ret
ptempo:	ld a,e
	cp 32
	ret c
	ld (ix+MTEMPO),e
	ret
pvol:	ld a,e
	and 15
	ld (ix+MAMP),a
	ret
pmod:	ld (ix+MPER),e
	ld (ix+MPER+1),d
	ret
pshape:	ld a,e
	and 15
	ld (ix+MSHAPE),a
	ld (ix+MAMP),10h
	ret

; N: a note by number, of which 0 is a rest
pnumber:
	call pnum
	ret c
	ld a,e
	cp 97
	ret nc
	or a
	jr z,pr1
	call pperiod
	ld c,(ix+MLEN)
	jr psound
prest:	call pnum
	ld a,4
	jr c,pr2
	ld a,e
	dec a
	cp 64
	ld a,4
	jr nc,pr2
	ld a,e
	jr pr2
pr1:	ld a,(ix+MLEN)
pr2:	ld c,a
	ld hl,0
	jr psound

pnote:	sub 'A'
	ld e,a
	ld d,0
	ld hl,psemis
	add hl,de
	ld b,(hl)
	call pchar
	jr c,po3
	cp '+'
	jr z,po1
	cp '#'
	jr z,po1
	cp '-'
	jr z,po2
	call pback
	jr po3
po1:	inc b
	jr po3
po2:	dec b
po3:	ld a,(ix+MOCT)		; twelve to an octave
	dec a
	ld e,a
	add a,a
	add a,e
	add a,a
	add a,a
	add a,b
	call pperiod
	push hl
	call pnum
	pop hl
	ld c,(ix+MLEN)
	jr c,psound
	ld a,e
	dec a
	cp 64
	jr nc,psound
	ld c,e

; A note of period HL (0: a rest) and length C into the queue, as long as the dots after it say
psound:
	push hl
	ld e,(ix+MTEMPO)
	ld d,0
	ld hl,0
	ld b,c
ps1:	add hl,de
	djnz ps1
	ex de,hl
	ld a,(ROMID)		; 60 frames a second are 14400 for a whole note at a quarter a minute, 50 are 12000
	rla
	ld bc,14400
	jr nc,ps2
	ld bc,12000
ps2:	ld hl,-1		; BC divided by DE
ps3:	inc hl
	ld a,c
	sub e
	ld c,a
	ld a,b
	sbc a,d
	ld b,a
	jr nc,ps3
	ld a,h
	or a
	jr nz,ps4
	ld a,l
	cp 5			; (the shortest there is)
	jr nc,ps4
	ld l,5
ps4:	ld b,h
	ld c,l
ps5:	call pchar
	jr c,ps7
	cp '.'
	jr nz,ps6
	srl b
	rr c
	add hl,bc
	jr ps5
ps6:	call pback
ps7:	ex de,hl
	pop hl
	di
	push de
	ld e,d
	call pput
	pop de
	call pput
	ld e,h
	call pput
	ld e,l
	call pput
	ld a,h
	or l
	jr z,ps8
	ld a,(ix+MAMP)
ps8:	ld e,a
	call pput
	bit 4,e
	jr z,ps9
	ld e,(ix+MPER)
	call pput
	ld e,(ix+MPER+1)
	call pput
	ld e,(ix+MSHAPE)
	call pput
ps9:	ei
	ret

; The tone period of note A, 0 a C of octave 1: each octave's are half the one's below it
pperiod:
	ld b,0
pp1:	cp 12
	jr c,pp2
	sub 12
	inc b
	jr pp1
pp2:	add a,a
	ld e,a
	ld d,0
	ld hl,periods
	add hl,de
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,b
	or a
	ret z
pp3:	srl h
	rr l
	djnz pp3
	ret nc
	inc hl
	ret

psemis:	db 9,11,0,2,4,5,7	; A to G
; 3579545 / 32 / the note's frequency, with A of octave 4 at 440
periods:
	dw 3420,3229,3047,2876,2715,2562,2419,2283,2155,2034,1920,1812
