; Copyright (c) 2026 Magnominus. SPDX-License-Identifier: GPL-2.0-or-later
; MSX-DOS 2's part of the work area, right below the drives' buffers, and its segment, which it has at 8000h for a moment
D2SIZE	equ 4D3h
D2A0	equ 0EB97h-D2SIZE
MAPVAR	equ D2A0		; the mapper's: its slot, how many segments, free ones, the system's and the programs'
MAPJMP	equ D2A0+16		; ALL_SEG and so on
MAPCOD	equ HREC+288
SEGTAB	equ MAPCOD+190h		; whose each segment is: 0 nobody's, FFh the system's, else a process's and 1
SEGMAX	equ 64
D2V	equ D2A0+64
D2W	equ D2V+104
P0SEG	equ D2V			; what's in each page, as the mapper's routines were told
P1SEG	equ D2V+1
P2SEG	equ D2V+2
P3SEG	equ D2V+3
D2SEG	equ D2V+4		; the segment with the FATs and the tables
D2A	equ D2V+5
FNIX	equ D2V+6
FNBC	equ D2V+8
LASTER	equ D2V+10		; the last function's error
D2TWO	equ D2V+11		; bit 0 of each drive's is that its FAT is to be written, bit 1 that it's there: A, B and H
DCLUS	equ D2V+14		; the directory that's looked in: its first cluster, 0 the root
CWDC	equ D2V+16		; each drive's current one
DRVN	equ D2V+32		; the drive of a path, 1 A
IFLAG	equ D2V+33		; what the last item of a path is, as function 5Bh gives it
WHOLE	equ D2V+34		; the last item in the whole path
PROC	equ D2V+36		; the process
HNUM	equ D2V+37		; the handle, its table's entry and its number of file
HMAP	equ D2V+38
HFIL	equ D2V+40
UCH	equ D2V+41
D2TMP	equ D2V+42
TERMC	equ D2V+44		; what the last process ended with
VERIFY	equ D2V+46
CHECK	equ D2V+47
RAMDS	equ D2V+48		; the RAM disk's segments
DPBH	equ D2V+49		; and its parameters, 21 bytes
D2STOP	equ D2V+70		; where MSX-DOS's own stack is, its size below it
D2TMP2	equ D2V+72
D2TMP3	equ D2V+74
REDIR	equ D2V+76
ENTR	equ D2V+77		; the number of an entry
D2CHG	equ D2V+78		; bits 4 and 5: that drive's disk was changed
FATW	equ D2V+80
DSRET	equ D2V+82
HNLEFT	equ D2V+84
FNA	equ D2V+86		; what a function was called with in A
PARENT	equ D2V+88
LPOS	equ D2V+90		; what's still to be had of it, and how much that is
LLEN	equ D2V+92
ENVN	equ D2V+94		; how long a name is
BUFN	equ D2V+95		; how many buffers there are said to be
HZERO	equ D2V+96
HFIL2	equ D2V+100		; 64 less the file that may be open, else 0
NEWNUM	equ D2V+101		; where a file went that was moved
NEWDIR	equ D2V+102
; E780h: a function's own, that nobody needs after it. There's a game that has 256 bytes there, with its music from an interrupt
HREC	equ D2A0+0BCh		; an open file
HREF	equ HREC		; how many handles
HMODE	equ HREC+1		; bit 0 not to write, 1 not to read, 2 a child has it too
HDEV	equ HREC+2		; 0, or 80h and, less 1, a device
HSTAT	equ HREC+3		; bit 0 written to, 1 gone, 5 ASCII, 6 at its end
HPTR	equ HREC+4
HFCB	equ HREC+8
HATTR	equ HREC+45
FIBB	equ HREC+64		; a file's block, as it's made or was given
PBUF	equ FIBB+64		; a path
WPATH	equ PBUF+80		; the whole path of what was found
REDCH	equ D2W+0		; a letter from or to a file, and the column that such are in
REDCOL	equ D2W+1
REDRES	equ D2W+2		; not 0: HL is made from A and B
SEGSAV	equ D2W+3
; Directories that BASIC's names say. A drive in an FCB is one of these with 48h or 50h added
FSLOT	equ D2W+4		; which one: 0 none
FNSLOT	equ D2W+5		; the search's
DIRO	equ D2W+6		; their first clusters
DIRNEW	equ D2W+10		; the one that was used last, 0 or 1
NMAT	equ D2W+11		; the name as BASIC has it, how long it is, what it's for, and its last item
NMLEN	equ D2W+13
NMFOR	equ D2W+14
NMITEM	equ D2W+15
NMLAST	equ D2W+17		; and the drive of the last one with a directory
D2VEND	equ SEGTAB+SEGMAX
STACK2	equ 0EB97h		; (down to D2VEND)
; In the segment
SFATA	equ 8000h
SFATB	equ 8600h
SFATH	equ 8C00h
SCWD	equ 9200h		; the drives' current directories, 64 each
SMAP	equ 9400h		; each process's 64 handles
SFIL	equ 9600h		; the files that are open, 64 each
SRAMD	equ 0A600h		; the RAM disk's segments
SENV	equ 0A640h		; names and values
SENVE	equ 0BC00h
SDATA	equ 0BC00h		; the data's sector: it's in SECBUF while something's done with it
SLINE	equ 0BE00h		; a line that was typed for CON
PROCS	equ 8
DOS2	equ 0F313h		; 23h with MSX-DOS 2's kernel
BOOTDR	equ 0F2FDh
SYSSTK	equ 0F2FEh
SYSERR	equ 0F300h		; MSXDOS2.SYS's, for a disk's error and for the end of a program
SYSEND	equ 0F302h
DBANK	equ 7FF0h
