; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; MSX-DOS's kernel: the screen, the keyboard, the printer and the clock

bios:	ld iy,(EXPTBL-1)
	jp 1Ch
; The letter A, on the screen and on the printer when Ctrl-P was typed. All registers stay
outch:	push af
	push bc
	push de
	push hl
	push ix
	push iy
	push af
	ld ix,CHPUT
	call bios
	pop bc
	ld a,(ECHO)
	or a
	ld a,b
	call nz,print
	pop iy
	pop ix
	pop hl
	pop de
	pop bc
	pop af
	ret
print:	ld ix,LPTOUT
	jr bios
; Z when no key waits
waits:	push ix
	push iy
	ld ix,CHSNS
	call bios
	pop iy
	pop ix
	ret
key:	push ix
	push iy
	ld ix,CHGET
	call bios
	pop iy
	pop ix
	ret

; Ctrl-C, S, P and N, when one of them is the next key
special:
	call waits
	ret z
	ld hl,(GETPNT)
	ld a,(hl)
	cp 3
	jr z,brk
	cp 19
	jr z,sp10
	cp 16
	jr z,sp11
	cp 14
	ret nz
	call key
	xor a
	jr sp12
sp11:	call key
	ld a,1
sp12:	ld (ECHO),a
	ret
sp10:	call key
	call key
	cp 3
	ret nz
brk:	call waits
	call nz,key
	jp break
; A key, and Ctrl-C stops the program
keybrk:	call key
	cp 3
	jr z,brk
	cp 16
	jr z,kb1
	cp 14
	ret nz
	xor a
	jr kb2
kb1:	ld a,1
kb2:	ld (ECHO),a
	jr keybrk

conout:	push de
	ld a,e
	call outch
	call special
	pop de
	ld a,e
	ld l,a
	ret
	if KERNEL2=0
conin:	call keybrk
	call outch
	ld l,a
	ret
coninq:	call keybrk
	ld l,a
	ret
conraw:	call key
	ld l,a
	ret
condir:	ld a,e
	cp 0FFh
	jr nz,cd1
	call waits
	ld a,0
	ld l,a
	ret z
	jr conraw
cd1:	call outch
	ld l,a
	ret
constat:
	call special
	call waits
	ld a,0
	jr z,cs1
	dec a
cs1:	ld l,a
	ret
	endif
lstout:	push ix
	push iy
	ld a,e
	call print
	pop iy
	pop ix
	ld a,e
	ld l,a
	ret
	if KERNEL2=0
auxin:	call 0F371h
	ld l,a
	ret
	endif
auxout:	ld a,e
	call 0F374h
	ld l,a
	ret

	if KERNEL2=0
; A line, to DE+2 on: DE has how many letters there may be, and DE+1 how many there are now. Those are the template
conline:
	push de
	ld h,d
	ld l,e
	ld de,(SECBUF)
	inc d
	ld bc,256
	call copy		; it stays here, a byte with its length before it
	ld hl,(SECBUF)
	inc h
	ld a,(hl)
	or a
	jr z,li9
	inc hl
	cp (hl)
	jr nc,li1
	ld (hl),0
li1:	call editor		; A letters at HL
	ld b,0
	ld c,a
	push hl
	add hl,bc
	ld (hl),13
	pop hl
	pop de
	push de
	push bc
	inc de
	inc de
	inc bc
	call copy
	pop bc
	ld hl,(SECBUF)
	inc h
	ld (hl),c
	pop de
	inc de
	ld bc,1
	call copy
	push af
li9:	pop af
	xor a
	ld l,a
	ret

	endif
; A line with nothing before it
typed:	ld hl,(SECBUF)
	inc h
	ld (hl),128
	inc hl
	ld (hl),0
	call editor
	push af
	ld a,10
	call outch
	pop af
	ret

; What's typed is at (SECBUF), B letters of it; the template 256 further, its most letters and its own number first,
; and C is where that is at
editor:	xor a
	ld (INSERT),a
	ld b,a
	ld c,a
