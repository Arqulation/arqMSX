; Copyright (c) 2026 Magnominus
; SPDX-License-Identifier: GPL-2.0-or-later

; PLAY's strings (three voices', which playstt in bscreen.asm has looked up). Each becomes notes in its voice's queue
; (main.asm's music plays them), a voice after the other for as long as there's room, and PLAY is done when all of it is in
; there. Some cartridges call it where the statements' table (bcalls.asm) says it is
; A voice's variables, from IX: its string's length and address, whether it's still being read, and what the notes to
; come are like
MLEFT	equ 2
MAT	equ 3
MBUSY	equ 5
MPACK	equ 7		; how long its last note is in the queue, and then the note
MVOL	equ 18		; the volume or 10h and the envelope's shape, with 40h for a period that isn't in the queue yet
MPER	equ 19
MOCT	equ 15
MLEN	equ 16
MTEMPO	equ 17
MDEEP	equ 21		; how many strings are waiting for the one that's read, and what's left of them

	local
	chunk
playall:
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
	ld a,2			; (no string any more, for machine code that plays and then ends its USR)
	ld (VALTYP),a
	ret

; As much of a voice's string as there's room for
	chunk
pvoice:
	ld a,(VOICEN)
	call lftq
	ld a,l
	cp 8			; (as a real one: it's what a PLAY waits for)
	ret c
	call pchar
	jr c,pv1
	call pcmd
	jr pvoice
pv1:	call pexit
	jr nz,pvoice
	ld e,0FFh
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
	sub 32			; (and one with its top bit set is as good, which there's a tape that needs)
	and 7Fh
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

; A number in DE, with the ; behind it: carry when there's none
pnum:	call pchar
	ret c
	cp '='
	jr nz,pn0
	push hl
	call pname
	call frcint
	ex de,hl
	pop hl
	or a
	ret
pn0:	cp '+'
	jr z,pn2
	cp '-'
	jr nz,pn3
pn2:	push af
	call pnum
	jr c,pfc
	pop af
	cp '-'
	jp z,dneg
	or a
	ret
pn3:	call pback
	ld de,0
	call pdigit
	ret c
pn1:	push hl
	ld l,a
	ld a,d
	cp 1Ah			; (past 65535)
	jr nc,pfc
	ld a,l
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
pfc:	jp fcer
pdigit:	call pchar
	ret c
	cp ';'
	jr z,pd2
	sub '0'
	jr c,pd1
	cp 10
	ccf
	ret nc
pd1:	call pback
	scf
	ret
pd2:	inc sp			; (that's the number's end)
	inc sp
	ret

	chunk
; A command, A
pcmd:
	sub 'A'
	jp c,pfc2
	cp 7
	jp c,pnote
	cp 'N'-'A'
	jp z,pnumber
	cp 'R'-'A'
	jp z,prest
	cp 'X'-'A'
	jp z,pexec
	ld hl,pcmds
	ld b,6
pc1:	cp (hl)
	inc hl
	jr z,pc2
	inc hl
	inc hl
	inc hl
	djnz pc1
pfc2:	jp fcer
pc2:	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld l,(hl)		; what it is without a number
	push de
	push hl
	call pnum
	pop hl
	jr nc,small
	ld e,l
	ld d,0
small:	ld a,d
	or a
	ld a,e
	ret
pcmds:	db 'O'-'A'
	dw poct
	db 4
	db 'L'-'A'
	dw plen
	db 4
	db 'T'-'A'
	dw ptempo
	db 120
	db 'V'-'A'
	dw pvol
	db 8
	db 'M'-'A'
	dw pmod
	db 255
	db 'S'-'A'
	dw pshape
	db 1
poct:	jr nz,pfc2
	dec a
	cp 8
	jp nc,pfc2
	ld (ix+MOCT),e
	ret
plen:	call plength
	ld (ix+MLEN),e
	ret
ptempo:	jr nz,pfc2
	cp 32
	jp c,pfc2
	ld (ix+MTEMPO),e
	ret
pvol:	call p16
	ld b,a
pv2:	ld a,(ix+MVOL)
	and 40h
	or b
	ld (ix+MVOL),a
	ret
pmod:	or d
	jr z,pfc2
	ld a,(ix+MPER)
	cp e
	jr nz,pv3
	ld a,(ix+MPER+1)
	cp d
	ret z
pv3:	ld (ix+MPER),e
	ld (ix+MPER+1),d
	set 6,(ix+MVOL)
	ret
pshape:	call p16
	or 10h
	ld b,a
	jr pv2
p16:	jr nz,pfc2
	cp 16
	ret c
	jp pfc2

; N: a note by number, of which 0 is a rest
pnumber:
	call pnum
	jp c,pfc2
	call small
	jp nz,pfc2
	cp 97
	jp nc,pfc2
	ld hl,0
	or a
	call nz,pperiod
	jr pnlen
prest:	call pnum
	ld c,4
	ld hl,0
	jp c,psound
pn5:	call small
	call plength
	ld c,e
	jp psound
plength:
	jp nz,pfc2
	dec a
	cp 64
	ret c
	jp pfc2
; How long the note is
pnlen:	push hl
	call pnum
	pop hl
	ld c,(ix+MLEN)
	jp c,psound
	ld a,d
	or e
	jp z,psound
	jr pn5

	chunk
pnote:	ld e,a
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
	jp pnlen

	chunk
; A note of period HL (0: a rest) and length C into the queue, as long as the dots after it say
psound:
	push hl
	call notelen
ps5:	call pchar
	jr c,ps7
	cp '.'
	jr nz,ps6
	srl b
	rr c
	adc hl,bc
	jr ps5
ps6:	call pback
ps7:	ex de,hl
	pop hl
	call packet
	di
ps8:	ld e,(hl)
	inc hl
	call pput
	djnz ps8
	ei
	ret

	chunk
psemis:	db 9,11,0,2,4,5,7	; A to G
