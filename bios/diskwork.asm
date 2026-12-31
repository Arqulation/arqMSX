; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; The disks' work area, F197h to F37Fh: what the books or the programs give an address keeps it
DPBA	equ 0F197h		; the drives' parameters, 21 bytes each
DPBB	equ 0F1ACh
MOTOR	equ 0F1C1h		; frames until it stops
FRESH	equ 0F1C2h		; and for each drive, those in which its disk can't have been changed
TRACK	equ 0F1C4h		; each drive's track, FFh when it isn't known
DRIVE	equ 0F1C6h		; the one that's selected
FDRUP	equ 0F1C7h		; 5Ah once the turbo R's controller was told how to work
HASRTC	equ 0F338h		; not 0 when there is a clock: MSX-DOS asks for the date otherwise
RESIDE	equ 0F1C9h		; code: see diskboot.asm
DMA	equ 0F23Dh
DAY	equ 0F23Fh		; the date, for an MSX without a clock
OLDTIM	equ 0F241h		; what was at H.TIMI
ECHO	equ 0F246h		; output goes to the printer too
DEFDRV	equ 0F247h
DSECT	equ 0F248h		; the sector in the directory's buffer, its drive (FFh: none), and whether it's to be written
DSDRV	equ 0F24Ah
DSDIRT	equ 0F24Bh
BSECT	equ 0F24Ch		; the same for the data's
BSDRV	equ 0F24Eh
FREEHK	equ 0F24Fh		; hooks, to F2B7h. Programs put their own in the first, where one drive asks for the other disk
DOSWRG	equ 99			; how far below the rest of them WRSLT is, for the interrupt's stack: from where MSX-DOS ends
DOSGAP	equ 30h			; free above MSX-DOS's slot routines: programs have their stack at HIMEM, right there. One has a buffer up to
				; DD3Fh, and the interrupt its stack between that and the routines
HDIVID	equ 0F27Fh		; one of them: before a sector's number, BC, is divided by DE, how many a track has
SLOTC	equ 0F25Eh		; here those from this on are for slot code
FCB	equ 0F2B8h		; the FCB a function works on
FNAME	equ FCB+1
FBLOCK	equ FCB+12
FRSIZE	equ FCB+14
FSIZE	equ FCB+16
FDATE	equ FCB+20
FTIME	equ FCB+22
FDEV	equ FCB+24
FDIR	equ FCB+25
FFIRST	equ FCB+26
FLAST	equ FCB+28
FREL	equ FCB+30
FRECO	equ FCB+32
FRAND	equ FCB+33
BSDIRT	equ 0F2DDh
FNDE	equ 0F2DEh		; what a function was called with
FNHL	equ 0F22Dh		; (F2E0h is free: a music driver writes there from its interrupt)
FNSP	equ 0F2E2h
NAME	equ 0F2E4h		; what's looked for, in capitals
NAMDRV	equ 0F2EFh
INDEX	equ 0F2F0h		; the next entry to look at
POS	equ 0F2F1h		; in the file
LEFT	equ 0F2F5h
PTR	equ 0F2F9h		; in memory
RECS	equ 0F2FBh		; how many are asked for
	if TURBO		; (MSXDOS2.SYS has these four's place)
WRITE	equ 0F228h		; 1: it writes; 2: zeros
CLUST	equ 0F229h
DVRW	equ 0F22Bh		; the driver's
	else
WRITE	equ 0F2FDh
CLUST	equ 0F2FEh
DVRW	equ 0F301h
	endif
DVDRV	equ 0F21Ah
DVLEFT	equ 0F21Bh
DVMEDIA	equ 0F21Ch
DVSECT	equ 0F21Dh
DVPTR	equ 0F21Fh
DVSIDE	equ 0F221h
DVTRK	equ 0F222h
DVSECN	equ 0F223h
DVTRY	equ 0F224h
HIDDEN	equ 0F227h		; the attributes a file that's looked for can't have
DVAT	equ 0F225h		; where its bytes go: PTR, or SECBUF
; (F304h to F308h are MSXDOS.SYS's own, F23Bh too)
DOSRES	equ 0F306h		; not 0: it makes HL from A and B when the function comes back
MULV	equ 0F309h
INCLUS	equ 0F30Dh
SEARCH	equ 0F314h		; functions 11h and 12h: the name, the drive and the next entry. (F313h says which MSX-DOS there is)
INSERT	equ 0F321h
ERRHAN	equ 0F323h		; points to where the address of what's done about an error is
BRKHAN	equ 0F325h		; and about Ctrl-C
ERRDEF	equ 0F327h
BRKDEF	equ 0F329h
OLDNAM	equ 0F32Bh		; (rename's entry)
ENTRYF	equ 0F331h		; F37D's: RST 30h and where it goes
BOOTF	equ 0F340h
RAMAD0	equ 0F341h
RAMAD1	equ 0F342h
RAMAD2	equ 0F343h
RAMAD3	equ 0F344h
BOOTED	equ 0FD09h		; (the main ROM's own part of SLTWRK)
DOSRAN	equ 0F346h		; not 0 once MSX-DOS was there: CALL SYSTEM goes back to it
PROCNM	equ 0FD89h
DRIVES	equ 0F347h
ROMSLT	equ 0F348h
DSKLOW	equ 0F349h
DOSTOP	equ 0F34Bh
SECBUF	equ 0F34Dh		; pointers to the buffers
DATBUF	equ 0F34Fh
DIRBUF	equ 0F351h
ZERO	equ 0F35Bh		; (nothing but zeros)
FCBS	equ 0F345h		; BASIC's files' FCBs: how many, and where
FCBASE	equ 0F353h
FCBMOST	equ 7
DPBLST	equ 0F355h
INA8	equ 0F365h
TOROM	equ 0F368h		; the disk's ROM at 4000h, and the RAM
TORAM	equ 0F36Bh
RAMLDI	equ 0F36Eh		; LDIR with the RAM there
BDOS	equ 0F37Dh
HOKVLD	equ 0FB20h
DRVTBL	equ 0FB21h
SLTWRK	equ 0FD09h
DVWORK	equ 0F1C1h
EXTBIO	equ 0FFCAh
; The buffers, from the top down
SECBU	equ 0EF97h
DATBU	equ 0ED97h
INTSTK	equ 0EB97h-120
DIRBU	equ 0EB97h
FATA	equ 0E597h		; (with a byte before each that says it's to be written)
FATB	equ 0DF96h
LOWEST	equ 0DF95h
DOSEND	equ 0DD09h
ONEUP	equ 616h		; how much higher they are with one drive: its FAT's 601h, and 21 bytes of parameters
; The controller
FDCCMD	equ 7FF8h
FDCTRK	equ 7FF9h
FDCSEC	equ 7FFAh
FDCDAT	equ 7FFBh
FDSIDE	equ 7FFCh
FDDRV	equ 7FFDh
FDLINE	equ 7FFFh		; bit 6 low: it's done; bit 7 low: a byte
; The main ROM's
CHSNS	equ 9Ch
CHGET	equ 9Fh
CHPUT	equ 0A2h
LPTOUT	equ 0A5h
INITXT	equ 6Ch
