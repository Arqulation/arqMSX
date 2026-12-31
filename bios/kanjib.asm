; arqMSX's open BIOS: Kanji BASIC. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; CALL's statements for texts with characters of two bytes (Shift JIS). What they give, also for what's wrong, was found by
; running them on a real one.
	include "work.asm"
BASERR	equ 406Fh
BASCHR	equ 4666h
BASEVAL	equ 4C64h
BASTYPE	equ 517Ah		; the number in DAC gets the type A
BASBYTE	equ 521Ch
BASVAR	equ 5EA4h
BASROOM	equ 6627h		; room for a string of A characters: DSCTMP says where
BASFREE	equ 67D0h		; the string in DAC is done with: HL is what describes it
PROCNAM	equ 0FD89h
VALTYPE	equ 0F663h
DSCTMP	equ 0F698h
DACC	equ 0F7F6h
TXT	equ 0F55Eh		; BASIC's line buffer: the string that's looked at
KTLEN	equ PROCNAM		; its length
KTVAR	equ PROCNAM+1		; the variable for what it gives, and its type
KTTYP	equ PROCNAM+3
KTNUM	equ PROCNAM+4		; the numbers a statement was given
KTNUM2	equ PROCNAM+5
KTOUT	equ PROCNAM+6		; how long what it gives is, up to now

	org 4000h
	db "AB"
	dw 0,statement,0,0,0,0,0

; --- What's called of BASIC's: IX the address
cbas:	call 0159h
	ei
	ret
chr:	ld ix,BASCHR
	jr cbas
; The character at HL once more, less spaces: Z at the statement's end
cur:	dec hl
	jr chr
; The character behind the call has to be at HL
need:	call cur
	ex (sp),hl
	cp (hl)
	inc hl
	ex (sp),hl
	jr z,chr
esyn:	ld e,2
	jr err
efc:	ld e,5
	jr err
etype:	ld e,13
err:	ld ix,BASERR
	jp 0159h
; A = a number up to 255
byte:	ld ix,BASBYTE
	jr cbas
; A statement's end: HL is behind it
done:	call need
	db ')'
	call cur
	jr nz,esyn
	or a
	ret

; --- CALL
statement:
	push hl
	ld hl,callnames
st1:	ld de,PROCNAM
st2:	ld a,(de)
	inc de
	cp ' '
	jr z,st2
	cp (hl)
	jr nz,st3
	inc hl
	or a
	jr nz,st2
	ld e,(hl)
	inc hl
	ld d,(hl)
	pop hl
	push de
	ret
st3:	ld a,(hl)
	inc hl
	or a
	jr nz,st3
	inc hl
	inc hl
	ld a,(hl)
	or a
	jr nz,st1
	pop hl
	scf
	ret
callnames:
	db "KANJI",0
	dw kanji0
	db "KANJI0",0
	dw kanji0
	db "KANJI1",0
	dw kanji1
	db "KANJI2",0
	dw kanji2
	db "KANJI3",0
	dw kanji3
	db "ANK",0
	dw ank
	db "CLS",0
	dw callcls
	db "PALETTE",0
	dw palette
	db "AKCNV",0
	dw akcnv
	db "JIS",0
	dw jis
	db "KACNV",0
	dw kacnv
	db "KEXT",0
	dw kext
	db "KINSTR",0
	dw kinstr
	db "KLEN",0
	dw klen
	db "KMID",0
	dw kmid
	db "KNJ",0
	dw knj
	db "KTYPE",0
	dw ktype
	db "SJIS",0
	dw sjis
	db 0

