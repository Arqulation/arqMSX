; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; BASIC's words, by their first letter and without it: the last one has its top bit set, and then comes the number the
; MSX2 Technical Handbook's table 2.20 gives it, less 80h for those with an FFh in front. Longer ones come before what they start with
words:
	db "TTR",80h+"$",233
	db "UT",80h+"O",169
	db "B",80h+"S",6
	db "N",80h+"D",246
	db "S",80h+"C",21
	db "T",80h+"N",14
	db 0			; A
	db "LOA",80h+"D",207
	db "SAV",80h+"E",208
	db "AS",80h+"E",201
	db "EE",80h+"P",192
	db "IN",80h+"$",29
	db 0			; B
	db "IRCL",80h+"E",188
	db "SRLI",80h+"N",232
	db "LEA",80h+"R",146
	db "LOA",80h+"D",155
	db "LOS",80h+"E",180
	db "OLO",80h+"R",189
	db "SAV",80h+"E",154
	db "AL",80h+"L",202
	db "DB",80h+"L",32
	db "HR",80h+"$",22
	db "IN",80h+"T",30
	db "ON",80h+"T",153
	db "OP",80h+"Y",214
	db "SN",80h+"G",31
	db "L",80h+"S",159
	db "M",80h+"D",215
	db "O",80h+"S",12
	db "V",80h+"D",42
	db "V",80h+"I",40
	db "V",80h+"S",41
	db 0			; C
	db "EFDB",80h+"L",174
	db "EFIN",80h+"T",172
	db "EFSN",80h+"G",173
	db "EFST",80h+"R",171
	db "ELET",80h+"E",168
	db "SKI",80h+"$",234
	db "SKO",80h+"$",209
	db "AT",80h+"A",132
	db "RA",80h+"W",190
	db "SK",80h+"F",38
	db "E",80h+"F",151
	db "I",80h+"M",134
	db 0			; D
	db "RAS",80h+"E",165
	db "RRO",80h+"R",166
	db "LS",80h+"E",161
	db "N",80h+"D",129
	db "O",80h+"F",43
	db "Q",80h+"V",249
	db "R",80h+"L",225
	db "R",80h+"R",226
	db "X",80h+"P",11
	db 0			; E
	db "IEL",80h+"D",177
	db "ILE",80h+"S",183
	db "PO",80h+"S",39
	db "I",80h+"X",33
	db "O",80h+"R",130
	db "R",80h+"E",15
	db 80h+"N",222
	db 0			; F
	db "OSU",80h+"B",141
	db "OT",80h+"O",137
	db "E",80h+"T",178
	db 0			; G
	db "EX",80h+"$",27
	db 0			; H
	db "NKEY",80h+"$",236
	db "NPU",80h+"T",133
	db "NST",80h+"R",229
	db "M",80h+"P",250
	db "N",80h+"P",16
	db "N",80h+"T",5
	db "P",80h+"L",213
	db 80h+"F",139
	db 0			; I
	db 0			; J
	db "IL",80h+"L",212
	db "E",80h+"Y",204
	db 0			; K
	db "FILE",80h+"S",187
	db "OCAT",80h+"E",216
	db "PRIN",80h+"T",157
	db "EFT",80h+"$",1
	db "LIS",80h+"T",158
	db "IN",80h+"E",175
	db "IS",80h+"T",147
	db "OA",80h+"D",181
	db "PO",80h+"S",28
	db "SE",80h+"T",184
	db "E",80h+"N",18
	db "E",80h+"T",136
	db "O",80h+"C",44
	db "O",80h+"F",45
	db "O",80h+"G",10
	db 0			; L
	db "ERG",80h+"E",182
	db "OTO",80h+"R",206
	db "ID",80h+"$",3
	db "KD",80h+"$",48
	db "KI",80h+"$",46
	db "KS",80h+"$",47
	db "A",80h+"X",205
	db "O",80h+"D",251
	db 0			; M
	db "AM",80h+"E",211
	db "EX",80h+"T",131
	db "E",80h+"W",148
	db "O",80h+"T",224
	db 0			; N
	db "CT",80h+"$",26
	db "PE",80h+"N",176
	db "F",80h+"F",235
	db "U",80h+"T",156
	db 80h+"N",149
	db 80h+"R",247
	db 0			; O
	db "RESE",80h+"T",195
	db "AIN",80h+"T",191
	db "OIN",80h+"T",237
	db "RIN",80h+"T",145
	db "EE",80h+"K",23
	db "LA",80h+"Y",193
	db "OK",80h+"E",152
	db "SE",80h+"T",194
	db "A",80h+"D",37
	db "D",80h+"L",36
	db "O",80h+"S",17
	db "U",80h+"T",179
	db 0			; P
	db 0			; Q
	db "ESTOR",80h+"E",140
	db "ESUM",80h+"E",167
	db "ETUR",80h+"N",142
	db "IGHT",80h+"$",2
	db "ENU",80h+"M",170
	db "EA",80h+"D",135
	db "SE",80h+"T",185
	db "E",80h+"M",143
	db "N",80h+"D",8
	db "U",80h+"N",138
	db 0			; R
	db "TRING",80h+"$",227
	db "CREE",80h+"N",197
	db "PACE",80h+"$",25
	db "PRIT",80h+"E",199
	db "OUN",80h+"D",196
	db "TIC",80h+"K",34
	db "TRI",80h+"G",35
	db "AV",80h+"E",186
	db "PC",80h+"(",223
	db "TE",80h+"P",220
	db "TO",80h+"P",144
	db "TR",80h+"$",19
	db "WA",80h+"P",164
	db "E",80h+"T",210
	db "G",80h+"N",4
	db "I",80h+"N",9
	db "Q",80h+"R",7
	db 0			; S
	db "ROF",80h+"F",163
	db "AB",80h+"(",219
	db "HE",80h+"N",218
	db "IM",80h+"E",203
	db "RO",80h+"N",162
	db "A",80h+"N",13
	db 80h+"O",217
	db 0			; T
	db "SIN",80h+"G",228
	db "S",80h+"R",221
	db 0			; U
	db "ARPT",80h+"R",231
	db "PEE",80h+"K",24
	db "POK",80h+"E",198
	db "A",80h+"L",20
	db "D",80h+"P",200
	db 0			; V
	db "IDT",80h+"H",160
	db "AI",80h+"T",150
	db 0			; W
	db "O",80h+"R",248
	db 0			; X
	db 0			; Y
	db 0			; Z

