#!/bin/sh
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
# Makes the BIOS, and src/msx/openbios.inc of it, which the core is built with. bios/build.sh FOLDER keeps the ROMs there
# too: an MSX's main ROM, an MSX2's main ROM and sub-ROM, and a floppy drive's
set -e
cd "$(dirname "$0")"
to=${1:-$(mktemp -d)}
python3 font.py > font.asm
python3 bcoef.py > bcoef.asm
for d in "2 0xDDA9" "1 0xE3BF"; do
	python3 ../tools/z80asm.py dosslots.asm "$to/dos${d% *}.bin" RES=${d#* } >&2
	echo "dosrm${d% *}:"
	python3 -c 'import sys; b=open(sys.argv[1],"rb").read(); [print("	db "+",".join(map(str,b[i:i+24]))) for i in range(0,len(b),24)]' "$to/dos${d% *}.bin"
	rm "$to/dos${d% *}.bin"
done > dosslots.inc
python3 ../tools/z80asm.py main.asm "$to/open1.rom" MSX2=0
python3 ../tools/z80asm.py main.asm "$to/open2.rom" MSX2=1
python3 ../tools/z80asm.py sub.asm "$to/open2sub.rom" MSX2=1
python3 ../tools/z80asm.py disk.asm "$to/opendisk.rom"
python3 - "$to" > ../src/msx/openbios.inc <<'P'
import sys
print("// Made by bios/build.sh")
for name, rom, size in ("openBios", "open1", 0xC000), ("openBios2", "open2", 0xC000), ("openSub", "open2sub", 0x4000), ("openDisk", "opendisk", 0x4000):
    data = open(f"{sys.argv[1]}/{rom}.rom", "rb").read()
    assert len(data) == size
    data = data.rstrip(b"\xff")
    print(f"static const uint8_t {name}[{len(data)}] = {{")
    for i in range(0, len(data), 32):
        print("\t" + ",".join(str(b) for b in data[i:i + 32]) + ",")
    print("};")
P
[ -n "$1" ] || rm -r "$to"
