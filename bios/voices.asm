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

; The same as VOICE COPY gives them, 32 bytes each: name (8), transposition (2), feedback (bits 1 to 3), 5 unused, then for each of
; the two parts multiple, level, attack and decay, sustain level and release, and 4 unused. The wave shapes have no place there.
; (A driver for the chip looks for the first one's name from 4E00h on.)
	ds 7000h-$,0FFh
names:
	db "Piano 1 ",0,0,00h,0,0,0,0,0
	db 13h,99h,0F2h,11h,00h,00h,00h,00h,01h,00h,0C4h,23h,00h,00h,00h,00h
	db "Piano 2 ",0,0,08h,0,0,0,0,0
	db 13h,1Ch,0F3h,22h,00h,00h,00h,00h,11h,00h,0D4h,24h,00h,00h,00h,00h
	db "Violin  ",0,0,0Eh,0,0,0,0,0
	db 71h,1Eh,0D0h,00h,00h,00h,00h,00h,61h,00h,78h,17h,00h,00h,00h,00h
	db "Flute 1 ",0,0,0Eh,0,0,0,0,0
	db 31h,0Eh,0A8h,70h,00h,00h,00h,00h,61h,00h,64h,27h,00h,00h,00h,00h
	db "Clarinet",0,0,0Ch,0,0,0,0,0
	db 32h,1Eh,0E0h,00h,00h,00h,00h,00h,21h,00h,76h,28h,00h,00h,00h,00h
	db "Oboe    ",0,0,0Ah,0,0,0,0,0
	db 31h,16h,0E0h,00h,00h,00h,00h,00h,22h,00h,71h,18h,00h,00h,00h,00h
	db "Trumpet ",0,0,0Eh,0,0,0,0,0
	db 21h,1Dh,82h,10h,00h,00h,00h,00h,61h,00h,81h,07h,00h,00h,00h,00h
	db "PipeOrg1",0,0,0Ch,0,0,0,0,0
	db 22h,24h,75h,00h,00h,00h,00h,00h,21h,00h,62h,08h,00h,00h,00h,00h
	db "Xylophon",0,0,00h,0,0,0,0,0
	db 17h,18h,0FAh,0A6h,00h,00h,00h,00h,02h,00h,0F8h,0A8h,00h,00h,00h,00h
	db "Organ   ",0,0,08h,0,0,0,0,0
	db 23h,2Dh,0A2h,00h,00h,00h,00h,00h,21h,00h,72h,07h,00h,00h,00h,00h
	db "Guitar  ",0,0,0Ah,0,0,0,0,0
	db 13h,1Ah,0D8h,23h,00h,00h,00h,00h,41h,00h,0F7h,13h,00h,00h,00h,00h
	db "Santoor1",0,0,08h,0,0,0,0,0
	db 03h,16h,0F6h,54h,00h,00h,00h,00h,01h,00h,0F4h,34h,00h,00h,00h,00h
	db "E.Piano1",0,0,06h,0,0,0,0,0
	db 16h,20h,0F6h,34h,00h,00h,00h,00h,01h,00h,0D3h,25h,00h,00h,00h,00h
	db "Clavich1",0,0,0Ah,0,0,0,0,0
	db 05h,1Ah,0FAh,42h,00h,00h,00h,00h,01h,00h,0F6h,34h,00h,00h,00h,00h
	db "Harpsi 1",0,0,02h,0,0,0,0,0
	db 13h,83h,0FAh,10h,00h,00h,00h,00h,01h,00h,0E4h,04h,00h,00h,00h,00h
	db "Harpsi 2",0,0,0Ch,0,0,0,0,0
	db 14h,14h,0FAh,20h,00h,00h,00h,00h,02h,00h,0E5h,14h,00h,00h,00h,00h
	db "Vibraphn",0,0,0Eh,0,0,0,0,0
	db 17h,24h,0F8h,22h,00h,00h,00h,00h,0C1h,00h,0F8h,12h,00h,00h,00h,00h
	db "Koto 1  ",0,0,0Ah,0,0,0,0,0
	db 12h,17h,0F9h,53h,00h,00h,00h,00h,01h,00h,0F5h,34h,00h,00h,00h,00h
	db "Taiko   ",0,0,0Ch,0,0,0,0,0
	db 01h,06h,0F8h,75h,00h,00h,00h,00h,00h,00h,0F6h,46h,00h,00h,00h,00h
	db "Engine 1",0,0,0Eh,0,0,0,0,0
	db 20h,02h,0F0h,00h,00h,00h,00h,00h,20h,00h,0F0h,05h,00h,00h,00h,00h
	db "UFO     ",0,0,0Ah,0,0,0,0,0
	db 0E2h,10h,31h,10h,00h,00h,00h,00h,0E1h,00h,32h,04h,00h,00h,00h,00h
	db "SynBell ",0,0,04h,0,0,0,0,0
	db 07h,1Ch,0F4h,33h,00h,00h,00h,00h,02h,00h,0F3h,24h,00h,00h,00h,00h
	db "Chime   ",0,0,00h,0,0,0,0,0
	db 0Dh,22h,0F3h,22h,00h,00h,00h,00h,01h,00h,0F2h,22h,00h,00h,00h,00h
	db "SynBass ",0,0,0Ah,0,0,0,0,0
	db 61h,0Ch,0C2h,20h,00h,00h,00h,00h,50h,00h,0F5h,42h,00h,00h,00h,00h
	db "Synth   ",0,0,00h,0,0,0,0,0
	db 41h,0Bh,85h,71h,00h,00h,00h,00h,61h,00h,0F7h,07h,00h,00h,00h,00h
	db "SynPercs",0,0,0Eh,0,0,0,0,0
	db 03h,08h,0F9h,86h,00h,00h,00h,00h,00h,00h,0F7h,57h,00h,00h,00h,00h
	db "SynRhyth",0,0,0Eh,0,0,0,0,0
	db 0Eh,06h,0FAh,87h,00h,00h,00h,00h,00h,00h,0F8h,68h,00h,00h,00h,00h
	db "HarmDrum",0,0,0Eh,0,0,0,0,0
	db 0Eh,04h,0F7h,66h,00h,00h,00h,00h,02h,00h,0F6h,56h,00h,00h,00h,00h
	db "Cowbell ",0,0,0Ah,0,0,0,0,0
	db 08h,10h,0FAh,86h,00h,00h,00h,00h,05h,00h,0F8h,78h,00h,00h,00h,00h
	db "HihatCls",0,0,0Eh,0,0,0,0,0
	db 0Eh,00h,0FCh,0A9h,00h,00h,00h,00h,0Fh,00h,0FAh,9Ah,00h,00h,00h,00h
	db "Snare   ",0,0,0Eh,0,0,0,0,0
	db 0Eh,00h,0F9h,87h,00h,00h,00h,00h,01h,00h,0F8h,77h,00h,00h,00h,00h
	db "BassDrum",0,0,08h,0,0,0,0,0
	db 01h,0Ch,0F9h,86h,00h,00h,00h,00h,00h,00h,0F7h,67h,00h,00h,00h,00h
	db "Piano 3 ",0,0,04h,0,0,0,0,0
	db 11h,18h,0F3h,12h,00h,00h,00h,00h,01h,00h,0C3h,24h,00h,00h,00h,00h
	db "E.Piano2",0,0,04h,0,0,0,0,0
	db 14h,22h,0F5h,24h,00h,00h,00h,00h,11h,00h,0D3h,25h,00h,00h,00h,00h
	db "Santoor2",0,0,06h,0,0,0,0,0
	db 07h,18h,0F7h,55h,00h,00h,00h,00h,01h,00h,0F4h,34h,00h,00h,00h,00h
	db "Brass   ",0,0,0Eh,0,0,0,0,0
	db 21h,17h,83h,10h,00h,00h,00h,00h,21h,00h,82h,17h,00h,00h,00h,00h
	db "Flute 2 ",0,0,06h,0,0,0,0,0
	db 22h,1Ch,96h,30h,00h,00h,00h,00h,61h,00h,74h,17h,00h,00h,00h,00h
	db "Clavich2",0,0,0Ch,0,0,0,0,0
	db 03h,14h,0FAh,42h,00h,00h,00h,00h,01h,00h,0F5h,34h,00h,00h,00h,00h
	db "Clavich3",0,0,08h,0,0,0,0,0
	db 06h,18h,0FAh,42h,00h,00h,00h,00h,02h,00h,0F5h,34h,00h,00h,00h,00h
	db "Koto 2  ",0,0,08h,0,0,0,0,0
	db 04h,19h,0F9h,53h,00h,00h,00h,00h,01h,00h,0F4h,33h,00h,00h,00h,00h
	db "PipeOrg2",0,0,0Ah,0,0,0,0,0
	db 24h,20h,75h,00h,00h,00h,00h,00h,22h,00h,62h,08h,00h,00h,00h,00h
	db "Rhodes L",0,0,04h,0,0,0,0,0
	db 1Ah,24h,0F7h,34h,00h,00h,00h,00h,01h,00h,0D3h,25h,00h,00h,00h,00h
	db "Rhodes R",0,0,04h,0,0,0,0,0
	db 1Eh,26h,0F7h,34h,00h,00h,00h,00h,11h,00h,0D3h,25h,00h,00h,00h,00h
	db "Orch. L ",0,0,0Eh,0,0,0,0,0
	db 61h,1Bh,64h,10h,00h,00h,00h,00h,61h,00h,55h,16h,00h,00h,00h,00h
	db "Orch. R ",0,0,0Eh,0,0,0,0,0
	db 62h,1Dh,64h,10h,00h,00h,00h,00h,61h,00h,55h,16h,00h,00h,00h,00h
	db "SynViol.",0,0,0Eh,0,0,0,0,0
	db 0E1h,18h,72h,00h,00h,00h,00h,00h,61h,00h,63h,16h,00h,00h,00h,00h
	db "SynOrgan",0,0,0Ch,0,0,0,0,0
	db 24h,18h,0B3h,00h,00h,00h,00h,00h,61h,00h,82h,08h,00h,00h,00h,00h
	db "SynBrass",0,0,0Eh,0,0,0,0,0
	db 61h,14h,85h,20h,00h,00h,00h,00h,21h,00h,83h,17h,00h,00h,00h,00h
	db "Tube    ",0,0,04h,0,0,0,0,0
	db 21h,24h,84h,20h,00h,00h,00h,00h,22h,00h,72h,17h,00h,00h,00h,00h
	db "Shamisen",0,0,0Ch,0,0,0,0,0
	db 03h,16h,0FBh,53h,00h,00h,00h,00h,02h,00h,0F6h,45h,00h,00h,00h,00h
	db "Magical ",0,0,04h,0,0,0,0,0
	db 0C5h,1Ah,0A3h,22h,00h,00h,00h,00h,0C1h,00h,72h,14h,00h,00h,00h,00h
	db "Huwawa  ",0,0,0Ah,0,0,0,0,0
	db 0E1h,08h,53h,20h,00h,00h,00h,00h,0C0h,00h,42h,15h,00h,00h,00h,00h
	db "WandFlat",0,0,06h,0,0,0,0,0
	db 0E2h,1Eh,73h,20h,00h,00h,00h,00h,61h,00h,52h,14h,00h,00h,00h,00h
	db "HardRock",0,0,0Eh,0,0,0,0,0
	db 61h,09h,0F1h,20h,00h,00h,00h,00h,41h,00h,0E3h,13h,00h,00h,00h,00h
	db "Machine ",0,0,0Eh,0,0,0,0,0
	db 2Bh,06h,0F1h,10h,00h,00h,00h,00h,20h,00h,0F1h,06h,00h,00h,00h,00h
	db "MachineV",0,0,0Eh,0,0,0,0,0
	db 6Bh,06h,0F1h,10h,00h,00h,00h,00h,60h,00h,0F1h,06h,00h,00h,00h,00h
	db "Comic   ",0,0,0Ah,0,0,0,0,0
	db 41h,10h,0A7h,43h,00h,00h,00h,00h,02h,00h,0F6h,45h,00h,00h,00h,00h
	db "ComicEff",0,0,0Ch,0,0,0,0,0
	db 0C3h,08h,97h,43h,00h,00h,00h,00h,42h,00h,0D6h,46h,00h,00h,00h,00h
	db "Laser   ",0,0,0Eh,0,0,0,0,0
	db 43h,06h,0F5h,55h,00h,00h,00h,00h,44h,00h,0F5h,45h,00h,00h,00h,00h
	db "Noise   ",0,0,0Eh,0,0,0,0,0
	db 2Fh,00h,0F0h,00h,00h,00h,00h,00h,2Eh,00h,0F1h,06h,00h,00h,00h,00h
	db "Star 1  ",0,0,08h,0,0,0,0,0
	db 0CFh,12h,0F4h,33h,00h,00h,00h,00h,45h,00h,0F3h,24h,00h,00h,00h,00h
	db "Star 2  ",0,0,08h,0,0,0,0,0
	db 0CBh,10h,0F4h,33h,00h,00h,00h,00h,47h,00h,0F3h,24h,00h,00h,00h,00h
	db "Engine 2",0,0,0Eh,0,0,0,0,0
	db 21h,00h,0F0h,00h,00h,00h,00h,00h,20h,00h,0E0h,05h,00h,00h,00h,00h
	db "Silence ",0,0,00h,0,0,0,0,0
	db 00h,3Fh,0Fh,0F0h,00h,00h,00h,00h,00h,00h,0Fh,0FFh,00h,00h,00h,00h
