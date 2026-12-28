; The FM ROM's 64 voices for RDDATA and code 82h, by the names MSX-MUSIC gives them. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; They're this BIOS's own, not a real ROM's: those that the chip has an instrument for are that instrument, the others were
; made for it. Bytes: tremolo, vibrato, held, shorter when high and multiple (modulator, carrier), its level, wave shapes and
; feedback, attack and decay, sustain level and release
voices:
	db 13h,01h,99h,00h,0F2h,0C4h,11h,23h	; piano 1
	db 13h,11h,1Ch,04h,0F3h,0D4h,22h,24h	; piano 2
	db 71h,61h,1Eh,17h,0D0h,78h,00h,17h	; violin
	db 31h,61h,0Eh,07h,0A8h,64h,70h,27h	; flute 1
	db 32h,21h,1Eh,06h,0E0h,76h,00h,28h	; clarinet
	db 31h,22h,16h,05h,0E0h,71h,00h,18h	; oboe
	db 21h,61h,1Dh,07h,82h,81h,10h,07h	; trumpet
	db 22h,21h,24h,06h,75h,62h,00h,08h	; pipe organ 1
	db 17h,02h,18h,00h,0FAh,0F8h,0A6h,0A8h	; xylophone
	db 23h,21h,2Dh,14h,0A2h,72h,00h,07h	; organ
	db 13h,41h,1Ah,0Dh,0D8h,0F7h,23h,13h	; guitar
	db 03h,01h,16h,04h,0F6h,0F4h,54h,34h	; santoor 1
	db 16h,01h,20h,03h,0F6h,0D3h,34h,25h	; electric piano 1
	db 05h,01h,1Ah,05h,0FAh,0F6h,42h,34h	; clavichord 1
	db 13h,01h,83h,11h,0FAh,0E4h,10h,04h	; harpsichord 1
	db 14h,02h,14h,06h,0FAh,0E5h,20h,14h	; harpsichord 2
	db 17h,0C1h,24h,07h,0F8h,0F8h,22h,12h	; vibraphone
	db 12h,01h,17h,05h,0F9h,0F5h,53h,34h	; koto 1
	db 01h,00h,06h,06h,0F8h,0F6h,75h,46h	; taiko
	db 20h,20h,02h,07h,0F0h,0F0h,00h,05h	; engine 1
	db 0E2h,0E1h,10h,05h,31h,32h,10h,04h	; UFO
	db 07h,02h,1Ch,02h,0F4h,0F3h,33h,24h	; synthesizer bell
	db 0Dh,01h,22h,00h,0F3h,0F2h,22h,22h	; chime
	db 61h,50h,0Ch,05h,0C2h,0F5h,20h,42h	; synthesizer bass
	db 41h,61h,0Bh,18h,85h,0F7h,71h,07h	; synthesizer
	db 03h,00h,08h,07h,0F9h,0F7h,86h,57h	; synthesizer percussion
	db 0Eh,00h,06h,07h,0FAh,0F8h,87h,68h	; synthesizer rhythm
	db 0Eh,02h,04h,07h,0F7h,0F6h,66h,56h	; harmonic drum
	db 08h,05h,10h,05h,0FAh,0F8h,86h,78h	; cowbell
	db 0Eh,0Fh,00h,07h,0FCh,0FAh,0A9h,9Ah	; hi-hat, closed
	db 0Eh,01h,00h,07h,0F9h,0F8h,87h,77h	; snare drum
	db 01h,00h,0Ch,04h,0F9h,0F7h,86h,67h	; bass drum
	db 11h,01h,18h,02h,0F3h,0C3h,12h,24h	; piano 3
	db 14h,11h,22h,02h,0F5h,0D3h,24h,25h	; electric piano 2
	db 07h,01h,18h,03h,0F7h,0F4h,55h,34h	; santoor 2
	db 21h,21h,17h,07h,83h,82h,10h,17h	; brass
	db 22h,61h,1Ch,03h,96h,74h,30h,17h	; flute 2
	db 03h,01h,14h,06h,0FAh,0F5h,42h,34h	; clavichord 2
	db 06h,02h,18h,04h,0FAh,0F5h,42h,34h	; clavichord 3
	db 04h,01h,19h,04h,0F9h,0F4h,53h,33h	; koto 2
	db 24h,22h,20h,05h,75h,62h,00h,08h	; pipe organ 2
	db 1Ah,01h,24h,02h,0F7h,0D3h,34h,25h	; Rhodes piano, left
	db 1Eh,11h,26h,02h,0F7h,0D3h,34h,25h	; Rhodes piano, right
	db 61h,61h,1Bh,07h,64h,55h,10h,16h	; orchestra, left
	db 62h,61h,1Dh,07h,64h,55h,10h,16h	; orchestra, right
	db 0E1h,61h,18h,07h,72h,63h,00h,16h	; synthesizer violin
	db 24h,61h,18h,06h,0B3h,82h,00h,08h	; synthesizer organ
	db 61h,21h,14h,07h,85h,83h,20h,17h	; synthesizer brass
	db 21h,22h,24h,02h,84h,72h,20h,17h	; tube
	db 03h,02h,16h,06h,0FBh,0F6h,53h,45h	; shamisen
	db 0C5h,0C1h,1Ah,02h,0A3h,72h,22h,14h	; magical
	db 0E1h,0C0h,08h,05h,53h,42h,20h,15h	; huwawa
	db 0E2h,61h,1Eh,03h,73h,52h,20h,14h	; wander flat
	db 61h,41h,09h,07h,0F1h,0E3h,20h,13h	; hard rock
	db 2Bh,20h,06h,07h,0F1h,0F1h,10h,06h	; machine
	db 6Bh,60h,06h,07h,0F1h,0F1h,10h,06h	; machine, vibrato
	db 41h,02h,10h,05h,0A7h,0F6h,43h,45h	; comic
	db 0C3h,42h,08h,06h,97h,0D6h,43h,46h	; comic effect
	db 43h,44h,06h,07h,0F5h,0F5h,55h,45h	; laser
	db 2Fh,2Eh,00h,07h,0F0h,0F1h,00h,06h	; noise
	db 0CFh,45h,12h,04h,0F4h,0F3h,33h,24h	; star 1
	db 0CBh,47h,10h,04h,0F4h,0F3h,33h,24h	; star 2
	db 21h,20h,00h,07h,0F0h,0E0h,00h,05h	; engine 2
	db 00h,00h,3Fh,00h,0Fh,0Fh,0F0h,0FFh	; silence
plain	equ voices		; (the program's own voice before it gives one)
