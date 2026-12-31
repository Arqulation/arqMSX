; arqMSX's open BIOS: Kanji BASIC's screens. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; CALL KANJI's four modes are drawn on screen 5 or 7: letters of 8 or 6 dots by 16, kanji of twice that, and 13 lines of
; them, or 24 with the lines of two pages in turn. Where things are was seen on a real one's screen.
CHGMOD	equ 5Fh
WRTVDP	equ 47h
RDSLTC	equ 0Ch
EXTROMC equ 15Fh
KNJMOD	equ 0			; from IX, 8 bytes of this slot's in SLTWRK: bit 7: CALL KANJI has been, bit 6: the text's on the screen; the mode
KNJLED	equ 1			; the first half of a character that's still to come
KNJESC	equ 2			; where in an ESC's sequence it is
KNJROW	equ 3
KNJEXT	equ 5			; who had the extended BIOS's hook: a slot, and an address, or 0 for nobody
SLTWRK	equ 0FD09h
EXPTAB	equ 0FCC1h
CSRSWI	equ 0FCA9h
VDP8	equ 0FFE7h
VDP9	equ 0FFE8h
CGPNTS	equ 0F91Fh
CRTCNTK equ 0F3B1h
CLMLSTK equ 0F3B2h
TTYPOSK equ 0F661h
FNKSWK	equ 0FBCDh
ACPAGEK equ 0FAF6h
OLDSCRK equ 0FCB0h

; IX: this slot's work area. The rest stays
kwork:	push af
	push bc
	push hl
	in a,(0A8h)
	rrca
	rrca
	and 3
	ld c,a
	ld b,0
	ld hl,EXPTAB
	add hl,bc
	bit 7,(hl)
	ld a,0
	jr z,kw1
	ld a,l
	add a,4
	ld l,a
	ld a,(hl)
	and 0Ch
kw1:	ld b,a
	ld a,c
	add a,a
	add a,a
	add a,a
	add a,a
	or b
	add a,a
	ld c,a
	ld b,0
	ld ix,SLTWRK
	add ix,bc
	pop hl
	pop bc
	pop af
	ret
; A: this slot, as RDSLT has it
kslot:	in a,(0A8h)
	rrca
	rrca
	and 3
	ld c,a
	ld b,0
	ld hl,EXPTAB
	add hl,bc
	bit 7,(hl)
	ret z
	ld a,l
	add a,4
	ld l,a
	ld a,(hl)
	and 0Ch
	or c
	or 80h
	ret

; --- CALL KANJI, ANK, CLS and PALETTE
kanji0:	xor a
	jr kj1
kanji1:	ld a,1
	jr kj1
kanji2:	ld a,2
	jr kj1
kanji3:	ld a,3
kj1:	push af
	call cur
	jp nz,esyn
	pop af
	push hl
	call kwork
	call kmode
	pop hl
	or a
	ret
; Mode A, by IX
kmode:	or 80h
	ld c,(ix+KNJMOD)
	ld (ix+KNJMOD),a
	push bc
	call khooks
	call extend
	call kwork
	pop bc
	bit 6,c
	jp nz,kinit
	ld a,(SCRMOD)
	cp 2
	jp c,kinit
	ld hl,101h		; a program's own picture stays
	ld (CSRY),hl
	ld (ix+KNJLED),0
	ld (ix+KNJESC),0
; How many lines there are
crtlines: call istile
	ld a,12
	jr c,cl1
	ld a,3
	jr z,cl1
	ld a,13
	bit 1,(ix+KNJMOD)
	jr z,cl1
	ld a,24
cl1:	ld (CRTCNTK),a
	ret
ank:	call cur
	jp nz,esyn
	push hl
	call kwork
	bit 7,(ix+KNJMOD)
	jr z,an1
	call tank
an1:	pop hl
	or a
	ret
tank:	call untext
	ld (ix+KNJMOD),0
	ld a,24
	ld (CRTCNTK),a
	ld a,(OLDSCRK)
	jp CHGMOD
callcls: call cur
	jp nz,esyn
	push hl
	call onscr
	jr z,cc2
	bit 6,(ix+KNJMOD)
	jr z,cc1
	call kcls
	jp an1
