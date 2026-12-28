; arqMSX's open BIOS: a line of BASIC as it's stored. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; It's in the third part

	local
; --- From text to what's stored: HL's in KBUF, and BC how long it is there with the 0
xcrunch: ld de,KBUF
	xor a
	ld (DORES),a
	ld (DONUM),a
cr1:	ld a,(hl)
	or a
	jp z,crend
	cp '"'
	jp z,crstring
	cp ' '
	jr nz,cr0
	inc hl			; (what a name is may go on behind it)
	call crto
	jr cr1
cr0:	cp '?'
	jr nz,cr2
	ld a,91h
	jr cr9
cr2:	call isdigit
	jp c,crnum
	cp '.'
	jp z,crnum
	cp '&'
	jp z,crbase
	cp 27h
	jr nz,cr3
	ld a,':'
	call crto
	ld a,TREM
	call crto
	ld a,0E6h
	inc hl
	jp crrest
cr3:	cp '_'
	jp z,crunder
	call upper
	cp 'A'
	jr c,cr4
	cp 'Z'+1
	jp c,crword
cr4:	push hl			; a sign that has a number of its own?
	ld hl,crsigns
	ld bc,900h+0EEh
cr5:	cp (hl)
	jr z,cr6
	inc hl
	inc c
	djnz cr5
	jr cr7
cr6:	ld a,c
	cp 0F6h
	jr nz,cr7
	ld a,0FCh
cr7:	pop hl
; A sign or a letter: no name goes on after it. A line's number still can after a comma, a minus or an equals
cr8:	cp ','
	jr z,crput
	cp 0F2h
	jr z,crput
	cp TEQ
	jr z,crput
cr9:	push af
	xor a
	ld (DONUM),a
	pop af
crput:	inc hl
	push af
	xor a
	ld (DORES),a
	pop af
	call crto
	jp cr1
; A to the crunched line, if there's still room
crto:	ld (de),a
	inc de
	push hl
	ld hl,KBUFEND-4
	rst 20h
	pop hl
	ret nc
	jp lberr
crstring:
	call crto
	inc hl
	ld a,(hl)
	or a
	jp z,cr1
	cp '"'
	jr nz,crstring
	jr crput
crend:	ld (de),a		; three zeros: what follows a line isn't one
	inc de
	push de
	ld (de),a
	inc de
	ld (de),a
	pop hl
	ld bc,KBUF
	or a
	sbc hl,bc
	ld b,h
	ld c,l
	ret
crsigns: db ">=<+-*/^",5Ch
; _ and CALL: the name that follows stays as it is
crname:	call crto
	inc hl
cn3:	ld a,(hl)
	call isname
	jr nc,cn4
	call upper
	call crto
	inc hl
	jr cn3
cn4:	xor a
	ld (DORES),a
	ld (DONUM),a
	jp cr1
; A number: a line's, one of a name's digits, or any other
crnum:	ld a,(DORES)
	or a
	ld a,(hl)
	jr z,cm1
	inc hl
	call crto
	jp cr1
cm1:	cp '.'
	jr z,cm2
	ld a,(DONUM)
	or a
	jr z,cm2
	push de
	call linget
	ex (sp),hl
	ex de,hl
	ld b,h
	ld c,l
	pop hl
	jr cmline
cm2:	push de
	call fin
	pop de
cm8:	dec hl			; (the spaces behind it stay)
	ld a,(hl)
	cp ' '
	jr z,cm8
	inc hl
	push hl
	ld hl,DAC
	ld a,(VALTYP)
	cp 2
	jr z,cm4
	ld b,a
	cp 4
	ld a,1Dh
	jr z,cm3
	ld a,1Fh
cm3:	call crto
cm3b:	ld a,(hl)
	inc hl
	call crto
	djnz cm3b
	pop hl
	jp cr1
cm4:	inc hl
	inc hl
	ld c,(hl)
	inc hl
	ld b,(hl)
	pop hl
	ld a,b
	or a
	jr nz,cm6
	ld a,c
	cp 10
	jr nc,cm5
	add a,11h
	call crto
	jp cr1
cm5:	ld a,0Fh
	call crto
	ld a,c
	call crto
	jp cr1
cm6:	ld a,1Ch
cm7:	call crto
	ld a,c
	call crto
	ld a,b
	call crto
	jp cr1
cmline:	ld a,0Eh
	jr cm7

; &H and &O become numbers, and &B stays
crbase:	inc hl
	ld a,(hl)
	call upper
	cp 'H'
	ld c,0Ch
	jr z,cb1
	cp 'O'
	ld c,0Bh
	jr z,cb1
	push af
	ld a,'&'
	call crto
	pop af
	call crto
	inc hl
	ld a,1
	ld (DORES),a
	jp cr1
cb1:	push de
	push bc
	call based
	pop bc
	ex (sp),hl
	ex de,hl
	ex (sp),hl
	ld a,c
	pop bc
	call crto
	ld a,c
	call crto
	ld a,b
	call crto
	jp cr1
; A letter: a word of BASIC's, or a name's
crword:	push hl
	push de
	call xlookup2
	jr c,cw1
	pop de
	pop hl
	ld a,(hl)
	call upper
	inc hl
	call crto
	ld a,1
	ld (DORES),a
	dec a			; (and no line's number comes behind it)
	ld (DONUM),a
	jp cr1
cw1:	pop de			; HL is behind it, and A its number
	pop bc
	ld c,a
	xor a
	ld (DORES),a
	ld (DONUM),a
	ld a,c
	bit 7,a
	jr nz,cw2
	ld a,0FFh
	call crto
	ld a,c
	or 80h
	call crto
	jp cr1
cw2:	cp TELSE
	jr nz,cw3
	ld a,':'
	call crto
cw3:	ld a,c
	cp TREM
	jr z,crrest
	cp TDATA
	jr z,crdata
	cp 0CAh
	jp nz,cw4
	call crto
	jr callname
crunder: call crto
	inc hl
; CALL's and _'s name: all up to ( or : is of it, and no word of BASIC's
callname:
	ld a,(hl)
	or a
	jr z,cw6
	cp ':'
	jr z,cw6
	cp '('
	jr z,cw6
	inc hl
	call upper
	cp ' '
	jr z,cw5
	cp '0'			; (signs like , and $ aren't kept)
	jr c,callname
cw5:	call crto
	jr callname
cw6:	jp cn4
cw4:	push hl
	ld hl,lineafter
	ld b,lineaftern
cw7:	cp (hl)
	inc hl
	jr z,cw8
	djnz cw7
	jr cw9
cw8:	ld a,1
	ld (DONUM),a
cw9:	pop hl
	ld a,c
	call crto
	jp cr1
; The rest of the line as it is
crrest:	call crto
	ld a,(hl)
	or a
	jp z,cr1
	inc hl
	jr crrest
crdata:	call crto
	push hl
	call todata
	pop bc
	push hl
	or a
	sbc hl,bc
	ld a,h
	or l
	ld h,b
	ld l,c
	ld b,a
	jr z,cd9
cd8:	ld a,(hl)
	inc hl
	call crto
	djnz cd8
cd9:	pop hl
	jp cr1
; Words that a line's number can follow
lineafter:
	db 89h,8Dh,0DAh,0A1h,8Ch,0A7h,8Eh,8Ah,93h,9Eh,0A8h,0AAh,0A9h,0E1h
lineaftern equ 14
