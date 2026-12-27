	chunk
; PUT: a sprite or a record
putstt:	cp 0C7h			; (SPRITE)
	jp z,putsprite
	jp putrec
fposfn:
attrfn:
setstt:
callstt:
colorset:
colorspr:
copybox:
	jp fcer
