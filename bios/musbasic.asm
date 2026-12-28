; arqMSX's open BIOS: MSX-MUSIC's BASIC, for the FM chip (YM2413). Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; The statements of the MSX-MUSIC Extended BASIC manual. How long notes are, and when a key goes up, was found by playing on
; a real one and looking at what the chip was sent.
; PLAY #2's strings are read as BASIC's own PLAY reads its: a bit of each in turn, into a queue for each that the interrupt
; empties. What the interrupt finds in a queue:
;	00-60	a note, and its length (2 bytes, in 16ths of a frame)
;	80-E0	the same, and after how long its key goes up (2 bytes)
;	7F	a rest, and its length
;	70	the rhythm: which sounds, which of them are loud, and a length
;	71-78	volume, voice, a register and what's for it, all strings start together from here, the PSG's envelope's shape and
;		its length, the volume of loud sounds, a note goes on for a length
WTAKES	equ 807			; what CALL MUSIC takes of the memory
CTR	equ 41			; a string's
NOTEEV	equ 60h
RESTEV	equ 7Fh
DRUMEV	equ 70h
VOLEV	equ 71h
VOICEEV	equ 72h
REGEV	equ 73h
MARKEV	equ 74h
SHAPEEV	equ 75h
ENVEV	equ 76h
LOUDEV	equ 77h
MOREEV	equ 78h
QUEUED	equ 216			; for all strings

