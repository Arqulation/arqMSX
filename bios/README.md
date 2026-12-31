# arqMSX's open BIOS

An MSX's main ROM, an MSX2's with its sub-ROM, a floppy drive's and MSX-MUSIC's, written for arqMSX and under its licence
(GPL-2.0-or-later). arqMSX uses it when there's no real one, or always with System > BIOS set to arqMSX. An MSX2+ has
the MSX2's, which finds out what it runs on, and so has a turbo R, with some changes and a drive's ROM of its own that has
MSX-DOS 2.

    bios/build.sh          makes it, and src/msx/openbios.inc, which is what's built into arqMSX
    bios/build.sh FOLDER   keeps the ROMs there as files too

That needs Python 3 only: `tools/z80asm.py` is the assembler.

| File | |
|---|---|
| `main.asm` | the entries at 0000h to 015Bh and all behind them |
| `slots.asm`, `slotwr.asm`, `callf.asm`, `video.asm` | the slots and the video chip, of both machines |
| `main2.asm`, `video2.asm`, `points2.asm` | what an MSX2's main ROM has more: its entries, its screens, and drawing on them |
| `sub.asm`, `kanji.asm`, `memdisk.asm` | an MSX2's sub-ROM, with `PUT KANJI` and the RAM disk |
| `kanjib.asm`, `kanjis.asm` | an MSX2+'s and turbo R's Kanji BASIC: `CALL KANJI` and its text commands; its screens. The letters come from the Kanji ROM; without one they're the BIOS's |
| `multi.asm` | screen 3 |
| `disk.asm` | the floppy drive's ROM: its entries, and all the files below |
| `diskboot.asm`, `diskwork.asm` | how it starts, and its work area |
| `diskdrv.asm`, `diskform.asm` | the drive itself, and formatting |
| `diskfile.asm`, `diskcon.asm` | MSX-DOS 1's functions: files, and the keyboard and screen |
| `dosslots.asm`, `slotsub.asm`, `diskslot.asm` | what's in page 0 under MSX-DOS: the slot routines and the interrupt. `build.sh` makes `dosslots.inc` of it |
| `turbo.asm`, `diskfdc.asm`, `diskpcm.asm` | what a turbo R's main ROM has that an MSX2's hasn't, its drive's controller, and `CALL PAUSE`, `PCMPLAY` and `PCMREC` |
| `disk2.asm`, `disk2wrk.asm`, `disk2map.asm`, `disk2fat.asm`, `disk2dir.asm`, `disk2hnd.asm`, `disk2env.asm` | MSX-DOS 2's kernel, the drive's second bank: the memory mapper and the calls between the banks, the FATs and the RAM disk, directories, files by their handles, and the environment |
| `diskgate.asm`, `diskred.asm`, `diskfor2.asm` | the way to the kernel, the console's functions when files stand in for it, and formatting for it |
| `diskstat.asm`, `disknam.asm` | what MSX-DOS 2 adds to BASIC: `CALL CHDIR` and the others, and directories in a file's name |
| `play.asm` | `PLAY` |
| `music.asm`, `voices.asm` | MSX-MUSIC's ROM: the calls for the FM chip, and its 64 voices |
| `musbasic.asm`, `musictab.py` | its BASIC: `CALL MUSIC`, `PLAY #2` and the others, and the numbers for the notes |
| `bcore.asm`, `bcold.asm`, `bflow.asm`, `bskip.asm`, `brenum.asm` | BASIC: its start, the prompt, and the statements for a program's course; `RENUM` |
| `baswork.asm`, `bwords.asm`, `bmsgs.asm`, `bstub.asm` | BASIC's memory, its words, its messages, and the way to what's in other parts |
| `bexpr.asm`, `bmath.asm`, `bfuncs.asm`, `bnumber.asm`, `bout.asm`, `bcoef.py` | expressions, the arithmetic in decimal, the functions, and the numbers those are made with |
| `bvars.asm`, `bcrunch.asm` | variables, arrays, strings; a line's words made tokens |
| `bprint.asm`, `bfiles.asm`, `bdevice.asm`, `bload.asm` | `PRINT`, `LIST` and files, those on a cartridge's device too; programs on tape and disk |
| `bscreen.asm`, `bdraw.asm`, `bset.asm` | the screen, drawing and sprites, and an MSX2's `SET` and `COPY` |
| `bthird.asm` | how the main ROM uses its third part, which is behind the cartridges |
| `bcall.asm` | `CALL` |
| `bcalls.asm`, `bplaces.asm`, `bmathtab.asm`, `inner.asm`, `inner2.asm` | the addresses in BASIC that programs in machine code call |
| `work.asm` | the names of the work area at F380h to FFFFh |
| `font.py`, `kana.txt` | the 256 characters, drawn for it, and those a Japanese MSX has instead; it makes `font.asm` |
| `arabic.asm`, `arabic.txt` | the second ROM of an Arabic MSX: how letters join, text from right to left, its keyboard and its characters, drawn for it |
| `keys.asm`, `keysj.asm` | what each key types, on an international keyboard and on a Japanese one |

