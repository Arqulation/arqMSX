; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; MSX-DOS 2's kernel: the environment, what errors are called, the RAM disk, and what's left
	local

; The environment is names and values, each with a 0 behind it, and one more 0. The name at the program's HL: B how long it
; is with its 0, and ENVN
ename:	push hl
	ld b,1
en1:	call uget
	inc hl
	or a
	jr z,en2
	call term
	jr c,en3
	inc b
	jr nz,en1
en3:	ld a,0C0h
	jp fail
en2:	ld a,b
	dec a
	jr z,en3
	pop hl
	ret
; The item of that name: HL in the segment, and DE its value there. Carry when there's none, then HL is the end
efind:	ld de,SENV
ef1:	push hl
	push de
	ex de,hl
	call segbyt
	or a
	jr z,ef9
ef2:	call segbyt
	call upper
	ld c,a
	ex de,hl
	call uget
	call upper
	ex de,hl
	cp c
	jr nz,ef3
	inc hl
	inc de
	or a
	jr nz,ef2
	ex de,hl
	pop hl
	pop bc
	ret
ef3:	pop hl			; the next one
	call eskip
	call eskip
	ex de,hl
	pop hl
	jr ef1
ef9:	pop hl
	pop de
	scf
	ret
eskip:	call segbyt
	inc hl
	or a
	jr nz,eskip
	ret

