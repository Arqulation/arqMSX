# arqMSX

An emulator of the MSX home computers, for ARM and x86 handhelds and desktops: a libretro core and a
standalone app. It runs cartridges, disks and tapes for the MSX, MSX2, MSX2+ and MSX turbo R (`docs/ROADMAP.md` has
what's missing).

## BIOS

None is needed for an MSX, an MSX2 and an MSX2+: arqMSX's own, in `bios`, is built in. It has BASIC and runs cartridges, disks and
tapes, and System > BIOS can choose it over a real one. A real one is used in its place from the system folder:

| File | What it is |
|---|---|
| `msx.rom` | An international MSX's BIOS and BASIC, 32 KB |
| `msxj.rom` | A Japanese MSX's |
| `msx.zip` | Both, under those names |
| `MSXAR.ROM` and `ARAB1.ROM` | An Arabic MSX's (Sakhr's AX-150), used for the cartridges known to need one in place of our own |
| `MSX2.ROM` and `MSX2EXT.ROM` | An international MSX2's BIOS and its second ROM |
| `MSX2J.rom` and `MSX2JEXT.rom` | A Japanese MSX2's |
| `MSX2P.ROM` and `MSX2PEXT.ROM` | An MSX2+'s |
| `fs-a1gt_firmware.rom` | A turbo R's (Panasonic's FS-A1GT), all 4 MB: games for it on disk need it. Or its parts: `MSXTR.ROM`, `MSXTREXT.ROM`, `MSXTRMUS.ROM`, `MSXDOS23.ROM` and, if there, `MSXTROPT.ROM` |
| `MSXKANJI.ROM` | An MSX2+'s Kanji BASIC, for a few of its games. Without it there's arqMSX's own |
| `KANJI.ROM` or `fs-a1gt_kanjifont.rom` | The Kanji characters of a Japanese MSX2, MSX2+ or turbo R |
| `MSX2PMUS.ROM` | MSX-MUSIC's, in place of our own |
| `FMPAC.ROM` | The FM-PAC's, for the MSX-MUSIC option's FM-PAC |
| `PHILIPSDISK.ROM` or `DISK.ROM` | A floppy drive's, for games on disk (with an MSX2's two). `NATIONALDISK.ROM`, `MICROSOLDISK.ROM` and `PANASONICDISK.ROM` are used without either, and the last for the two disks known to need it. Without any of them, what uses the drive runs on our own BIOS |
| `MOONSOUND.rom` | The Moonsound cartridge's instruments (Yamaha's YRW801), 2 MB. It's in for the games known to use it, or by its option |
| `SFG05.ROM` or `SFG01.ROM` | Yamaha's FM unit's. Also `sfg05a.rom`, the best of them here, and MAME's `msx_cart_sfg05.zip` and `msx_cart_sfg01.zip` as they are |
| `SUNRISEIDE.ROM` | Sunrise's ATA-IDE cartridge's, for hard disks |

MIDI that's sent, by a turbo R's own port, Yamaha's FM unit or Philips's Music Module (with MSX-AUDIO on), goes to RetroArch's MIDI output, if
one is chosen in its audio settings. In the standalone app on Linux, choose the device or the software synthesizer that
plays it under Audio, MIDI Output. The app has none on Android yet.

## Controls

The D-pad is the joystick, and presses the cursor keys too; the Controller 1 option picks one of the two. The left stick
does what the D-pad does, for both players, unless Left Stick as D-Pad is off. A mouse, the dial and the light guns are moved
with either stick, whatever that option says.

Select opens a keyboard over the picture. Two taps on SHIFT, CTRL, GRAPH or CODE hold it. Keyboard Opacity sets how much of
the picture its keys hide, 10% to 100% (50% at first), Keyboard Position puts it at the bottom or the top, where R3 moves it too,
and Keyboard Typing Buttons has L and R or L2 and R2 press the highlighted keys.

## Two cartridges

