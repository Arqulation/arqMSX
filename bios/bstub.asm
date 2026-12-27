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
