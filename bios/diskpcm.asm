; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; A turbo R's own statements in BASIC: CALL PAUSE(milliseconds), CALL PCMPLAY and CALL PCMREC, with (@start,end,rate[,S]) for
; the memory or the video memory, or (variable,[length],rate)
; PCMREC also has a level to wait for and whether to leave out silence, before the S
BVAL	equ 4C64h		; the value at HL in DAC
BWORD	equ 542Fh		; as an address: DE
BBYTE	equ 521Ch		; as a byte: E
BVAR	equ 5EA4h		; DE where a variable is
BDBL	equ 303Ah		; DAC as a double
BDAC	equ 0F7F6h
BSUBF	equ 0F6A5h
PCM1	equ 0F7BCh		; the arguments: where, how many, and the first of the two for A
PCMN	equ PCM1+3
PCMA	equ PCMN+3
PCMR	equ PCMA+1

; HL behind the name in BASIC's text
pausest:
	call pcopen
	ld ix,BWORD
	call 159h
	call pcclose
	ei			; (BASIC's come back with them off, and TIME goes on)
	push hl
	xor a
	out (0E6h),a		; (it counts from here: 256 of it are a millisecond)
	in a,(0E7h)
	ld c,a
pau1:	ld a,d
	or e
	jr z,pau3
pau2:	call 0B7h		; BREAKX
	jr c,pau3
	in a,(0E7h)
	cp c
	jr z,pau2
	inc c
	dec de
	jr pau1
pau3:	pop hl
	or a
	ret

playst:	xor a
	jr pcst
recst:	ld a,1
pcst:	ld (PCMR),a
	call pcopen
	call pcspace
	cp '@'
	jr nz,pcvar
	inc hl
	call pcaddr
	ld (PCM1),de
	ld (PCM1+2),a
	call pccomma
	call pcaddr
	push hl
	ld b,a
	ld hl,(PCM1)		; the last, less the first, and one
	ex de,hl
	or a
	sbc hl,de
	ld a,(PCM1+2)
	ld c,a
	ld a,b
	sbc a,c
	jr c,pcfour
	ld bc,1
	add hl,bc
	adc a,0
	ld (PCMN),hl
	ld (PCMN+2),a
	pop hl
	jr pcrate
pcfour:	pop hl
pcfcer:	ld e,5
	jr pcerr
pcsyn:	ld e,2
pcerr:	ld ix,406Fh
	jp 159h
; All of an array, or a text
pcvar:	ld a,1
	ld (BSUBF),a
	ld ix,BVAR
	call 159h
	xor a
	ld (BSUBF),a
	ld (PCM1+2),a
	ld (PCMN+2),a
	push hl
	ld h,b
	ld l,c
	ld a,(0F663h)
	cp 3
	jr z,pcfour
	ld a,(hl)
	add a,a
	inc a
	ld c,a
	ld b,0
	add hl,bc
	ld (PCM1),hl
	ex de,hl
	or a
	sbc hl,bc
	ld (PCMN),hl
	pop hl
	call pccomma
	call pcspace
	cp ','
	jr z,pcrate
	ld ix,BWORD
	call 159h
	push hl
	ld hl,(PCMN)
	or a
	sbc hl,de
	jp c,pcfour
	ld (PCMN),de
	pop hl
pcrate:	call pccomma
	ld ix,BBYTE
	call 159h
	ld a,e
	cp 4
	jr nc,pcfcer
	ld (PCMA),a
; S for the video memory. PCMREC's level and its pauses come before it
pcopt:	call pcspace
	cp ','
	jr nz,pcdone
	inc hl
	ld a,(PCMR)
	or a
	jr z,pcopt1
	inc a
	ld (PCMR),a		; (2 for the level, 3 for the pauses)
pcopt1:	call pcspace
	cp ','
	jr z,pcopt
	and 0DFh
	cp 'S'
	jr nz,pcopt2
	inc hl
	ld a,(PCMA)
	or 80h
	ld (PCMA),a
	jr pcopt
pcopt2:	ld a,(PCMR)
	or a
	jp z,pcsyn
	ld ix,BBYTE
	call 159h
	ld a,(PCMR)
	cp 3
	ld a,e
	jr c,pcopt3
	jr nz,pcsynb
	or a
	jr z,pcopt4
	ld a,4
	jr pcopt4
pcsynb:	jp pcsyn
pcopt3:	and 15
	add a,a
	add a,a
	add a,a
pcopt4:	ld e,a
	ld a,(PCMA)
	or e
	ld (PCMA),a
	jr pcopt
pcdone:	call pcclose
	push hl
	ld a,(PCMN+2)
	ld d,a
	ld a,(PCM1+2)
	ld e,a
	ld hl,(PCM1)
	ld bc,(PCMN)
	ld a,(PCMR)
	or a
	ld a,(PCMA)
	jr nz,pcd1
	call 186h
	jr pcd2
pcd1:	call 189h
pcd2:	pop hl
	jr nc,pcd3
	dec a			; (2 is STOP's, which BASIC sees itself)
	jp z,pcfcer
pcd3:	or a
	ret

pcspace: ld a,(hl)
	cp ' '
	ret nz
	inc hl
	jr pcspace
pccomma: ld c,','
	jr pcwant
pcopen:	ld c,'('
	jr pcwant
pcclose: ld c,')'
pcwant:	call pcspace
	cp c
	jp nz,pcsyn
	inc hl
	ret
; The value at HL up to 1FFFFh: A and DE. One below 0 is an address as BASIC has it
pcaddr:	ld ix,BVAL
	call 159h
	push hl
	ld ix,BDBL
	call 159h
	ld hl,0
	ld e,l			; EHL
	ld a,(BDAC)
	and 7Fh
	sub 40h
	jr c,pca4
	jr z,pca4
	cp 7
	jp nc,pcfour
	ld b,a
	ld ix,BDAC+1
	ld d,0
pca1:	ld a,(ix+0)
	bit 0,d
	jr nz,pca2
	rrca
	rrca
	rrca
	rrca
	dec ix
pca2:	inc ix
	inc d
	and 15
	push bc
	push de
	push af
	ld d,e			; times 10
	ld b,h
	ld c,l
	add hl,hl
	rl e
	add hl,hl
	rl e
	add hl,bc
	ld a,e
	adc a,d
	ld e,a
	add hl,hl
	rl e
	pop af
	ld c,a
	ld b,0
	add hl,bc
	ld a,e
	adc a,b
	pop de
	ld e,a
	pop bc
	djnz pca1
	ld a,(BDAC)
	or a
	jp p,pca4
	ex de,hl		; (HL below 0, by its low 16 bits)
	ld hl,0
	or a
	sbc hl,de
	ld e,0
pca4:	ld a,e
	cp 2
	jp nc,pcfour
	ex de,hl
	pop hl
	ret