; A string, from IY
SPTR	equ 0			; where it's read, and how much is left
SLEFT	equ 2
SDEEP	equ 3			; how many X are open, and where up to three before go on
SSTACK	equ 4
SLEN	equ 13			; L, Q, T and O
SQ	equ 14
STEMPO	equ 15
SOCT	equ 16
SKIND	equ 17			; 0 FM, 1 rhythm, 2 PSG
SCHAN	equ 18			; its first channel, and how many (the PSG's: its envelope's shape)
SCHANS	equ 19
SNOTE	equ 20			; the note that's been read and may go on yet (FFh: none), its length, and until its key goes up
SNLEN	equ 21
SNGATE	equ 23			; (FFFFh: with its end)
STIE	equ 25			; bit 0: & was read, 1: the note's start is in the queue already
STUP	equ 26			; how long each note in { } is, 0: outside
SRING	equ 28			; the queue, where it's written, and where it's read
SHEAD	equ 30
STAIL	equ 31
SCNT	equ 32			; the interrupt's: frames that are left, until the key goes up (FFFFh: no), and what goes on
SOFF	equ 34
SSTATE	equ 36			; bit 0 it plays, 1 it waits for the others, 2 what's behind this note was looked at
SVOL	equ 37			; (the PSG's: 10h its envelope)
SLOUD	equ 38
STEND	equ 39			; bit 0: all of it has been read, 1: its mark isn't written yet
SSIZE	equ 40			; its queue's size

; All of them, from IX
WCTR	equ 0
WRING	equ WCTR+12*CTR
WR20	equ WRING+QUEUED	; the chip's registers 2xh and 3xh
WR30	equ WR20+9
WPITCH	equ WR30+9		; each channel's pitch before PITCH and TRANSPOSE
WSHIFT	equ WPITCH+18		; its voice's
WOLDT	equ WSHIFT+18		; the interrupt's hook as it was
WVARS	equ WOLDT+5
WFM	equ 0			; behind WVARS: how many FM strings
WALL	equ 1			; and strings
WSIZE	equ 2			; each queue's size
WGO	equ 3			; PLAYs whose strings may start
WMODE	equ 4			; 1: with rhythm
WBGM	equ 5
WTUNE	equ 6			; PITCH and TRANSPOSE
WTRANS	equ 8
WTEMPER	equ 10
WKEYS	equ 11			; register 0Eh
WDRUMS	equ 12			; 36h to 38h
WTEXT	equ 15			; where BASIC goes on
WNEED	equ 17			; (strings that were given)
WOWN	equ 18			; voice 63: 8 bytes for the chip, and its shift
WSRC	equ 28			; a voice on its way to the chip, 8 bytes and its shift
WWAVE	equ 38			; a note on its way to its channels
WLAST	equ 40			; (WVARS+WLAST is WTAKES)

BASERR	equ 406Fh
BASNEW	equ 4601h
BASCHR	equ 4666h
BASEVAL	equ 4C64h
BASBYTE	equ 521Ch
BASWORD	equ 542Fh
BASVAR	equ 5EA4h
BASCLR	equ 629Ah
BASMAX	equ 7E6Bh
PROCNAM	equ 0FD89h
VALTYPE	equ 0F663h
DACC	equ 0F7F6h
HTIMER	equ 0FD9Fh
HPLAYS	equ 0FFC5h

; --- What's called of BASIC's: IX the address. IX and IY are lost, and the interrupts on
cbas:	call 0159h
	ei
	ret
chr:	push ix
	push iy
	ld ix,BASCHR
	call cbas
	pop iy
	pop ix
	ret
; The character at HL once more, less spaces: Z at the statement's end
cur:	dec hl
	jr chr
; The character behind the call has to be at HL
need:
	call cur
	ex (sp),hl
	cp (hl)
	inc hl
	ex (sp),hl
	jp nz,esyn
	jr chr
byte:	push ix
	push iy
	ld ix,BASBYTE
	call cbas
	pop iy
	pop ix
	ret
word:	push ix
	push iy
	ld ix,BASWORD
	call cbas
	pop iy
	pop ix
	ret
esyn:	ld e,2
	jr err
; What isn't allowed is STOPM, too
efc:	call work
	call nz,stopall
	ld e,5
	jr err
etype:	ld e,13
err:	ld ix,BASERR
	jp 0159h

; IX: the memory. NZ when CALL MUSIC has been
work:	push hl
	push de
	push bc
	push af
	call entry
	dec hl			; (page 0's word is this one's, page 1's is INIOPL's)
	ld a,(hl)
	dec hl
	ld l,(hl)
	ld h,a
	push hl
	pop ix
	pop bc
	or l
	ld a,b
	pop bc
	pop de
	pop hl
	ret
; IY: string A
string:	push hl
	push de
	push af
	push ix
	pop iy
	ld de,CTR
sg1:	or a
	jr z,sg2
	add iy,de
	dec a
	jr sg1
sg2:	pop af
	pop de
	pop hl
	ret
; HL: IX and the word behind the call. DE isn't kept
at:	pop hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	push hl
	push ix
	pop hl
	add hl,de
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
	ld ix,music		; before CALL MUSIC there's only that
	push ix
	ex (sp),hl
	or a
	sbc hl,de
	pop hl
	jr z,st5
	call work
	jr nz,st5
st6:	scf
	ret
st5:	call work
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
	jr st6
callnames:	db "MUSIC",0
	dw music
	db "PLAY",0
	dw callplay
	db "VOICE",0
	dw callvoice
	db "VOICECOPY",0
	dw voicecopy
	db "PITCH",0
	dw setpitch
	db "TRANSPOSE",0
	dw transpose
	db "TEMPER",0
	dw temper
	db "BGM",0
	dw bgm
	db "STOPM",0
	dw stopm
	db "AUDREG",0
	dw audreg
	db "CONVA",0
	dw efc
	db "CONVP",0
	dw efc
	db "COPYPCM",0
	dw efc
	db "LOADPCM",0
	dw efc
	db "PCMFREQ",0
	dw efc
	db "PCMVOL",0
	dw efc
	db "PLAYPCM",0
	dw efc
	db "RECPCM",0
	dw efc
	db "SAVEPCM",0
	dw efc
	db "SETPCM",0
	dw efc
	db "INMK",0
	dw efc
	db "KEYON",0
	dw efc
	db "KEYOFF",0
	dw efc
	db "MKPCM",0
	dw efc
	db "MKTEMPO",0
	dw efc
	db "MKVEL",0
	dw efc
	db "MKVOICE",0
	dw efc
	db "MKVOL",0
	dw efc
	db "MKSTAT",0
	dw efc
	db "APPENDMK",0
	dw efc
	db "CONTMK",0
	dw efc
	db "PLAYMK",0
	dw efc
	db "RECMK",0
	dw efc
	db "RECMOD",0
	dw efc
	db "SYNTHE",0
	dw efc
	db "APEEK",0
	dw efc
	db "APOKE",0
	dw efc
	db 0
; A statement's end: HL is behind it
done:	call cur
	jp nz,esyn
	or a
	ret

; --- CALL MUSIC [(mode, 0, channels of each string...)]
PMODE	equ PROCNAM
PCOUNT	equ PROCNAM+1
PCHANS	equ PROCNAM+2		; nine
PTEXT	equ PROCNAM+12
NOWHERE	equ 0F530h		; the end of BASIC's line buffer: code for when neither page 1 nor the stack stays
music:	ex de,hl
	ld hl,plainm
	ld bc,5
	push de
	ld de,PROCNAM
	ldir
	pop hl
	call cur
	jr z,mu5
	call need
	db '('
	call byte
	cp 2
	jp nc,efc
	ld (PMODE),a
	call cur
	cp ')'
	jr z,mu4
	call need
	db ','
	call byte
	or a
	jp nz,efc
	call cur
	cp ')'
	jr z,mu4
	xor a
	ld (PCOUNT),a
mu1:	ld a,(PCOUNT)
	cp 9
	jr nc,mu4
	call need
	db ','
	call byte
	or a
	jp z,efc
	cp 10
	jp nc,efc
	push hl
	ld hl,PCOUNT
	ld e,(hl)
	inc (hl)
	inc hl
	ld d,0
	add hl,de
	ld (hl),a
	pop hl
	call cur
	cp ')'
	jr nz,mu1
mu4:	call need
	db ')'
	jp nz,esyn
mu5:	push hl			; no more than there are
	ld hl,PCHANS
	ld a,(PCOUNT)
	ld b,a
	xor a
mu6:	add a,(hl)
	inc hl
	djnz mu6
	ld b,a
	ld a,(PMODE)
	or a
	ld a,9
	jr z,mu7
	ld a,6
mu7:	cp b
	jp c,efc
	pop hl
	ld (PTEXT),hl
	call work
	jr nz,mu8
	ld hl,(0FC4Ah)		; the first time: the memory's end is lower from now on
	ld de,-WTAKES
	add hl,de
	ld (0FC4Ah),hl
	jr mu9
mu8:	call stopall
mu9:	call myslot
	ld hl,moveb
	ld de,NOWHERE
	ld bc,movee-moveb
	push af
	ldir
	pop af
	ld (NOWHERE+mb1+1-moveb),a
	jp NOWHERE
plainm:	db 1,3,1,1,1
; There: the files' buffers and the stack move, and BASIC's variables are cleared
moveb:	ld a,(EXPTAB)
	ld h,40h
	call 24h
	ei
	ld a,(0F85Fh)
	call BASMAX
	call BASCLR
mb1:	ld a,0
	ld h,40h
	call 24h
	jp mu10
movee:
; This ROM's slot
myslot:	in a,(0A8h)
	rrca
	rrca
	and 3
	ld c,a
	ld b,0
	ld hl,EXPTAB
	add hl,bc
	ld a,(hl)
	and 80h
	jr z,my1
	inc hl
	inc hl
	inc hl
	inc hl
	ld a,(hl)
	and 0Ch
	or 80h
my1:	or c
	ret
mu10:	call work
	jr nz,mu12
	call entry
	dec hl
	ld de,(0FC4Ah)
	ld (hl),d
	dec hl
	ld (hl),e
	push de
	pop ix
	ld hl,HTIMER		; the interrupt's hook, with what was there behind it, and PLAY's
	push ix
	ex (sp),hl
	ld de,WOLDT
	add hl,de
	ex de,hl
	pop hl
	di
	push hl
	ld bc,5
	ldir
	pop hl
	ld bc,ontimer
	call sethook
	ld hl,HPLAYS
	ld bc,onplay
	call sethook
	jr mu13
mu12:	di
mu13:	ld hl,(PTEXT)
	push hl
	push ix			; all of it 0, but for the hook
	pop hl
	ld d,h
	ld e,l
	inc de
	ld bc,WOLDT-1
	ld (hl),0
	ldir
	call at
	dw WVARS
	ld d,h
	ld e,l
	inc de
	ld bc,WLAST-1
	ld (hl),0
	ldir
	push ix
	pop iy
	ld de,WVARS
	add iy,de
	pop hl
	ld (iy+WTEXT),l
	ld (iy+WTEXT+1),h
	ld (iy+WTEMPER),9
	ld (iy+WBGM),1
	ld a,(PMODE)
	ld (iy+WMODE),a
	ld e,a
	ld a,(PCOUNT)
	ld (iy+WFM),a
	add a,e
	add a,3
	ld (iy+WALL),a
	ld b,0			; each queue's part
	ld c,a
	ld hl,QUEUED
mu14:	or a
	sbc hl,bc
	jr c,mu15
	inc (iy+WSIZE)
	jr mu14
mu15:	ld a,(iy+WSIZE)
	cp 51
	jr c,mu20
	ld a,51
mu20:	ld l,a
	ld h,0
	push hl
	call at
	dw WRING
	pop de
	ld b,(iy+WALL)
	ld c,0			; which string, and in A' the next channel
	push ix
	pop iy
	xor a
	ex af,af'
mu16:	ld (iy+SRING),l
	ld (iy+SRING+1),h
	ld (iy+SSIZE),e
	add hl,de
	push hl
	call atfirst
	ld a,(PCOUNT)
	dec a
	cp c
	jr c,mu17
	push de			; an FM string: so many channels
	ld hl,PCHANS
	ld e,c
	ld d,0
	add hl,de
	pop de
	ex af,af'
	ld (iy+SCHAN),a
	add a,(hl)
	ex af,af'
	ld a,(hl)
	ld (iy+SCHANS),a
	jr mu19
mu17:	ld a,(PCOUNT)
	sub c			; 1 for the rhythm's, if there is one
	ld hl,PMODE
	add a,(hl)
	cp 1
	jr nz,mu18
	ld (iy+SKIND),1
	ld (iy+SVOL),1
	jr mu19
mu18:	neg			; the PSG's: 0 to 2
	ld (iy+SKIND),2
	ld (iy+SCHAN),a
mu19:	push de
	ld de,CTR
	add iy,de
	pop de
	pop hl
	inc c
	djnz mu16
	ld a,63			; voice 63 is the ROM's still
	call voiceat
	push hl
	call at
	dw WVARS+WOWN
	ex de,hl
	pop hl
	ld bc,8
	ldir
	xor a			; (its shift)
	ld (de),a
	inc de
	ld (de),a
	ld a,8
	ld e,0
	call psg
	inc a
	call psg
	inc a
	call psg
	ld a,7
	ld e,0B8h
	call psg
	call chipon
	ei
	call work
	call at
	dw WVARS+WTEXT
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	jr leave2
; Back to BASIC's next statement, HL
leave:	ld sp,(0F6B1h)
leave2:	push hl
	ld hl,backb
	ld de,NOWHERE
	ld bc,backe-backb
	ldir
	pop hl
	ld (NOWHERE+bk1+1-backb),hl
	jp NOWHERE
backb:	ld a,(EXPTAB)
	ld h,40h
	call 24h
	ei
bk1:	ld hl,0
	jp BASNEW
backe:
sethook:
	ld (hl),0F7h
	inc hl
	push bc
	push hl
	call myslot
	pop hl
	pop bc
	ld (hl),a
	inc hl
	ld (hl),c
	inc hl
	ld (hl),b
	inc hl
	ld (hl),0C9h
	ret
; The chip as CALL MUSIC leaves it
chipon:	ld a,0Eh
	ld e,0
	call wrtopl
	inc a
	call wrtopl
	ld a,20h
co1:	call wrtopl
	inc a
	cp 29h
	jr nz,co1
	ld a,10h
co2:	call wrtopl
	inc a
	cp 19h
	jr nz,co2
	call at			; every channel's voice is piano 1
	dw WR30
	ld b,9
	ld a,30h
co3:	ld (hl),33h
	ld e,(hl)
	call wrtopl
	inc hl
	inc a
	djnz co3
	push ix
	pop iy
	ld de,WVARS
	add iy,de
	ld a,(iy+WMODE)
	or a
	ret z
	ld (iy+WKEYS),20h
	ld hl,drumregs
co4:	ld a,(hl)
	inc hl
	or a
	jr z,co5
	ld e,(hl)
	inc hl
	call wrtopl
	jr co4
co5:	ld (iy+WDRUMS),1
	ld (iy+WDRUMS+1),11h
	ld (iy+WDRUMS+2),11h
	jp drumvol
drumregs: db 16h,20h,17h,50h,18h,0C0h,26h,5,27h,5,28h,1,0Eh,20h,0
; 36h to 38h, from IY's WDRUMS
drumvol: ld a,36h
	ld e,(iy+WDRUMS)
	call wrtopl
	inc a
	ld e,(iy+WDRUMS+1)
	call wrtopl
	inc a
	ld e,(iy+WDRUMS+2)
	jp wrtopl

; IY's L, Q, T, O and V as they are at first
atfirst:	ld (iy+SLEN),4
	ld (iy+SQ),8
	ld (iy+STEMPO),120
	ld (iy+SOCT),4
	ld (iy+SVOL),88h
	ld (iy+SLOUD),0
	ld (iy+SNOTE),0FFh
	ld (iy+SCNT),0
	ld (iy+SCNT+1),0
	ret
firstvol: ld a,(iy+SKIND)	; the rhythm's V has other numbers, and FM's is in the chip's registers
	dec a
	jr nz,pv1
	ld (iy+SVOL),1
	ret
pv1:	inc a
	ret nz
	ld a,3
	ld de,nx20
	jp each
; All of it stops at once, and what the strings said about it is forgotten
stopall:
	di
	push hl
	push ix
	pop iy
	call at
	dw WVARS+WALL
	ld b,(hl)
sa1:	push bc
	call letup
	bit 1,(iy+SKIND)
	call nz,psgfree
	ld (iy+SSTATE),0
	call atfirst
	call firstvol
	ld (iy+SHEAD),0
	ld (iy+STAIL),0
	ld de,CTR
	add iy,de
	pop bc
	djnz sa1
	call at
	dw WVARS+WGO
	ld (hl),0
	call at
	dw WVARS+WMODE
	bit 0,(hl)
	ld a,0Eh
	ld e,20h
	call nz,wrtopl
	call at
	dw WVARS+WKEYS
	ld (hl),20h
	pop hl
	ei
	ret

; --- The others
stopm:	call done
	call stopall
	or a
	ret
one:	call need		; (a number)
	db '('
	jp word
bgm:	call one
	ld a,d
	or a
	jp nz,efc
	ld a,e
	cp 2
	jp nc,efc
	push de
	call close
	pop bc
	push hl
	call at
	dw WVARS+WBGM
	ld (hl),c
	pop hl
	or a
	ret
close:	call need
	db ')'
	jp nz,esyn
	ret
temper:	call one
	ld a,d
	or a
	jp nz,efc
	ld a,e
	cp 22
	jp nc,efc
	push de
	call close
	pop bc
	push hl
	call at
	dw WVARS+WTEMPER
	ld (hl),c
	pop hl
	or a
	ret
; What's behind PITCH's and TRANSPOSE's number: another that says nothing here
other:	call cur
	cp ','
	jr nz,close
	call need
	db ','
	push de
	call word
	pop de
	jr close
setpitch:	call one
	push hl
	ld hl,-410
	add hl,de
	ex de,hl
	ld hl,-50
	add hl,de
	jp c,efc
	pop hl
	call other
	push hl
	ld hl,fmpitch
	add hl,de
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld bc,WTUNE
	jr tr3
transpose:
	call one
	push hl
	ld hl,12799		; within 12799 cents
	add hl,de
	ld bc,-25599
	add hl,bc
	jp c,efc
	pop hl
	call other
	push hl
	bit 7,d
	push af
	jr z,tr1
	xor a
	sub e
	ld e,a
	sbc a,a
	sub d
	ld d,a
tr1:	ld h,d			; times 64
	ld l,e
	xor a
	ld b,6
tr2:	add hl,hl
	rla
	djnz tr2
	ld de,25
	call divide
	ex de,hl
	pop af
	jr z,tr4
	xor a
	sub e
	ld e,a
	sbc a,a
	sub d
	ld d,a
tr4:	ld bc,WTRANS
tr3:	push de
	push bc
	call at
	dw WVARS
	pop bc
	add hl,bc
	pop de
	di
	ld (hl),e
	inc hl
	ld (hl),d
	ld c,0			; what sounds changes too
tr5:	call at
	dw WR20
	ld b,0
	add hl,bc
	bit 4,(hl)
	call nz,sound
	inc c
	ld a,c
	cp 9
	jr nz,tr5
	pop hl
	ei
	or a
	ret
; AHL by DE, in HL
divide:	push bc
	ld c,a
	ld a,h
	ld b,l			; CAB
	ld hl,0
	push ix
	ld ixl,24
dv1:	sla b
	rla
	rl c
	adc hl,hl
	jr c,dv3
	sbc hl,de
	jr nc,dv2
	add hl,de
	jr dv4
dv3:	or a
	sbc hl,de
dv2:	inc b
dv4:	dec ixl
	jr nz,dv1
	pop ix
	ld h,a
	ld l,b
	pop bc
	ret
audreg:	call one
	ld a,d
	or a
	jp nz,efc
	ld a,e
	cp 40h
	jp nc,efc
	push af
	call need
	db ','
	call byte
	pop bc
	ld c,a
	push bc
	call cur
	cp ','
	jp z,efc
	call close
	pop bc
	ld a,b
	ld e,c
	di
	call reg
	ei
	or a
	ret
; E to the register A, whose copy knows. HL stays
reg:	call wrtopl
	push hl
	ld c,a
	push de
	sub 20h
	cp 9
	jr nc,rg1
	call at
	dw WR20
	jr rg2
rg1:	sub 10h
	cp 9
	jr nc,rg3
	call at
	dw WR30
	ld e,a			; the volume stays what V said, from the next note on
	ld d,0
	add hl,de
	pop de
	ld a,(hl)
	xor e
	and 0Fh
	xor e
	ld (hl),a
	pop hl
	ret
rg2:	ld e,a
	ld d,0
	add hl,de
	pop de
	ld (hl),e
	pop hl
	ret
rg3:	pop de
	pop hl
	ret
; CALL PLAY(string,variable)
callplay:
	call one
	ld a,d
	or a
	jp nz,efc
	push hl
	push de
	call at
	dw WVARS+WALL
	pop de
	ld a,(hl)
	pop hl
	cp e
	jp c,efc
	push de
	call need
	db ','
	call var
	ld a,(VALTYPE)
	cp 3
	jp z,etype
	push de
	call close
	pop de
	pop bc
	push hl
	push de
	ld a,c
	or a
	jr z,cp1
	dec a
	call string
	call busy
	jr cp3
cp1:	call allbusy
cp3:	pop hl
	ld bc,0			; an integer, or a number that starts with C110h for -1
	jr z,cp4
	dec bc
cp4:	ld a,(VALTYPE)
	cp 2
	jr z,cp6
	push hl
	ld e,a
cp5:	ld (hl),0
	inc hl
	dec e
	jr nz,cp5
	pop hl
	ld a,b
	or a
	jr z,cp7
	ld bc,10C1h
cp6:	ld (hl),c
	inc hl
	ld (hl),b
cp7:	pop hl
	or a
	ret
; NZ while IY's string plays or has more to
busy:	ld a,(iy+SSTATE)
	and 3
	ret nz
	ld a,(iy+SHEAD)
	cp (iy+STAIL)
	ret
allbusy: call at
	dw WVARS+WALL
	ld b,(hl)
	xor a
ab1:	push af
	call string
	call busy
	jr nz,ab2
	pop af
	inc a
	djnz ab1
	xor a
	ret
ab2:	pop af
	or 1
	ret
; The variable at HL: DE where it is
var:	push ix
	push iy
	ld ix,BASVAR
	call cbas
	pop iy
	pop ix
	ret

; A sound register of the PSG: E to A
psg:	out (0A0h),a
	push af
	ld a,e
	out (0A1h),a
	pop af
	ret

; --- Voices
; CALL VOICE([@n or an array],...): a channel's each
callvoice:	call need
	db '('
	jp z,esyn
	cp ')'
	jp z,esyn
	ld c,0
vo1:	call cur
	jp z,esyn
	cp ','
	jr z,vo4
	cp ')'
	jr z,vo5
	ld b,a
	ld a,c
	cp 9
	jp nc,efc
	ld a,b
	push bc
	cp '@'
	jr nz,vo2
	call chr
	call byte
	cp 64
	jp nc,efc
	pop bc
	push hl
	di
	call setvoice
	ei
	pop hl
	jr vo3
vo2:	call array
	pop bc
	push hl
	push bc
	di
	call tochip
	call at
	dw WVARS+WSRC
	pop bc
	call ownvoice
	ei
	pop hl
vo3:	call cur
	cp ')'
	jr z,vo5
	cp ','
	jp nz,esyn
vo4:	inc c
	call chr
	jr vo1
vo5:	call chr
	jp nz,esyn
	or a
	ret
; CALL VOICE COPY(@n or an array,@63 or an array)
voicecopy:
	call need
	db '('
	cp '@'
	jr nz,vc1
	call chr
	call byte
	cp 64
	jp nc,efc
	push hl
	push af
	call chipvoice
	pop bc
	jp c,efc		; (the chip's own can't be)
	ld a,b
	di
	call source
	pop hl
	jr vc2
vc1:	call array
	push hl
	di
	call tochip
	pop hl
vc2:	push hl
	call at
	dw WVARS+WSRC
	ld de,NOWHERE
	ld bc,10
	ldir
	ei
	pop hl
	call need
	db ','
	cp '@'
	jr nz,vc3
	call chr
	call byte
	cp 63
	jp nz,efc
	call close
	push hl
	call at
	dw WVARS+WOWN
	ex de,hl
	ld hl,NOWHERE
	ld bc,10
	ldir
	pop hl
	or a
	ret
vc3:	call array
	push de
	call close
	pop de
	push hl
	ld hl,NOWHERE		; its 32 bytes
	push de
	ld b,8			; no name
	ld a,' '
vc4:	ld (de),a
	inc de
	djnz vc4
	ld b,24
	xor a
vc5:	ld (de),a
	inc de
	djnz vc5
	pop de
	push de
	pop ix
	ld a,(hl)
	ld (ix+16),a
	inc hl
	ld a,(hl)
	ld (ix+24),a
	inc hl
	ld a,(hl)
	ld (ix+17),a
	inc hl
	ld a,(hl)
	and 7
	add a,a
	ld (ix+10),a
	ld a,(hl)
	and 0C0h
	ld (ix+25),a
	inc hl
	ld a,(hl)
	ld (ix+18),a
	inc hl
	ld a,(hl)
	ld (ix+26),a
	inc hl
	ld a,(hl)
	ld (ix+19),a
	inc hl
	ld a,(hl)
	ld (ix+27),a
	inc hl
	ld a,(hl)
	ld (ix+8),a
	inc hl
	ld a,(hl)
	ld (ix+9),a
	pop hl
	or a
	ret
; An array's 32 bytes at DE as the chip has them, to WSRC
tochip:	push ix
	push de
	call at
	dw WVARS+WSRC
	pop ix
	ld a,(ix+16)
	ld (hl),a
	inc hl
	ld a,(ix+24)
	ld (hl),a
	inc hl
	ld a,(ix+17)
	ld (hl),a
	inc hl
	ld a,(ix+10)
	rrca
	and 7
	ld c,a
	ld a,(ix+25)
	and 0C0h
	or c
	ld (hl),a
	inc hl
	ld a,(ix+18)
	ld (hl),a
	inc hl
	ld a,(ix+26)
	ld (hl),a
	inc hl
	ld a,(ix+19)
	ld (hl),a
	inc hl
	ld a,(ix+27)
	ld (hl),a
	inc hl
	ld a,(ix+8)
	ld (hl),a
	inc hl
	ld a,(ix+9)
	ld (hl),a
	pop ix
	ret
; The array whose name is at HL: DE its data, at least 32 bytes
array:	call cur
	call letter
	jp c,esyn
	ld c,a
	ld b,0
	call chr
	call letter
	jr nc,ar1
	cp '0'
	jr c,ar3
	cp '9'+1
	jr nc,ar3
ar1:	ld b,a
ar2:	call chr		; (more of the name says nothing)
	call letter
	jr nc,ar2
	cp '0'
	jr c,ar3
	cp '9'+1
	jr c,ar2
ar3:	push hl
	ld e,2
	cp '%'
	jr z,ar4
	inc e
	cp '$'
	jr z,ar4
	inc e
	cp '!'
	jr z,ar4
	ld e,8
	cp '#'
	jr z,ar4
	ld hl,0F6CAh-'A'	; DEFINT and so on
	ld a,l
	add a,c
	ld l,a
	jr nc,ar5
	inc h
ar5:	ld e,(hl)
	pop hl
	jr ar6
ar4:	pop hl
	call chr
ar6:	push hl
	ld a,e
	cp 3
	jp z,etype
	ld hl,(0F6C4h)		; the arrays, up to F6C6h's
ar7:	ld de,(0F6C6h)
	push hl
	or a
	sbc hl,de
	pop hl
	jp nc,efc
	push af
	xor (hl)
	inc hl
	ld d,a
	ld a,(hl)
	inc hl
	xor c
	or d
	ld d,a
	ld a,(hl)
	inc hl
	xor b
	or d
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	jr z,ar8
	add hl,de
	pop af
	jr ar7
ar8:	pop af
	ld a,(hl)		; how many dimensions
	inc hl
	add a,a
	inc a
	push bc
	ld c,a
	ld b,0
	ex de,hl
	or a
	sbc hl,bc		; the data's size
	ld bc,32
	sbc hl,bc
	pop bc
	jp c,efc
	ld l,a
	ld h,0
	dec hl
	add hl,de
	ex de,hl
	pop hl
	ret
letter:	cp 'a'
	jr c,lt1
	and 0DFh
lt1:	cp 'A'
	ret c
	cp 'Z'+1
	ccf
	ret
; The chip's own instrument for voice A, in A: carry if it has one
chipvoice:
	ld hl,chips
	ld b,15
cv1:	cp (hl)
	jr z,cv2
	inc hl
	djnz cv1
	or a
	ret
cv2:	ld a,16
	sub b
	scf
	ret
chips:	db 2,10,0,3,4,5,6,9,48,24,14,16,23,33,12
; Channel C (its register's copy, too) has voice A
setvoice:
	push af
	push bc
	call chipvoice
	pop bc
	jr nc,sv1
	pop de
	ld hl,0
	jr sv3
sv1:	pop af
	push bc
	call source
	call at
	dw WVARS+WSRC
	pop bc
; The voice at HL, of 10 bytes
ownvoice:
	push bc
	push hl
	call down8
	pop hl
	ld bc,8
	add hl,bc
	pop bc
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	xor a
sv3:	push hl			; its instrument in A
	add a,a
	add a,a
	add a,a
	add a,a
	push af
	call at
	dw WR30
	ld b,0
	add hl,bc
	pop de
	ld a,(hl)
	and 0Fh
	or d
	ld (hl),a
	ld e,a
	ld a,30h
	add a,c
	call wrtopl
	call at
	dw WSHIFT
	add hl,bc
	add hl,bc
	pop de
	ld (hl),e
	inc hl
	ld (hl),d
	ret
; Voice A to WSRC
source:	push af
	call at
	dw WVARS+WSRC
	pop af
	push hl
	cp 63
	jr nz,so1
	call at
	dw WVARS+WOWN
	pop de
	ld bc,10
	ldir
	ret
so1:	call voiceat
	pop de
	push de
	ld bc,8
	ldir
	pop hl
	inc hl
	ld a,(hl)		; the carrier's multiple of the note is made up for
	and 0Fh
	ld c,a
	xor a
	ld (de),a
	inc de
	ld hl,multis
	add hl,bc
	ld a,(hl)
	ld (de),a
	ret
multis:	db 12,0,0F4h,0EDh,0E8h,0,0,0,0,0,0,0,0,0,0,0	; (from 5 on they're no notes)

; --- PLAY #
onplay:	push af
	push hl
	call cur
	cp '#'
	jr z,pl1
	pop hl
	pop af
	ret
pl1:	call chr
	call byte
	or a
	jr nz,pl2
	call need		; PLAY #0 is PLAY
	db ','
	pop de
	pop de
	ret
pl2:	cp 2
	jr z,pl3
	cp 3
	jp nz,efc
pl3:	call need
	db ','
	ld e,24
	jp z,err
	call work
	push hl
	call at
	dw WVARS+WALL
	ld b,(hl)
	xor a
pl4:	call string		; nothing to say for any yet
	ld (iy+SLEFT),0
	ld (iy+SDEEP),0
	ld (iy+SSTACK),0
	ld (iy+SSTACK+1),0
	ld (iy+SNOTE),0FFh
	ld (iy+STIE),0
	ld (iy+STUP),0
	ld (iy+STUP+1),0
	ld (iy+STEND),2
	inc a
	djnz pl4
	pop hl
	ld c,0
pl5:	call cur
	jr z,pl9
	cp ','
	jr z,pl8
	push hl
	call at
	dw WVARS+WALL
	ld a,c
	cp (hl)
	pop hl
	jp nc,esyn
	call string
	push bc
	push ix
	push iy
	ld ix,BASEVAL
	call cbas
	pop iy
	pop ix
	ld a,(VALTYPE)
	cp 3
	jp nz,etype
	push hl
	ld hl,(DACC+2)
	ld (iy+SSTACK),l
	ld (iy+SSTACK+1),h
	call text
	ld hl,(0F6C2h)		; what's written in the program isn't kept: BASIC has room for ten
	or a
	sbc hl,de
	jr c,pl6
	call letgostr
	ld (iy+SSTACK),0
	ld (iy+SSTACK+1),0
pl6:	pop hl
	pop bc
	call cur
	jr z,pl9
	cp ','
	jp nz,esyn
pl8:	inc c
	call chr
	jr pl5
pl9:	push hl
	call at
	dw WVARS+WTEXT
	pop de
	ld (hl),e
	inc hl
	ld (hl),d
	call at
	dw WVARS+WNEED
	ld (hl),1
	call at
	dw WVARS+WALL
	ld a,(hl)
pl10:	dec a			; those that BASIC had to keep, from the last
	call string
	push af
	ld l,(iy+SSTACK)
	ld h,(iy+SSTACK+1)
	ld a,h
	or l
	jr z,pl11
	push hl
	ld (DACC+2),hl
	ld a,3
	ld (VALTYPE),a
	call letgostr
	pop hl
	call text
pl11:	pop af
	jr nz,pl10
; They're read, something of each in turn
pl12:	call at
	dw WVARS+WALL
	ld b,(hl)
	ld de,0			; D: one isn't at its end, E: something was read
	xor a
pl13:	push af
	push bc
	push de
	call string
	bit 0,(iy+STEND)
	jr nz,pl15
	call space
	pop de
	ld d,1
	push de
	cp 8
	jr c,pl15
	call step
	pop de
	ld e,1
	push de
pl15:	pop de
	pop bc
	pop af
	inc a
	djnz pl13
	ld a,d
	or a
	jr z,pl16
	ld a,e
	or a
	jr nz,pl12
	call go			; all queues are full
	halt
	ld a,(0FC9Bh)		; CTRL and STOP
	cp 3
	jr nz,pl12
pl17:	call stopall
	jr pl20
pl16:	call go
	call at
	dw WVARS+WBGM
	bit 0,(hl)
	jr nz,pl20
pl18:	call allbusy
	jr z,pl20
	halt
	ld a,(0FC9Bh)
	cp 3
	jr nz,pl18
	jr pl17
pl20:	call at
	dw WVARS+WTEXT
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	jp leave
; These strings may start, when all from before have ended
go:	call at
	dw WVARS+WNEED
	ld a,(hl)
	ld (hl),0
	push af
	call at
	dw WVARS+WGO
	pop af
	di
	add a,(hl)
	ld (hl),a
	ei
	ret
; IY's text, from what BASIC has at HL
text:	ld a,(hl)
	ld (iy+SLEFT),a
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld (iy+SPTR),e
	ld (iy+SPTR+1),d
	ret
letgostr:
	push ix
	push iy
	ld ix,67D0h
	call cbas
	pop iy
	pop ix
	ret
; A: how many bytes IY's queue has room for
space:	ld a,(iy+SHEAD)
	sub (iy+STAIL)
	jr nc,sc1
	add a,(iy+SSIZE)
sc1:	cpl
	add a,(iy+SSIZE)
	ret
; A to the queue. All but the flags stay
put:	push hl
	push de
	ld e,(iy+SHEAD)
	ld d,0
	ld l,(iy+SRING)
	ld h,(iy+SRING+1)
	add hl,de
	ld (hl),a
	ld d,a
	inc e
	ld a,e
	cp (iy+SSIZE)
	jr c,pu1
	xor a
pu1:	ld (iy+SHEAD),a
	ld a,d
	pop de
	pop hl
	ret
; A and E to it, A and HL
put2:	di
	call put
	ld a,e
pt1:	call put
	ei
	ret
puthl:	di
	call put
	ld a,l
	call put
	ld a,h
	jr pt1

; --- Reading a string
; The next character in A, a capital, without spaces: Z at the end
getc:	ld a,(iy+SLEFT)
	or a
	jr z,gc2
	call take
	cp ' '
	jr z,getc
	cp 'a'
	jr c,gc1
	cp 'z'+1
	jr nc,gc1
	sub 20h
gc1:	or a
	jr z,getc
	ret
gc2:	ld a,(iy+SDEEP)		; what X was in goes on
	or a
	ret z
	dec (iy+SDEEP)
	ld a,(iy+SSTACK)
	ld (iy+SLEFT),a
	ld a,(iy+SSTACK+1)
	ld (iy+SPTR),a
	ld a,(iy+SSTACK+2)
	ld (iy+SPTR+1),a
	push iy
	pop hl
	ld de,SSTACK
	add hl,de
	ld d,h
	ld e,l
	inc hl
	inc hl
	inc hl
	ld bc,6
	ldir
	jr getc
take:	ld l,(iy+SPTR)
	ld h,(iy+SPTR+1)
	ld a,(hl)
	inc hl
	ld (iy+SPTR),l
	ld (iy+SPTR+1),h
	dec (iy+SLEFT)
	ret
; What's next, and isn't taken: 0 at the end
peek:	ld a,(iy+SLEFT)
	or a
	ret z
	ld l,(iy+SPTR)
	ld h,(iy+SPTR+1)
	ld a,(hl)
	cp ' '
	jr z,pk1
	cp 'a'
	ret c
	cp 'z'+1
	ret nc
	sub 20h
	ret
pk1:	call take
	jr peek
; A number, or =variable;: DE, and carry when there's none
number:	call peek
	cp '='
	jr z,nu3
	call digit
	ret c
	ld de,0
nu1:	push de
	call take
	sub '0'
	pop hl
	ld c,a
	ld b,0
	ld d,h
	ld e,l
	add hl,hl
	jp c,efc
	add hl,hl
	jp c,efc
	add hl,de
	jp c,efc
	add hl,hl
	jp c,efc
	add hl,bc
	jp c,efc
	ex de,hl
	push de
	call peek
	pop de
	call digit
	jr nc,nu1
	or a
	ret
nu3:	call take
	call variable
	ld a,(VALTYPE)
	cp 3
	jp z,etype
	ld c,a
	ld b,0
	ex de,hl
	ld de,DACC
	cp 2
	jr nz,nu4
	inc de
	inc de
nu4:	ldir
	ld a,(VALTYPE)
	cp 2
	jr z,nu6
	ld a,(DACC)		; below 0, and 30000 and more, are too much
	cp 45h
	jr c,nu5
	bit 7,a
	jp nz,efc
	cp 45h
	jp nz,efc
	ld a,(DACC+1)
	cp 30h
	jp nc,efc
nu5:	ld a,(DACC)		; its decimal digits before the point, two in a byte
	ld de,0
	sub 40h
	jr c,nu9
	jr z,nu9
	ld b,a
	ld hl,DACC+1
nu7:	xor a
	rld
	push hl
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
	dec b
	jr z,nu9
	xor a
	rld
	push hl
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
	inc hl
	djnz nu7
nu9:	or a
	ret
nu6:	ld de,(DACC+2)
	bit 7,d
	jp nz,efc
	or a
	ret
digit:	cp '0'
	ret c
	cp '9'+1
	ccf
	ret
; The variable that's named next, up to its ;: DE as PTRGET says
variable:
	ld l,(iy+SPTR)
	ld h,(iy+SPTR+1)
	push hl
	call var
	pop bc
	push de
	push hl
	or a
	sbc hl,bc
	ld a,h
	or a
	jp nz,efc
	ld a,(iy+SLEFT)
	sub l
	jp c,efc
	ld (iy+SLEFT),a
	pop hl
	ld (iy+SPTR),l
	ld (iy+SPTR+1),h
	call peek
	cp ';'
	jp nz,efc
	call take
	pop de
	ret
; A number from the first byte behind the call up to the second, in A: the third when there's none (FFh: there has to be)
within:	call number
	pop hl
	jr nc,wi1
	inc hl
	inc hl
	ld a,(hl)
	inc hl
	cp 0FFh
	jp z,efc
	jp (hl)
wi1:	ld a,d
	or a
	jp nz,efc
	ld a,e
	cp (hl)
	jp c,efc
	inc hl
	ld a,(hl)
	cp e
	jp c,efc
	inc hl
	inc hl
	ld a,e
	jp (hl)

; One thing of IY's string
step:	bit 1,(iy+STEND)
	jr z,sp1
	res 1,(iy+STEND)
	di
	ld a,MARKEV
	call put
	call at			; an FM string's temperament from here on is kept where the others have their loudness
	dw WVARS+WTEMPER
	ld a,(iy+SKIND)
	or a
	ld a,LOUDEV
	call z,put
	ld a,(hl)
	bit 0,(iy+SKIND)
	jr nz,sp6
	bit 1,(iy+SKIND)
	call z,put
	jr z,sp6
	ld a,(iy+SLEFT)
	or a
	call nz,psgbusy
sp6:	ei
	ret
sp1:	call getc
	jr nz,sp2
	ld a,(iy+STUP)
	or (iy+STUP+1)
	jp nz,efc
	call flush
	set 0,(iy+STEND)
	ret
sp2:	ld hl,drumtab
	bit 0,(iy+SKIND)
	jr nz,sp3
	ld hl,fmtab
	bit 1,(iy+SKIND)
	jr z,sp4
	ld hl,psgtab
sp4:	cp 'A'
	jr c,sp3
	cp 'H'
	jp c,anote
sp3:	ld b,a
sp5:	ld a,(hl)
	or a
	jp z,efc
	cp b
	inc hl
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	jr nz,sp5
	ex de,hl
	jp (hl)
fmtab:	db 'Q'
	dw tq
	db '@'
	dw tat
	db 'Y'
	dw treg
	db '{'
	dw topen
	db '}'
	dw tclose
	db 'S'
	dw snothing
	db 'M'
	dw mnothing
	db 'V'
	dw tvol
bothtab: db '&'
	dw ttie
	db 'L'
	dw tlen
	db 'O'
	dw toct
	db 'T'
	dw ttempo
	db '>'
	dw tup
	db '<'
	dw tdown
	db 'X'
	dw sx
	db 'N'
	dw tnum
	db 'R'
	dw trest
	db 0
psgtab:	db 'Q'
	dw nothing
	db 'Z'
	dw nothing
	db '@'
	dw pat
	db 'Y'
	dw preg
	db 'S'
	dw tshape
	db 'M'
	dw tenv
	db 'V'
	dw pvol
	db '&'
	dw ttie
	db 'L'
	dw tlen
	db 'O'
	dw toct
	db 'T'
	dw ttempo
	db '>'
	dw tup
	db '<'
	dw tdown
	db 'X'
	dw sx
	db 'N'
	dw tnum
	db 'R'
	dw trest
	db 0
drumtab: db 'Y'
	dw treg
	db 'B'
	dw tdrums
	db 'S'
	dw tdrums
	db 'M'
	dw tdrums
	db 'C'
	dw tdrums
	db 'H'
	dw tdrums
	db '@'
	dw dat
	db 'T'
	dw ttempo
	db 'V'
	dw dvol
	db 'X'
	dw sx
	db 'R'
	dw trest
	db 0
nothing: jp number
snothing: call within
	db 0,15,1
	ret
mnothing: call number
	ret c
	ld a,d
	or e
	jp z,efc
	ret
tq:	call within
	db 1,8,8
	ld (iy+SQ),a
	ret
tlen:	call within
	db 1,96,4
	ld (iy+SLEN),a
	ret
toct:	call within
	db 1,8,4
	ld (iy+SOCT),a
	ret
ttempo:	call within
	db 32,255,120
	ld (iy+STEMPO),a
	ret
tup:	ld a,(iy+SOCT)
	inc a
	cp 9
	jp nc,efc
	ld (iy+SOCT),a
	ret
tdown:	ld a,(iy+SOCT)
	dec a
	jp z,efc
	ld (iy+SOCT),a
	ret
ttie:	ld a,(iy+SNOTE)
	inc a
	ret z
	set 0,(iy+STIE)
	ret
tvol:	call within
	db 0,15,8
	ld e,a			; half of what's missing to 15
	ld a,15
	sub e
	srl a
	ld e,a
vol:	push de
	call flush
	pop de
	ld a,VOLEV
	jp put2
pvol:	call within
	db 0,15,8
	or 80h
	ld e,a
	jp vol
dvol:	call within
	db 0,15,8
dv5:	ld e,a
	ld a,15
	sub e
	srl a
	srl a
	ld e,a
	jp vol
dat:	call getc
	cp 'V'
	jr z,da1
	cp 'A'
	jp nz,efc
	call within
	db 0,15,0FFh
	ld e,a
	ld a,15
	sub e
	srl a
	srl a
	ld e,a
	ld a,LOUDEV
	jp put2
da1:	call within
	db 0,127,0FFh
	srl a
	srl a
	srl a
	jr dv5
tat:	call peek
	cp 'V'
	jr z,sa5
	cp 'W'
	jr z,sa6
	call within
	db 0,63,0FFh
	ld e,a
	push de
	call flush
	pop de
	ld a,VOICEEV
	jp put2
sa5:	call take
	call within
	db 0,127,0FFh
	rrca
	rrca
	rrca
	rrca
	and 7
	xor 7
	ld e,a
	jp vol
sa6:	call take		; the note goes on
	call waitlen
	ret z
	call notelen
sa7:	ld a,(iy+SNOTE)
	inc a
	jr z,sa8
	ld e,(iy+SNLEN)
	ld d,(iy+SNLEN+1)
	add hl,de
	ld (iy+SNLEN),l
	ld (iy+SNLEN+1),h
	ld a,h
	cp 70h
	ret c
	jp flush
sa8:	ld a,MOREEV
	jp puthl
pat:	call peek
	cp 'W'
	jr nz,pa1
	call take
	call waitlen
	ret z
	push de
	call flush
	pop de
	or a
	jp trest1
pa1:	cp 'V'
	jr nz,pa2
	call take
pa2:	jp number
treg:	call within
	db 0,63,0FFh
	push af
	call comma
	call within
	db 0,255,0FFh
	push af
	call flush
	pop de
	pop bc
	di
	ld a,REGEV
	call put
	ld a,b
	call put
	ld a,d
	call put
	ei
	ret
preg:	call within
	db 0,63,0FFh
	call comma
	call within
	db 0,255,0FFh
	ret
; @W's length has to be there, but nothing at all behind it is no wait: Z
waitlen: call peek
	or a
	ret z
	call number
	jp c,efc
	ld a,d
	or e
	jp z,efc		; (NC and NZ from here on)
	ret
comma:	call getc
	cp ','
	ret z
	jp efc
tshape:	call within
	db 0,15,1
	ld e,a
	push de
	call flush
	pop de
	ld a,SHAPEEV
	jp put2
tenv:	call number
	jr nc,se1
	ld de,255
se1:	ld a,d
	or e
	jp z,efc
	push de
	call flush
	pop hl
	ld a,ENVEV
	jp puthl
; X: another string's text
sx:	ld a,(iy+SDEEP)
	cp 3
	jp nc,efc
	call variable
	ld a,(VALTYPE)
	cp 3
	jp nz,etype
	push de
	push iy
	pop hl
	ld de,SSTACK+5
	add hl,de
	ld d,h
	ld e,l
	inc de
	inc de
	inc de
	ld bc,6
	lddr
	ld a,(iy+SLEFT)
	ld (iy+SSTACK),a
	ld a,(iy+SPTR)
	ld (iy+SSTACK+1),a
	ld a,(iy+SPTR+1)
	ld (iy+SSTACK+2),a
	inc (iy+SDEEP)
	pop hl
	jp text
trest:	call flush
	call number
trest1:	call notelen
	ld a,RESTEV
	jp puthl
tnum:	call within
	db 0,96,0FFh
	push af
	ld de,0
	scf
	jr an4
; A to G
anote:	sub 'A'
	ld e,a
	ld d,0
	ld hl,semis
	add hl,de
	ld a,(hl)
	push af
	call peek
	pop bc
	cp '#'
	jr z,an1
	cp '+'
	jr nz,an2
an1:	inc b
	ld a,b
	cp 12
	jr nz,an3
	ld b,0
	jr an3
an2:	cp '-'
	jr nz,an5
	dec b
	jp p,an3
	ld b,11
an3:	push bc
	call take
	pop bc
an5:	ld a,(iy+SOCT)
	dec a
	add a,a
	add a,a
	ld c,a
	add a,a
	add a,c
	add a,b
	push af
	call number
an4:	call notelen
	pop bc			; the note in B, its length in HL
	ld de,0FFFFh
	bit 1,(iy+SKIND)
	jr nz,an7
	ld a,(iy+SQ)
	cp 8
	jr z,an7
	push hl			; until its key goes up: so many eighths
	ld de,0
	ld c,a
	ld a,3
an6:	srl h
	rr l
	bit 2,c
	jr z,an8
	ex de,hl
	add hl,de
	ex de,hl
an8:	sla c
	dec a
	jr nz,an6
	pop hl
an7:	bit 0,(iy+STIE)
	jr z,an9
	ld a,(iy+SNOTE)
	cp b
	jr nz,an9
	res 0,(iy+STIE)		; the same with &: one note
	ld a,d
	and e
	inc a
	jr z,an10
	push hl
	ld l,(iy+SNLEN)
	ld h,(iy+SNLEN+1)
	add hl,de
	ex de,hl
	pop hl
an10:	ld (iy+SNGATE),e
	ld (iy+SNGATE+1),d
	push bc
	call sa7
	pop bc
	ld a,(iy+SNOTE)
	inc a
	ret nz
	ld (iy+SNOTE),b		; it was too long for one: the rest goes on
	ld (iy+SNLEN),0
	ld (iy+SNLEN+1),0
	ld (iy+STIE),2
	ret
an9:	push bc
	push de
	push hl
	call flush
	pop hl
	pop de
	pop bc
	ld (iy+SNOTE),b
	ld (iy+SNLEN),l
	ld (iy+SNLEN+1),h
	ld (iy+SNGATE),e
	ld (iy+SNGATE+1),d
	ret
semis:	db 9,11,0,2,4,5,7
; The note that was read goes into the queue
flush:	ld a,(iy+SNOTE)
	cp 0FFh
	ret z
	ld (iy+SNOTE),0FFh
	ld l,(iy+SNLEN)
	ld h,(iy+SNLEN+1)
	bit 1,(iy+STIE)
	ld (iy+STIE),0
	jr nz,fl2
	ld e,(iy+SNGATE)
	ld d,(iy+SNGATE+1)
	ld b,a
	ld a,d
	and e
	inc a
	ld a,b
	jp z,puthl
	or 80h
	di
	call put
	ld a,l
	call put
	ld a,h
	call put
	ld a,e
	call put
	ld a,d
	call put
	ei
	ret
fl2:	ld a,h
	or l
	ret z
	ld a,MOREEV
	jp puthl
; HL: how long, for the number DE (carry: none), and its dots
notelen: jr c,nl1
	ld a,d
	or a
	jp nz,efc
	ld a,e
	or a
	jr z,nl1
	cp 97
	jp nc,efc
	jr nl2
nl1:	ld l,(iy+STUP)
	ld h,(iy+STUP+1)
	ld a,h
	or l
	jr nz,nl3
	ld a,(iy+SLEN)
nl2:	ld b,a			; 14400 / (T * L) frames
	ld e,(iy+STEMPO)
	ld d,0
	ld h,d
	ld l,d
nl4:	add hl,de
	djnz nl4
	ex de,hl
	ld a,3
	ld hl,8400h
	call divide
nl3:	push hl
	pop de			; what a dot adds half of
nl5:	push hl
	push de
	call peek
	pop de
	pop hl
	cp '.'
	ret nz
	push hl
	push de
	call take
	pop de
	pop hl
	ld a,e			; half a frame is one
	and 0Fh
	ld c,a
	bit 4,e
	jr z,nl6
	push hl
	ld hl,10h
	add hl,de
	ex de,hl
	pop hl
	ld c,0
nl6:	srl d
	rr e
	ld a,e
	and 0F0h
	or c
	ld e,a
	add hl,de
	jr nl5
; {: how long each note in it is
topen:	ld a,(iy+STUP)
	or (iy+STUP+1)
	jp nz,efc
	ld l,(iy+SPTR)
	ld h,(iy+SPTR+1)
	push hl
	ld b,(iy+SLEFT)
	push bc
	ld c,0
	inc b
op1:	dec b
	jp z,efc
	ld a,(hl)
	inc hl
	cp '}'
	jr z,op5
	cp '='
	jr z,op3
	cp 'X'
	jr z,op3
	cp 'x'
	jr z,op3
	cp 'N'
	jr z,op2
	cp 'n'
	jr z,op2
	cp 'R'
	jr z,op2
	cp 'r'
	jr z,op2
	and 0DFh
	cp 'A'
	jr c,op1
	cp 'H'
	jr nc,op1
op2:	inc c
	jr op1
op3:	dec b			; a variable's name
	jp z,efc
	ld a,(hl)
	inc hl
	cp ';'
	jr nz,op3
	jr op1
op5:	dec b
	ld a,c
	or a
	jp z,efc
	push bc
	ld (iy+SPTR),l
	ld (iy+SPTR+1),h
	ld (iy+SLEFT),b
	call number
	call notelen
	pop bc
	ld e,c
	ld d,0
	xor a
	call divide
	ld a,h
	or l
	jr nz,op6
	inc l
op6:	ld (iy+STUP),l
	ld (iy+STUP+1),h
	pop bc
	pop hl
	ld (iy+SPTR),l
	ld (iy+SPTR+1),h
	ld (iy+SLEFT),b
	ret
tclose:	ld a,(iy+STUP)
	or (iy+STUP+1)
	jp z,efc
	ld (iy+STUP),0
	ld (iy+STUP+1),0
	call number
	jp c,notelen
	ld a,e			; (no more than 64 here)
	cp 65
	jp nc,efc
	or a
	jp notelen
; The rhythm's: which together, those with ! louder, and then their length
tdrums:	ld bc,0
	ld (iy+SNGATE),b
	ld (iy+SNGATE+1),b
dr10:	call drumbit
	push af
	or (iy+SNGATE)
	ld (iy+SNGATE),a
	call peek
	cp '!'
	jr nz,dr11
	call take
	pop af
	or (iy+SNGATE+1)
	ld (iy+SNGATE+1),a
	call peek
	jr dr12
dr11:	pop bc
dr12:	push af
	call drumbit
	jr z,dr13
	pop af
	push af
	call take
	pop af
	jr dr10
dr13:	pop af
	call number
	jp c,efc
	ld a,d
	or e
	jp z,efc
	call notelen
	di
	ld a,DRUMEV
	call put
	ld a,(iy+SNGATE)
	call put
	ld a,(iy+SNGATE+1)
	call put
	ld a,l
	call put
	ld a,h
	call put
	ei
	ret
; A: the chip's bit for that sound, 0 and Z if it's none
drumbit: ld c,10h
	cp 'B'
	jr z,db1
	srl c
	cp 'S'
	jr z,db1
	srl c
	cp 'M'
	jr z,db1
	srl c
	cp 'C'
	jr z,db1
	srl c
	cp 'H'
	jr z,db1
	ld c,0
db1:	ld a,c
	or a
	ret

; --- Playing: once a frame, before BASIC's own
ontimer: push af
	call work
	jr z,ot9
	call at
	dw WVARS+WALL
	ld b,(hl)
	push ix
	pop iy
	ld c,0FFh		; do all of them wait?
ot1:	push bc
	call tick
	pop bc
	ld a,(iy+SSTATE)
	and c
	ld c,a
	ld de,CTR
	add iy,de
	djnz ot1
	bit 1,c
	jr z,ot8
	call at
	dw WVARS+WGO
	ld a,(hl)
	or a
	jr z,ot8
	dec (hl)
	call at
	dw WVARS+WALL
	ld b,(hl)
	push ix
	pop iy
ot2:	push bc
	ld (iy+SSTATE),4	; (it has just been let go)
	call next
	ld de,CTR
	add iy,de
	pop bc
	djnz ot2
ot8:	call at
	dw WOLDT
	pop af
	jp (hl)
ot9:	pop af
	ret
tick:	bit 1,(iy+SKIND)	; BIOS's PLAY sees that the voice is busy, and counts what never ends
	jr z,tk0
	call psgbit
	ld hl,0FB3Fh
	and (hl)
	jr z,tk0
	call busy
	call nz,psgbusy
tk0:	ld a,(iy+SSTATE)
	bit 1,a
	ret nz
	rrca
	jp nc,next
	ld l,(iy+SCNT)
	ld h,(iy+SCNT+1)
	ld de,-16
	add hl,de
	jr c,tk1
	ld hl,0
tk1:	ld (iy+SCNT),l
	ld (iy+SCNT+1),h
	ld a,l
	and 0F0h
	or h
	jp z,next
	ld a,(iy+SKIND)
	or a
	ret nz
	ld e,(iy+SOFF)
	ld d,(iy+SOFF+1)
	ld a,d
	and e
	inc a
	jr z,tk3
	ld hl,-16		; the key goes up before the note's end
	add hl,de
	jr c,tk2
	ld hl,0
tk2:	ld (iy+SOFF),l
	ld (iy+SOFF+1),h
	ld a,l
	and 0E0h
	or h
	ret nz
	ld (iy+SOFF),0FFh
	ld (iy+SOFF+1),0FFh
	set 2,(iy+SSTATE)
	jp letup
tk3:	ld a,l			; or a frame before a rest or the end
	and 0E0h
	or h
	ret nz
	bit 2,(iy+SSTATE)
	ret nz
	set 2,(iy+SSTATE)
	ld b,(iy+STAIL)
tk4:	call pull
	jr z,tk6
	cp VOLEV
	jr c,tk5		; (80h and above aren't, but are notes)
	cp MARKEV
	jr z,tk6
	cp RESTEV
	jr z,tk6
	jr nc,tk5
	cp MOREEV
	jr z,tk5
	cp REGEV
	call z,pull
	call pull
	jr tk4
tk5:	ld (iy+STAIL),b
	ret
tk6:	ld (iy+STAIL),b
	jp letup
; The next byte of IY's queue: Z when there's none
pull:	push hl
	push de
	ld e,(iy+STAIL)
	ld a,e
	cp (iy+SHEAD)
	jr z,pl30
	ld d,0
	ld l,(iy+SRING)
	ld h,(iy+SRING+1)
	add hl,de
	inc e
	ld a,e
	cp (iy+SSIZE)
	jr c,pl31
	xor a
pl31:	ld (iy+STAIL),a
	ld a,(hl)
	inc d			; (NZ)
pl30:	pop de
	pop hl
	ret
; What's next in the queue
next:	call pull
	jr nz,nx1
	ld a,(iy+SSTATE)
	or a
	jr z,nx0
	ld (iy+SSTATE),0
	call letup
	bit 1,(iy+SKIND)
	call nz,psgfree
nx0:	ld (iy+SCNT),0
	ld (iy+SCNT+1),0
	ret
nx1:	ld hl,next
	push hl
	cp MARKEV
	jr z,nx3
	jr c,nx4
	cp RESTEV
	jp z,nx5
	jp nc,play
	cp SHAPEEV
	jr z,nx6
	cp ENVEV
	jr z,nx7
	cp LOUDEV
	jr z,nx8
	pop hl			; MOREEV
	ld (iy+SOFF),0FFh
	ld (iy+SOFF+1),0FFh
	jp longer
nx3:	pop hl			; the others' end is waited for
	bit 0,(iy+SSTATE)
	call nz,letup
	ld (iy+SSTATE),2
	ret
nx4:	cp DRUMEV
	jp z,beat
	jp c,play
	cp VOLEV
	jr z,nx9
	cp VOICEEV
	jr z,nx10
	call pull		; REGEV
	ld d,a
	call pull
	ld e,a
	ld a,d
	jp reg
nx6:	ld (iy+SVOL),90h
nx8:	call pull
	ld (iy+SLOUD),a
	ret
nx7:	call pull
	ld e,a
	ld a,11
	call psg
	call pull
	ld e,a
	ld a,12
	jp psg
nx9:	call pull
	ld (iy+SVOL),a
	ld d,a
	ld a,(iy+SKIND)
	or a
	ret nz
	ld a,d
	ld de,nx20
	jr each
nx20:	push af
	call at
	dw WR30
	ld b,0
	add hl,bc
	pop af
	ld b,a
	ld a,(hl)
	and 0F0h
	or b
	ld (hl),a
	ld e,a
	ld a,30h
	add a,c
	jp wrtopl
nx10:	call pull
	ld de,setvoice
; DE is called for each of the string's channels, C, from the last, with A
each:	ld b,(iy+SCHANS)
	ld c,b
	dec c
	ex af,af'
	ld a,c
	add a,(iy+SCHAN)
	ld c,a
	ex af,af'
ea1:	push af
	push bc
	push de
	ld hl,ea2
	push hl
	push de
	ret
ea2:	pop de
	pop bc
	pop af
	dec c
	djnz ea1
	ret
nx5:	pop hl			; a rest
	call letup
	ld (iy+SOFF),0FFh
	ld (iy+SOFF+1),0FFh
	call longer
	set 2,(iy+SSTATE)
	ret
; A length from the queue, with what's left of a frame before it
longer:	call pull
	ld l,a
	call pull
	ld h,a
	ld e,(iy+SCNT)
	ld d,(iy+SCNT+1)
	add hl,de
	ld (iy+SCNT),l
	ld (iy+SCNT+1),h
	ld (iy+SSTATE),1
	ret
; A note
play:	pop hl
	ld c,a
	ld e,(iy+SCNT)		; the part of a frame
	ld d,0
	push de
	call longer
	pop de
	ld hl,0FFFFh
	bit 7,c
	jr z,py1
	call pull
	ld l,a
	call pull
	ld h,a
	add hl,de
py1:	ld (iy+SOFF),l
	ld (iy+SOFF+1),h
	ld a,c
	and 7Fh
	bit 1,(iy+SKIND)
	jp nz,tone
	ld h,a			; with this temperament
	ld l,0
	ex de,hl
	ld b,a
py2:	sub 12
	jr nc,py2
	add a,12
	push af
	ld a,(iy+SLOUD)
	add a,a			; 12 times
	add a,a
	ld l,a
	ld h,0
	ld e,l
	ld d,h
	add hl,hl
	add hl,de
	ld de,fmtemper
	add hl,de
	pop af
	ld e,a
	ld d,0
	add hl,de
	ld a,(hl)
	ld l,a
	add a,a
	sbc a,a
	ld h,a
	add hl,hl
	ld e,0
	ld d,b
	add hl,de
	push hl
	call at
	dw WVARS+WWAVE
	pop de
	ld (hl),e
	inc hl
	ld (hl),d
	ld de,strike
	jp each
strike:	call at
	dw WR20
	ld b,0
	add hl,bc
	ld a,(hl)
	bit 4,a
	jr z,sk1
	and 0EFh
	ld (hl),a
	ld e,a
	ld a,20h
	add a,c
	call wrtopl
sk1:	call at
	dw WVARS+WWAVE
	ld e,(hl)
	inc hl
	ld d,(hl)
	push de
	call at
	dw WPITCH
	add hl,bc
	add hl,bc
	pop de
	ld (hl),e
	inc hl
	ld (hl),d
	call sound
	call at
	dw WR30
	add hl,bc
	ld e,(hl)
	ld a,30h
	add a,c
	call wrtopl
	call at
	dw WR20
	add hl,bc
	set 4,(hl)
	ld e,(hl)
	ld a,20h
	add a,c
	jp wrtopl
; The PSG's
tone:	ld hl,psgnotes
	ld b,0
tz1:	sub 12
	jr c,tz2
	inc b
	jr tz1
tz2:	add a,12
	ld e,a
	ld d,0
	add hl,de
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld a,b
	or a
	jr z,tz4
tz3:	srl d
	rr e
	djnz tz3
	jr nc,tz4
	inc de
tz4:	ld a,(iy+SCHAN)
	add a,a
	call psg
	inc a
	ld e,d
	call psg
	ld e,(iy+SVOL)
	ld a,(iy+SCHAN)
	add a,8
	call psg
	bit 4,e
	jr z,psgbusy
	ld a,13
	ld e,(iy+SLOUD)
	call psg
; MUSICF's bit for it, and what's left of its note in the BIOS's block for the voice is never at its end
psgbusy: call psgbit
	ld hl,0FB3Fh
	or (hl)
	ld (hl),a
	ld hl,0FB41h
	ld a,(iy+SCHAN)
	or a
	jr z,pb1
	ld b,a
	ld de,37
pb2:	add hl,de
	djnz pb2
pb1:	ld (hl),2
	inc hl
	ld (hl),0
	ret
psgbit:	ld a,(iy+SCHAN)
	inc a
	cp 3
	ret nz
	inc a
	ret
; The string's channels are let go
letup:	bit 0,(iy+SKIND)
	ret nz
	bit 1,(iy+SKIND)
	jr nz,kz2
	ld de,kz1
	jp each
kz1:	call at
	dw WR20
	ld b,0
	add hl,bc
	bit 4,(hl)
	ret z
	res 4,(hl)
	ld e,(hl)
	ld a,20h
	add a,c
	jp wrtopl
kz2:	ld a,(iy+SCHAN)
	add a,8
	ld e,0
	jp psg
psgfree: call psgbit
	cpl
	ld hl,0FB3Fh
	and (hl)
	ld (hl),a
	ret
; The rhythm's
beat:	pop hl
	call pull
	ld b,a			; which
	call pull
	ld c,a			; which louder
	push bc
	call longer
	pop bc
	push iy
	pop hl
	push hl
	ld d,(iy+SVOL)
	ld e,(iy+SLOUD)
	push de
	call at
	dw WVARS
	push hl
	pop iy
	pop de
	ld h,(iy+WKEYS)
	bit 4,c
	call nibble
	ld (iy+WDRUMS),a
	bit 0,c
	call nibble
	add a,a
	add a,a
	add a,a
	add a,a
	ld l,a
	bit 3,c
	call nibble
	or l
	ld (iy+WDRUMS+1),a
	bit 2,c
	call nibble
	add a,a
	add a,a
	add a,a
	add a,a
	ld l,a
	bit 1,c
	call nibble
	or l
	ld (iy+WDRUMS+2),a
	call drumvol
	ld a,b
	cpl
	and h
	ld e,a
	ld a,0Eh
	call wrtopl
	ld a,e
	or b
	or 20h
	ld e,a
	ld (iy+WKEYS),a
	ld a,0Eh
	call wrtopl
	pop iy
	ret
nibble:	ld a,d
	ret z
	ld a,e
	ret
; Channel C's note as it's to be heard now
sound:	push bc
	call at
	dw WPITCH
	add hl,bc
	add hl,bc
	ld e,(hl)
	inc hl
	ld d,(hl)
	push de
	call at
	dw WSHIFT
	add hl,bc
	add hl,bc
	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	pop de
	call plus
	push hl
	call at
	dw WVARS+WTUNE
	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ld c,(hl)
	inc hl
	ld b,(hl)
	pop hl
	call plus
	ld e,c
	ld d,b
	call plus
	ld de,3			; (as it was heard)
	call plus
	ld a,h
	ld c,0FFh		; the octave
tn1:	bit 7,a
	jr z,tn2
	add a,12
	dec c
	jr tn1
tn2:	cp 12
	jr c,tn3
	sub 12
	inc c
	jr tn2
tn3:	cp 7
	jr c,tn4
	inc c
tn4:	push af
	ld b,l
	ld e,a
	ld d,0
	ld hl,fmsteps
	add hl,de
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	ld hl,0
	ld a,8
tn5:	rr b
	jr nc,tn6
	add hl,de
tn6:	rr h
	rr l
	dec a
	jr nz,tn5
	pop af
	push hl
	ld e,a
	ld d,0
	ld hl,fmnotes
	add hl,de
	add hl,de
	ld e,(hl)
	inc hl
	ld d,(hl)
	pop hl
	add hl,de
	jr nc,tn7
	rr h
	rr l
	inc c
tn7:	bit 7,c
	jr z,tn8
	srl h
	rr l
	inc c
	jr tn7
tn8:	ld a,c
	cp 8
	jr c,tn9
	ld c,7
tn9:	add hl,hl
	rl c
	ld d,c
	ld e,h
	pop bc
	ld a,10h
	add a,c
	call wrtopl
	push de
	call at
	dw WR20
	ld b,0
	add hl,bc
	pop de
	ld a,(hl)
	and 30h
	or d
	ld (hl),a
	ld e,a
	ld a,20h
	add a,c
	jp wrtopl
; HL + DE, which goes no further than 16 bits do
plus:	or a
	adc hl,de
	ret po
	ld hl,7FFFh
	ret m
	inc hl
	ret
	include "musictab.asm"
