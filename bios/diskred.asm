; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; MSX-DOS 2: functions 01h to 0Bh, when handles 0 and 1 can be something else than the keyboard and the screen
	local
; What MSX-DOS 2's functions all come to
bdosg:	push hl
	ld hl,eiback
	ex (sp),hl
	ld (FNBC),bc
	dec c
	ld (D2A),a
	ld a,c
	inc c
	cp 11
	ld a,(D2A)
	jr nc,rg2
	ld a,c
	ld hl,redtab-2
	add a,a
	add a,l
	ld l,a
	jr nc,rg1
	inc h
rg1:	ld a,(hl)
	inc hl
	ld h,(hl)
	ld l,a
	ld a,(REDIR)
	rrca			; carry: it's read from a file
	jp (hl)
; For others, how many records there were is in HL
bdosh:	call bdosg
	push af
	ld a,(FNBC)
	and 0FEh
	cp 26h
	jr nz,rh1
	ex de,hl
rh1:	pop af
	ret
; Those up to 30h give back what they have in L, and B in H, but for some that have something else in HL. The clock's have
; it in C, or BC
rg2:	ld a,c
	cp 67h
	jp z,format2
	cp 1Bh			; (that one's HL, too)
	jr z,rg6
	cp 31h
rg6:	ld a,(D2A)
	jp nc,gate
	push af
	ld a,1
	ld (REDRES),a
	pop af
	call gate
	push af
	ld a,(FNBC)
	and 0FEh
	cp 26h			; (how many records there were is in DE)
	jr nz,rg7
	ex de,hl
	jr rg8
rg7:	ld a,(REDRES)
	or a
	jr z,rg3
rg8:
	pop af
	push af
	ld l,a
	ld h,b
rg3:	ld a,(FNBC)
	cp 2Ch
	jr nz,rg4
	ld b,h
	ld c,l
rg4:	sub 2Ah
	cp 4
	jr nc,rg5
	cp 2
	jr z,rg5
	pop af
	ld c,a
	ret
rg5:	pop af
	ret
redtab:	dw rconin,rconout,auxin,auxout,lstout,rdirio,rraw
	dw rnoecho,rstring,rline,rstat
rconin:	call rkey
	cp 16
	call nz,echoch
	ld l,a
	ret
echoch:	push af
	ld e,a
	call rconout
	pop af
	ret
rdirio:	ld a,e
	inc a
	jr z,rd2
	ld a,(REDIR)
	bit 1,a
	jp z,condir
	jr rput
rd2:	ld a,(REDIR)
	rrca
	jp nc,condir
rd3:	call rin
	ld l,a
	ret
rraw:	jr c,rd3
	jp conraw
rnoecho: call rkey
	ld l,a
	ret
rstat:	jp nc,constat
	xor a
	ld l,a
	ret
rstring: ex de,hl
	call ruget
	inc hl
	ex de,hl
	cp '$'
	ret z
	push de
	ld e,a
	call rconout
	pop de
	jr rstring
; The letter E, with tabs as spaces
rconout: ld a,(REDIR)
	bit 1,a
	jp z,conout
	ld a,e
	cp 9
	jr z,ro3
	ld hl,REDCOL
	cp 13
	jr nz,ro1
	ld (hl),0
ro1:	cp 8
	jr nz,ro4
	ld a,(hl)
	or a
	jr z,rput
	dec (hl)
	jr rput
ro4:	cp ' '
	jr c,rput
	inc (hl)
rput:	ld a,e
	ld (REDCH),a
	push bc
	push de
	push hl
	ld bc,49h
	call rfile
	pop hl
	pop de
	pop bc
	ld l,a
	ret z
	ld b,9Ch
; The program ends with error B (function 62h)
redend:	ld c,62h
	jp gate
ro3:	ld e,' '
	call rconout
	ld a,(REDCOL)
	and 7
	jr nz,ro3
	ret
rfile:	set 0,b
	ld a,c
	cp 49h
	jr z,rf1
	dec b
rf1:	ld de,REDCH
	ld hl,1
	call kern
	or a
	ret
; A key, with Ctrl-C to stop
rkey:	ld a,(REDIR)
	rrca
	jp nc,keybrk
	call rin
	cp 3
	ret nz
	jp break
rin:	push bc
	push de
	push hl
	ld bc,48h
	call rfile
	pop hl
	pop de
	pop bc
	ld a,(REDCH)
	ret z
	ld b,9Bh
	jr redend
rline:	jr c,rl0
	ld a,(REDIR)		; (what's typed is on the screen)
	push af
	xor a
	ld (REDIR),a
	call conline
	pop af
	ld (REDIR),a
	xor a
	ret
rl0:	ex de,hl
	call ruget
	ld c,a
	inc hl
	push hl
	inc hl
	ld b,0
rl1:	call rkey
	cp 10
	jr z,rl1
	ld (REDCH),a
	cp 13
	jr z,rl2
	ld a,b
	cp c
	jr z,rl1
	inc b
	call rl3
	push hl
	ld a,(REDCH)
	call echoch
	pop hl
	jr rl1
rl2:	ld a,b
	cp c
	call nz,rl3
	ld a,b
	ld (REDCH),a
	pop hl
	call rl3
	ld a,13
	call echoch
	xor a
	ld l,a
	ret
rl3:	push bc
	ex de,hl
	ld hl,REDCH
	ld bc,1
	push de
	call copy
	pop hl
	inc hl
	pop bc
	ret
; The program's byte at HL
ruget:	push hl
	push de
	push bc
	ld de,REDCH
	ld bc,1
	call copy
	pop bc
	pop de
	pop hl
	ld a,(REDCH)
	ret
