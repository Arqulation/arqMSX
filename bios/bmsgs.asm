; arqMSX's open BIOS: what BASIC says about errors, 1 to 25 and then 50 on. Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
	local
; What BASIC is, and how much memory's free
xhellomsg:
	ld hl,hello
	call prtext
	jr xprfree
hello:	db "arqMSX BASIC",13,10,0
xprfree:	ld hl,(STKTOP)
	ld de,(STREND)
	or a
	sbc hl,de
	call prhl
	ld hl,bytesfree
	jp prtext
bytesfree: db " Bytes free",13,10,0
; What error E is
xsaymsg:
	ld hl,messages
	ld a,e
	cp 26
	jr c,er3
	sub 24
	cp 26
	jr c,er4
	cp 47
	jr c,er3		; 50 and on come after the 25th
er4:	ld a,23
er3:	ld b,a
er6:	dec b
	jr z,er8
er7:	ld a,(hl)
	inc hl
	or a
	jr nz,er7
	jr er6
er8:	jp prtext
messages:
	db "NEXT without FOR",0,"Syntax error",0,"RETURN without GOSUB",0,"Out of DATA",0,"Illegal function call",0
	db "Overflow",0,"Out of memory",0,"Undefined line number",0,"Subscript out of range",0,"Redimensioned array",0
	db "Division by zero",0,"Illegal direct",0,"Type mismatch",0,"Out of string space",0,"String too long",0
	db "String formula too complex",0,"Can't CONTINUE",0,"Undefined user function",0,"Device I/O error",0,"Verify error",0
	db "No RESUME",0,"RESUME without error",0,"Unprintable error",0,"Missing operand",0,"Line buffer overflow",0
	db "FIELD overflow",0,"Internal error",0,"Bad file number",0,"File not found",0,"File already open",0
	db "Input past end",0,"Bad file name",0,"Direct statement in file",0,"Sequential I/O only",0,"File not OPEN",0
	db "Bad FAT",0,"Bad file mode",0,"Bad drive name",0,"Bad sector number",0,"File still open",0
	db "File already exists",0,"Disk full",0,"Too many files",0,"Disk write protected",0,"Disk I/O error",0
	db "Disk offline",0,"Rename across disk",0
