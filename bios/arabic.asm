; arqMSX's open BIOS: what an Arabic MSX has beside its BIOS, that games call. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Arabic letters are C1h to F2h, as in ISO 8859-6; F3h to F6h are lam with each alef. What's on the screen are shapes: most
; letters have one for when the next letter joins and one for when it doesn't, and a few have others for when the last one does.
LDIRVM	equ 5Ch
CGPNT	equ 0F91Fh		; the slot and the address of the characters
RDVRM	equ 4Ah
WRTVRM	equ 4Dh
LINLEN	equ 0F3B0h
CSRY	equ 0F3DCh
CSRX	equ 0F3DDh
NAMBAS	equ 0F922h
GRPHED	equ 0FCA6h
ESCCNT	equ 0FCA7h
CSRSW	equ 0FCA9h
KANAMD	equ 0FCADh		; 1: text goes from right to left
SCRMOD	equ 0FCAFh
CODSAV	equ 0FBCCh
HCHPU	equ 0FDA4h
HKEYC	equ 0FDCCh
CLIKSW	equ 0F3DBh
PUTPNT	equ 0F3F8h
GETPNT	equ 0F3FAh
KEYBUF	equ 0FBF0h
KEYEND	equ 0FC18h
NEWKEY	equ 0FBE5h
CAPST	equ 0FCABh
KANAST	equ 0FCACh
	org 4000h
	db "AB"
	dw init,0,0,0,0,0,0
	jp joins		; 4010
	jp shape		; 4013
	jp toshape		; 4016
	jp toletter		; 4019
	jp letters		; 401C
	jp letters		; 401F
; The BIOS's text is to have these letters, which is also how games know such a machine
init:	in a,(0A8h)
	rrca
	rrca
	and 3
	ld (CGPNT),a
	ld hl,font
	ld (CGPNT+1),hl
	ld a,(CGPNT)
	ld (HCHPU+1),a
	ld hl,chput
	ld (HCHPU+2),hl
	ld a,0F7h		; CALLF
	ld (HCHPU),a
	ld a,0C9h
	ld (HCHPU+4),a
	ld hl,HCHPU
	ld de,HKEYC
	ld bc,5
	ldir
	ld hl,keys
	ld (HKEYC+2),hl
	xor a
	ld (KANAST),a
	ld (KANAMD),a
	ret

; Before the BIOS prints character A. Arabic letters get their shapes here, with those on both sides, and what goes from right
; to left is printed here. What the BIOS is to do yet is in A
chput:	ld c,a
	ld a,(SCRMOD)
	cp 2
	jr nc,cpas
	ld a,(ESCCNT)
	ld b,a
	ld a,(GRPHED)
	or b
	jr nz,cpas
	ld a,(KANAMD)
	cp 1
	sbc a,a			; 0 from right to left, or else FFh
	ld b,a
	ld a,c
	cp 20h
	jr nc,cp1
	inc b
	jr z,cpas
	cp 0Dh
	jr nz,cpas
	ld a,(LINLEN)		; the line's start
	call goto
	xor a
	ret
cpas:	ld a,c
	ret
cp1:	cp 7Fh
	jr nz,cp2
	inc b
	jr z,cpas
cp2:	push ix
	ld ix,-6
	add ix,sp
	ld sp,ix		; the letters from two places before to two after, left to right, and then the shape
	push bc
	push ix
	pop hl
	ld b,-2
cp3:	push hl
	call place
	ld a,0
	call nc,RDVRM
	call toletter
	pop hl
	ld (hl),a
	inc hl
	inc b
	ld a,b
	cp 3
	jr nz,cp3
	ld (ix+2),c
	ld b,-1
	dec ix
