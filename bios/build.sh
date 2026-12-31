#!/bin/sh
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
# Makes the BIOS, and src/msx/openbios.inc of it, which the core is built with. bios/build.sh FOLDER keeps the ROMs there
# too: an MSX's main ROM, an MSX2's main ROM and sub-ROM, and a floppy drive's, and MSX-MUSIC's
set -e
cd "$(dirname "$0")"
to=${1:-$(mktemp -d)}
python3 font.py > font.asm
python3 font.py arabic > fonta.asm
python3 bcoef.py > bcoef.asm
python3 musictab.py > musictab.asm
python3 ../tools/z80asm.py dosslots.asm "$to/dos1.bin" RES=0x4000 TURBO=0 >&2
python3 ../tools/z80asm.py dosslots.asm "$to/dos2.bin" RES=0xD123 TURBO=0 >&2
python3 - "$to" > dosslots.inc <<'P'
import sys
a, b = (open(f"{sys.argv[1]}/dos{n}.bin", "rb").read() for n in (1, 2))
word = lambda d, i: d[i] + 256 * d[i + 1]
size, last = next((word(a, i), word(a, i + 2)) for i in range(len(a) - 4) if word(a, i) == i and i > 256)
out, fix, at, i = bytearray(a[:size]), [], 0, 0
while i < size:
	if a[i] != b[i]:
		assert (word(b, i) - word(a, i)) & 0xFFFF == 0xD123 - 0x4000 and 0 < i - at < 256
		v = word(a, i) - 0x4000
		out[i], out[i + 1] = v & 255, v >> 8 & 255
		fix.append(i - at)
		at = i
		i += 1
	i += 1
jumps, i = [], size + 10
while a[i]:
	v = word(a, i + 1) - 0x4000
	jumps += [a[i], v & 255, v >> 8]
	i += 3
print(f"DOSRLN	equ {size}\nDOSWRS	equ {word(a, size + 8)}\nDOSRSL	equ {last}\nDOSST1	equ {word(a, size + 4)}\nDOSST2	equ {word(a, size + 6)}\ndosrm:")
for d in out, fix + [0], jumps + [0]:
	for i in range(0, len(d), 24):
		print("	db " + ",".join(map(str, d[i:i + 24])))
P
rm "$to/dos1.bin" "$to/dos2.bin"
SYMBOLS="$to/open1.sym" python3 ../tools/z80asm.py main.asm "$to/open1.rom" MSX2=0
SYMBOLS="$to/open2.sym" python3 ../tools/z80asm.py main.asm "$to/open2.rom" MSX2=1
# (A cartridge's own ROM can be where BASIC is when it calls the BIOS)
# (what's high on real ones too: RST 8 to 18 and 28, the tape, PAINT; and the printer, GRPPRT, screen 3 and LEFTC, which a cartridge has a use for where it is)
python3 ../tools/lowcheck.py "$to/open1.rom" "$to/open1.sym" 1780 8 10 18 28 A5 A8 AE B1 B4 E1 E4 E7 EA ED F0 123 126 129 12C 12F 14D 8D \
	leftcj inimlt inimltk setmlt sm9 im1 im2 im3 >&2