ed1:	push bc
	call keybrk
	pop bc
	cp 13
	jr z,ed9
	ld hl,ed1
	push hl
	cp 8
	jp z,rubout
	cp 29
	jp z,rubout
	cp 28
	jp z,copy1
	cp 31
	jp z,copyall
	cp 24
	jp z,copyup
	cp 127
	jr z,skip1
	cp 12
	jp z,skipup
	cp 30
	jp z,void
	cp 27
	jp z,void
	cp 21
	jp z,void
	cp 11
	jp z,newline
	cp 10
	ret z
	cp 18
	jr nz,putc
	ld a,(INSERT)
	cpl
	ld (INSERT),a
	ret
putc:	call put
	ld a,(INSERT)
	or a
	ret nz
skip1:	call tlen
	cp c
	ret z
	inc c
	ret
ed9:	call outch
	ld a,b
	ld hl,(SECBUF)
	ret
; The letter A is added
put:	ld d,a
	ld hl,(SECBUF)
	inc h
	ld a,(hl)
	dec a
	cp b
	ret z			; (no room)
	dec h
	ld a,l
	add a,b
	ld l,a
	jr nc,pu1
	inc h
pu1:	ld (hl),d
	inc b
	ld a,d
	cp 32
	jp nc,outch
	ld a,'^'
	call outch
	ld a,d
	add a,64
	jp outch
tlen:	ld hl,(SECBUF)
	inc h
	inc hl
	ld a,(hl)
	ret
; The template's letter C, or Z when it has no more
tchar:	call tlen
	cp c
	ret z
	inc hl
	ld a,l
	add a,c
	ld l,a
	jr nc,tc1
	inc h
tc1:	ld a,(hl)
	or a
	ret nz
	inc a
	ld a,0
	ret
copy1:	call tchar
	ret z
	inc c
	jr put
copyall:
	call tchar
	ret z
	inc c
	call put
	jr copyall
copyup:	call upto
	ret nz
cy1:	push af
	call copy1
	pop af
	dec a
	jr nz,cy1
	ret
skipup:	call upto
	ret nz
	add a,c
	ld c,a
	ret
; A how far the template's next letter is that's typed now. NZ when there's none
upto:	push bc
	call key
	pop bc
	ld d,a
	push bc
	ld e,0
up1:	inc c
	inc e
	call tchar
	jr z,up2
	cp d
	jr nz,up1
	pop bc
	ld a,e
	ret
up2:	pop bc
	inc a
	or 1
	ret
rubout:	ld a,b
	or a
	ret z
	dec b
	ld a,c
	or a
	jr z,rb1
	dec c
rb1:	ld hl,(SECBUF)
	ld a,l
	add a,b
	ld l,a
	jr nc,rb2
	inc h
rb2:	ld a,(hl)
	cp 32
	call c,rb3
rb3:	ld a,8
	call outch
	ld a,' '
	call outch
	ld a,8
	jp outch
void:	ld a,b
	or a
	jr z,vo1
	call rubout
	jr void
vo1:	ld c,0
	ret
newline:
	ld hl,(SECBUF)
	ld d,h
	ld e,l
	inc d
	inc de
	ld a,b
	ld (de),a
	inc de
	or a
	jr z,nl1
	ld c,b
	ld b,0
	ldir
nl1:	ld bc,0
	ld a,13
	call outch
	ld a,10
	jp outch

; --- The clock: an MSX2's chip, or for an MSX the date it was told

; A and the number in the clock's registers C and C+1, the ones and the tens
two:	ld a,c
	inc a
	out (CLKADR),a
	in a,(CLKDAT)
	and 15
	ld b,a
	add a,a
	add a,a
	add a,b
	add a,a
	ld b,a
	ld a,c
	out (CLKADR),a
	in a,(CLKDAT)
	and 15
	add a,b
	ret
; and the other way
totwo:	ld b,0
to1:	sub 10
	jr c,to2
	inc b
	jr to1
to2:	add a,10
	push af
	ld a,c
	out (CLKADR),a
	pop af
	out (CLKDAT),a
	ld a,c
	inc a
	out (CLKADR),a
	ld a,b
	out (CLKDAT),a
	ret
bank:	push af
	ld a,13
	out (CLKADR),a
	pop af
	out (CLKDAT),a
	ret

; DE the date and HL the time, as a directory has them
now:	call today
	ld a,l
	add a,a
	ld l,a
	ld a,d
	cp 8
	jr c,nw1
	inc l
