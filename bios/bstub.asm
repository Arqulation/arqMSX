	chunk
; PUT: a sprite or a record
putstt:	cp 0C7h			; (SPRITE)
	jp z,putsprite
	jp putrec
fileout:
fileat:
infilefn:
prfile:
infile:
linefile:
dskffn:
fposfn:
eoffn:
locfn:
loffn:
attrfn:
dskifn:
runfile:
csavestt:
cloadstt:
openstt:
fieldstt:
getstt:
putrec:
loadstt:
mergestt:
filesstt:
lsetstt:
rsetstt:
savestt:
lfilesstt:
bloadstt:
bsavestt:
dskostt:
setstt:
namestt:
killstt:
copystt:
callstt:
colorset:
colorspr:
	jp fcer
closeall:
closestt:
	ret
