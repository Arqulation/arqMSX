; arqMSX's open BIOS: Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Where an MSX1's BIOS has its routines: there are programs, tapes most of all, that call them there and not through the table
; at the start. Each goes on to the table; what the routines are made of is in parts, wherever there's room between these
	hole 1B6h
	jp 0Ch
	hole 1D1h
	jp 14h
	hole 1FFh
	jp 159h
	hole 205h
	jp 30h
	hole 217h
	jp 1Ch
	hole 25Eh
	jp 24h
	hole 3FBh
	jp 0BAh
	hole 44Eh
	ret			; (a key goes down: a cartridge calls it for nothing that lasts)
	hole 468h
	jp 156h
	hole 46Fh
	jp 0B7h
	hole 49Dh
	jp 3Bh
	hole 4BDh
	jp 90h
	hole 50Eh
	jp 6Ch
	hole 538h
	jp 6Fh
	hole 570h
	jp 44h
	hole 577h
	jp 41h
	hole 57Fh
	jp 47h
	hole 594h
	jp 78h
	hole 5B4h
	jp 7Bh
	hole 5D2h
	jp 72h
	hole 602h
	jp 7Eh
	hole 61Fh
	jp 75h
	hole 659h
	jp 81h
	hole 6A8h
	jp 69h
	hole 6E4h
	jp 84h
	hole 6F9h
	jp 87h
	hole 704h
	jp 8Ah
	hole 70Fh
	jp 59h
	hole 744h
	jp 5Ch
	hole 777h
	jp clsany		; (in the middle of the first BIOS: three disks call it to clear the screen)
grpjmp:	jp grpprt		; (what's at 008Fh is this address's upper half, and one disk runs into it: 07h does nothing)
	hole 7CDh
	jp 4Dh
	hole 7D7h
	jp 4Ah
	hole 7DFh
	jp 53h
	hole 7ECh
	jp 50h
	hole 815h
	jp 56h
	hole 83Bh
	jp 0D2h
	hole 848h
	ret nz
	jp clsany		; (0849h: programs call it to clear the screen whatever the flags are)
	hole 84Fh
	jp 5Fh
	hole 85Dh
	jp 0A5h
	hole 884h
	jp 0A8h
	hole 88Eh
	jp 0C6h
	hole 89Dh
	jp 0ABh
	hole 8BCh
	jp 0A2h
	hole 0B15h
	jp 0CCh
	hole 0B26h
	jp 0C9h
	hole 0B2Bh
	jp 0CFh
	hole 0BF2h		; (where HL's character is on the screen, for a compiler's programs)
	jp textadr
	hole 0C3Ch
	jp 38h
	hole 0D02h
; The end of an interrupt. Cartridges with a hook of their own jump here when they've done all there was
; to do, with IX on top of the stack
kiend:
	pop ix
	pop iy
	pop af
	pop bc
	pop de
	pop hl
	ex af,af'
	exx
	pop af
	pop bc
	pop de
	pop hl
	ei
	ret
; And one that waits for a key with interrupts off calls this, right behind it: the keyboard's looked at, and A isn't 0
; when HL points at a key
	call keyscan
	ld hl,(GETPNT)
	ld a,(PUTPNT)
	sub l
	ret
	hole 0D6Ah
	jp 9Ch
	hole 0DA5h		; what the keys say, the keyboard's rows 0 to 5, for those who read the keyboard themselves
keysplain:
	db "0123456789-=",5Ch,"[];",27h,60h,",./",0
	db "abcdefghijklmnopqrstuvwxyz"
keysshift:
	db ")!@#$%^&*(_+|{}:",22h,"~<>?",0
	db "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
	hole 0F3Dh
	jp 132h
	hole 0F74h
	ld a,0Eh		; (the key click's bit off)
	out (PPICTL),a
	ret
	hole 0F7Ah
	jp 135h
	hole 10B9h
	ret			; (two cartridges end the sound of a frame with a jump here, to something that comes back)
	hole 10CBh
	jp 9Fh
	hole 10F9h
	jp 0BDh
	hole 1102h
	jp 93h
	hole 110Eh
	jp 96h
	hole 1113h
	jp 0C0h
	hole 11C4h
	jp 99h
	hole 11EEh
	jp 0D5h
	hole 1240h		; (a program that leaves an address too many on the stack returns to here)
	ret
	hole 1253h
	jp 0D8h
	hole 1273h
	jp 0DEh
	hole 12ACh
	jp 0DBh
	hole 1384h
	jp 0F3h
	hole 139Dh
	jp 3Eh
	hole 1449h
	jp 13Eh
	hole 144Ch
	jp 138h
	hole 144Fh
	jp 13Bh
	hole 1452h
	jp 141h
	hole 1455h		; (a cartridge calls 155h for KILBUF, so this address's 14h is an instruction: it must do no harm)
getv2:	jp getvc2
	hole 145Fh
	jp 14Ah
	hole 146Ah
	jp 20h
	hole 1470h
	jp 150h
	hole 1474h
	jp 153h
	hole 1477h
	jp gv1			; (HL where byte L of voice A is)
	hole 148Ah
	jp 144h
	hole 148Eh
	jp 147h
	hole 1492h
	jp 0F9h
	hole 14EBh
	jp 0F6h
	hole 1504h
	jp queue		; (HL where the six bytes of queue A are)
	hole 1510h
	jp 8Dh
	hole 1599h
	jp 10Eh
	hole 15DFh
	jp 111h
	hole 1639h
	jp 114h
	hole 1640h
	jp 117h
	hole 1647h
	jp 11Dh
	hole 1676h
	jp 11Ah
	hole 167Eh
	jp 120h
	hole 16ACh
	jp 0FCh
	hole 16C5h
	jp 0FCh
	hole 16EEh
	jp 0FFh
	hole 170Ah
	jp 10Bh
	hole 172Ah
	jp 108h
	hole 173Ch
	jp 105h
	hole 175Dh
	jp 102h
	hole 1809h
	jp 123h
	hole 18C7h
	jp 126h
	hole 18CFh
	jp 129h
	hole 18E4h
	jp 12Ch
	hole 197Ah
	jp 12Fh
	hole 19DDh
	jp 0F0h
	hole 19E9h
	jp 0E7h
	hole 19F1h
	jp 0EAh
	hole 1A19h
	jp 0EDh
	hole 1A63h
	jp 0E1h
	hole 1ABCh
	jp 0E4h
	hole 1B45h
	jp 18h
	hole 1B63h
	jp 14Dh
