; Made by bcoef.py
; The sine of up to a quarter of a turn, by its part's odd powers
sincoef: db 9
	db 64,10h,08h,96h,95h,50h,16h,47h
	db 192,71h,77h,33h,79h,21h,41h,35h
	db 65,38h,19h,92h,80h,94h,22h,72h
	db 194,15h,09h,46h,41h,67h,61h,18h
	db 66,42h,05h,86h,93h,92h,54h,29h
	db 194,76h,70h,58h,59h,75h,28h,25h
	db 66,81h,60h,52h,49h,27h,60h,74h
	db 194,41h,34h,17h,02h,24h,04h,00h
	db 65,62h,83h,18h,53h,07h,17h,96h
; An angle by its tangent, up to that of a twelfth of pi
atncoef: db 8
	db 191,52h,07h,14h,81h,89h,02h,37h
	db 63,75h,30h,32h,60h,92h,90h,12h
	db 191,90h,81h,30h,47h,93h,34h,05h
	db 64,11h,11h,07h,92h,29h,99h,67h
	db 192,14h,28h,57h,08h,50h,74h,55h
	db 64,19h,99h,99h,99h,94h,83h,99h
	db 192,33h,33h,33h,33h,33h,31h,57h
	db 65,10h,00h,00h,00h,00h,00h,00h
; The logarithm of (1+z)/(1-z), for z up to .52
logcoef: db 13
	db 64,49h,04h,09h,69h,61h,91h,61h
	db 192,33h,31h,56h,53h,83h,95h,88h
	db 64,31h,26h,56h,35h,27h,27h,71h
	db 63,36h,52h,18h,01h,63h,07h,95h
	db 64,13h,19h,18h,66h,24h,74h,65h
	db 64,13h,13h,32h,43h,48h,81h,81h
	db 64,15h,40h,36h,09h,37h,16h,68h
	db 64,18h,18h,06h,19h,20h,96h,27h
	db 64,22h,22h,22h,70h,52h,37h,17h
	db 64,28h,57h,14h,27h,41h,86h,50h
	db 64,40h,00h,00h,00h,01h,42h,40h
	db 64,66h,66h,66h,66h,66h,65h,98h
	db 65,20h,00h,00h,00h,00h,00h,00h
; 10 to the power of up to .5
expcoef: db 14
	db 60,14h,09h,99h,08h,20h,99h,90h
	db 60,37h,12h,61h,10h,59h,41h,69h
	db 61,24h,97h,47h,70h,64h,66h,32h
	db 62,11h,50h,02h,45h,61h,30h,51h
	db 62,50h,15h,58h,66h,57h,62h,10h
	db 63,19h,59h,72h,75h,32h,30h,75h
	db 63,68h,08h,94h,37h,39h,84h,55h
	db 64,20h,69h,95h,84h,03h,59h,17h
	db 64,53h,93h,82h,92h,98h,11h,36h
	db 65,11h,71h,25h,51h,48h,88h,52h
	db 65,20h,34h,67h,85h,92h,29h,41h
	db 65,26h,50h,94h,90h,55h,23h,92h
	db 65,23h,02h,58h,50h,92h,99h,40h
	db 65,10h,00h,00h,00h,00h,00h,00h
turninv:	db 64,15h,91h,54h,94h,30h,91h,90h
halfpi:	db 65,15h,70h,79h,63h,26h,79h,49h
pi6:	db 64,52h,35h,98h,77h,55h,98h,30h
root3:	db 65,17h,32h,05h,08h,07h,56h,89h
tan12:	db 64,26h,79h,49h,19h,24h,31h,12h
ln10:	db 65,23h,02h,58h,50h,92h,99h,40h
log10e:	db 64,43h,42h,94h,48h,19h,03h,25h
quarter:	db 64,25h,00h,00h,00h,00h,00h,00h
mquarter:	db 192,25h,00h,00h,00h,00h,00h,00h
half5:	db 64,50h,00h,00h,00h,00h,00h,00h
c75:	db 64,75h,00h,00h,00h,00h,00h,00h
c28:	db 64,28h,00h,00h,00h,00h,00h,00h
c316:	db 64,31h,60h,00h,00h,00h,00h,00h
