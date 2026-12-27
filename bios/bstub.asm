	chunk
; PUT: a sprite or a record
putstt:	cp 0C7h			; (SPRITE)
	jp z,putsprite
	jp putrec
fposfn:
attrfn:
	if MSX2=0
setstt:
	endif
	jp fcer
; What others give BASIC
cmdstt:	call 0FE0Dh		; (H.CMD)
	jp fcer
iplstt:	call 0FE03h		; (H.IPL)
	jp fcer
