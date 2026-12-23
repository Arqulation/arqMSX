#!/usr/bin/env python3
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
"""cbios.py FOLDER > src/msx/cbios.inc: C-BIOS's ROMs as C arrays, without their trailing fill."""
import sys

print("// C-BIOS's ROMs for the MSX and MSX2, made by tools/cbios.py. Its licence is LICENSES/BSD-2-Clause-C-BIOS.txt.")
for name, file in (("cbiosMain", "main_msx1"), ("cbiosLogo", "logo_msx1"), ("cbiosMain2", "main_msx2"),
                   ("cbiosLogo2", "logo_msx2"), ("cbiosSub", "sub"), ("cbiosMusic", "music")):
    data = open(f"{sys.argv[1]}/cbios_{file}.rom", "rb").read()
    fill = data[-1]
    size = len(data.rstrip(bytes([fill])))
    print(f"enum {{ {name}Fill = {fill} }};")
    print(f"static const uint8_t {name}[{size}] = {{")
    for i in range(0, size, 32):
        print("\t" + ",".join(str(b) for b in data[i:min(i + 32, size)]) + ",")
    print("};")
