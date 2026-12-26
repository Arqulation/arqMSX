# arqMSX's open BIOS

An MSX's main ROM, and an MSX2's with its sub-ROM, written for arqMSX and under its licence (GPL-2.0-or-later). System > BIOS set to arqMSX uses it, for
cartridges that need no BASIC. It has none yet, and an MSX2+ or a turbo R doesn't start with it.

    bios/build.sh          makes it, and src/msx/openbios.inc, which is what's built into arqMSX
    bios/build.sh FOLDER   keeps the three ROMs there as files too

That needs Python 3 only: `tools/z80asm.py` is the assembler.

| File | |
|---|---|
| `main.asm` | the entries at 0000h to 015Bh and all behind them |
| `slots.asm`, `video.asm` | the slots and the video chip, of both machines |
| `main2.asm`, `video2.asm`, `points2.asm` | what an MSX2's main ROM has more: its entries, its screens, and drawing on them |
| `sub.asm` | an MSX2's sub-ROM |
| `play.asm` | the table of BASIC's statements and the one statement there is, `PLAY` |
| `work.asm` | the names of the work area at F380h to FFFFh |
| `font.py` | the 256 characters, drawn for it; it makes `font.asm` |

## Where it comes from

What each entry does, the work area, the hooks, the start of a cartridge and the music language are as ASCII's *MSX
Technical Data Book* and *MSX2 Technical Handbook* describe them, and its names are the books'.

What the books leave open was settled by looking at a real one from the outside: each entry was called on both with the
same registers and memory, and what came back compared. Some cartridges rely on more than the entries, and what they do
showed what has to be where. An MSX2's 297 were played the same way, and its sub-ROM's entries called:

- the stack starts below F0A0h, since cartridges keep their data from there to F380h
- an interrupt ends at 0D02h, with IX on top of the stack
- the characters are at 1BBFh
- BASIC's table of statements is at 392Eh
- a few cartridges jump or call into the middle of the ROM. Playing 988 of them showed each address they use, and calling
  it on a real one what comes back: 044Eh (nothing that lasts), 0D12h (is there a key), 0F74h (the key click's bit off),
  10B9h (just a return), 1477h and 1504h (a voice's area and its queue), 3193h and 323Ah (a product and a remainder)

No commercial BIOS is an input to the build, none of its code or data was copied, and C-BIOS's code wasn't used. It wasn't
made by a team kept apart from everything known about the original, so this is not a certified clean-room development and
shouldn't be called one.

## What's missing

- BASIC, but for `PLAY` with its strings in quotes (no variables, `X` or `=`)
- disks
- an MSX2's `KNJPRT`, light pen and pictures from and to disks
- an MSX2+'s and a turbo R's own parts
- `SCANR` and `SCANL` (the two for `PAINT`), touch pads, and the Graph, Code and dead keys
