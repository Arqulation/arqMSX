#!/bin/sh
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
# Makes the BIOS, and src/msx/openbios.inc of it, which the core is built with. bios/build.sh FOLDER keeps the ROMs there
# too: an MSX's main ROM, an MSX2's main ROM and sub-ROM, and a floppy drive's
set -e
cd "$(dirname "$0")"
to=${1:-$(mktemp -d)}
python3 font.py > font.asm
python3 ../tools/z80asm.py main.asm "$to/open1.rom" MSX2=0
python3 ../tools/z80asm.py main.asm "$to/open2.rom" MSX2=1
python3 ../tools/z80asm.py sub.asm "$to/open2sub.rom" MSX2=1
python3 ../tools/z80asm.py disk.asm "$to/opendisk.rom"
python3 - "$to" > ../src/msx/openbios.inc <<'P'
import sys
print("// Made by bios/build.sh")
for name, rom, size in ("openBios", "open1", 0x8000), ("openBios2", "open2", 0x8000), ("openSub", "open2sub", 0x4000), ("openDisk", "opendisk", 0x4000):
    data = open(f"{sys.argv[1]}/{rom}.rom", "rb").read()
    assert len(data) == size
    data = data.rstrip(b"\xff")
    print(f"static const uint8_t {name}[{len(data)}] = {{")
    for i in range(0, len(data), 32):
        print("\t" + ",".join(str(b) for b in data[i:i + 32]) + ",")
    print("};")
P
[ -n "$1" ] || rm -r "$to"
