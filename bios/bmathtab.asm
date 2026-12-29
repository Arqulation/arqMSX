; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; The Math-Pack's entries, where the MSX2 Technical Handbook's appendix 2 has them. What's behind them is in bmath.asm and
; bnumber.asm, wherever there's room
	hole 268Ch
	call inpage1
	dw decsub
	hole 269Ah
	call inpage1
	dw decadd
	hole 26FAh
	call inpage1
	dw decnrm
	hole 273Ch
	call inpage1
	dw decrou
	hole 27E6h
	call inpage1
	dw decmul
	hole 289Fh
	call inpage1
	dw decdiv
	hole 2993h
	call inpage1
	dw cosine
	hole 29ACh
	call inpage1
	dw sine
	hole 29FBh
	call inpage1
	dw tangent
	hole 2A14h
	call inpage1
	dw arctan
	hole 2A72h
	call inpage1
	dw logarith
	if MSX2=0
; LEFTC, on an even page: one cartridge starts in its own data, which reads the upper half of this address. And another program
; calls one byte into the jump here, which is ADD A,2Ah then
	hole 2AC6h
leftcj:	jp leftc
	endif
	hole 2AFFh
	call inpage1
	dw sqroot
	hole 2B4Ah
	call inpage1
	dw expo
	hole 2BDFh
	call inpage1
	dw random
	hole 2C4Dh
maf:	ld hl,DAC
mam:	ld de,ARG
mov8dh:	jr mdh
	hole 2C59h
mfa:	ld hl,ARG
mfm:	ld de,DAC
mdh:	ld bc,8
	ldir
	ret
	hole 2C67h
mmf:	ld de,DAC
mov8hd:	ex de,hl
	jr mdh
	hole 2C6Fh
	call inpage1
	dw xtf
	hole 2CC7h
	call inpage1
	dw pha
	hole 2CCCh
	call inpage1
	dw phf
	hole 2CDCh
	call inpage1
	dw ppa
	hole 2CE1h
	call inpage1
	dw ppf
	hole 2D00h		; (a cartridge's music player strays to these four, and takes what's there for notes: 0 is a rest)
	dw 0
	hole 2E71h
	call inpage1
	dw signof
	hole 2E82h
	call inpage1
	dw absfn
	hole 2E8Dh
	call inpage1
	dw negfn
	hole 2E97h
	call inpage1
	dw sgnfn
	hole 2EB1h
	call inpage1
	dw pushf
	hole 2EBEh
movfm:	jp mfm4
movfr:	ld (DAC),bc		; (C is the first of the four)
	ld (DAC+2),de
	ret
	hole 2ECCh
movrf:	ld bc,(DAC)
	ld de,(DAC+2)
	ret
	hole 2ED6h
movrmi:	ld c,(hl)
	inc hl
	ld b,(hl)
	inc hl
	jr mvr1
	hole 2EDFh
movrm:	jp mvrm
	hole 2EE8h
movmf:	ld de,DAC
movehd:	jp mhd4
	hole 2EEFh
vmovam:	ld de,ARG
movvfm:	ex de,hl
vmove:	jp vmov
mvr1:	ld e,(hl)
	inc hl
	ld d,(hl)
	inc hl
	ret
	hole 2F05h
vmovfa:	ld hl,ARG
vmovfm:	ld de,DAC
	jr movvfm
	hole 2F0Dh
vmovaf:	ld hl,ARG
vmovmf:	ld de,DAC
	jr vmove
	hole 2F21h
	call inpage1
	dw fcomp
	hole 2F4Dh
icomp:	jp icmp
	hole 2F5Ch
	call inpage1
	dw xdcomp
	hole 2F8Ah
	call inpage1
	dw frcint
; HL as a whole number: programs' own routines end with it, for what USR gives
	hole 2F99h
	call inpage1
	dw makint
	hole 2FB2h
	call inpage1
	dw frcsng
	hole 303Ah
	call inpage1
	dw frcdbl
	hole 30BEh
	call inpage1
	dw fixer
; (turbo R programs put a faster way to multiply over 314Ah to 3165h and 31A0h to 31B2h, in the RAM the ROM's been copied to)
	hole 314Ah
	call inpage1
	dw umult
	ds 3166h-$,0C9h
	hole 3167h
	call inpage1
	dw isub
	hole 3172h
	call inpage1
	dw iadd
; These two are what cartridges use: HL times DE, and the remainder of DE by HL
	hole 3193h
	push bc
	ld b,h
	ld c,l
	call mul16
	pop bc
	ret
	hole 31A0h
	ds 31B3h-$,0C9h
	hole 31E6h
	call inpage1
	dw idiv
	hole 323Ah
	ld a,h
	or l
	ret z
	push bc
	ld a,d
	push af			; (the remainder has the sign of what's divided)
	call negde
	ex de,hl
	ld a,d
	call negde
	ld b,h
	ld c,l
	ld hl,0
	ld a,16
rm1:	sla c
	rl b
	adc hl,hl
	or a
	sbc hl,de
	jr nc,rm2
	add hl,de
rm2:	dec a
	jr nz,rm1
	pop af
	pop bc
	ex de,hl
	call negde
	ex de,hl
	ret
; DE without the sign that A's top bit is
negde:	rlca
	ret nc
	xor a
	sub e
	ld e,a
	sbc a,a
	sub d
	ld d,a
	ret
	hole 3286h
	dw 0
	hole 3297h
	pop hl
	ret
	hole 3299h
	call inpage1
	dw fin
	hole 32B6h
	dw 0
	hole 3425h
	xor a
	jp pufout
	hole 3586h
	dw 0
	hole 371Ah
	jp gfoutb
	hole 371Eh
	jp gfouto
	hole 3722h
	call inpage1
	dw fouth
	hole 37C8h
	call inpage1
	dw power
	hole 37D7h
	call inpage1
	dw power
	hole 37FDh		; (inside it, where there's no more to multiply)
	jp bm1
	ret			; 3800h: a cartridge's game leaves an address too many on the stack, and returns to here
	chunk 4000h
bm1:	ld b,d
	ld c,e
	ld hl,1
	ret
	hole 383Fh
	call inpage1
	dw intexp
