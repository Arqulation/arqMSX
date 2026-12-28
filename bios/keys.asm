; arqMSX's open BIOS: what each key is, by the keyboard's rows. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Graph's from 40h to 5Fh come after a 1. A 1 to 4 is an accent for the next letter: ` ' ^ and "
	db 30h,31h,32h,33h,34h,35h,36h,37h,38h,39h,2Dh,3Dh,5Ch,5Bh,5Dh,3Bh	; alone
	db 27h,60h,2Ch,2Eh,2Fh,01h,61h,62h,63h,64h,65h,66h,67h,68h,69h,6Ah
	db 6Bh,6Ch,6Dh,6Eh,6Fh,70h,71h,72h,73h,74h,75h,76h,77h,78h,79h,7Ah
	db 29h,21h,40h,23h,24h,25h,5Eh,26h,2Ah,28h,5Fh,2Bh,7Ch,7Bh,7Dh,3Ah	; Shift
	db 22h,7Eh,3Ch,3Eh,3Fh,02h,41h,42h,43h,44h,45h,46h,47h,48h,49h,4Ah
	db 4Bh,4Ch,4Dh,4Eh,4Fh,50h,51h,52h,53h,54h,55h,56h,57h,58h,59h,5Ah
	db 49h,0ACh,0ABh,0BAh,0EFh,0BDh,0F4h,0FBh,0ECh,47h,57h,0F1h,5Eh,41h,4Dh,46h	; Graph
	db 45h,0BBh,0F3h,0F2h,5Dh,01h,0C4h,51h,0BCh,0C7h,0CDh,54h,55h,53h,0DCh,0C6h
	db 0DDh,0C8h,4Bh,5Bh,0C2h,0DBh,0CCh,58h,0D2h,52h,0C0h,5Ah,0CFh,5Ch,59h,4Fh
	db 4Ah,00h,0FDh,0FCh,00h,00h,0F5h,00h,00h,48h,5Fh,0F0h,56h,42h,4Eh,44h	; Graph and Shift
	db 43h,0F7h,0AEh,0AFh,0F6h,02h,0FEh,00h,0FAh,0C1h,0CEh,0D4h,50h,0D6h,0DFh,0CAh
	db 0DEh,0C9h,4Ch,0D3h,0C3h,0D7h,0CBh,0A9h,0D1h,00h,0C5h,0D5h,0D0h,0F9h,0AAh,0F8h
	db 0EBh,09Fh,0D9h,0BFh,09Bh,98h,0E0h,0E1h,0E7h,87h,0EEh,0E9h,00h,0EDh,0DAh,0B7h	; Code
	db 0B9h,0E5h,86h,0A6h,0A7h,03h,84h,97h,8Dh,8Bh,8Ch,94h,81h,0B1h,0A1h,91h
	db 0B3h,0B5h,0E6h,0A4h,0A2h,0A3h,83h,93h,89h,96h,82h,95h,88h,8Ah,0A0h,85h
	db 0D8h,0ADh,09Eh,0BEh,09Ch,09Dh,00h,00h,0E2h,80h,00h,00h,00h,0E8h,0EAh,0B6h	; Code and Shift
	db 0B8h,0E4h,8Fh,00h,0A8h,04h,8Eh,00h,00h,00h,00h,99h,09Ah,0B0h,00h,92h
	db 0B2h,0B4h,00h,0A5h,00h,0E3h,00h,00h,00h,00h,90h,00h,00h,00h,00h,00h
