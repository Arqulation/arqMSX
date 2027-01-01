# Roadmap

arqMSX emulates ASCII's MSX computers: MSX, MSX2, MSX2+ and turbo R. Each milestone is done when the test
programs for its chips pass, or their failures are listed here, and every game of its kind starts and answers
the controller.

## 1. MSX cartridges

- [x] The Z80 (Arqulators') with the MSX's wait on every opcode fetch
- [x] The TMS9918A and TMS9929A (Arqulators'), 60 and 50 Hz
- [x] The AY-3-8910 (Arqulators'), the joysticks through it, the key click
- [x] The 8255: slots, keyboard
- [x] Mappers: ASCII 8K and 16K, with battery RAM; Konami with and without the SCC; the single-game boards.
      Known cartridges by CRC-32, others guessed from what their program writes
- [x] The SCC (Arqulators')
- [ ] Every cartridge in the set starts and answers input
- [x] The Z80 test programs. (None is known for the TMS9918's picture: it follows its manual)
- [x] The TMS9918's access slots: bytes written or read too soon go wrong as measured on real MSXs, with Fast Video
      Writes set to that. By default they all arrive, as on an MSX2: many games on tape are too fast for the chip
- [x] A frame's flag set just as its status register is read is lost, on all three video chips
- [x] Tests of the processors run on real machines: ZEXALL and ZEXDOC pass, and the turbo R's timing by openMSX's
      r800-timing is within two counts of an FS-A1ST's, and a CALL's and an interrupt's by r800-irq within 6%
- [x] The undocumented mixes of its modes, by Sean Young's description of the chip
- [x] The on-screen keyboard (Arqulators'), and keys on the pad's buttons
- [x] What a game needs of the pad, for the 101 known to need something: the key that starts it, Q, A, O and P on the
      D-pad, or joystick 2 (pads.inc)
- [x] A second cartridge, for the ones that work with another: an .m3u's second line

## 2. MSX2 cartridges

- [x] The V9938 (new in Arqulators): its modes, sprites, palette, commands and their timing
- [x] The V9938 in the machine
- [x] The memory mapper (256 KB), expanded slots and the sub-ROM
- [x] The RP5C01 clock
- [x] The clock's settings, which BASIC's SET keeps, saved with each game (.rtc)
- [x] Cheats: RAM held at a value
- [ ] Every cartridge in the set starts and answers input
- [x] The mouse, and the dial sold with two games, plugged in by themselves for the games known to need them
- [x] An Arabic MSX2, for 36477F60, which restarts on any other. (F5427547, made for one too, runs without)
- [x] The Gunstick and the Terminator Laser, for the six titles that need one
- [x] Flash chips that games save in: ASCII16-X's board, and Konami's SCC banks on an AM29F040B
- [ ] Plain paddles and the trackball: nothing in the set is known to need them

## 3. Disks and MSX2+

- [x] The WD2793 family (new in Arqulators), wired as Philips's and Sony's drives have it
- [x] The other makers' ways of wiring it (National's, Microsol's)
- [x] .dsk images, with what's written kept beside the saves; disk swapping and playlists
- [ ] Every disk game to hand starts and answers input
      1,506 first disks were tried. These still stop or show nothing: 02B05C62 (one maker's system disk),
      65B627C1 (copy-protected, and this image has lost the protection), and two whose images are damaged: 673AF38F,
      in its loader, and EBE9CA53, in the table that sets its screen mode.
      33575926 waits for a sector that can't be read, which its image marks. B0470865 wants a Brazilian machine's RAM in
      slot 2 and Microsol's interface, and A77C0AAD and 4A821B70 the second drive's memory: they're given them
      02644601 wants BASIC at 80 columns first, and 684FCFBF waits for F2 with nothing on the screen. Ten disks are
      given an MSX, which they need
- [x] The MSX2's RAM in slot 3-2, as Philips's have it: about 60 of 424 MSX disks stopped with it in 3-0, and 14 of
      932 Japanese ones against 5. 18 want it in 3-3 and 10 in 3-0, which they're given (MSX2 Memory Slot)
- [x] The V9958, and the MSX2+ with its cartridges and Kanji BASIC, chosen for the disks made for it
- [x] MSX-MUSIC on the YM2413 (Arqulators'), and Konami's sound cartridge with the SCC-I, for the 20 disks known to use it
- [x] The FM-PAC, with the memory it saves games in
      5B89BC9D and 9F92F165 stop with it in; they run without it, which is how it starts
- [x] A folder as a disk, named by an .m3u
- [x] Track images (.dmk), for disks whose format a .dsk can't hold

## 4. turbo R and the rest

- [x] The R800, as a variant of the shared Z80, and the S1990
- [x] The TC8566AF disk controller, on arqZ80's uPD765, and the PCM
- [x] MSX-AUDIO (Y8950, 256 KB of samples), without the cartridges' own ROMs and BASIC commands, and with nothing
  connected to its MIDI, microphone and keyboard
- [x] Moonsound (OPL4), with 1 MB of its own RAM
- [x] A Japanese office program's 1 MB board, and disks that come with a cartridge
- [x] Yamaha's FM unit (SFG-01, SFG-05), with its MIDI out
- [ ] Its music keyboard, and MIDI in
- [x] Cassettes: .cas and .tsx, started at BASIC's prompt, loaded at once or in real time
      1,294 were tried. 11 of them need the MSX's RAM in slot 2 and one needs an MSX2's, which they're given. These don't
      start: 883EE148, BFD0362D and EC823423 lack part of what they load; 24EC771B leaves interrupts without a handler,
      which 5399FD47, the same otherwise, has; CF7C9DE7 is for a Japanese machine, and stops on ours too
- [x] The Kanji ROM, for the MSX2, MSX2+ and turbo R
- [x] The FS-A1GT's MIDI, as if nothing were plugged in: its status, timer and interrupt
- [x] The sprites past a line's limit, a faster CPU, other colors, volumes and stereo, as options
- [x] The Graphics9000 (V9990), whose picture is shown in place of the computer's while a program has it on
- [x] The printer port: a printer, whose output is kept in a file, or the Simpl's sound
- [x] Hard disks, on Sunrise's ATA-IDE cartridge. What's written is kept in the save, up to 2 MB
- [ ] Every turbo R disk to hand starts and answers input
      75 first disks were tried, and 61 start. These need DOS 2 but their boot sectors ask for DOS 1, so BASIC refuses their
      commands, as the machine would: 3DAB74D6, 65F9BAA0, 7ECA8AC2, 81F23EAE, CB11589A, 85E05982, B6CD052D.
      113447CB, C71E6887, 1BF3A50C and 82309E65 are started by hand, and 3ADAC3AD and 450767D5 hold only data. The file
      7CAFCC2C boots isn't a program, and 65F9BAA0 has lost the names of the files it opens
- [x] The pause key: the keyboard's, or a pad button given it
- [x] MIDI out, the FS-A1GT's and Philips's Music Module's, given to a frontend that has a MIDI output (RetroArch)
- [x] MIDI out in the app, on Linux
- [x] RS-232C, with a modem that calls over the network. (The makers' own modems, with their chips, aren't there:
      F79F7C07, 97937A6D and the disks that came with them want those)
- [x] A debugger, which runs scripts too: breakpoints, watches on memory and ports, and the last instructions
      (msxdebug, docs/DEBUGGER.md)
- [x] A BIOS of our own (bios/, System > BIOS): an MSX's, an MSX2's, an MSX2+'s and a turbo R's, for cartridges, disks and tapes, with
      BASIC, and MSX-DOS 2 on the turbo R. Two cartridges still want a real one: 3AEECD87 reads Microsoft's ROM as its copy
      protection, and 6488CC19 needs an Arabic MSX's
- [ ] MIDI out in the app on Android, and the FS-A1GT's own software. (The PCM's recording needs a microphone: three disks in the set
      could use one)

## How the hardware is decided

As Arqulators' docs/STRUCTURE.md says: the makers' manuals first, then tests on the hardware. What isn't
settled is in the comments of the part it's about.
