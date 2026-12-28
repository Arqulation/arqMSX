; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; From one of the ROM's banks to the other: this is in both, at the same place
gate:	ld (D2A),a
	ld a,1
	ld (DBANK),a
	call 4010h		; (disp2)
gate0:	push af
	xor a
	ld (DBANK),a
	pop af
	ret
; HL in the RAM's page 1 or anywhere, and back. All that it's called with and all it gives back stays
gprog:	push hl
	ld hl,gback
	ex (sp),hl
	push hl
	ld hl,TOROM
	ex (sp),hl
	push hl
gprog2:	push af
	xor a
	ld (DBANK),a
	pop af
	jp TORAM
gback:	push af
	ld a,1
	ld (DBANK),a
	pop af
	ret
; HL, never to come back
ggone:	push hl
	jr gprog2