cc1:	call clear		; (a picture's cursor stays where it is)
	jp an1
cc2:	xor a
	call 0C3h
	jp an1
palette: call cur
	jr nz,pl1
	push hl
	ld ix,141h		; the standard ones
	call EXTROMC
	ei
	jp an1
pl1:	call need
	db '('
	call byte
	cp 16
	jp nc,efc
	ld (KTNUM),a
	call pl2
	add a,a
	add a,a
	add a,a
	add a,a
	ld (KTNUM2),a
	call pl2
	ld (KTOUT),a
	call pl2
	push af
	call need
	db ')'
	call cur
	jp nz,esyn
	pop af
	push hl
	ld hl,KTNUM2
	or (hl)
	ld hl,(KTOUT)
	ex de,hl
	ld hl,KTNUM
	ld d,(hl)
	ld ix,14Dh
	call EXTROMC
	ei
	jp an1
pl2:	call need
	db ','
	call byte
	cp 8
	ret c
	jp efc

; The extended BIOS: device 11h's function 0 says which mode it is, 0 for none, and 1 sets it. The others are for who was there first
extend:	ld hl,(0FFCCh)
	ld de,kext11
	or a
	sbc hl,de
	jr nz,ex1
	call kslot
	ld hl,0FFCBh
	cp (hl)
	ret z			; (it's this one already)
ex1:	ld hl,0FFCAh
	ld a,(hl)
	cp 0F7h
	jr z,ex2
	ld (ix+KNJEXT),0
	ld (ix+KNJEXT+1),0
	ld (ix+KNJEXT+2),0
	jr ex3
ex2:	inc hl
	ld a,(hl)
	ld (ix+KNJEXT),a
	inc hl
	ld a,(hl)
	ld (ix+KNJEXT+1),a
	inc hl
	ld a,(hl)
	ld (ix+KNJEXT+2),a
ex3:	call kslot
	ld c,a
	ld hl,exttab
	call hk1
	ld hl,0FB20h		; there is one
	set 0,(hl)
	ret
exttab:	dw 0FFCAh,kext11,0
kext11:	push af
	ld a,d
	cp 11h
	jr nz,kx13
	ld a,e
	cp 2
	jr nc,kx19
	or a
	jr z,kx11
	pop af
	cp 5
	ret nc
	push af
	push bc
	push de
	push hl
	call kwork
	dec a
	cp 4
	push af
	call c,kmode
	pop af
	call nc,tank
	pop hl
	pop de
	pop bc
	pop af
	ret
kx11:	pop af
	call kwork
	ld a,(ix+KNJMOD)
	or a
	ret z
	and 3
	inc a
	ret
kx13:	call kwork
	ld a,(ix+KNJEXT+1)
	or (ix+KNJEXT+2)
	jr z,kx19
	push hl
	ld l,(ix+KNJEXT+1)
	ld h,(ix+KNJEXT+2)
	push ix
	pop iy
	ld a,(iy+KNJEXT)
	push hl
	pop ix
	ld h,a
	push hl
	pop iy
	pop hl
	pop af
	jp 1Ch
kx19:	pop af
	ret

; The hooks, all with this slot
khooks:	call kslot
	ld c,a
	ld hl,hooktab
hk1:	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld a,d
	or e
	ret z
	di
	inc de			; (a hook that's half there must not be called)
	ld a,c
	ld (de),a
	inc de
	ld a,(hl)
	inc hl
	ld (de),a
	inc de
	ld a,(hl)
	inc hl
	ld (de),a
	inc de
	ld a,0C9h
	ld (de),a
	dec de
	dec de
	dec de
	dec de
	ld a,0F7h
	ld (de),a
	ei
	jr hk1
hooktab: dw 0FDA4h,khchpu
	dw 0FDA9h,khdspc
	dw 0FDAEh,kherac
	dw 0FDB3h,khdspf
	dw 0FDB8h,kheraf
	dw 0FDBDh,khtote
	dw 0FDDBh,khpinl
	dw 0FDE5h,khinli
	dw 0FF84h,hwidt
	dw 0FFC0h,hscre
	dw 0

; IX, and NZ when text is to be drawn: a text screen that there is now means that SCREEN 0 or 1 was asked for, which is this one at
; its first width. On a program's own picture there are as many letters as fit
onscr:	call kwork
	bit 7,(ix+KNJMOD)
	ret z
	bit 6,(ix+KNJMOD)
	ret nz
	ld a,(SCRMOD)
	cp 2
	jr nc,os1
	call kinit
	call kwork
	or 1
	ret
os1:	call crtlines
	call most
	call half
	push hl
	ld hl,LINLEN
	cp (hl)
	jr z,os3
	push af
	ld a,(hl)
	call zones		; (PRINT's columns are still those of the lines before, as on a real one)
	pop af
	ld (hl),a
os3:	pop hl
	or a
	ret
; IX, and NZ on this one's own text screen, as it is: the BIOS has its keys drawn in the middle of a change of screens
istext:	call kwork
	bit 7,(ix+KNJMOD)
	ret z
	bit 6,(ix+KNJMOD)
	ret
; The same, only for this one's own text screen
ontext:	call onscr
	ret z
	bit 6,(ix+KNJMOD)
	ret
khchpu:	push af
	push bc
	push de
	push hl
	ld e,a
	push de
	call onscr
	pop de
	ld a,e
	call nz,kout
hexit:	pop hl
	pop de
	pop bc
	pop af
	ret
khdspc:
kherac:	push af
	push bc
	push de
	push hl
	call ontext
	call nz,cursor
	jr hexit
khdspf:	push af
	push bc
	push de
	push hl
	call istext
	call nz,keyline
	jr hexit
kheraf:	push af
	push bc
	push de
	push hl
	call istext
	call nz,lastline
	jr hexit
; SCREEN with a number: it's no text of ours from then on
hscre:	push af
	push ix
	push hl
	ld a,(hl)
	cp ','
	jr z,hs1
	call byte		; which one it'll be: the one that's there keeps its cursor's place
	call kwork
	ld hl,SCRMOD
	cp (hl)
	jr nz,hs2
	bit 6,(ix+KNJMOD)
	jr z,hs1
hs2:	call untext
	ld hl,101h
	ld (CSRY),hl
hs1:	pop hl
	pop ix
	pop af
	ret
; Other screens have their sprites, and no lines on two pages unless they're asked for
untext:	bit 6,(ix+KNJMOD)
	ret z
	res 6,(ix+KNJMOD)
	push bc
	push de
	push hl
	ld a,(VDP8)
	and 0FDh
	ld b,a
	ld c,8
	call WRTVDP
	ld a,(VDP9)
	and 0F3h
	ld b,a
	ld c,9
	call WRTVDP
	pop hl
	pop de
	pop bc
	ret
; Back to a text screen
khtote:	push af
	push bc
	push de
	push hl
	call ontext
	jr nz,ht1
	bit 7,(ix+KNJMOD)
	jp z,hexit
	call kinit
ht1:	pop hl
	pop de
	pop bc
	ld de,0FDC1h
	jr skiprest
; WIDTH: A
hwidt:	push hl
	push af
	call onscr
	jr z,hw1
	bit 6,(ix+KNJMOD)
	jp z,efc		; not for a picture
	pop af
	call setwidth
	jp c,efc
	pop hl
	push hl
	ld de,0FF88h
	jr skiprest
hw1:	pop af
	pop hl
	ret
; A word's on the stack that isn't needed. The BIOS's routine doesn't go on behind its hook, whose last byte is at DE: where
; that returns to is on the stack as well, and the word after that is where the routine goes on. There that byte is once more: a RET
skiprest:
	push hl
	ld hl,4
	add hl,sp
sr10:	ld a,(hl)
	inc hl
	cp e
	jr nz,sr10
	ld a,(hl)
	cp d
	jr nz,sr10
	inc hl
	ld (hl),e
	inc hl
	ld (hl),d
	pop hl
	pop af
	ret

; --- The screen
; Its mode, by IX, at the first width
kinit:	ld a,(OLDSCRK)		; as wide as the text screen's lines, for letters of this width
	or a
	jr nz,kn1
	ld a,(LINL40)
	bit 0,(ix+KNJMOD)
	jr nz,kn3
	ld l,a			; 4/5
	ld h,0
	add hl,hl
	add hl,hl
	ld de,5
	ld a,-1
	or a
kn0:	inc a
	sbc hl,de
	jr nc,kn0
	jr kn3
kn1:	ld a,(LINL32)
	bit 0,(ix+KNJMOD)
	jr z,kn3
	ld l,a			; 5/4
	srl l
	srl l
	add a,l
kn3:	cp 26
	jr nc,setwidth
	ld a,26
; A letters a line: carry when that can't be
setwidth:
	call kwork
	ld c,a
	cp 26
	ret c
	call most
	cp c
	ret c
	ld a,c
	ld (LINLEN),a
	push bc
	call zones
	call most
	srl a
	cp c
	ld a,5
	jr nc,sw2
	ld a,7
sw2:	call CHGMOD
	call kwork
	ld a,(VDP8)
	or 2
	ld b,a
	ld c,8
	call WRTVDP
	ld a,(VDP9)
	and 0F3h
	bit 1,(ix+KNJMOD)
	jr z,sw3
	or 0Ch
sw3:	ld b,a
	ld c,9
	call WRTVDP
	call kwork
	call crtlines
	set 6,(ix+KNJMOD)
	ld (ix+KNJLED),0
	ld (ix+KNJESC),0
	call kcls
	call border
	pop bc
	xor a
	ld (TTYPOSK),a
	ret
; The last of PRINT's columns on lines of A letters
zones:	push bc
	ld b,14
	ld c,a
sw1:	sub b
	jr nc,sw1
	add a,b
	ld b,a
	ld a,c
	sub b
	sub 14
	ld (CLMLSTK),a
	pop bc
	ret
; A: the most letters a line can have
most:	ld a,64
	bit 0,(ix+KNJMOD)
	ret z
	ld a,80
	ret
; Carry on screens 2 and 4, Z on 3
istile:	ld a,(SCRMOD)
	cp 3
	ret z
	cp 5
	ret c
	or a
	ret
; Z with 512 dots a line
is512:	ld a,(SCRMOD)
	cp 6
	ret z
	cp 7
	ret
; A: half of it with 256
half:	push bc
	ld b,a
	call is512
	ld a,b
	pop bc
	ret z
	srl a
	push af
	ld a,(SCRMOD)
	cp 3
	jr z,ha1
	pop af
	ret
ha1:	pop af
	rrca
	rrca
	ret
; The last line for text: A
last:	push bc
	ld a,(CNSDFG)
	or a
	ld a,(CRTCNTK)
	jr z,la1
	dec a
la1:	pop bc
	ret
; HL: the dot where the column A starts, counted from 0
xof:	push de
	ld e,a
	push af
	call most
	call half
	ld d,a
	ld a,(LINLEN)
	neg
	add a,d
	srl a			; what's left is on both sides
	add a,e
	ld l,a
	ld h,0
	ld d,h
	ld e,l
	add hl,hl
	add hl,de		; 3
	bit 0,(ix+KNJMOD)
	jr nz,xo2
	add hl,de		; 4
xo2:	add hl,hl
	pop af
	pop de
	ret

; The video chip's command at BLK
command: di
cm1:	ld a,2
	out (99h),a
	ld a,8Fh
	out (99h),a
	in a,(99h)
	rrca
	ld b,a
	xor a
	out (99h),a
	ld a,8Fh
	out (99h),a
	bit 7,b			; (what was bit 0: it's still busy)
	jr nz,cm1
	ld a,32
	out (99h),a
	ld a,91h
	out (99h),a
	ld hl,kblk
	ld bc,0F9Bh
	otir
	ei
	ret
kblk	equ PROCNAM		; registers 32 to 46
; Lines of text: from B on, C of them, HL the first dot across and DE how many. A is the command; BLK+12 has the colour,
; BLK+2 the line that's copied from, and BLK+13 is 8 when it goes upwards from the last line, B
rect:	ld (kblk+14),a
	ld a,(SCRMOD)
	cp 5
	jp c,trect
	ld (kblk),hl
	ld (kblk+4),hl
	ld (kblk+8),de
	ld a,c
	call times
	ld (kblk+10),a
	ld a,b
	call dotline
	ld (kblk+6),a
	ld a,(kblk+2)
	call dotline
	ld (kblk+2),a
rect2:	xor a
	ld (kblk+11),a
	call page
	bit 1,(ix+KNJMOD)
	jr z,rt1
	push af
	call rt1
	pop af
	inc a
rt1:	ld (kblk+3),a
	ld (kblk+7),a
	jr command
times:	add a,a
	add a,a
	add a,a
	bit 1,(ix+KNJMOD)
	ret nz
	add a,a
	ret
dotline: call times
	ld h,a
	ld a,(kblk+13)
	and 8
	ld a,h
	ret z
	ld a,1
	call times
	dec a
	add a,h
	ret
; A: the page that's drawn on, the first of two when the lines are on both
page:	ld a,(ACPAGEK)
	bit 1,(ix+KNJMOD)
	ret z
	and 0FEh
	ret
; A: a colour in all the dots of a byte
both:	ld h,a
	ld a,(SCRMOD)
	cp 8
	ld a,h
	ret nc
	ld a,(SCRMOD)
	cp 6
	ld a,h
	jr nz,bo1
	and 3
	ld h,a
	add a,a
	add a,a
	or h
bo1:	and 15
	ld h,a
	add a,a
	add a,a
	add a,a
	add a,a
	or h
	ret
paper:	xor a
	ld (kblk+13),a
	ld a,(BAKCLR)
	call both
	ld (kblk+12),a
	ret
; DE: all the dots of a line
wide:	ld de,256
	call is512
	jr nz,wi1
	ld d,2
	ret
wi1:	cp 3
	ret nz
	ld de,64
	ret

clear:	ld a,(SCRMOD)
	cp 5
	jr nc,cc3
	ld a,(CRTCNTK)
	ld c,a
	ld b,0
	jp blanks
cc3:	call paper
	ld hl,0
	ld (kblk+4),hl
	ld (kblk+6),hl
	call wide
	ld (kblk+8),de
	ld a,212
	ld (kblk+10),a
	ld a,0C0h
	ld (kblk+14),a
	jp rect2
kcls:	call clear
	ld hl,101h
	ld (CSRY),hl
	ld a,(CNSDFG)
	or a
	ret z
keyline: call lastline		; five keys' first letters, with a space between them at least
	ld a,(CRTCNTK)
	ld l,a
	ld h,1
	ld de,FNKSTR
	ld a,(FNKSWK)
	or a
	jr nz,kf1
	ld de,FNKSTR+80
kf1:	ld a,(LINLEN)
	inc a
	ld c,0
kf2:	inc c
	sub 5
	jr nc,kf2
	dec c			; how far they're apart
	ld b,5
kf3:	push bc
	push hl
	push de
	ld b,c
	dec b
	ld a,b
	cp 17
	jr c,kf4
	ld b,16
kf4:	ld a,(de)
	inc de
	or a
	jr z,kf6
	push bc
	push de
	push hl
	cp 20h
	call nc,letter
	pop hl
	pop de
	pop bc
	inc h
	djnz kf4
kf6:	pop de
	ld hl,16
	add hl,de
	ex de,hl
	pop hl
	pop bc
	ld a,h
	add a,c
	ld h,a
	djnz kf3
	ret
lastline: ld a,(CRTCNTK)
; Line A of the text gets empty
blankln: dec a
	ld b,a
	ld c,1
blanks:	push bc
	call paper
	call wide
	pop bc
	ld hl,0
	ld a,0C0h
	jp rect

; Lines B to the last, less one, are what's a line below; or the other way round. Counted from 1
upfrom:	call last
	sub b
	jr z,uf1
	jr c,uf1
	ld c,a
	ld a,b
	ld (kblk+2),a
	dec b
	xor a
uf2:	ld (kblk+13),a
	call wide
	ld hl,0
	ld a,0D0h
	push bc
	call rect
	pop bc
	or a
	ret
uf1:	scf
	ret
scroll:	ld b,1
delline: call upfrom
	call last
	jr blankln
insline: push bc
	call last
	sub b
	jr z,il1
	jr c,il1
	ld c,a
	call last
	dec a
	ld b,a
	dec a
	ld (kblk+2),a
	ld a,8
	call uf2
il1:	pop bc
	ld a,b
	jr blankln

; The cursor: the letter's place turned over. The same once more takes it off
cursor:	ld hl,(CSRY)
	ld a,h
	dec a
	ld b,l
	dec b
	call xof
	xor a
	ld (kblk+13),a
	ld a,(BAKCLR)
	ld c,a
	ld a,(FORCLR)
	xor c
	and 15
	jr nz,cr1
	ld a,15
cr1:	ld (kblk+12),a
	ld c,1
	ld de,8
	bit 0,(ix+KNJMOD)
	jr z,cr2
	ld e,6
cr2:	ld a,83h
	jp rect

; --- Characters. A one-byte one at column H, line L
letter:	ld c,a
	ld de,-33		; (its dots, 16 words, and the byte the pointer's behind)
	push hl
	ld hl,0
	add hl,de
	add hl,sp
	pop de			; where it goes
	ld (KSTK),sp
	ld sp,hl
	push de
	bit 0,(ix+KNJMOD)
	jr nz,lt5
	ld a,c			; the letters are the left halves of the kanji ROM's first row
	ld (KTMP),a
	sub 20h
	cp 60h
	jr c,lt1
	add a,20h
	sub 0A0h
	cp 40h
	jr nc,lt4
	ld de,864
	jr lt2
lt1:	ld de,0
lt2:	push hl
	ld l,a
	ld h,0
	add hl,de
	call kaddr
	pop hl
	push hl
	call quarter
	pop hl
	push hl
	ld a,(hl)		; (with no such ROM it's all FFh)
	inc hl
	inc hl
	and (hl)
	inc a
	jr z,lt8
	call other
	pop de
	push de
	ld hl,16
	add hl,de
	call quarter
	pop hl
	jr lt9
lt4:	xor a			; nothing there
	ld b,32
	push hl
lt3:	ld (hl),a
	inc hl
	djnz lt3
	pop hl
	jr lt9
; six dots: the BIOS's own letters, each of their lines twice
lt8:	pop hl
	ld a,(KTMP)
	ld c,a
lt5:	push hl
	ex de,hl
	ld l,c
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	ld bc,(CGPNTS+1)
	add hl,bc
	ld b,8
lt6:	push bc
	push de
	ld a,(CGPNTS)
	call RDSLTC
	pop de
	pop bc
	ld c,2
lt7:	ld (de),a
	inc de
	push af
	xor a
	ld (de),a
	inc de
	pop af
	dec c
	jr nz,lt7
	inc hl
	djnz lt6
	pop hl
lt9:	pop de
	call dotsw
	call draw
lt10:	ld sp,(KSTK)
	ret
KSTK	equ PROCNAM+14		; (BLK's last two bytes: no command's made while it's needed)
; Eight lines of 8 dots from the ROM, to every other byte at HL, with 0 between
quarter: ld b,8
qu1:	call kread
	ld (hl),a
	inc hl
	ld (hl),0
	inc hl
	djnz qu1
	ret
other:	ld b,8			; past the right half
ot1:	call kread
	djnz ot1
	ret
kread:	ld a,(KSET)
	or a
	jr nz,kr1
	in a,(0D9h)
	ret
kr1:	in a,(0DBh)
	ret
KSET	equ PROCNAM+13
; HL: which one of the ROM's, 16 by 16 each
kaddr:	xor a
kaddr2:	ld (KSET),a
	ld a,l
	and 3Fh
	ld d,a
	add hl,hl
	add hl,hl
	ld a,h
	and 3Fh
	ld e,a
	ld a,(KSET)
	or a
	ld a,d
	jr nz,ka20
	out (0D8h),a
	ld a,e
	out (0D9h),a
	ret
ka20:	out (0DAh),a
	ld a,e
	out (0DBh),a
	ret
; The character DE, of Shift JIS, at column H, line L
kanji:	push hl
	call tojis
	ld hl,-33
	add hl,sp
	pop bc
	ld (KSTK),sp
	ld sp,hl
	push bc
	push hl
	ld a,e
	sub 21h
	cp 5Eh
	jr nc,kq9
	inc a
	ld e,a
	ld a,d
	sub 20h
	jr c,kq9
	ld bc,0
	cp 10h
	jr c,kq1
	ld b,4
	sub 10h
	cp 20h
	jr c,kq1
	sub 20h
	ld bc,8000h		; the second set
	cp 30h
	jr nc,kq9
kq1:	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	push de
	ld d,h
	ld e,l
	add hl,hl
	add hl,de
	pop de
	ld d,0
	add hl,de
	ld a,b
	and 80h
	push af
	xor b
	ld b,a
	add hl,bc
	pop af
	call kaddr2
	pop hl
	push hl
	call quarter
	pop hl
	push hl
	inc hl
	call qright
	pop hl
	push hl
	ld bc,16
	add hl,bc
	push hl
	call quarter
	pop hl
	inc hl
	call qright
	pop hl
	bit 0,(ix+KNJMOD)
	call nz,narrow
	jr kq10
kq9:	pop hl
	push hl
	ld b,32
	xor a
kq8:	ld (hl),a
	inc hl
	djnz kq8
	pop hl
kq10:	pop de
	call dotsw
	add a,a
	call draw
	jp lt10
qright:	ld b,8
qr1:	call kread
	ld (hl),a
	inc hl
	inc hl
	djnz qr1
	ret
; 16 dots to 12: of every four, the two in the middle get to be one
narrow:	push hl
	ld b,16
nr1:	push bc
	ld d,(hl)
	inc hl
	ld e,(hl)
	ld b,4
nr2:	push bc
	xor a
	ex de,hl
	add hl,hl
	adc a,a			; the first
	add hl,hl
	ld b,0
	rl b
	add hl,hl
	jr nc,nr3
	ld b,1
nr3:	rrc b
	adc a,a			; one of the two
	add hl,hl
	adc a,a			; the last
	ex de,hl
	ld c,a
	ld a,(KTMP)		; three more of them behind what there is
	ld b,a
	ld a,(KTMP+1)
	add a,a
	rl b
	add a,a
	rl b
	add a,a
	rl b
	or c
	ld (KTMP+1),a
	ld a,b
	ld (KTMP),a
	pop bc
	djnz nr2
	ld a,(KTMP+1)		; and to the left
	ld b,4
	ld c,a
	ld a,(KTMP)
nr4:	sla c
	adc a,a
	djnz nr4
	dec hl
	ld (hl),a
	inc hl
	ld (hl),c
	inc hl
	pop bc
	djnz nr1
	pop hl
	ret
KTMP	equ PROCNAM+11
; A: how wide a letter is
dotsw:	ld a,8
	bit 0,(ix+KNJMOD)
	ret z
	ld a,6
	ret
; What's at HL, 16 lines of two bytes, A dots wide, at column D, line E. Two dots are a byte of the video memory
draw:	push iy
	ld b,a
	push hl
	ex de,hl
	ld a,h
	dec a
	push hl
	call xof
	ld a,(SCRMOD)
	cp 5
	jp c,tdraw
	cp 6
	jr z,ddots
	cp 8
	jr nc,ddots
	srl h
	rr l
	ld c,l			; C: the byte across
	pop hl
	ld a,l
	dec a
	call times
	ld e,a			; E: the dots' line
	pop hl
	call page
	ld d,a			; D: the page
	srl b			; bytes a line
	push bc
	ld a,(FORCLR)
	and 15
	ld b,a
	ld a,(BAKCLR)
	and 15
	ld c,a
	push bc
	pop iy			; IYH: ink, IYL: paper
	call wait2
	pop bc
	bit 1,(ix+KNJMOD)
	jr nz,dr3
	ld a,16
dr1:	push af
	call dotrow
	inc e
	pop af
	dec a
	jr nz,dr1
	pop iy
	ret
dr3:	ld a,8			; one line on each page
dr4:	push af
	call dotrow
	inc d
	call dotrow
	dec d
	inc e
	pop af
	dec a
	jr nz,dr4
	pop iy
	ret
; Screens 6 and 8 to 12 get their dots one by one. HL: the first one across, B: how many; the line, the dots and IY are on the stack
ddots:	ld (kblk+4),hl
	ld l,b
	ld h,0
	ld (kblk+8),hl
	pop hl
	ld a,l
	dec a
	call times
	ld (kblk+6),a
	ld a,16
	bit 1,(ix+KNJMOD)
	jr z,dd1
	rrca
dd1:	ld (kblk+10),a
	xor a
	ld (kblk+11),a
	pop hl
	ld de,(KSTK)		; (the command's byte is there)
	push de
	call page
	ld c,0
	bit 1,(ix+KNJMOD)
	jr z,dd2
	ld c,2			; every other line on each page
	push af
	push hl
	call dd3
	pop hl
	inc hl
	inc hl
	pop af
	inc a
	ld c,2
dd2:	call dd3
	pop hl
	ld (KSTK),hl
	pop iy
	ret
; Page A's from HL on, C bytes passed over behind each line
dd3:	ld (kblk+7),a
	xor a
	ld (kblk+13),a
	ld a,(hl)		; the first dot goes with the command
	add a,a
	call dotcol
	ld (kblk+12),a
	ld a,0B0h
	ld (kblk+14),a
	push hl
	push bc
	call command
	pop bc
	pop hl
	di
	ld a,0ACh		; the others to register 44
	out (99h),a
	ld a,91h
	out (99h),a
	ei
	ld a,1
	ld (kblk+13),a
	ld a,(kblk+10)
	ld b,a
dd4:	push bc
	ld d,(hl)
	inc hl
	ld e,(hl)
	inc hl
	ld a,(kblk+8)
	ld b,a
dd5:	sla e
	rl d
	call dotcol
	ld c,a
	ld a,(kblk+13)
	or a
	jr nz,dd7
dd6:	di
	ld a,2
	out (99h),a
	ld a,8Fh
	out (99h),a
	in a,(99h)
	rlca
	push af
	xor a
	out (99h),a
	ld a,8Fh
	out (99h),a
	ei
	pop af
	jr nc,dd6
	ld a,c
	out (9Bh),a
dd7:	xor a
	ld (kblk+13),a
	djnz dd5
	pop bc
	ld a,b
	ld b,0
	add hl,bc
	ld b,a
	djnz dd4
	ret
; A: the ink with carry, or the paper
dotcol:	ld a,(FORCLR)
	ret c
	ld a,(BAKCLR)
	ret
; --- Screens 2 to 4: the letters are in the patterns, 512 bytes a line of them, and the colours 2000h behind, but on screen 3
; HL: the first dot across, B: how many; the line, the dots and IY are on the stack
tdraw:	push hl
	call tbank
	pop hl
	ld a,(SCRMOD)
	cp 3
	jp z,qdraw
	ld a,l
	and 7
	ld (kblk),a
	ld a,l
	and 0F8h
	ld (kblk+1),a
	ld hl,0			; which dots of three bytes they are
	ld c,l
td1:	scf
	rr h
	rr l
	djnz td1
	ld a,(kblk)
	or a
	jr z,td3
td2:	srl h
	rr l
	rr c
	dec a
	jr nz,td2
td3:	ld a,h
	ld (kblk+2),a
	ld a,l
	ld (kblk+3),a
	ld a,c
	ld (kblk+4),a
	pop hl
	ld a,l
	dec a
	add a,a
	ld (kblk+5),a
	call tcolour
	pop hl
	ld b,0
td4:	push bc
	ld d,(hl)
	inc hl
	ld e,(hl)
	inc hl
	push hl
	call taddr
	ld c,0
	ld a,(kblk)
	or a
	jr z,td6
td5:	srl d
	rr e
	rr c
	dec a
	jr nz,td5
td6:	push bc
	ld a,(kblk+2)
	ld c,a
	ld a,d
	call tbyte
	ld a,(kblk+3)
	ld c,a
	ld a,e
	call tbyte
	pop bc
	ld a,(kblk+4)
	ld b,a
	ld a,c
	ld c,b
	call tbyte
	pop hl
	pop bc
	inc b
	bit 4,b
	jr z,td4
	pop iy
	ret
; HL: where line B of a letter is
taddr:	ld hl,(kblk+4)		; (H is +5)
	bit 3,b
	jr z,ta1
	inc h
ta1:	ld a,b
	and 7
	ld l,a
	ld a,(kblk+1)
	or l
	ld l,a
	ret
; The dots C of the byte at HL get to be A's, and HL the next one along
tbyte:	inc c
	dec c
	jr z,tb1
	and c
	ld b,a
	ld a,c
	cpl
	ld c,a
	call vget
	and c
	or b
	call vput
	set 5,h
	ld a,(kblk+6)
	call vput
	res 5,h
tb1:	ld a,l
	add a,8
	ld l,a
	ret
; Screen 3: a dot's a block of four by four, two in a byte
qdraw:	ld a,l
	add a,a
	add a,a
	ld (kblk+1),a
	srl b
	ld a,b
	ld (kblk+2),a
	pop hl
	ld a,l
	dec a
	add a,a
	ld (kblk+5),a
	pop hl
	ld b,0
qd1:	push bc
	ld d,(hl)
	inc hl
	ld e,(hl)
	inc hl
	push hl
	call taddr
	ld a,(kblk+2)
	ld b,a
qd2:	call qdot
	add a,a
	add a,a
	add a,a
	add a,a
	ld c,a
	call qdot
	or c
	call vput
	ld a,l
	add a,8
	ld l,a
	djnz qd2
	pop hl
	pop bc
	inc b
	bit 4,b
	jr z,qd1
	pop iy
	ret
qdot:	sla e
	rl d
	call dotcol
	and 15
	ret
tcolour: ld a,(FORCLR)
	add a,a
	add a,a
	add a,a
	add a,a
	ld l,a
	ld a,(BAKCLR)
	and 15
	or l
	ld (kblk+6),a
	ret
; The video memory's first 16 KB
tbank:	xor a
	di
	out (99h),a
	ld a,8Eh
	out (99h),a
	ei
	ret
vget:	ld a,l
	di
	out (99h),a
	ld a,h
	and 3Fh
	out (99h),a
	ex (sp),hl		; (time for the chip)
	ex (sp),hl
	in a,(98h)
	ei
	ret
vput:	push af
	call vto
	pop af
	out (98h),a
	ret
vto:	ld a,l
	di
	out (99h),a
	ld a,h
	and 3Fh
	or 40h
	out (99h),a
	ei
	ret
; What rect does, on these screens: empty lines, or lines from others
trect:	push hl
	call tbank
	pop hl
	ld a,(SCRMOD)
	cp 3
	jr nz,tr1
	add hl,hl
	add hl,hl
	ex de,hl
	add hl,hl
	add hl,hl
	ex de,hl
tr1:	ld a,l
	and 0F8h
	ld l,a
	sla b
	sla c
	ld a,(kblk+14)
	cp 0D0h
	jr z,tcopy
	push hl
	call tcolour
	pop hl
	ld h,b
	ld b,c
tr2:	push bc
	ld a,(SCRMOD)
	cp 3
	jr z,tr3
	xor a
	call tfill
	set 5,h
	ld a,(kblk+6)
	call tfill
	res 5,h
	jr tr4
tr3:	ld a,(BAKCLR)
	call both
	push hl
	push af
	pop hl
	ld a,h
	pop hl
	call tfill
tr4:	inc h
	pop bc
	djnz tr2
	ret
; DE bytes from HL on get to be A
tfill:	push de
	push af
	call vto
	pop bc			; (B)
tf1:	ld a,b
	out (98h),a
	dec de
	ld a,d
	or e
	jr nz,tf1
	pop de
	ret
; C rows of 256 bytes, to row B on, or down to it
tcopy:	ld a,(kblk+2)
	add a,a
	ld l,a			; from
	ld h,b			; to
	ld b,c
	ld c,1
	ld a,(kblk+13)
	or a
	jr z,tc1
	inc h
	inc l
	ld c,-1
tc1:	push bc
	push hl
	call tc2
	pop hl
	ld a,(SCRMOD)
	cp 3
	jr z,tc3
	push hl
	set 5,h
	set 5,l
	call tc2
	pop hl
tc3:	pop bc
	ld a,h
	add a,c
	ld h,a
	ld a,l
	add a,c
	ld l,a
	djnz tc1
	ret
tc2:	ld d,h			; D: the row to, E: from
	ld e,l
	ld hl,-32
	add hl,sp
	ld sp,hl
	ld c,0
tc4:	push de
	push hl
	ld h,e
	ld l,c
	call vget		; (it's the first one, and it's read once more)
	ld a,l
	di
	out (99h),a
	ld a,h
	and 3Fh
	out (99h),a
	ei
	pop hl
	push hl
	ld b,32
tc5:	in a,(98h)
	ld (hl),a
	inc hl
	djnz tc5
	ld h,d
	ld l,c
	call vto
	pop hl
	push hl
	ld b,32
tc6:	ld a,(hl)
	out (98h),a
	inc hl
	djnz tc6
	pop hl
	pop de
	ld a,c
	add a,32
	ld c,a
	jr nz,tc4
	ld hl,32
	add hl,sp
	ld sp,hl
	ret
; The chip can be busy with a rectangle that's under this
wait2:	di
	ld a,2
	out (99h),a
	ld a,8Fh
	out (99h),a
	in a,(99h)
	ld b,a
	xor a
	out (99h),a
	ld a,8Fh
	out (99h),a
	ei
	bit 0,b
	jr nz,wait2
	ret
; Line E of page D, from byte C on, B bytes: the two at HL
dotrow:	push bc
	push de
	push de
	ld a,(SCRMOD)
	cp 7
	jr z,dw1
	srl e			; screen 5: 128 bytes a line, 8000h a page
	ld a,c
	jr nc,dw0
	or 80h
dw0:	ld c,a
	bit 0,d
	jr z,dw6
	set 7,e
dw6:	srl d
dw1:	sla d			; screen 7: 256, 10000h
	sla d
dw2:	ld a,e
	rlca
	rlca
	and 3
	or d
	di
	out (99h),a
	ld a,8Eh
	out (99h),a
	ld a,c
	out (99h),a
	ld a,e
	and 3Fh
	or 40h
	out (99h),a
	pop de
	ld d,(hl)
	inc hl
	ld e,(hl)
	inc hl
dw3:	sla e
	rl d
	ld a,iyl
	jr nc,dw4
	ld a,iyh
dw4:	add a,a
	add a,a
	add a,a
	add a,a
	ld c,a
	sla e
	rl d
	ld a,iyl
	jr nc,dw5
	ld a,iyh
dw5:	or c
	out (98h),a
	djnz dw3
	ei
	pop de
	pop bc
	ret

; --- What's printed
kout:	push af
	bit 6,(ix+KNJMOD)
	call nz,border
	pop af
	call kputc
	ld a,(CSRX)		; PRINT and POS have to know
	dec a
	ld (TTYPOSK),a
	ret
; The border has the paper's colour
border:	ld a,(FORCLR)
	add a,a
	add a,a
	add a,a
	add a,a
	ld b,a
	ld a,(BAKCLR)
	and 15
	or b
	ld b,a
	ld a,(0F3E6h)
	cp b
	ret z
	push ix
	ld c,7
	call WRTVDP
	pop ix
	ret
kputc:	ld c,a
	ld a,(ix+KNJESC)
	or a
	ld a,c
	jp nz,escape
	ld d,(ix+KNJLED)
	ld (ix+KNJLED),0
	inc d
	dec d
	jr z,kp1
	cp 40h			; its second half, or it wasn't one
	jr c,kp1
	cp 7Fh
	jr z,kp1
	cp 0FDh
	jr nc,kp1
	ld e,a
	ld a,(LINLEN)		; it isn't cut in two at a line's end
	ld hl,(CSRY)
	cp h
	jr nz,kp2
	push de
	call newline
	pop de
	ld hl,(CSRY)
kp2:	call kanji
	ld a,2
	jr onward
kp1:	cp 20h
	jr c,control
	cp 7Fh
	jp z,rubout
	call lead
	jr nc,kp3
	ld (ix+KNJLED),a
	ret
kp3:	ld hl,(CSRY)
	call letter
	ld a,1
onward:	ld hl,CSRX
	add a,(hl)
	ld (hl),a
	dec a
	ld hl,LINLEN
	cp (hl)
	ret c
newline: ld a,1
	ld (CSRX),a
linefeed: call last
	ld hl,CSRY
	cp (hl)
	jr z,lf1
	jr c,lf1
	inc (hl)
	ret
lf1:	jp scroll
control: cp 7
	jp z,0C0h
	cp 8
	jr z,goleft
	cp 9
	jr z,tab
	cp 10
	jr z,linefeed
	cp 11
	jr z,gohome
	cp 12
	jp z,kcls
	cp 13
	jr z,goback
	cp 27
	jr z,esc0
	cp 28
	jr z,goright
	cp 29
	jr z,goleft
	cp 30
	jr z,goup
	cp 31
	ret nz
godown:	call last
	ld hl,CSRY
	cp (hl)
	ret z
	ret c
	inc (hl)
	ret
goup:	ld hl,CSRY
	ld a,(hl)
	dec a
	ret z
	ld (hl),a
	ret
gohome:	ld hl,101h
	ld (CSRY),hl
	ret
goback:	ld a,1
	ld (CSRX),a
	ret
goright: ld a,(CSRX)
	ld hl,LINLEN
	cp (hl)
	jr nc,gr1
	inc a
	ld (CSRX),a
	ret
gr1:	call last
	ld hl,CSRY
	cp (hl)
	ret z
	ret c
	inc (hl)
	jr goback
goleft:	ld a,(CSRX)
	dec a
	jr z,gl1
	ld (CSRX),a
	ret
gl1:	ld a,(CSRY)
	dec a
	ret z
	ld (CSRY),a
	ld a,(LINLEN)
	ld (CSRX),a
	ret
tab:	ld a,' '
	call kp1
	ld a,(CSRX)
	dec a
	and 7
	jr nz,tab
	ret
esc0:	ld (ix+KNJESC),1
	ret
rubout:	call goleft
	ld a,' '
	ld hl,(CSRY)
	jp letter
; Behind an ESC
escape:	dec (ix+KNJESC)
	jp nz,es3
	ld hl,esctab
es1:	ld a,(hl)
	inc hl
	or a
	ret z
	cp c
	jr z,es2
	inc hl
	inc hl
	jr es1
es2:	ld e,(hl)
	inc hl
	ld d,(hl)
	push de
	ret
esctab:	db 'A'
	dw goup
	db 'B'
	dw godown
	db 'C'
	dw esright
	db 'D'
	dw esleft
	db 'E'
	dw kcls
	db 'H'
	dw gohome
	db 'J'
	dw esrest
	db 'K'
	dw esline
	db 'L'
	dw esins
	db 'M'
	dw esdel
	db 'Y'
	dw esy
	db 'j'
	dw kcls
	db 'l'
	dw esall
	db 'x'
	dw esx
	db 'y'
	dw esz
	db 0
esright: ld a,(CSRX)
	ld hl,LINLEN
	cp (hl)
	ret nc
	inc a
	ld (CSRX),a
	ret
esleft:	ld a,(CSRX)
	dec a
	ret z
	ld (CSRX),a
	ret
esins:	ld a,1
	ld (CSRX),a
	ld a,(CSRY)
	ld b,a
	jp insline
esdel:	ld a,1
	ld (CSRX),a
	ld a,(CSRY)
	ld b,a
	jp delline
esall:	ld a,(CSRY)
	jp blankln
esrest:	call esline
	ld a,(CSRY)
	ld b,a
	call last
	sub b
	ret z
	ret c
	ld c,a
	jp blanks
esline:	call paper
	ld a,(CSRX)
	dec a
	ld hl,0
	call nz,xof
	push hl
	call wide
	ex de,hl
	pop de
	or a
	sbc hl,de
	ex de,hl
	ld a,(CSRY)
	dec a
	ld b,a
	ld c,1
	ld a,0C0h
	jp rect
esy:	ld (ix+KNJESC),3
	ret
esx:	ld (ix+KNJESC),4
	ret
esz:	ld (ix+KNJESC),5
	ret
; (it's one less by now: 2 is the line, 1 the column, 3 what's to be on, 4 what's to be off)
es3:	ld a,(ix+KNJESC)
	cp 3
	jr nc,es5
	dec a
	jr z,es4
	ld (ix+KNJROW),c	; the line
	ld (ix+KNJESC),6
	ret
es4:	ret
es5:	jr nz,es6
	ld (ix+KNJESC),0	; ESC x5: no cursor
	ld a,c
	cp '5'
	ret nz
	xor a
	jr es7
es6:	cp 5
	jr z,es8
	ld (ix+KNJESC),0	; ESC y5
	ld a,c
	cp '5'
	ret nz
	ld a,1
es7:	ld (CSRSWI),a
	ret
es8:	ld (ix+KNJESC),0
	ld a,(ix+KNJROW)
	sub 1Fh
	ld b,a
	call last
	cp b
	jr c,es9
	ld a,b
es9:	ld (CSRY),a
	ld a,c
	sub 1Fh
	ld b,a
	ld a,(LINLEN)
	cp b
	jr c,es10
	ld a,b
es10:	ld (CSRX),a
	ret

; --- A line typed: it's kept as it's typed, as there are no letters to be read from this screen
khinli:	ld de,0FDE9h
	jr hp1
khpinl:	ld de,0FDDFh
hp1:	push af
	push hl
	push de
	call onscr
	pop de
	pop hl
	jr nz,hp2
	pop af
	ret
hp2:	pop af
	push de
	ld hl,TXT
hp3:	push hl
	call hcurs
	call 9Fh
	push af
	call hcurs
	pop af
	pop hl
	cp 13
	jr z,hp8
	cp 3
	jr z,hp7
	cp 8
	jr z,hp5
	cp 7Fh
	jr z,hp5
	cp 20h
	jr c,hp3
	ld c,a
	ld a,l			; as much as there's room for
	cp low (TXT+254)
	jr z,hp3
	ld (hl),c
	inc hl
	push hl
	ld a,c
	call 0A2h
	pop hl
	jr hp3
; A picture has a cursor as well while a line's typed
hcurs:	call kwork
	bit 6,(ix+KNJMOD)
	ret nz
	ld a,(SCRMOD)
	cp 5
	ret c
	jp cursor
hp5:	ld a,l			; the last one goes
	cp low TXT
	jr z,hp3
	push hl
	ld (hl),0
	ld de,TXT		; how long is it?
hp6:	ex de,hl
	ld a,(hl)
	call lead
	ld c,1
	jr nc,hp9
	inc hl
	inc c
hp9:	inc hl
	ex de,hl
	ld a,e
	cp l
	jr c,hp6
	pop hl
	ld b,c
hp10:	dec hl
	push hl
	push bc
	ld a,7Fh
	call 0A2h
	pop bc
	pop hl
	djnz hp10
	jr hp3
hp7:	ld hl,TXT		; CTRL and C: nothing, and carry
	ld (hl),0
	scf
	jr hp11
hp8:	ld (hl),0
	or a
hp11:	push af
	ld a,13
	call 0A2h
	ld a,10
	call 0A2h
	pop af
	ld hl,TXT-1
	pop de
	push af
	jp skiprest
