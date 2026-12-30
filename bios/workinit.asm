; arqMSX's open BIOS: what the work area starts as, from F380h. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
workinit:
	out (SLTSEL),a		; RDPRIM
	ld e,(hl)
	jr wi1
	out (SLTSEL),a		; WRPRIM
	ld (hl),e
wi1:	ld a,d
	out (SLTSEL),a
	ret
	out (SLTSEL),a		; CLPRIM
	ex af,af'
	call CLPRIM+12
	ex af,af'
	pop af
	out (SLTSEL),a
	ex af,af'
	ret
	jp (ix)
	dw fcerr,fcerr,fcerr,fcerr,fcerr,fcerr,fcerr,fcerr,fcerr,fcerr
	db 37,29,37,24,14	; (an international MSX has 37 columns, for televisions)
	if MSX2
	dw 0,0,0800h,0,0
	else
	dw 0,0,0800h,0,0
	endif
	dw 1800h,2000h,0,1B00h,3800h
	dw 1800h,2000h,0,1B00h,3800h
	dw 0800h,0,0,1B00h,3800h
	db 1,1,1,0
	if MSX2
	db 0,60h,0,0,0,0,0,0,0,0FFh
	else
	db 0,0E0h,0,0,0,0,0,0,0,0FFh
	endif
	db 15,4,4
	jp 0
	jp 0
	db 15
	dw QUETAB
	db 255,1,50
	dw KEYBUF,KEYBUF
	db 83,92,38,45,15
	db 37,45,14,22,31
	db 83,92,38,45,15
	dw 256,256
	db 58
workend:
