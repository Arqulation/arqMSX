#!/usr/bin/env python3
# Makes tests/opendisk.txt from opendisk.asm
import os, subprocess, sys, tempfile
here = os.path.dirname(os.path.abspath(__file__))
with tempfile.TemporaryDirectory() as d:
    out = os.path.join(d, "o")
    subprocess.run([sys.executable, os.path.join(here, "../tools/z80asm.py"), os.path.join(here, "opendisk.asm"), out], check=True, stdout=subprocess.DEVNULL)
    b = open(out, "rb").read()
t = "-- The open BIOS's disk ROM: MSX-DOS's functions on a folder used as a disk. Made by opendisk.py from opendisk.asm\nc 600\n"
for i in range(0, len(b), 24):
    t += "e %04X %s\n" % (0xC000 + i, b[i:i + 24].hex(" "))
t += "set iff 1\nset im 1\nset sp DC00\nset pc C000\nc 1200\nregs\nm D000 48\nm D800 16\n"
for a, v, w in (
    ("[D800] == 0", "", "open"), ("[D801] == 2E && [D802] == 0", "", "as many as it has"), ("[D803] == 1", "", "and its end was met"),
    ("[D000] == 41 && [D02B] == 30", "", "what's in it"), ("[D804] == 0 && [D805] == 0 && [D806] == 0", "", "created, written and closed"),
    ("[D807] == 2", "", "two files"), ("[D808] == B8 && [D809] == 0B", "", "3000 bytes"), ("[D80A] == E8 && [D80B] == 3", "", "1000 read from its middle"),
    ("[D80C] == 1", "", "which are the ones written"), ("[D80D] == 0 && [D80E] == FF", "", "deleted, and not to be found")):
    t += "-- %s\nexpect %s\n" % (w[0].upper() + w[1:], a)
t += """-- As BASIC starts, what's done about a disk's error is its own, whatever the boot sector had there
expect [F323] == 27 && [F324] == F3 && [F325] == 29 && [F326] == F3
-- F27Fh is called before a sector's number, BC, is divided by the sectors on a track, DE
e D900 f5 3e 5a 32 10 d8 f1 ed 43 11 d8 ed 53 13 d8 c9
e F27F c3 00 d9
e D910 fb 11 05 00 21 00 01 0e 2f cd 7d f3 f3 18 fe
set iff 1
set sp DC00
set pc D910
c 120
expect [D810] == 5A && [D811] == 5 && [D812] == 0 && [D813] == 9 && [D814] == 0
-- After all of these, still no MSX-DOS 2
expect [F313] == 0
-- What's in page 0's place for a disk's own program: the interrupt's stack is right below it, with nothing between
expect [DD94] == F3 && [DDA1] == 11 && [DDA2] == 94 && [DDA3] == DD
"""
open(os.path.join(here, "opendisk.txt"), "w").write(t)
