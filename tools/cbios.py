#!/usr/bin/env python3
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
"""cbios.py MAIN LOGO > src/msx/cbios.inc: C-BIOS's MSX ROMs as C arrays, without their trailing fill."""
import sys

print("// C-BIOS's ROMs for the MSX, made by tools/cbios.py. Its licence is LICENSES/BSD-2-Clause-C-BIOS.txt.")
for name, path in (("cbiosMain", sys.argv[1]), ("cbiosLogo", sys.argv[2])):
    data = open(path, "rb").read()
    fill = data[-1]
    size = len(data.rstrip(bytes([fill])))
    print(f"enum {{ {name}Size = {len(data)}, {name}Fill = {fill} }};")
    print(f"static const uint8_t {name}[{size}] = {{")
    for i in range(0, size, 32):
        print("\t" + ",".join(str(b) for b in data[i:min(i + 32, size)]) + ",")
    print("};")
