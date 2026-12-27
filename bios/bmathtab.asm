; The Math-Pack's entries, where the MSX2 Technical Handbook's appendix 2 has them. What's behind them is in bmath.asm and
; bnumber.asm, wherever there's room
	hole 268Ch
	jp decsub
	hole 269Ah
	jp decadd
	hole 26FAh
	jp decnrm
	hole 273Ch
	jp decrou
	hole 27E6h
	jp decmul
	hole 289Fh
	jp decdiv
	hole 2993h
	jp cosine
	hole 29ACh
	jp sine
	hole 29FBh
	jp tangent
	hole 2A14h
	jp arctan
	hole 2A72h
	jp logarith
	hole 2AFFh
	jp sqroot
	hole 2B4Ah
	jp expo
	hole 2BDFh
	jp random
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
	jp xtf
	hole 2CC7h
	jp pha
	hole 2CCCh
	jp phf
	hole 2CDCh
	jp ppa
	hole 2CE1h
	jp ppf
	hole 2D00h		; (a cartridge's music player strays to these four, and takes what's there for notes: 0 is a rest)
	dw 0
	hole 2E71h
	jp signof
	hole 2E82h
	jp absfn
	hole 2E8Dh
	jp negfn
	hole 2E97h
	jp sgnfn
	hole 2EB1h
	jp pushf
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
	jp fcomp
	hole 2F4Dh
icomp:	jp icmp
	hole 2F5Ch
	jp xdcomp
	hole 2F8Ah
	jp frcint
	hole 2FB2h
	jp frcsng
	hole 303Ah
	jp frcdbl
	hole 30BEh
	jp fixer
	hole 314Ah
	jp umult
	hole 3167h
	jp isub
	hole 3172h
	jp iadd
; These two are what cartridges use: HL times DE, and the remainder of DE by HL
	hole 3193h
	push bc
	ld b,h
	ld c,l
	ld hl,0
	ld a,16
ml1:	add hl,hl
	sla c
	rl b
	jr nc,ml2
	add hl,de
ml2:	dec a
	jr nz,ml1
	pop bc
	ret
	hole 31E6h
	jp idiv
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
	jp fin
	hole 32B6h
	dw 0
	hole 3425h
	xor a
	jp pufout
	hole 3586h
	dw 0
	hole 371Ah
	jp foutb
	hole 371Eh
	jp fouto
	hole 3722h
	jp fouth
	hole 37C8h
	jp power
	hole 37D7h
	jp power
	hole 37FDh		; (inside it, where there's no more to multiply)
	ld b,d
	ld c,e
	ld hl,1
	ret
	hole 383Fh
	jp intexp
