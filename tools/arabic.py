#!/usr/bin/env python3
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
"""arabic.py HASHDIR > src/msx/arabic.inc

Cartridges for an Arabic MSX, by CRC-32, as MAME's software list (CC0-1.0) says. No titles."""
import sys
import xml.etree.ElementTree as ET

found = set()
for software in ET.parse(f"{sys.argv[1]}/msx1_cart.xml").getroot():
    roms = [r for r in software.iter("rom") if r.get("crc")]
    if len(roms) == 1 and any("Arabic MSX" in (i.get("value") or "") for i in software.findall("info")):
        found.add(int(roms[0].get("crc"), 16))
print("// Made by tools/arabic.py")
row = [f"0x{crc:08X}" for crc in sorted(found)]
for i in range(0, len(row), 10):
    print("\t" + ", ".join(row[i:i + 10]) + ",")