dgenv:	push de
	call ename
	ld b,0
	call efind
	ex de,hl
	pop de
	jr nc,gn1
	ld hl,0BFFFh		; (there's always a 0 there)
gn1:	ld a,(FNBC+1)
	ld b,a
; From the segment at HL to the program's DE, B bytes at most
gn2:	push de
	call gn3
	pop de
	ret
gn3:	call segbyt
	inc hl
	call uput
	inc de
	or a
	ret z
	djnz gn3
elong:	ld a,0BFh
	jp fail
dfenv:	push hl
	ld hl,SENV
fv1:	dec de
	ld a,d
	or e
	jr z,fv2
	call segbyt
	or a
	jr z,fv2
	call eskip
	call eskip
	jr fv1
fv2:	pop de
	ld a,(FNBC+1)
	ld b,a
	push de
	call gn2
	pop hl
	ret

dsenv:	call uget		; (one that has no name is nowhere, without an error)
	or a
	ret z
	push de
	call ename
	ld a,b
	ld (ENVN),a
	pop de
	push hl
	ex de,hl		; how long the value is, with its 0
	push hl
	ld bc,0
sv1:	call uget
	inc hl
	inc bc
	or a
	jr z,sv2
	ld a,b
	or a
	jr z,sv1
	jr elong
sv2:	pop de
	pop hl
	push de
	push bc
	push hl
	call efind		; the old one goes
	jr c,sv4
	push hl
	ex de,hl
	call eskip
	push hl
sv3:	call segbyt
	or a
	jr z,sv5
	call eskip
	call eskip
	jr sv3
sv5:	inc hl
	pop de			; from there to the end
	or a
	sbc hl,de
	ld b,h
	ld c,l
	ex de,hl
	pop de
	call segcpy
sv4:	pop hl
	pop bc
	pop de
	dec bc
	ld a,b
	or c
	ret z
	inc bc
	push de
	push hl
	ld a,(ENVN)
	add a,c
	ld c,a
	jr nc,sv6
	inc b
sv6:	push bc
	ld hl,SENV
sv7:	call segbyt
	or a
	jr z,sv8
	call eskip
	call eskip
	jr sv7
sv8:	pop bc			; all goes up
	push hl
	add hl,bc
	ld de,SENVE-1
	or a
	sbc hl,de
	add hl,de
	ld a,0DEh
	jp nc,fail
	ex de,hl
	pop hl
	push hl
	ld bc,SENV-1
	or a
	sbc hl,bc
	ld b,h
	ld c,l
	pop hl
	call segup
	pop hl			; and the new one's in front
	ld de,SENV
sv9:	call uget
	call upper
	call sput
	jr nz,sv9
	pop hl
sva:	call uget
	call sput
	jr nz,sva
	ret
sput:	inc hl
	ex de,hl
	call segput
	inc hl
	ex de,hl
	or a
	ret
; SEGCPY from the end down
segup:	ld a,i
	push af
	di
	in a,(0FEh)
	ld (SEGSAV),a
	ld a,(D2SEG)
	out (0FEh),a
	lddr
	ld a,(SEGSAV)
	out (0FEh),a
	pop af
	ret po
	ei
	ret

getdta:	ld de,(DMA)
	ret
getverify:
	ld a,(VERIFY)
	or a
	jr z,gv1
	ld a,0FFh
gv1:	ld b,a
	ret
fflush:	push de
	call flush
	pop de
	inc d
	ret nz
	ld a,0FFh
	ld (DSDRV),a
	ld (BSDRV),a
	xor a
	ld (D2TWO),a
	ld (D2TWO+1),a
	ret
geterr:	ld a,(LASTER)
	ld b,a
	ret
defab:	ret			; (MSXDOS2.SYS has these)
defer2:	ret
buffers: ld a,b
	or a
	jr z,bu2
	cp 21
	jr c,bu1
	ld a,20
bu1:	ld (BUFN),a
bu2:	ld a,(BUFN)
	ld b,a
	ret
assign:	inc d
	dec d
	jr z,ag1
	inc d
	jr nz,ag2
ag1:	ld d,b
	ret
ag2:	dec d
	ld a,b
	cp d
	ret z
	ld a,0DBh
	jp fail
dskchk:	ld a,(FNA)
	or a
	jr z,dc1
	ld a,b
	ld (CHECK),a
dc1:	ld a,(CHECK)
	ld b,a
	ret
dosver:	ld bc,231h
	ld de,0
	ret
redirect:
	ld a,(FNA)
	or a
	ld hl,REDIR
	ld c,(hl)
	jr z,rd1
	ld (hl),b
rd1:	ld b,c
	ret
formatd:
	ld a,0F0h		; (CALL FORMAT does it)
	jp fail

ramdpb:	db 7,0FFh
	dw 512
	db 15,4,0,1
	dw 1
	db 2,64
	dw 7,0
	db 1
	dw 3,SFATH
ramdisk:
	ld a,b
	inc a
	jp z,rk9
	ld hl,RAMDS
	dec a
	jp z,rk5
	ld a,(hl)
	or a
	ld a,0BCh
	jp nz,fail
	ld c,b
	ld hl,SRAMD
rk1:	push bc
	ld a,1
	ld b,0
	call MAPJMP
	pop bc
	jr c,rk2
	call segput
	inc hl
	ld a,(RAMDS)
	inc a
	ld (RAMDS),a
	cp c
	jr nz,rk1
rk2:	ld a,(RAMDS)
	or a
	ld a,0DEh
	jp z,fail
	ld hl,ramdpb
	ld de,DPBH
	ld bc,21
	ldir
	ld a,(RAMDS)		; 32 sectors each: a FAT that's as large as it must be, and room for more files the
	ld c,1			; more there are
	cp 11
	jr c,rk7
	inc c
	cp 22
	jr c,rk7
	inc c
rk7:	push af
	rrca
	rrca
	and 15
	add a,4
	ld b,a
	add a,a
	add a,a
	add a,a
	add a,a
	ld (DPBH+11),a
	ld a,c
	ld (DPBH+16),a
	add a,a
	inc a
	ld (DPBH+17),a
	add a,b
	ld (DPBH+12),a
	ld c,a
	pop af
	ld l,a
	ld h,0
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	add hl,hl
	inc hl
	inc hl
	ld b,0
	or a
	sbc hl,bc
	ld (DPBH+14),hl
	ld hl,(DIRBUF)
	push hl
	push af
	call flush
	pop af
	pop hl
	ld bc,512
	call clear
	ld a,0FFh
	ld (DSDRV),a
	ld hl,(DIRBUF)
	ld de,SFATH
	ld b,3
rk3:	push bc
	push hl
	ld bc,512
	call segcpy
	pop hl
	pop bc
	djnz rk3
	ld iy,DPBH
	ld a,(DPBH+12)
	sub (iy+17)
	ld b,a
	ld e,(iy+17)
	ld d,0
rk4:	push bc
	ld b,1
	ld a,1
	ld hl,(DIRBUF)
	call sectors
	inc de
	pop bc
	djnz rk4
	ld hl,0
	ld (CWDC+14),hl
	call cwdtxt
	xor a
	call segput
rk9:	ld a,(RAMDS)
	ld b,a
	ret
rk5:	ld b,(hl)
	inc b
	ld (hl),0
	ld hl,SRAMD
rk6:	dec b
	ret z
	call segbyt
	push bc
	ld b,0
	call MAPJMP+3
	pop bc
	inc hl
	jr rk6

; What error B is called: 64 bytes at DE
explain:
	push de
	call explain1
	pop de
	ret
explain1:
	ld a,b
	or a
	ret z
	ld hl,errtab
ex1:	ld a,(hl)
	or a
	jr z,ex5
	cp b
	inc hl
	jr z,ex3
ex2:	ld a,(hl)
	inc hl
	rlca
	jr nc,ex2
	jr ex1
ex3:	ld a,(hl)		; (the last letter has bit 7)
	inc hl
	ld c,a
	and 7Fh
	call uput
	inc de
	ld a,c
	rlca
	jr nc,ex3
	ld b,0
ex4:	xor a
	jp uput
ex5:	ld hl,errsys
	ld a,b
	cp 40h
	jr nc,ex6
	ld hl,errusr
ex6:	ld a,(hl)
	inc hl
	or a
	jr z,ex7
	call uput
	inc de
	jr ex6
ex7:	ld c,b
	ld b,0
	ld h,100
	call digit
	ld h,10
	call digit
	ld a,c
	add a,'0'
	call uput
	inc de
	ld a,(FNBC+1)
	ld b,a
	jr ex4
digit:	ld a,c
	ld l,'0'-1
dg1:	inc l
	sub h
	jr nc,dg1
	add a,h
	ld c,a
	ld a,l
	cp '0'
	jr nz,dg2
	bit 0,b
	ret z
dg2:	set 0,b
	call uput
	inc de
	ret
errsys:	db "System error ",0
errusr:	db "User error ",0
errtab:
	db 255,"Incompatible dis",235
	db 254,"Write erro",242
	db 253,"Disk erro",242
	db 252,"Not read",249
	db 251,"Verify erro",242
	db 250,"Data erro",242
	db 249,"Sector not foun",228
	db 248,"Write protected dis",235
	db 247,"Unformatted dis",235
	db 246,"Not a DOS dis",235
	db 245,"Wrong dis",235
	db 244,"Wrong disk for fil",229
	db 243,"Seek erro",242
	db 242,"Bad file allocation tabl",229
	db 240,"Cannot format this driv",229
	db 223,"Internal erro",242
	db 222,"Not enough memor",249
	db 220,"Invalid MSX-DOS cal",236
	db 219,"Invalid driv",229
	db 218,"Invalid filenam",229
	db 217,"Invalid pathnam",229
	db 216,"Pathname too lon",231
	db 215,"File not foun",228
	db 214,"Directory not foun",228
	db 213,"Root directory ful",236
	db 212,"Disk ful",236
	db 211,"Duplicate filenam",229
	db 210,"Invalid directory mov",229
	db 209,"Read only fil",229
	db 208,"Directory not empt",249
	db 207,"Invalid attribute",243
	db 206,"Invalid . or .. operatio",238
	db 205,"System file exist",243
	db 204,"Directory exist",243
	db 203,"File exist",243
	db 202,"File already in us",229
	db 201,"Cannot transfer above 64",203
	db 200,"File allocation erro",242
	db 199,"End of fil",229
	db 198,"File access violatio",238
	db 197,"Invalid process i",228
	db 196,"No spare file handle",243
	db 195,"Invalid file handl",229
	db 194,"File handle not ope",238
	db 193,"Invalid device operatio",238
	db 192,"Invalid environment strin",231
	db 191,"Environment string too lon",231
	db 190,"Invalid dat",229
	db 189,"Invalid tim",229
	db 188,"RAM disk (drive H:) already exist",243
	db 187,"RAM disk does not exis",244
	db 186,"File handle has been delete",228
	db 184,"Invalid sub-function numbe",242
	db 159,"Ctrl-STOP presse",228
	db 158,"Ctrl-C presse",228
	db 157,"Disk operation aborte",228
	db 156,"Error on standard outpu",244
	db 155,"Error on standard inpu",244
	db 143,"Wrong version of COMMAN",196
	db 142,"Unrecognized comman",228
	db 141,"Command too lon",231
	db 139,"Invalid paramete",242
	db 138,"Too many parameter",243
	db 137,"Missing paramete",242
	db 136,"Invalid optio",238
	db 135,"Invalid numbe",242
	db 134,"File for HELP not foun",228
	db 133,"Wrong version of MSX-DO",211
	db 132,"Cannot concatenate destination fil",229
	db 131,"Cannot create destination fil",229
	db 130,"File cannot be copied onto itsel",230
	db 129,"Cannot overwrite previous destination fil",229
	db 0