; --- What's in the brackets
; (variable, : a string's, or a number's
strvar:	call var
	ld a,(KTTYP)
	cp 3
	ret z
	jp etype
numvar:	call var
	ld a,(KTTYP)
	cp 3
	ret nz
	jp etype
var:	call need
	db '('
	ld ix,BASVAR
	call cbas
	ld (KTVAR),de
	ld a,(VALTYPE)
	ld (KTTYP),a
	call need
	db ','
	ret
; What's at HL now, a string: it's put in TXT, with a 0 behind it
string:	ld ix,BASEVAL
	call cbas
; The same for one that's worked out
strgot:	ld a,(VALTYPE)
	cp 3
	jp nz,etype
	push hl
	ld ix,BASFREE
	call cbas
	ld a,(hl)
	ld (KTLEN),a
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	ex de,hl
	ld de,TXT
	ld c,a
	ld b,0
	or a
	jr z,sr1
	ldir
sr1:	xor a
	ld (de),a
	pop hl
	ret
; A comma, and a number, A. NC and nothing's done when it's the end
opt:	call cur
	cp ')'
	ret z
	call need
	db ','
	call byte
	scf
	ret
; --- Characters
; HL is at one: carry when it has two bytes, and Z at the end
kchar:	ld a,(hl)
	call lead
	ret nc
	inc hl
	ld a,(hl)
	dec hl
	or a			; (half a one, at the end, is a character of one)
	jr z,kc1
	scf
	ret
kc1:	or 1
	ret
; Carry when a character of two bytes starts with A
lead:	cp 81h
	ccf
	ret nc
	cp 0A0h
	ret c
	cp 0E0h
	ccf
	ret nc
	cp 0FDh
	ret
; HL is A characters further on: carry when there aren't so many
skip:	ld b,a
	inc b
	jr sk2
sk1:	call atend
	scf
	ret z
	call kchar
	jr nc,sk3
	inc hl
sk3:	inc hl
sk2:	djnz sk1
	or a
	ret
; Z when HL is behind TXT's last
atend:	push hl
	push de
	ld de,TXT
	or a
	sbc hl,de
	ld a,(KTLEN)
	cp l
	pop de
	pop hl
	ret

; --- What a statement gives KTVAR: C characters at DE, or the number A
give:	push hl
	push de
	ld a,c
	push af
	ld ix,BASROOM
	call cbas
	pop af
	pop de
	ld c,a
	ld b,0
	ld hl,(DSCTMP+1)
	ex de,hl
	or a
	jr z,gv1
	ldir
gv1:	ld hl,DSCTMP
	ld de,(KTVAR)
	ld bc,3
	ldir
	pop hl
	jp done
givenum: push hl
	ld l,a
	ld h,0
	ld (DACC+2),hl
	ld a,2
	ld (VALTYPE),a
	ld a,(KTTYP)
	cp 2
	ld ix,BASTYPE
	call nz,cbas
	ld a,(KTTYP)
	ld c,a
	ld b,0
	ld hl,DACC
	cp 2
	jr nz,gn1
	inc hl
	inc hl
gn1:	ld de,(KTVAR)
	ldir
	pop hl
	jp done

; --- The statements
; KLEN(number,string[,type]): how many characters, of one byte (1) or of two (2)
klen:	call numvar
	call string
	call opt
	jr c,kl1
	xor a
kl1:	cp 3
	jp nc,efc
	ld c,a
	push hl
	ld hl,TXT
	ld b,0
kl2:	call atend
	jr z,kl6
	call kchar
	inc hl
	ld a,1
	jr nc,kl3
	inc hl
	inc a
kl3:	inc c
	dec c
	jr z,kl4
	cp c
	jr nz,kl2
kl4:	inc b
	jr kl2
kl6:	ld a,b
	pop hl
	jp givenum

; KTYPE(number,string,position): 1 for a character of two bytes, 0 for one
ktype:	call numvar
	call string
	call opt
	jp nc,esyn
	or a
	jp z,efc
	push hl
	ld hl,TXT
	dec a
	call skip
	jp c,efc
	call atend
	jp z,efc
	ld a,(hl)
	call lead
	pop hl
	ld a,0
	adc a,a
	jp givenum

; KMID(string,string,position[,length])
kmid:	call strvar
	call string
	call opt
	jp nc,esyn
	or a
	jp z,efc
	ld (KTNUM),a
	call opt
	jr c,km1
	ld a,255
km1:	ld (KTNUM2),a
	ld a,(KTNUM)
	push hl
	dec a
	ld hl,TXT
	call skip
	jr nc,km2
	call toend
km2:	push hl
	ld a,(KTNUM2)
	call skip
	call c,toend
	pop de
	or a
	sbc hl,de
	ld c,l
	pop hl
	jp give
toend:	ld hl,(KTLEN)
	ld h,0
	ld de,TXT
	add hl,de
	or a
	ret

; KEXT(string,string,type): what has one byte (0), or two (1)
kext:	call strvar
	call string
	call opt
	jp nc,esyn
	cp 2
	jp nc,efc
	ld c,a
	push hl
	ld hl,TXT
	ld de,TXT
kx1:	call atend
	jr z,kx4
	call kchar
	jr c,kx2
	ld a,(hl)
	inc hl
	bit 0,c
	jr nz,kx1
	ld (de),a
	inc de
	jr kx1
kx2:	ld a,(hl)
	inc hl
	ld b,(hl)
	inc hl
	bit 0,c
	jr z,kx1
	ld (de),a
	inc de
	ld a,b
	ld (de),a
	inc de
	jr kx1
kx4:	ld hl,-TXT
	add hl,de
	ld c,l
	pop hl
	ld de,TXT
	jp give

; KINSTR(number,[position,]string,string)
kinstr:	call numvar
	ld ix,BASEVAL
	call cbas
	ld a,(VALTYPE)
	cp 3
	ld a,1
	jr z,ki1
	push hl			; it's the position
	ld ix,BASTYPE
	ld a,2
	call cbas
	pop hl
	ld de,(DACC+2)
	ld a,d
	or a
	jp nz,efc
	or e
	jp z,efc
	ld (KTNUM),a
	call need
	db ','
	ld ix,BASEVAL
	call cbas
	ld a,(KTNUM)
ki1:	ld (KTNUM),a
	call strgot
	call need
	db ','
	ex de,hl		; the first one waits on the stack while there's a second to work out
	ld (KTOUT),sp
	ld a,(KTLEN)
	ld (KTNUM2),a
	ld c,a
	ld b,0
	inc bc
	ld hl,0
	or a
	sbc hl,bc
	add hl,sp
	ld sp,hl
	push de
	ex de,hl
	ld hl,TXT
	ldir
	pop hl
	call string
	ex de,hl
	ld hl,0
	add hl,sp
	push de
	ld a,(KTNUM2)
	ld b,a			; what's left of it
	ld a,(KTNUM)
	ld c,1
ki2:	inc b
	dec b
	jr z,ki6
	cp c
	jr z,ki3
	jr nc,ki5
ki3:	push bc			; here?
	push hl
	ld de,TXT
	ld a,(KTLEN)
	ld c,a
	ld a,b
	cp c
	jr c,ki7		; (there's less than that left)
	ld b,c
	inc b
	jr ki9
ki8:	ld a,(de)
	cp (hl)
	jr nz,ki7
	inc hl
	inc de
ki9:	djnz ki8
	pop hl
	pop bc
	ld a,c
	jr ki10
ki7:	pop hl
	pop bc
ki5:	call kchar
	inc hl
	jr nc,ki4
	inc hl
	dec b
ki4:	dec b
	inc c
	ld a,(KTNUM)
	jr ki2
ki6:	xor a
ki10:	pop hl
	ld sp,(KTOUT)
	jp givenum

; --- Shift JIS and JIS
; DE, Shift JIS, to JIS
tojis:	ld a,d
	cp 0A0h
	jr c,tj1
	sub 40h
tj1:	sub 70h
	add a,a
	ld d,a
	ld a,e
	cp 9Fh
	jr c,tj2
	sub 7Eh
	ld e,a
	ret
tj2:	dec d
	cp 80h
	jr c,tj3
	dec a
tj3:	sub 1Fh
	ld e,a
	ret
; And back
tosjis:	ld a,d
	srl a
	jr c,ts1
	ld d,a
	ld a,e
	add a,7Eh
	ld e,a
	jr ts3
ts1:	inc a
	ld d,a
	ld a,e
	add a,1Fh
	cp 7Fh
	jr c,ts2
	inc a
ts2:	ld e,a
ts3:	ld a,d
	add a,70h
	cp 0A0h
	jr c,ts4
	add a,40h
ts4:	ld d,a
	ret
; HL is at a string's first character: DE, and carry when it has two bytes. An empty one isn't allowed
first:	call strvar
	call string
	ld a,(KTLEN)
	or a
	jp z,efc
	push hl
	ld hl,TXT
	call kchar
	ld d,(hl)
	inc hl
	ld e,(hl)
	pop hl
	ret
; JIS(string,string): the first character's code
jis:	call first
	jr nc,hex1
	call tojis
	jr hex2
sjis:	call first
	jr nc,hex1
hex2:	push hl
	ld hl,TXT
	ld a,d
	call hex
	ld a,e
	ld c,4
	jr hx1
hex1:	push hl
	ld hl,TXT
	ld a,d
	ld c,2
hx1:	call hex
	pop hl
	ld de,TXT
	jp give
hex:	push af
	rrca
	rrca
	rrca
	rrca
	call hexd
	pop af
hexd:	and 15
	add a,90h
	daa
	adc a,40h
	daa
	ld (hl),a
	inc hl
	ret
; KNJ(string,string): the character with a code, of JIS below 8000h
knj:	call strvar
	call string
	ld a,(KTLEN)
	cp 4
	jp nz,efc
	push hl
	ld hl,TXT
	call unhex
	ld d,a
	call unhex
	ld e,a
	ld a,d
	rlca
	call nc,tosjis
	ld hl,TXT
	ld (hl),d
	inc hl
	ld (hl),e
	pop hl
	ld de,TXT
	ld c,2
	jp give
unhex:	call uh1
	add a,a
	add a,a
	add a,a
	add a,a
	ld c,a
	call uh1
	add a,c
	ret
uh1:	ld a,(hl)
	inc hl
	cp 'a'
	jr c,uh2
	sub 20h
uh2:	sub '0'
	jp c,efc
	cp 10
	ret c
	sub 7
	cp 10
	jp c,efc
	cp 16
	ret c
	jp efc

; --- One byte to two and back. What's made can be longer than what it's made of: it's on the stack until it's done
; HL, the text, waits in KTOUT+2; IX is where the next one goes, and C how many there are
conv:	call strvar
	call string
	ld (KTOUT+2),hl
	pop de
	ld (KTOUT),sp
	ld hl,-258
	add hl,sp
	ld sp,hl
	push hl
	pop ix
	ld hl,TXT
	ld c,0
	push de
	ret
put:	ld (ix+0),a
	inc ix
	inc c
	ret nz
	ld e,15			; String too long
	jp err
cvend:	ld hl,0
	add hl,sp
	ex de,hl
	ld hl,(KTOUT+2)
	push hl
	ld hl,TXT
	ex de,hl
	push bc
	ld b,0
	inc bc
	ldir
	pop bc
	pop hl
	ld sp,(KTOUT)
	ld de,TXT
	jp give

; AKCNV(string,string): to two
akcnv:	call conv
ak1:	call atend
	jr z,cvend
	call kchar
	jr nc,ak2
	ld a,(hl)
	inc hl
	call put
	ld a,(hl)
	inc hl
	call put
	jr ak1
ak2:	ld a,(hl)
	inc hl
	ld de,asc2
	cp 20h
	jr c,ak3
	cp 7Fh
	jr c,ak4
	ld de,kana2
	sub 0A1h
	jr c,ak5
	cp 3Fh
	jr c,ak6
ak5:	add a,0A1h
ak3:	call put		; none like it
	jr ak1
ak4:	sub 20h
ak6:	push hl
	ld l,a
	ld h,0
	ld b,h
	add hl,hl
	add hl,de
	ld d,(hl)
	inc hl
	ld e,(hl)
	pop hl
	ld a,d			; the marks that make another sound of it are one with it
	cp 83h
	jr nz,ak9
	ld b,(hl)
	call atend
	jr z,ak9
	ld a,b
	cp 0DEh
	jr z,ak7
	cp 0DFh
	jr nz,ak9
	ld a,e			; ha, hi, hu, he, ho
	cp 6Eh
	jr c,ak9
	cp 7Bh
	jr nc,ak9
	inc e
	jr ak8
ak7:	ld a,e
	cp 93h			; (n is taken for u)
	jr z,ak8
	cp 45h
	jr nz,ak10
	ld e,93h		; u: vu
	jr ak8
ak10:	cp 4Ah
	jr c,ak9
	cp 62h			; (the small tu, and na to no have none)
	jr z,ak9
	cp 69h
	jr c,ak8
	cp 6Eh
	jr c,ak9
	cp 7Bh
	jr nc,ak9
ak8:	inc e
	inc hl
ak9:	ld a,d
	call put
	ld a,e
	call put
	jp ak1

; KACNV(string,string): to one. Hiragana gets to be katakana, and kanji stay as they are
kacnv:	call conv
ka1:	call atend
	jp z,cvend
	call kchar
	ld a,(hl)
	inc hl
	jr c,ka2
	call put
	jr ka1
ka2:	ld d,a
	ld e,(hl)
	inc hl
	call one
	jr nz,ka3
	ld a,d
	call put
	ld a,e
ka3:	call put
	jr ka1
; DE's one byte, A, put already but for the last; Z when there's none
one:	ld a,e
	cp 7Fh			; (that's 80h's)
	jr nz,on0
	inc e
on0:	ld a,d
	cp 81h
	jr nz,on3
	ld a,e
	sub 40h
	cp 58h
	jr nc,on9
	push hl
	ld hl,sign1
on1:	add a,l
	ld l,a
	jr nc,on2
	inc h
on2:	ld a,(hl)
	pop hl
	or a
	ret
on3:	cp 82h
	jr nz,on5
	ld a,e
	cp 9Fh
	jr nc,on4
	sub 1Fh
	cp 61h
	jr c,on8
	dec a
on8:	or a
	ret
on4:	sub 9Fh
	jr on6
on5:	cp 83h
	jr nz,on9
	ld a,e
	cp 7Fh
	jr c,on7
	dec a			; (there's no 7Fh)
on7:	sub 40h
on6:	cp 56h
	jr nc,on9
	push hl
	ld hl,kana1
	add a,l
	ld l,a
	jr nc,on10
	inc h
on10:	ld a,(hl)
	pop hl
	or a
	ret m
	ld b,0DEh		; one of two sounds: the mark is behind it
	cp 2Fh
	jr nc,on11
	add a,20h
	inc b
on11:	add a,80h
	call put
	ld a,b
	or a
	ret
on9:	xor a
	ret
; What's like 20h to 7Eh, and 0A1h to 0DFh
asc2:	db 81h,40h,81h,49h,81h,68h,81h,94h
	db 81h,90h,81h,93h,81h,95h,81h,66h
	db 81h,69h,81h,6Ah,81h,96h,81h,7Bh
	db 81h,43h,81h,7Ch,81h,44h,81h,5Eh
	db 82h,4Fh,82h,50h,82h,51h,82h,52h
	db 82h,53h,82h,54h,82h,55h,82h,56h
	db 82h,57h,82h,58h,81h,46h,81h,47h
	db 81h,83h,81h,81h,81h,84h,81h,48h
	db 81h,97h,82h,60h,82h,61h,82h,62h
	db 82h,63h,82h,64h,82h,65h,82h,66h
	db 82h,67h,82h,68h,82h,69h,82h,6Ah
	db 82h,6Bh,82h,6Ch,82h,6Dh,82h,6Eh
	db 82h,6Fh,82h,70h,82h,71h,82h,72h
	db 82h,73h,82h,74h,82h,75h,82h,76h
	db 82h,77h,82h,78h,82h,79h,81h,6Dh
	db 81h,8Fh,81h,6Eh,81h,4Fh,81h,51h
	db 81h,65h,82h,81h,82h,82h,82h,83h
	db 82h,84h,82h,85h,82h,86h,82h,87h
	db 82h,88h,82h,89h,82h,8Ah,82h,8Bh
	db 82h,8Ch,82h,8Dh,82h,8Eh,82h,8Fh
	db 82h,90h,82h,91h,82h,92h,82h,93h
	db 82h,94h,82h,95h,82h,96h,82h,97h
	db 82h,98h,82h,99h,82h,9Ah,81h,6Fh
	db 81h,62h,81h,70h,81h,60h
kana2:	db 81h,42h,81h,75h,81h,76h,81h,41h
	db 81h,45h,83h,92h,83h,40h,83h,42h
	db 83h,44h,83h,46h,83h,48h,83h,83h
	db 83h,85h,83h,87h,83h,62h,81h,5Bh
	db 83h,41h,83h,43h,83h,45h,83h,47h
	db 83h,49h,83h,4Ah,83h,4Ch,83h,4Eh
	db 83h,50h,83h,52h,83h,54h,83h,56h
	db 83h,58h,83h,5Ah,83h,5Ch,83h,5Eh
	db 83h,60h,83h,63h,83h,65h,83h,67h
	db 83h,69h,83h,6Ah,83h,6Bh,83h,6Ch
	db 83h,6Dh,83h,6Eh,83h,71h,83h,74h
	db 83h,77h,83h,7Ah,83h,7Dh,83h,7Eh
	db 83h,80h,83h,81h,83h,82h,83h,84h
	db 83h,86h,83h,88h,83h,89h,83h,8Ah
	db 83h,8Bh,83h,8Ch,83h,8Dh,83h,8Fh
	db 83h,93h,81h,4Ah,81h,4Bh
; What's like 8140h to 8197h, 0 for none
sign1:	db 20h,0A4h,0A1h,2Ch,2Eh,0A5h,3Ah,3Bh
	db 3Fh,21h,0DEh,0DFh,00h,00h,00h,5Eh
	db 00h,5Fh,00h,00h,00h,00h,00h,00h
	db 00h,00h,00h,0B0h,2Dh,00h,2Fh,00h
	db 7Eh,00h,7Ch,00h,00h,60h,27h,00h
	db 22h,28h,29h,00h,00h,5Bh,5Dh,7Bh
	db 7Dh,00h,00h,00h,00h,0A2h,0A3h,00h
	db 00h,00h,00h,2Bh,2Dh,00h,00h,00h
	db 00h,3Dh,00h,3Ch,3Eh,00h,00h,00h
	db 00h,00h,00h,00h,00h,00h,00h,5Ch
	db 24h,00h,00h,25h,23h,26h,2Ah,40h
; Katakana from 8340h on, and hiragana from 829Fh: 80h less when there's a DEh behind it, 0A0h less with a DFh
kana1:	db 0A7h,0B1h,0A8h,0B2h,0A9h,0B3h,0AAh,0B4h
	db 0ABh,0B5h,0B6h,36h,0B7h,37h,0B8h,38h
	db 0B9h,39h,0BAh,3Ah,0BBh,3Bh,0BCh,3Ch
	db 0BDh,3Dh,0BEh,3Eh,0BFh,3Fh,0C0h,40h
	db 0C1h,41h,0AFh,0C2h,42h,0C3h,43h,0C4h
	db 44h,0C5h,0C6h,0C7h,0C8h,0C9h,0CAh,4Ah
	db 2Ah,0CBh,4Bh,2Bh,0CCh,4Ch,2Ch,0CDh
	db 4Dh,2Dh,0CEh,4Eh,2Eh,0CFh,0D0h,0D1h
	db 0D2h,0D3h,0ACh,0D4h,0ADh,0D5h,0AEh,0D6h
	db 0D7h,0D8h,0D9h,0DAh,0DBh,0DCh,0DCh,0B2h
	db 0B4h,0A6h,0DDh,4Dh,0B6h,0B9h
	include "kanjis.asm"
	ds 6000h-$,0FFh		; (the rest of the 32 KB is empty)