## Where it comes from

What each entry does, the work area, the hooks, the start of a cartridge and the music language are as ASCII's *MSX
Technical Data Book* and *MSX2 Technical Handbook* describe them, and its names are the books'.

What the books leave open was settled by looking at a real one from the outside: each entry was called on both with the
same registers and memory, and what came back compared. Some cartridges rely on more than the entries, and what they do
showed what has to be where. An MSX2's 297 were played the same way, and its sub-ROM's entries called:

- on an MSX, what the BIOS's entries need is below 1780h (`tools/lowcheck.py` checks it), since programs copy the BIOS to RAM and write over
  the rest of it
- the stack starts below F0A0h, since cartridges keep their data from there to F380h
- an interrupt ends at 0D02h, with IX on top of the stack
- the characters are at 1BBFh
- BASIC's table of statements is at 392Eh, and about 90 of its routines are where programs call them (`bplaces.asm`)
- BASIC calls the hooks that cartridges were seen to take over: H.READ, H.MAIN, H.DIRD, H.NEWS, H.ERRO, H.ERRP, H.ERRF, H.RUNC,
  H.STKE, H.ISFL, H.OUTD, H.PARD and H.BINL, with what a real one has in the registers there. The others aren't called
- BASIC was compared by running the same programs on both, and what they printed. What its books don't say is in the comments
- a few cartridges jump or call into the middle of the ROM. Playing 988 of them showed each address they use, and calling
  it on a real one what comes back: 044Eh (nothing that lasts), 0D12h (is there a key), 0F74h (the key click's bit off),
  10B9h (just a return), 1477h and 1504h (a voice's area and its queue), 3193h and 323Ah (a product and a remainder)

MSX-MUSIC's BASIC is as its manual, *MSX-MUSIC Extended BASIC*, describes it. How long notes are, when their keys go up, the
temperaments and what each mistake does were found by playing the same programs on both, and comparing what the chip was
sent. The voices are this BIOS's own, so they don't sound the same; the 15 that the chip has itself do.

The drive's ROM is from the Handbook's chapter 3 and the Data Book's 3.4 and 3.5. Here too disks count on more than the books
say, which showed in what they did on both:

- MSX-DOS's interrupt has its own stack, and turns interrupts off itself, since programs run it with `RST 38h`
- a slot call leaves interrupts as the routine it called left them
- a block read or write leaves how many records it was in BC as well, and one of sectors how many sectors
- the drive's interrupt routine is at 7900h, and the main ROM clears the screen at 0777h
- one disk's program calls 289Fh and goes on with A as 0
- the sub-ROM's copy commands take their block from F562h, whatever HL is
- the sub-ROM's `SETPAG` waits for the lower border first
- before a boot sector runs the disk is taken to be an F9h one, whatever its FAT says
- a function MSX-DOS 1 hasn't got leaves HL as it was
- F3E8h has all five triggers, F1h when none is pressed

MSX-DOS 2 is as its *Program Interface Specification* and *Function Specification* describe it. Each function was called on
both with the same registers, files and memory, and what came back compared; the same with batches of commands, and with
BASIC's programs, whose error numbers for a wrong name or directory are in no book.

The Arabic ROM has no manual at hand. What it does was measured from outside on a real one: what its six routines return for
every value, what printing a character leaves on the screen, what each key types, and which variables it sets. Its characters
are our own drawings. Many Arabic cartridges start over unless they find the maker's name and the word Copyright in that ROM,
so a sentence in ours has both, and says that it isn't theirs.

No commercial BIOS is an input to the build, none of its code or data was copied, and C-BIOS's code wasn't used. It wasn't
made by a team kept apart from everything known about the original, so this is not a certified clean-room development and
shouldn't be called one.

## What's missing

- `SET PASSWORD`, and the last digits of `SQR`, `TAN`, `ATN`, `EXP` and of a division can differ from a real one's
- MSX-DOS 2 for the other machines, which had it on a cartridge. A turbo R's hasn't `APPEND` and Kanji in names, uses the
  memory in one slot only, and a directory's first 255 entries
- an MSX2's light pen
- in Kanji BASIC: `CLS` and `LINE` work on its text screen, where a real one refuses them; no cursor on screens 2 to 4 while a line's typed
- `SCANR` and `SCANL` (the two for `PAINT`) and touch pads
- an Arabic MSX's BASIC: letters print and type, but a line that's typed is read back as their shapes
- places inside Microsoft's BASIC that hardly anything uses. An Arabic BASIC on cartridge (6488CC19) needs about 190 of them
