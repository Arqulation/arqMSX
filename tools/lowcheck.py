#!/usr/bin/env python3
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
"""What the BIOS's jump table leads to, and all that calls, has to be below a limit on an MSX: programs copy the BIOS to RAM and
write over the rest of it. lowcheck.py ROM SYM LIMIT EXCEPT...: the parts that aren't; EXCEPT are entries (in hex, capitals)
and names (in small letters) that may be."""
import re
import sys

sys.path.insert(0, __file__.rsplit("/", 1)[0])
from z80dis import dis

rom = open(sys.argv[1], "rb").read()
limit = int(sys.argv[3], 16)
skip = {int(a, 16) for a in sys.argv[4:] if re.fullmatch("[0-9A-F]+", a)}
names = {}
for line in open(sys.argv[2]):
    m = re.match(r"(\w+) equ ([0-9A-Fa-f]+)h", line)
    if m:
        names.setdefault(int(m[2], 16), m[1])
entries = [a for a in [*range(8, 0x40, 8), *range(0x3B, 0x64, 3), *range(0x66, 0x15C, 3)] if rom[a] == 0xC3 and a not in skip]
late = {}
for entry in entries:
    todo, seen = [rom[entry + 1] | rom[entry + 2] << 8], set()
    while todo:
        a = todo.pop()
        while a < 0x4000 and a not in seen:
            seen.add(a)
            if a >= limit:
                late.setdefault(a, set()).add(entry)
            after, text = dis(rom, a)
            text = text[18:].strip()
            m = re.match(r"(call|jp|jr|djnz|rst) (?:(?:n?[zc]|p[oe]?|m),)?([0-9a-f]+)$", text)
            if m:
                to = int(m[2], 16)
                if to < 0x4000 and to > 0x40 or m[1] == "rst":
                    todo.append(to)
            if re.match(r"(ret|reti|retn|jp \(\w\w\)|(jp|jr) [0-9a-f]+)$", text):
                break
            a = after
starts = sorted(names)
parts = {}
for a, who in late.items():
    at = max((s for s in starts if s <= a), default=a)
    if names.get(at) not in sys.argv[4:]:
        parts.setdefault(names.get(at, hex(at)), set()).update(who)
for name, who in sorted(parts.items()):
    print(name, " ".join(f"{e:04X}" for e in sorted(who)))
sys.exit(bool(parts))
