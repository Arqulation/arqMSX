#!/usr/bin/env python3
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
"""Numbers for MSX-MUSIC's BASIC: the chip's frequencies, PITCH in 256ths of a semitone, and the 22 temperaments of TEMPER."""
from math import log2
# What the chip is sent for the twelve notes of octave 4 with each: a temperament here is what comes to that
heard = """557 56F 582 597 5B3 5CA 5E9 702 713 722 731 746
55B 56A 584 59F 5B1 5D0 5E5 703 70F 722 736 744
55B 56E 584 59B 5B3 5CF 5E8 703 712 722 734 746
55B 56E 584 59B 5B3 5CF 5E8 703 712 722 734 745
559 56C 584 59A 5B1 5CD 5E8 702 710 722 733 745
55B 56D 584 59B 5B1 5CE 5E8 703 712 722 734 745
55B 56D 584 59B 5B3 5CE 5E8 703 712 722 734 746
55A 56D 583 59B 5B2 5CE 5E7 703 712 722 734 745
55B 56D 584 59E 5B1 5D0 5E6 703 711 722 736 744
559 56D 583 59A 5B2 5CC 5E8 702 711 722 733 745
55C 56A 587 5A2 5B3 5D0 5E3 705 710 722 739 746
54F 56A 583 592 5AD 5BF 5E3 5F7 70C 722 72E 742
55C 573 582 59C 5AD 5D0 5E3 702 716 722 735 742
55C 56A 582 592 5B3 5C5 5E3 705 710 722 72E 746
55C 573 582 5A2 5B3 5D0 5F5 705 716 722 739 74E
557 566 582 592 5AD 5D0 5E3 702 70C 722 735 742
54F 56A 579 592 5B3 5C5 5E3 5F7 710 722 72E 742
55C 56A 582 5A2 5B3 5D0 5E3 705 716 722 735 742
553 56A 587 597 5B3 5C5 5E9 705 710 722 72E 746
55C 578 587 5A2 5B3 5D6 5F5 705 716 722 739 746
55C 56A 582 592 5B3 5D0 5E3 702 70C 722 72E 742
55C 573 582 5A2 5BE 5D0 5EF 702 716 722 735 74E"""
BIAS = 3
def freq(n):
	"""The chip's number for note n of octave 4, block 2"""
	return 440 * 2 ** ((n - 9) / 12) * 2 ** 19 / (3579545 / 72) / 2 / 4
table = [round(freq(n) * (128 if n < 7 else 64)) for n in range(12)]
steps = [round(freq(n + 1) * (128 if n < 7 else 64)) - table[n] for n in range(12)]
def chip(p):
	"""What the ROM works out for pitch p, in 256ths of a semitone from octave 4's C"""
	p += BIAS
	s, f = p >> 8, p & 255
	o, s = divmod(s, 12)
	v = table[s] + (steps[s] * f >> 8)
	b = 2 + o + (s >= 7)
	if v > 65535:
		return (b + 1) << 9 | v >> 8
	return b << 9 | v >> 7
if __name__ == "__main__":
	word = lambda name, l: print(f"{name}:\n	dw " + ",".join(str(x & 65535) for x in l))
	print("; By musictab.py")
	word("fmnotes", table)
	word("fmsteps", steps)
	word("fmpitch", [round(3072 * log2(p / 440)) for p in range(410, 460)])
	print("fmtemper:")
	for l in heard.split("\n"):
		row = []
		for n, h in enumerate(l.split()):
			ok = [t for t in range(-80, 80) if chip(256 * n + 2 * t) == int(h, 16)]
			row.append(0 if 0 in ok else ok[len(ok) // 2])
		print("	db " + ",".join(str(t & 255) for t in row))
	# (the numbers of the MSX's own PLAY)
	word("psgnotes", [3421, 3228, 3047, 2876, 2715, 2562, 2419, 2283, 2155, 2034, 1920, 1812])
