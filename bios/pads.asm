; Copyright (c) 2026 Magnominus
; SPDX-License-Identifier: GPL-2.0-or-later

; A touch pad: 0 whether it's touched, 1 and 2 where it was, and 3 its button, with 4 more for port 2. On a joystick up is the same
; line as touching, left as where, and right as the button, and at least one drawing program is used with one like that. What the
; ports' outputs are left as is what a real one leaves, for the button is only there while pin 8 is low
gtpad:
	cp 8
	jr c,gtp1
	if MSX2
	jp pads2
	else
	xor a
	ret
	endif
gtp1:	push bc
	ld c,a
	and 3
	jr z,gtp5
	cp 2
	ld a,(PADX)
	jr c,gtp9
	ld a,(PADY)
	jr z,gtp9
	ld b,0BFh
	ld a,c
	and 4
	jr z,gtp2
	ld a,40h
gtp2:	call gtpset
	and 8
gtp7:	ld a,0
	jr nz,gtp9
	dec a
gtp9:	pop bc
	ret
gtp5:	ld b,0A0h
	ld a,c
	or a
	ld a,0Dh
	jr z,gtp3
	ld b,90h
	ld a,47h
gtp3:	push af
	push bc
	call gtpset
	pop bc
	ld c,a
	pop af
	push bc
	ld bc,320		; (as long as a real one takes to find out)
gtp6:	dec bc
	inc b
	djnz gtp8
	inc c
	dec c
	jr z,gtp4
gtp8:	jr gtp6
gtp4:	pop bc
	cp 0Dh
	set 4,a
	jr z,gtpa
	xor 30h
gtpa:	call gtpset
	bit 0,c
	jr nz,gtp7
	ld a,c			; its bits are all what left is
	rrca
	rrca
	rrca
	sbc a,a
	ld (PADX),a
	ld (PADY),a
	xor a
	jr gtp7
; The outputs: B's bits stay, A's are set. A is what comes in
gtpset:
	push de
	ld e,a
	di
	ld a,15
	out (PSGADR),a
	in a,(PSGRD)
	and b
	or e
	out (PSGWR),a
	ld a,14
	out (PSGADR),a
	in a,(PSGRD)
	ei
	pop de
	ret
