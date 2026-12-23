#!/usr/bin/env python3
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
"""ctrl.py HASHDIR > src/msx/ctrl.inc

Disks to be started with Ctrl held, which leaves out the memory kept for a second drive, by the
CRC-32 of the first disk's image: those whose instructions say so in MAME's software lists (CC0-1.0), and
those in ctrl.txt, found to stop without it and go on with it. No titles."""
import os
import re
import sys
import xml.etree.ElementTree as ET

found = set()
for name in ("msx1_flop", "msx2_flop", "msx2p_flop", "msxr_flop"):
    for software in ET.parse(f"{sys.argv[1]}/{name}.xml").getroot():
        usage = " ".join(i.get("value") or "" for i in software.findall("info") if (i.get("name") or "").startswith("usage"))
        first = next((r for r in software.iter("rom") if r.get("crc")), None)
        if first is not None and re.search(r"(?i)\bc(tr|rt)l\b", usage):
            found.add(int(first.get("crc"), 16))
with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "ctrl.txt")) as f:
    found |= {int(line, 16) for line in f if line.strip() and not line.startswith("#")}
print("// Made by tools/ctrl.py")
row = [f"0x{crc:08X}" for crc in sorted(found)]
for i in range(0, len(row), 10):
    print("\t" + ", ".join(row[i:i + 10]) + ",")