nw1:	rrca
	rrca
	rrca
	and 0E0h
	or e
	ld e,a
	ld d,l
	push de
	call clock
	ld a,h
	add a,a
	add a,a
	add a,a
	ld h,a
	ld a,l
	rrca
	rrca
	rrca
	and 7
	or h
	ld h,a
	ld a,l
	rrca
	rrca
	rrca
	and 0E0h
	srl d
	or d
	ld l,a
	pop de
	ret

; L the year from 1980 on, D the month, E the day
today:	ld a,(HASRTC)
	or a
	jr z,td1
	ld a,8
	call bank
	ld c,11
	call two
	ld l,a
	ld c,9
	call two
	ld d,a
	ld c,7
	call two
	ld e,a
	ret
td1:	ld de,(DAY)
	ld a,d
	srl a
	ld l,a
	ld a,d
	and 1
	ld d,a
	ld a,e
	rlca
	rlca
	rlca
	and 7
	bit 0,d
	jr z,td2
	add a,8
td2:	ld d,a
	ld a,e
	and 31
	ld e,a
	ret
; H the hour, L the minute, D the second
clock:	ld hl,0
	ld d,h
	ld e,h
	ld a,(HASRTC)
	or a
	ret z
	ld a,8
	call bank
	ld c,4
	call two
	ld h,a
	ld c,2
	call two
	ld l,a
	ld c,0
	call two
	ld d,a
	ret

getdate:
	call today
	push de
	push hl
	ld a,l			; the day of the week: years, leap years, the month's part and the day
	add a,4
	ld l,a
	ld a,d
	cp 3
	jr nc,gt1
	dec l
gt1:	ld a,l
	srl a
	srl a
	add a,l
	add a,e
	add a,5
	ld c,d
	ld b,0
	ld hl,months-1
	add hl,bc
	add a,(hl)
gt2:	sub 7
	jr nc,gt2
	add a,7
	pop hl
	ld h,0
	ld de,1980
	add hl,de
	pop de
	ld bc,0
	jp inregs
months:	db 0,3,2,5,0,3,5,1,4,6,2,4
long:	db 31,29,31,30,31,30,31,31,30,31,30,31

wrong:	ld a,0FFh
	ld l,a
	ret
setdate:
	ld bc,1980
	or a
	sbc hl,bc
	jr c,wrong
	ld a,h
	or a
	jr nz,wrong
	ld a,l
	if KERNEL2
	cp 100
	else
	cp 120
	endif
	jr nc,wrong
	ld a,d
	dec a
	cp 12
	jr nc,wrong
	ld a,e
	dec a
	push hl
	ld hl,long-1
	ld c,d
	ld b,0
	add hl,bc
	cp (hl)
	pop hl
	jr nc,wrong
	ld a,d
	cp 2
	jr nz,sd1
	ld a,e
	cp 29
	jr nz,sd1
	ld a,l
	and 3
	jr nz,wrong
sd1:	ld a,(HASRTC)
	or a
	jr z,sd2
	ld a,9
	call bank
	ld a,11
	out (CLKADR),a
	ld a,l
	and 3
	out (CLKDAT),a		; how long ago a leap year was
	ld a,8
	call bank
	ld a,l
sd0:	cp 100
	jr c,sd3
	sub 100
	jr sd0
sd3:	ld c,11
	call totwo
	ld a,d
	ld c,9
	call totwo
	ld a,e
	ld c,7
	call totwo
	xor a
	ld l,a
	ret
sd2:	ld a,l
	add a,a
	ld h,a
	ld a,d
	cp 8
	jr c,sd4
	inc h
sd4:	rrca
	rrca
	rrca
	and 0E0h
	or e
	ld l,a
	ld (DAY),hl
	xor a
	ld l,a
	ret

gettime:
	call clock
	xor a
	ld b,a
	ld c,a
	jp inregs
settime:
	ld a,h
	cp 24
	jr nc,wrong2
	ld a,l
	cp 60
	jr nc,wrong2
	ld a,d
	cp 60
	jr nc,wrong2
	ld a,(HASRTC)
	or a
	jr z,sm1
	ld a,8
	call bank
	ld a,h
	ld c,4
	call totwo
	ld a,l
	ld c,2
	call totwo
	ld a,d
	ld c,0
	call totwo
sm1:	xor a
	ld l,a
	ret
wrong2:	jp wrong
