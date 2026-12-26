#!/bin/sh
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
# Makes the BIOS, and src/msx/openbios.inc of it, which the core is built with. bios/build.sh ROM keeps the ROM too
set -e
cd "$(dirname "$0")"
rom=${1:-$(mktemp)}
python3 font.py > font.asm
python3 ../tools/z80asm.py main.asm "$rom"
python3 - "$rom" > ../src/msx/openbios.inc <<'P'
import sys
data = open(sys.argv[1], "rb").read()
assert len(data) == 0x8000
data = data.rstrip(b"\xff")
print("// Made by bios/build.sh")
print(f"static const uint8_t openBios[{len(data)}] = {{")
for i in range(0, len(data), 32):
    print("\t" + ",".join(str(b) for b in data[i:i + 32]) + ",")
print("};")
P
[ -n "$1" ] || rm -f "$rom"