python3 ../tools/page1.py "$to/open1.rom" "$to/open1.sym" fileout basic basgo
python3 ../tools/page1.py "$to/open2.rom" "$to/open2.sym" fileout basic basgo own1
python3 ../tools/third.py "$to/open1.rom" "$to/open1.sym" dvloop
python3 ../tools/third.py "$to/open2.rom" "$to/open2.sym" dvloop
python3 font.py japanese > "$to/letters.asm"
python3 ../tools/z80asm.py "$to/letters.asm" "$to/letters.bin"
python3 ../tools/z80asm.py keysj.asm "$to/keys.bin"
paint=0x$(sed -n "s/^calpaint equ \([0-9A-Fa-f]*\)h.*/\1/p" "$to/open2.sym")
copies=0x$(sed -n "s/^bltfile[^ ]* equ \([0-9A-Fa-f]*\)h.*/\1/p" "$to/open2.sym")
python3 ../tools/z80asm.py sub.asm "$to/open2sub.rom" MSX2=1 TURBO=0 CALPAINT=$paint CALBLT=$copies
python3 ../tools/z80asm.py sub.asm "$to/openturbosub.rom" MSX2=1 TURBO=1 CALPAINT=$paint CALBLT=$copies
python3 ../tools/z80asm.py disk.asm "$to/opendisk.rom" TURBO=0 KERNEL2=0
python3 ../tools/z80asm.py disk.asm "$to/openturbodisk.rom" TURBO=1 KERNEL2=0
python3 ../tools/z80asm.py disk2.asm "$to/opendos2.rom" TURBO=1 KERNEL2=1
grep -v @ "$to/open2.sym" | sed -E 's/equ ([A-F])/equ 0\1/' > open2.equ
PATCHES="$to/turbo.dat" python3 ../tools/z80asm.py turbo.asm "$to/turbo.bin"
python3 ../tools/z80asm.py music.asm "$to/openmusic.rom"
python3 ../tools/z80asm.py kanjib.asm "$to/openkanji.rom"
python3 ../tools/z80asm.py arabic.asm "$to/openarabic.rom"
python3 - "$to" > ../src/msx/openbios.inc <<'P'
import sys
print("// Made by bios/build.sh")
for name, rom, size in ("openBios", "open1", 0xC000), ("openBios2", "open2", 0xC000), ("openSub", "open2sub", 0x4000), ("openDisk", "opendisk", 0x4000), ("openMusic", "openmusic", 0x4000), ("openKanji", "openkanji", 0x2000), ("openArabic", "openarabic", 0x4000), ("openTurboDisk", "openturbodisk", 0x4000), ("openDos2", "opendos2", 0x4000):
    data = open(f"{sys.argv[1]}/{rom}.rom", "rb").read()
    assert len(data) == size
    data = data.rstrip(b"\xff")
    print(f"static const uint8_t {name}[{len(data)}] = {{")
    for i in range(0, len(data), 32):
        print("\t" + ",".join(str(b) for b in data[i:i + 32]) + ",")
    print("};")
# What's different in a turbo R's main ROM and its sub-ROM: an address and a byte
def changes(name, pairs):
    print(f"static const uint16_t {name}[][2] = {{")
    for i in range(0, len(pairs), 16):
        print("\t" + ",".join("{%d,%d}" % p for p in pairs[i:i + 16]) + ",")
    print("};")
data = open(f"{sys.argv[1]}/turbo.dat", "rb").read()
changes("openTurbo", [(data[j] + 256 * data[j + 1], data[j + 2]) for j in range(0, len(data), 3)])
a, b = (open(f"{sys.argv[1]}/{n}.rom", "rb").read() for n in ("open2sub", "openturbosub"))
pairs = [(i, b[i]) for i in range(len(a)) if a[i] != b[i]]
assert 0 < len(pairs) < 200
changes("openTurboSub", pairs)
# What a Japanese MSX's has in their place
for name, rom, size in ("openLetters", "letters", 2048), ("openKeys", "keys", 288):
    data = open(f"{sys.argv[1]}/{rom}.bin", "rb").read()[:size]
    assert len(data) == size
    print(f"static const uint8_t {name}[{size}] = {{")
    for i in range(0, size, 32):
        print("\t" + ",".join(str(b) for b in data[i:i + 32]) + ",")
    print("};")
at = [int(line.split()[2].rstrip("Hh"), 16) for n in (1, 2) for line in open(f"{sys.argv[1]}/open{n}.sym") if line.split()[0].lower() == "keytabs"]
assert len(at) == 2
print(f"enum {{ OPEN_KEYS = {at[0]}, OPEN_KEYS2 = {at[1]} }};")
P
rm open2.equ "$to/turbo.dat" "$to/turbo.bin" "$to/letters.asm" "$to/letters.bin" "$to/keys.bin" "$to/open1.sym" "$to/open2.sym"
[ -n "$1" ] || rm -r "$to"