; The word of BASIC's at HL: carry, its number in A, and HL behind it
	local
xlookup2:
	ld de,words
	ld a,(hl)
	call upper
	sub 'A'
	ld b,a
	jr z,lw2
lw1:	ld a,(de)		; over the letters before it
	inc de
	or a
	jr nz,lw1
	djnz lw1
lw2:	push hl
	inc hl
lw3:	ld a,(de)
	or a
	jr z,lw9
	ld c,a
	and 7Fh
	ld b,a
	ld a,(hl)
	call upper
	cp b
	jr nz,lw5
	inc hl
	inc de
	bit 7,c
	jr z,lw3
	ld a,(de)
	pop de
	scf
	ret
lw5:	ld a,(de)		; not this one
	inc de
	rla
	jr nc,lw5
	inc de
	pop hl
	jr lw2
lw9:	pop hl			; GO TO is GOTO
	push hl
	ld de,goto_
	ld a,(hl)
	call upper
	cp 'G'
	jr nz,lw12
lw10:	inc hl
	ld a,(hl)
	call upper
	ld b,a
	ld a,(de)
	or a
	jr z,lw11
	cp b
	inc de
	jr z,lw10
	dec de
	cp 'T'
	jr nz,lw12
	ld a,b
	cp ' '
	jr z,lw10
lw12:	pop hl
	or a
	ret
lw11:	pop de
	ld a,89h
	scf
	ret
goto_:	db "O TO",0
; The word whose number is C to WORDB: the last one has its top bit set. Carry when there's none
xwordof:
	push hl
	push de
	push bc
	ld hl,words
	ld b,'A'
xw1:	ld a,(hl)
	or a
	jr z,xw4
	push hl
xw2:	ld a,(hl)
	inc hl
	rla
	jr nc,xw2
	ld a,(hl)
	inc hl
	cp c
	jr z,xw5
	pop de
	jr xw1
xw4:	inc hl
	inc b
	ld a,b
	cp 'Z'+1
	jr nz,xw1
	scf
	jr xw7
xw5:	pop hl
	ld de,WORDB
	ld a,b
	ld (de),a
xw6:	inc de
	ld a,(hl)
	inc hl
	ld (de),a
	rla
	jr nc,xw6
	or a
xw7:	pop bc
	pop de
	pop hl
	ret
; The slot, in C, with a program in BASIC at 8000h, when there is one: carry
xromslot:
	ld hl,SLTATR+2
	ld bc,1000h		; C counts the 16: the slot times four and the part
xr1:	ld a,(hl)
	rlca
	jr c,xr2
	inc hl
	inc hl
	inc hl
	inc hl
	inc c
	djnz xr1
	or a
	ret
xr2:	ld a,c
	rrca
	rrca
	and 3
	ld e,a
	ld d,0
	ld hl,EXPTBL
	add hl,de
	bit 7,(hl)
	jr z,xr3		; (not in parts)
	ld a,c
	and 3
	rlca
	rlca
	or e
	or 80h
xr3:	ld c,a
	scf
	ret