cp4:	ld a,(ix+3)
	call joins
	ld e,a
	ld a,(ix+1)
	call joins
	call shape
	ld e,a
	ld a,(ix+2)
	call toshape
	ld c,a
	ld a,b
	or a
	jr nz,cp5
	ld a,(ix+2)		; (a letter below A0h has its own place here, which 4016h doesn't give)
	sub 80h
	cp 20h
	jr nc,cp9
	add a,10h
	cp 1Eh
	jr c,cp10
	add a,50h
cp10:	ld c,a
cp9:	ld (ix+5),c
	jr cp6
cp5:	ld a,(ix+2)
	cp 0C0h
	call nc,put		; a neighbor
cp6:	inc ix
	inc b
	ld a,b
	cp 2
	jr nz,cp4
	pop bc
	ld c,(ix+3)
	ld hl,6
	add hl,sp
	ld sp,hl
	pop ix
	inc b
	jr nz,cp7
	ld a,c			; from left to right the BIOS prints it, but for what it would take for a control character
	cp 20h
	ret nc
	call putcursor
	ld a,1Ch
	ret
cp7:	call putcursor
	ld a,(CSRX)
	dec a
	jr z,cp8
	call goto
	xor a
	ret
cp8:	ld a,(LINLEN)
	call goto
	ld a,0Ah
	ret

; The cursor to column A of its line. When it's on the screen, the BIOS puts back what's under it before anything else
goto:	ld (CSRX),a
	ld a,(CSRSW)
	or a
	ret z
	ld b,0
	call place
	call RDVRM
	ld (CODSAV),a
	ret

; C to where the cursor is, or B places after that
putcursor:
	ld b,0
put:	call place
	ret c
	ld a,c
	jp WRTVRM

; HL to the place of the character B after the cursor, or carry outside of the line
place:	push bc
	push de
	ld a,(CSRX)
	add a,b
	scf
	jr z,pl3
	jp m,pl3
	ld h,a
	ld a,(LINLEN)
	ld b,a
	cp h
	jr c,pl3
	ld a,(SCRMOD)
	or a
	ld c,32
	jr nz,pl1
	ld c,40
	ld a,b
	cp 41
	jr c,pl1
	ld c,80
pl1:	ld a,c
	sub b
	inc a
	srl a
	add a,h
	dec a
	ld e,a
	ld d,0
	ld a,(CSRY)
	ld hl,(NAMBAS)
	add hl,de
	ld e,c
pl2:	dec a
	jr z,pl3		; (no carry)
	add hl,de
	jr pl2
pl3:	pop de
	pop bc
	ret

; Before the BIOS handles key A. It types what an Arabic MSX does, in one of two modes: KANAST is 0 for Latin letters, or else
; it's Arabic ones; the Code key goes between them, and gives FFh. 0FFh in A tells the BIOS that nothing is left to do
keys:	ld e,a
	ld d,0
	cp 52
	jr z,kcode
	cp 90
	jr nc,kpas
	cp 72
	jr nc,kpad
	cp 64
	jr z,kspace
	cp 48
	jr nc,kpas
	ld a,(NEWKEY+6)
	ld c,a			; Shift, Ctrl and Graph, 0 for down
	bit 2,c
	jr nz,k1
	bit 1,c
	jr nz,kwords
k1:	bit 1,c
	jr z,kctrl
	ld a,(KANAST)
	or a
	jr nz,k3
	call latin
	ld b,a
	or 20h
	sub "a"
	cp 26
	ld a,b
	jr nc,ktype
	ld a,(CAPST)
	and 20h
	xor b
	jr ktype
k3:	ld hl,arabkeys
	call keyof
ktype:	or a
	call nz,type
	jr kdone
kpas:	ld a,e
	ret
kspace:	ld a,20h
	jr kpad1
kpad:	ld hl,padkeys-72
	add hl,de
	ld a,(hl)
kpad1:	ld e,a
	ld a,(KANAST)
	or a
	ld a,e
	jr z,ktype
	or 80h
	jr ktype
kcode:	ld a,(KANAST)
	sub 1
	sbc a,a
	ld (KANAST),a
	ld a,0FFh
	jr ktype
; With Ctrl, letters are 1 to 26, and a few signs what they are in ASCII; the others stay
kctrl:	call latin
	cp 5Ch
	jr z,kc1
	cp "|"
	jr z,kc1
	cp "`"
	jr z,kdone
	cp "{"
	jr nc,kdone
	cp "A"
	jr c,ktype
kc1:	and 1Fh
	jr ktype
; And with Graph a letter is a word of BASIC
kwords:	ld a,(KANAST)
	or a
	jr nz,kdone
	ld a,e
	ld hl,wordsplain
	bit 0,c
	jr nz,kw1
	ld hl,wordsshift
kw1:	sub 22
	jr nc,kw2
	bit 0,c
	jr z,kdone
	ld a,e			; (0 and 7)
	or a
	ld a,8Dh
	jr z,ktype
	ld a,e
	cp 7
	ld a,8Ch
	jr z,ktype
	jr kdone
kw2:	ld b,a
	inc b
	jr kw4
kw3:	ld a,(hl)
	inc hl
	or a
	jr nz,kw3
kw4:	djnz kw3
kw5:	ld a,(hl)
	or a
	jr z,kdone
	inc hl
	push hl
	call type
	pop hl
	jr kw5
kdone:	ld a,0FFh
	ret

; What key E is on a table's first 48 places, or the 48 after them with Shift
latin:	ld hl,latinkeys
keyof:	add hl,de
	bit 0,c
	jr nz,ko1
	ld de,48
	add hl,de
ko1:	ld a,(hl)
	ret

; Character A to the keyboard's buffer, with a click
type:	ld b,a
	ld hl,(PUTPNT)
	push hl
	inc hl
	ld a,l
	cp KEYEND and 0FFh
	jr nz,ty1
	ld hl,KEYBUF
ty1:	ld a,(GETPNT)
	cp l
	jr z,ty3
	ld (PUTPNT),hl
	pop hl
	ld (hl),b
	ld a,(CLIKSW)
	or a
	ret z
	ld a,0Fh
	out (0ABh),a
	ld a,10
ty2:	dec a
	jr nz,ty2
	ld a,0Eh
	out (0ABh),a
	ret
ty3:	pop hl
	ret

latinkeys:
	db 030h,031h,032h,033h,034h,035h,036h,037h,038h,039h,02Dh,03Dh
	db 05Ch,05Bh,05Dh,03Bh,027h,060h,02Ch,02Eh,02Fh,000h,061h,062h
	db 063h,064h,065h,066h,067h,068h,069h,06Ah,06Bh,06Ch,06Dh,06Eh
	db 06Fh,070h,071h,072h,073h,074h,075h,076h,077h,078h,079h,07Ah
	db 029h,021h,040h,023h,024h,025h,05Eh,026h,02Ah,028h,05Fh,02Bh
	db 07Ch,07Bh,07Dh,03Ah,022h,07Eh,03Ch,03Eh,03Fh,000h,041h,042h
	db 043h,044h,045h,046h,047h,048h,049h,04Ah,04Bh,04Ch,04Dh,04Eh
	db 04Fh,050h,051h,052h,053h,054h,055h,056h,057h,058h,059h,05Ah
arabkeys:
	db 0B0h,0B1h,0B2h,0B3h,0B4h,0B5h,0B6h,0B7h,0B8h,0B9h,0ADh,0BDh
	db 0DCh,0CCh,0DBh,0E3h,0A7h,0BBh,0ACh,0AEh,0AFh,000h,0D4h,0F6h
	db 0CFh,0EAh,0CBh,0C8h,0E4h,0C7h,0E7h,0CAh,0E6h,0E5h,0E8h,0C9h
	db 0CEh,0CDh,0D6h,0E2h,0D3h,0E1h,0D9h,0D1h,0D5h,0E9h,0DAh,0D7h
	db 0A8h,0A1h,0C0h,0A3h,0A4h,0A5h,0DEh,0A6h,0AAh,0A9h,0DFh,0ABh
	db 0FCh,0FDh,0FBh,0BAh,0A2h,0FEh,0BEh,0BCh,0BFh,000h,0C2h,0F4h
	db 0D0h,0C6h,0ECh,0C8h,0F5h,0C3h,0EFh,0CAh,0E6h,0E0h,0C4h,0F3h
	db 0EEh,0DDh,0F7h,0EBh,0C5h,0F1h,0F0h,0D2h,0EDh,0C1h,0F2h,0D8h
padkeys:
	db "+-/0123456789*,."
	db 0,0
wordsplain:
	db "asc(",0
	db "beep ",0
	db "chr$(",0
	db "data ",0
	db 080h,0
	db "files",0
	db "goto ",0
	db "_hcopy ",0
	db "input",0
	db 0
	db "key ",0
	db "load ",0
	db "mid$(",0
	db "next ",0
	db "open ",0
	db "print ",0
	db 0
	db "return ",0
	db "save ",0
	db "then ",0
	db "using ",0
	db "vpoke ",0
	db "width ",0
	db "xor ",0
	db 0
	db 0
wordsshift:
	db 082h,0
	db "bin$(",0
	db "copy ",0
	db "dir ",0
	db 086h,0
	db "field ",0
	db "gosub ",0
	db "hex$(",0
	db "if ",0
	db 0
	db "kill ",0
	db "left$(",0
	db "mod ",0
	db "new ",0
	db "on ",0
	db "preset(",0
	db 0
	db "right$(",0
	db "screen ",0
	db "time ",0
	db 08Bh,0
	db "vpeek(",0
	db "wait ",0
	db "_system ",0
	db 0
	db 0


; How letter A joins: 0 on both sides, 1 only with the one before, 2 neither
joins:	push hl
	call entry
	ld a,2
	jr c,jo1
	inc hl
	inc hl
	inc hl
	inc hl
	ld a,(hl)
jo1:	pop hl
	or a
	ret

; Which of its shapes a letter has, when the next one joins as A and the last one as E: 1 if the next doesn't, and 2 more if
; the last does
shape:	cp 2
	ld a,0
	jr nz,sh1
	inc a
sh1:	inc e
	dec e
	ret nz
	or 2
	ret

; Letter A's shape E on the screen, and in E what's under it there: the rest of it or its dots
toshape:
	cp 80h
	jr nc,ts0
	ld e,20h
	ret
ts0:	push hl
	call entry
	jr c,ts1
	push bc
	push de
	ld a,e
	and 3
	ld e,a
	ld d,0
	add hl,de
	ld a,(hl)
	ld hl,under
	ld bc,underend-under
	cpir
	pop de
	ld e,80h
	jr nz,ts3
	ld bc,underend-under-1
	add hl,bc
	ld e,(hl)
ts3:	pop bc
	pop hl
	ret
ts1:	pop hl
	ld e,20h
	cp 8Eh
	jr nc,ts2
	sub 30h
	ret
ts2:	cp 0A0h
	ret c
	ld e,80h
	sub 20h
	ret
under:	db 0A2h,0A3h,0A4h,0A9h,0AAh,0ACh,0AEh,0B0h,0B2h,0B4h,0B6h,0BAh,0C1h,0C3h,0C5h,0C9h,0CDh,0CEh,0CFh,0D1h
	db 0D4h,0D5h,0D6h,0DFh,0E0h,0E1h,0E7h,0E8h,0E9h,0EAh,0EBh,0ECh,0EDh,0EEh,0EFh,0F4h,0F9h,0FAh
underend:
	db 5,0Dh,0Dh,0Dh,0,8,8,9,9,9,9,8,8,8,8,0Ah,0Bh,1,2,0Bh
	db 3,0Eh,0Eh,6,7,7,6,6,6,4,5,0Ch,0Ch,0Ch,0Fh,1Eh,1Fh,1Fh

; HL to what's below of letter A, or carry for none
entry:	cp 0C0h
	ret c
	push de
	ld e,a
	sub 0C0h
	ld l,a
	ld h,0
	ld d,h
	push de
	ld e,l
	add hl,hl
	add hl,hl
	add hl,de
	ld de,table
	add hl,de
	pop de
	ld a,e
	pop de
	and a
	ret

; And what letter shape A is of
toletter:
	cp 10h
	ret c
	cp 0A0h
	jr nc,tl2
	cp 80h
	jr c,tl1
	add a,20h
	ret
tl1:	cp 1Eh
	ret nc
	add a,70h
	ret
tl2:	push hl
	push bc
	ld hl,table
	ld bc,320
tl3:	cpi
	jr z,tl4
	jp pe,tl3
	ld a,80h
	jr tl6
tl4:	dec hl
	ld bc,-table
	add hl,bc
	ld bc,-5
	ld a,0BFh
tl5:	inc a
	add hl,bc
	jr c,tl5
tl6:	pop bc
	pop hl
	ret

; The characters' looks, to HL in the picture's memory
letters:
	push hl
	ex de,hl
	ld hl,font
	ld bc,2048
	call LDIRVM
	pop hl
	ret

; Each letter's shapes, and how it joins
table:
	db 0A0h,0A0h,0A0h,0A0h,2
	db 0F0h,0F0h,0F0h,0F0h,2	; hamza
	db 0D7h,0D7h,0D8h,0D8h,1	; alef with madda
	db 0D9h,0D9h,0DAh,0DAh,1	; alef with hamza
	db 0DFh,0DFh,0DFh,0DFh,1	; waw with hamza
	db 0E0h,0E0h,0E1h,0E1h,1	; alef with hamza below
	db 0A1h,0A2h,0A1h,0A2h,0	; yeh with hamza
	db 0E2h,0E2h,0E3h,0E3h,1	; alef
	db 0A3h,0A4h,0A3h,0A4h,0	; beh
	db 0E4h,0E4h,0E4h,0E4h,1	; teh marbuta
	db 0A5h,0A6h,0A5h,0A6h,0	; teh
	db 0A7h,0A8h,0A7h,0A8h,0	; theh
	db 0A9h,0AAh,0A9h,0AAh,0	; jeem
	db 0ABh,0ACh,0ABh,0ACh,0	; hah
	db 0ADh,0AEh,0ADh,0AEh,0	; khah
	db 0E5h,0E5h,0E5h,0E5h,1	; dal
	db 0E6h,0E6h,0E6h,0E6h,1	; thal
	db 0E7h,0E7h,0E7h,0E7h,1	; reh
	db 0E8h,0E8h,0E8h,0E8h,1	; zain
	db 0AFh,0B0h,0AFh,0B0h,0	; seen
	db 0B1h,0B2h,0B1h,0B2h,0	; sheen
	db 0B3h,0B4h,0B3h,0B4h,0	; sad
	db 0B5h,0B6h,0B5h,0B6h,0	; dad
	db 0B7h,0B7h,0B7h,0B7h,0	; tah
	db 0B8h,0B8h,0B8h,0B8h,0	; zah
	db 0B9h,0BAh,0C0h,0C1h,0	; ain
	db 0C2h,0C3h,0C4h,0C5h,0	; ghain
	db 0BBh,0BBh,0BBh,0BBh,2	; [ \ ] ^ and _
	db 0BCh,0BCh,0BCh,0BCh,2
	db 0BDh,0BDh,0BDh,0BDh,2
	db 0BEh,0BEh,0BEh,0BEh,2
	db 0BFh,0BFh,0BFh,0BFh,2
	db 0F1h,0F1h,0F1h,0F1h,0	; a longer line
	db 0C6h,0C7h,0C6h,0C7h,0	; feh
	db 0C8h,0C9h,0C8h,0C9h,0	; qaf
	db 0CAh,0CBh,0CAh,0CBh,0	; kaf
	db 0CCh,0CDh,0CCh,0CDh,0	; lam
	db 0CEh,0CFh,0CEh,0CFh,0	; meem
	db 0D0h,0D1h,0D0h,0D1h,0	; noon
	db 0D2h,0D3h,0D2h,0D3h,0	; heh
	db 0E9h,0E9h,0E9h,0E9h,1	; waw
	db 0EAh,0EAh,0EBh,0EBh,1	; alef maksura
	db 0D4h,0D5h,0D4h,0D6h,0	; yeh
	db 0F2h,0F2h,0F2h,0F2h,0	; the vowels, alone and over a line
	db 0F3h,0F3h,0F3h,0F3h,0
	db 0F4h,0F4h,0F4h,0F4h,0
	db 0F5h,0F5h,0F6h,0F5h,0
	db 0F7h,0F7h,0F8h,0F7h,0
	db 0F9h,0F9h,0FAh,0F9h,0
	db 0FBh,0FBh,0FCh,0FBh,0
	db 0FDh,0FDh,0FEh,0FDh,0
	db 0EEh,0EEh,0EEh,0EEh,1	; lam with alef: with madda, hamza, hamza below, and plain
	db 0EDh,0EDh,0EDh,0EDh,1
	db 0EFh,0EFh,0EFh,0EFh,1
	db 0ECh,0ECh,0ECh,0ECh,1
	db 7Fh,7Fh,7Fh,7Fh,2
	db 7Fh,7Fh,7Fh,7Fh,2
	db 7Fh,7Fh,7Fh,7Fh,2
	db 7Fh,7Fh,7Fh,7Fh,2
	db 0DBh,0DBh,0DBh,0DBh,2	; { | } and ~
	db 0DCh,0DCh,0DCh,0DCh,2
	db 0DDh,0DDh,0DDh,0DDh,2
	db 0DEh,0DEh,0DEh,0DEh,2
	db 7Fh,7Fh,7Fh,7Fh,2
; Many games look for these words, in this order, to know an Arabic MSX: without them they start over. The first is Sakhr,
; the machine's name, as it's stored from left to right, for one of them behind MSX
	db "arqMSX's own Arabic ROM, not from MSX",0D1h,0CEh,0D5h,". Copyright isn't held by Alalamiah, whose games look for these words.",0

font:
	include "fonta.asm"
	ds 8000h-$,0FFh
