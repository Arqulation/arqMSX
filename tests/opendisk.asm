; What tests/opendisk.txt puts at C000h: MSX-DOS's functions on a disk that's the folder tests/opendisk
	org 0C000h
BDOS	equ 0F37Dh
	ei
	ld de,0D000h
	ld c,1Ah
	call BDOS
	ld de,hello
	ld c,0Fh		; open it
	call BDOS
	ld (0D800h),a
	ld hl,1
	ld (hello+14),hl
	ld de,hello
	ld hl,100
	ld c,27h		; and ask for more than it has
	call BDOS
	ld (0D801h),hl
	ld (0D803h),a
	ld de,new
	ld c,16h		; another one
	call BDOS
	ld (0D804h),a
	ld hl,1
	ld (new+14),hl
	ld de,0C000h
	ld c,1Ah
	call BDOS
	ld de,new
	ld hl,3000		; of three clusters
	ld c,26h
	call BDOS
	ld (0D805h),a
	ld de,new
	ld c,10h
	call BDOS
	ld (0D806h),a
	ld de,0D100h
	ld c,1Ah
	call BDOS
	ld de,all
	ld c,11h		; the directory: how many there are
	call BDOS
	ld b,0
count:	or a
	jr nz,counted
	inc b
	push bc
	ld de,all
	ld c,12h
	call BDOS
	pop bc
	jr count
counted:
	ld a,b
	ld (0D807h),a
	ld hl,0
	ld (new+12),hl
	ld (new+33),hl
	ld (new+35),hl
	ld de,new
	ld c,0Fh
	call BDOS
	ld hl,(new+16)
	ld (0D808h),hl		; its size
	ld hl,1
	ld (new+14),hl
	ld hl,2000
	ld (new+33),hl
	ld de,new
	ld hl,1000
	ld c,27h
	call BDOS
	ld (0D80Ah),hl
	ld hl,0D100h		; is it what was written
	ld de,0C000h+2000
	ld bc,1000
same:	ld a,(de)
	cpi
	jr nz,wrong
	inc de
	jp pe,same
	ld a,1
	ld (0D80Ch),a
wrong:	ld de,new
	ld c,13h		; and it's gone again
	call BDOS
	ld (0D80Dh),a
	ld de,new
	ld c,0Fh
	call BDOS
	ld (0D80Eh),a
	di
done:	jr done
hello:	db 0,"HELLO   TXT"
	ds 25
new:	db 0,"NEW     DAT"
	ds 25
all:	db 0,"???????????"
	ds 25
