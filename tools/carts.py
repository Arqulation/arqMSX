#!/usr/bin/env python3
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
"""carts.py HASHDIR > src/msx/carts.inc

The table of known cartridges, from MAME's software lists msx1_cart.xml, msx2_cart.xml, msx2p_cart.xml and msxr_cart.xml (CC0-1.0):
a CRC-32, the kind of cartridge (cart.h), and the page a plain one starts at or its RAM's size in 2 KB,
with 80 if its ROM repeats.
No titles. Cartridges with hardware of their own that arqMSX doesn't have yet are left out."""
import sys
import zlib
import xml.etree.ElementTree as ET

KINDS = {
    "ascii8": "CART_ASCII8", "ascii16": "CART_ASCII16", "ascii8_sram": "CART_ASCII8_SRAM",
    "ascii16_sram": "CART_ASCII16_SRAM", "konami": "CART_KONAMI", "konami_scc": "CART_KONAMI_SCC",
    "synthesizer": "CART_KONAMI_DAC", "korean_25in1": "CART_MULTI_25", "korean_80in1": "CART_MULTI_80",
    "msxwrite": "CART_ASCII16", "sunrise_scc": "CART_FLASH_SCC",
    "korean_90in1": "CART_MULTI_90", "korean_126in1": "CART_MULTI_126",
}
# The boards the lists name after the one game on them, by the CRC-32 of that name
ONE_GAME = {
    0xF14E8A04: "CART_KONAMI_SRAM",
    0xE8AACC87: "CART_FIXED15",
    0x8D7BBC68: "CART_BANK4045",
    0x2F373904: "CART_HALVES",
    0x6462168F: "CART_BANK8000",
    0x6564347A: "CART_BANK8000_2",
    0x8FB2AFA1: "CART_BANK0000",
    0xA2877F9D: "CART_WRITE_ONCE",
    0x6ACFA0EB: "CART_SWAPPED",
    0xB8C6CBFF: "CART_SCRAMBLED",
}
# Boards the lists have wrong. These two switch banks only at 6000 and 7000, and each 16 KB of theirs is a
# bank with its own table of jumps; the RAM chip the list names for them is 2 KB.
CORRECTED = {0xD8055F5F: ("CART_ASCII16_SRAM", 1), 0xB886D7F5: ("CART_ASCII16_SRAM", 1),
             # (and this one, listed as plain, sets all four of the SCC board's banks)
             0x63084E71: ("CART_KONAMI_SCC", 0),
             # (one that's lost when an interrupt comes while it sets up its first song, and does on the Japanese MSX)
             0xFA8F9BBC: ("CART_ASCII8", 0x40),
             # (one whose board isn't listed: its first writes are banks 0 and 1 to 6000 and 7000)
             0x891A4929: ("CART_ASCII16", 0),
             # (two with their halves the other way round, which run at 4000 and 8000: they're all over the slot)
             0x170AFEAD: ("CART_PLAIN", 0x80), 0xD23E4CCB: ("CART_PLAIN", 0x80),
             # (a plain one whose screen stays black on an MSX)
             0x8686EDD7: ("CART_PLAIN", 0x41)}
# The flash board with a PSG of its own on it (1), by openMSX's list of cartridges
OWN_PSG = {0x492B06B8}
REPEATS, MSX2 = 0x80, 0x40  # cart.c's

found, left = {}, {}
for name in ("msx1_cart", "msx2_cart", "msx2p_cart", "msxr_cart"):
    for part in ET.parse(f"{sys.argv[1]}/{name}.xml").getroot().iter("part"):
        features = {f.get("name"): f.get("value") for f in part.findall("feature")}
        areas = {a.get("name"): a for a in part.findall("dataarea")}
        roms = [r for r in areas["rom"].findall("rom") if r.get("crc")] if "rom" in areas else []
        if len(roms) != 1:
            continue
        # The ROM is there more than once: a plain one all over its slot, a banked one with half as many banks
        # as its mapper counts (which sets the bit that asks for its RAM)
        again = any(r.get("loadflag") == "reload" for r in areas["rom"].findall("rom"))
        slot = features.get("slot")
        size = int(areas["rom"].get("size"), 0)
        if slot is None:
            kind, arg = "CART_PLAIN", 0 if size == 0x10000 else int(features.get("start_page", "1"), 0)
            if again:
                arg = REPEATS
        elif slot in KINDS or zlib.crc32(slot.encode()) in ONE_GAME:
            kind = KINDS.get(slot) or ONE_GAME[zlib.crc32(slot.encode())]
            arg = int(areas["sram"].get("size"), 0) // 0x800 if "sram" in areas else 0
            if again and "SRAM" in kind:
                arg |= REPEATS
        else:
            left[slot] = left.get(slot, 0) + 1
            continue
        crc = int(roms[0].get("crc"), 16)
        kind, arg = CORRECTED.get(crc, (kind, arg))
        arg |= crc in OWN_PSG
        if name != "msx1_cart" and crc not in found:
            arg |= MSX2
        elif crc in found:
            arg |= found[crc][1] & MSX2
        if found.setdefault(crc, (kind, arg)) != (kind, arg):
            print(f"{crc:08X}: {found[crc]} and {(kind, arg)}", file=sys.stderr)

# On a board of its own, and in the list of disks with the disk it comes with
found[0x40313FEC] = ("CART_OFFICE", MSX2 | 0x4000 // 0x800)

print("// Made by tools/carts.py from MAME's software lists (CC0-1.0)")
for crc, (kind, arg) in sorted(found.items()):
    print(f"\t{{ 0x{crc:08X}, {kind}, {arg} }},")
print(f"{len(found)} known; left out: {left}", file=sys.stderr)