Some games change when another cartridge is in too, and some cartridges are made to be used with a game. An `.m3u`
playlist of two cartridges puts its first line's in slot 1, which starts first, and its second's in slot 2. A disk on the
line after them goes in the drive, and so does one in the same archive as a cartridge. When both
have a battery, the first's is the one that's saved. A plain MSX then has no slot left for a floppy drive; an MSX2 has.

## A folder as a disk

An `.m3u` playlist's line can name a folder: it's a 720 KB disk with the folder's files on it (not the folders in it), their
names cut to 8 letters and 3. What the MSX writes is kept with the saves, and the folder's own files stay as they are. When
they change, what was written on the disk before no longer goes with it.

## Hard disks

An `.hdd` image, or a `.dsk` larger than any floppy, is a hard disk on Sunrise's ATA-IDE cartridge, in an MSX2: it needs that
cartridge's ROM. The image is never written to: up to 2 MB of changes are kept in the game's save, and in save states.

## Yamaha's FM unit

The FM Sound Synthesizer Unit (SFG-01, SFG-05) has eight FM voices and MIDI, and Yamaha's composers, voice editors and MIDI
programs need it. It's put in for those known to, or by the Yamaha FM Unit option, once its ROM is in the system folder. A
few of them wait in BASIC for their command: `CALL FMVOICE`, `CALL RX` or `CALL MR`. The music keyboard that plugs into it isn't
there, and nothing comes in by MIDI.

## Calling a bulletin board

With RS-232C Modem on, an RS-232C interface is in a free slot, with a modem whose telephone line is the network. It needs
the interface's ROM, `RS232.ROM`, in the system folder. From BASIC, `CALL COMINI("0:8N1XHNNN",1200,1200,0)` and
`CALL COMTERM` start the ROM's own terminal; a terminal program does as well. There:

- `ATDT board.example.org` calls a board, `ATDT board.example.org:2300` one that isn't at Telnet's port.
- `+++`, with a second of nothing before and after it, goes back to the modem; `ATH` then hangs up and `ATO` goes on.

Nobody can call in. A program on the MSX can connect to any address while it's on, so it's off to start with.

## Graphics9000 and Moonsound

Both cartridges are in for the programs known to use them, or by their options. The Graphics9000 has Yamaha's V9990, with
512 KB and a picture of its own: it's shown in place of the computer's while a program has it on, and the Graphics9000
Picture option keeps to either. Moonsound has Yamaha's OPL4 with 1 MB of RAM, and needs `MOONSOUND.rom` for its instruments.

## Printer port

The Printer Port option plugs in a printer, whose output is kept in a `.prn` file in the save folder, as the bytes the
program sent: text reads as it is, and pictures are the printer's own codes. It can take the Simpl sound adapter instead.

## Light guns

The Gunstick and ASCII's Terminator Laser are plugged in by themselves for the games known to need them, or by the Joystick
Port 1 option. A mouse, a touch, the sticks or the D-pad aim them, or a real light gun with the Light Gun Aim option.

## Cheats

A code is `AAAA:VV`, in hexadecimal: before every frame, `VV` is written to the RAM at address `AAAA`. Join several with
`+`. An MSX2 has more RAM than addresses, 16 KB at a time: `AAAA` is what's there at that moment, and `PP/AAAA:VV` is
always 16 KB number `PP`.

## Building

```sh
git submodule update --init
cmake -B build && make -C build
```

This makes `arq_msx_libretro.so`. `-DARQ_MSX_APP=ON` builds the app too.

## Testing

- `msxrun` runs a cartridge without a screen and prints checksums of its pictures and sound
  (`tests/msxrun.c` lists what it can do).
- `cartguess` checks the guess for unknown cartridges against the known ones.
- `coretest` drives the libretro core and checks that save states replay exactly.
- `msxdebug` is a debugger for MSX programs and runs scripts ([docs/DEBUGGER.md](docs/DEBUGGER.md)).

## Licence

GPL-2.0-or-later. The table of known cartridges is made from MAME's software lists (CC0-1.0). Arqulators lists its own parts' licences.
