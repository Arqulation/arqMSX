; arqMSX's open BIOS: what each key of a Japanese MSX's is, by the keyboard's rows. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; Graph's from 40h to 5Fh come after a 1. The kana are hiragana, and katakana with Caps
	db 30h,31h,32h,33h,34h,35h,36h,37h,38h,39h,2Dh,5Eh,5Ch,40h,5Bh,3Bh	; alone
	db 3Ah,5Dh,2Ch,2Eh,2Fh,00h,61h,62h,63h,64h,65h,66h,67h,68h,69h,6Ah
	db 6Bh,6Ch,6Dh,6Eh,6Fh,70h,71h,72h,73h,74h,75h,76h,77h,78h,79h,7Ah
	db 00h,21h,22h,23h,24h,25h,26h,27h,28h,29h,3Dh,7Eh,7Ch,60h,7Bh,2Bh	; Shift
	db 2Ah,7Dh,3Ch,3Eh,3Fh,5Fh,41h,42h,43h,44h,45h,46h,47h,48h,49h,4Ah
	db 4Bh,4Ch,4Dh,4Eh,4Fh,50h,51h,52h,53h,54h,55h,56h,57h,58h,59h,5Ah
	db 4Fh,47h,41h,42h,43h,44h,45h,46h,4Dh,4Eh,57h,00h,49h,00h,84h,82h	; Graph
	db 81h,85h,5Fh,5Dh,80h,83h,00h,5Bh,5Ah,54h,58h,55h,53h,4Ah,56h,00h
	db 00h,5Eh,4Bh,00h,00h,50h,00h,52h,4Ch,59h,00h,51h,00h,5Ch,48h,00h
	db 4Fh,47h,41h,42h,43h,44h,45h,46h,4Dh,4Eh,57h,00h,49h,00h,84h,82h	; Graph and Shift
	db 81h,85h,5Fh,5Dh,80h,83h,00h,5Bh,5Ah,54h,58h,55h,53h,4Ah,56h,00h
	db 00h,5Eh,4Bh,00h,00h,50h,00h,52h,4Ch,59h,00h,51h,00h,5Ch,48h,00h
	db 0FCh,0E7h,0ECh,91h,93h,94h,95h,0F4h,0F5h,0F6h,0EEh,0EDh,0B0h,0DEh,0DFh,0FAh	; kana
	db 99h,0F1h,0E8h,0F9h,0F2h,0FBh,0E1h,09Ah,09Fh,09Ch,92h,0EAh,97h,98h,0E6h,0EFh
	db 0E9h,0F8h,0F3h,0F0h,0F7h,09Eh,0E0h,09Dh,0E4h,96h,0E5h,0EBh,0E3h,09Bh,0FDh,0E2h
	db 86h,0E7h,0ECh,87h,89h,8Ah,8Bh,8Ch,8Dh,8Eh,0EEh,0EDh,0B0h,0DEh,0A2h,0FAh	; kana and Shift
	db 99h,0A3h,0A4h,0A1h,0A5h,0FBh,0E1h,09Ah,09Fh,09Ch,88h,0EAh,97h,98h,0E6h,0EFh
	db 0E9h,0F8h,0F3h,0F0h,0F7h,09Eh,0E0h,09Dh,0E4h,96h,0E5h,0EBh,0E3h,09Bh,0FDh,8Fh
