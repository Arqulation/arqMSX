#!/usr/bin/env python3
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
"""font.py [japanese or arabic] > font.asm: the BIOS's characters, in the order of the international MSX's or another's. They're drawn here: eight rows each, a
digit a row, whose five bits (0 to 9, then A to V) are its points from the left. Accents, lines and blocks are put together."""
import sys

ascii = """00000000 44444040 AAA00000 AAVAVAA0 4FKE5U40 OP248J30 8KK8LID0 44800000 24888420 84222480 04LEL400 044V4400 00000448
000V0000 00000CC0 01248G00 EHJLPHE0 4C4444E0 EH1248V0 V2421HE0 26AIV220 VGU11HE0 68GUHHE0 V1248880 EHHEHHE0 EHHF12C0 0CC0CC00
0CC0C480 248G8420 00V0V000 84212480 EH124040 EH1DLLE0 4AHHVHH0 UHHUHHU0 EHGGGHE0 SIHHHIS0 VGGUGGV0 VGGUGGG0 EHGNHHF0 HHHVHHH0
E44444E0 72222IC0 HIKOKIH0 GGGGGGV0 HRLLHHH0 HHPLJHH0 EHHHHHE0 UHHUGGG0 EHHHLID0 UHHUKIH0 FGGE11U0 V4444440 HHHHHHE0 HHHHHA40
HHHLLLA0 HHA4AHH0 HHHA4440 V1248GV0 E88888E0 0G842100 E22222E0 4AH00000 0000000V 84200000 00E1FHF0 GGMPHHU0 00EGGHE0 11DJHHF0
00EHVGE0 698S8880 00FHHF1E GGMPHHH0 40C444E0 206222IC GGIKOKI0 C44444E0 00QLLHH0 00MPHHH0 00EHHHE0 00UHHUGG 00FHHF11 00MPGGG0
00FGE1U0 88S88960 00HHHJD0 00HHHA40 00HHLLA0 00HA4AH0 00HHHF1E 00V248V0 24484420 44444440 84424480 008L2000 00000000""".split()
symbols = """00000000 EHRHLHE0 EVLVHVE0 0AVVVE40 04EVE400 4E4LVL4E 4EVVL4E0 00EEE000 ~00EEE000 0EHHHE00 ~0EHHHE00 735CIIC0 EHHE4E40
46544CC0 FF999BRO 4LEREL40""".split()
# A letter and its accent (' ` ^ " o ~ and , for a cedilla), or a drawing. The y with two dots ends a row higher than a y: what's at
# 2086h is 0 then, as on a Japanese MSX, which a cartridge needs
upper = """C, u" e' a^ a" a` ao c, e^ e" e` i" i^ i` A" Ao E' 00Q5FKF0 FKKUKKN0 o^ o" o` u^ u` A0HHF1E0 O" U" 4FKKKF40 698S88V0 HAV4V440 OKKOJII0
254E44K8 a' i' o' u' n~ N~ E1FHF0V0 EHHE0V00 4048GHE0 000VGG00 000V1100 GI48M127 GI48L372 OAI4B372 40444440 0059I950 00KI9IK0 A~ a~ I~ i~
O~ o~ U~ u~ LLLLL5M0 I0IIII26 008L2000 04AHA400 OP248LL0 FTTD5550 EGEHE1E0""".split()
greek = """00DIHID0 EHHUHHMG VGGGGGG0 00VAAAJ0 VG848GV0 00FIIIC0 00IIIITG 00V44420 4ELLLE40 EHHVHHE0 EHHHAAR0 684EHHE0 00ALLA00 01EJLPEG
0068E860 0EHHHHH0 0V0V0V00 44V440V0 842480V0 248420V0 25444444 444444K8 040V0400 8L208L20 CIIC0000 000CC000 00040000 744KKC40
SIII0000 O48S0000 00EEEE00 00000000""".split()
two = {"'": "24", "`": "84", "^": "4A", '"': "A0", "o": "CC", "~": "DM"}
one = {"'": "2", "`": "8", "^": "4", '"': "A", "o": "4", "~": "D"}


def drawing(text):
    rows = [int(c, 32) << 3 for c in text.lstrip("~")]
    return [r ^ 0xFC for r in rows] if text[0] == "~" else rows


def letter(name):
    if len(name) != 2:
        return drawing(name)
    base, accent = ascii[ord(name[0]) - 32], name[1]
    if accent == ",":
        return drawing(base[:7] + "4")
    if base[0] == "0" or name[0] == "i":
        return drawing(two[accent] + base[2:])
    return drawing(one[accent] + (base[:2] + base[3:7] if name[0] == "A" else base[0] + base[2:7]) + "0")


def points(test):
    return [sum(0x80 >> x for x in range(8) if test(x, y)) for y in range(8)]


def lines(ways):  # what of up, down, left and right goes from the middle
    return points(lambda x, y: x == 3 and ("u" in ways and y <= 3 or "d" in ways and y >= 3) or
                  y == 3 and ("l" in ways and x <= 3 or "r" in ways and x >= 3))


font = [drawing(s) for s in symbols]
font[1:3] = [0x7C, 0x82, 0xAA, 0x82, 0xAA, 0x92, 0x7C, 0], [0x7C, 0xFE, 0xD6, 0xFE, 0xD6, 0xEE, 0x7C, 0]  # (five points are too few for a face)
font += [points(lambda x, y: x in (3, 4) or y == 3)] + [lines(w) for w in "ulr dlr udl udr udlr ud lr rd ld ur ul".split()]
font += [points(lambda x, y: x in (y, 7 - y)), points(lambda x, y: x == 7 - y), points(lambda x, y: x == y)]
font += [points(lambda x, y: x == 3 or y in (3, 4))]
font += [drawing(s) for s in ascii] + [letter(s) for s in upper]
up, down, left, right = lambda x, y: y <= x and y <= 7 - x, lambda x, y: y >= x and y >= 7 - x, lambda x, y: x <= y and x <= 7 - y, lambda x, y: x >= y and x >= 7 - y
font += [points(t) for t in (
    lambda x, y: y > 5, lambda x, y: (x < 4) == (y < 4), lambda x, y: y > 1, lambda x, y: y < 2, lambda x, y: 2 <= y < 6, lambda x, y: y < 6,
    lambda x, y: x < 2, lambda x, y: (x < 4) != (y < 4), lambda x, y: x < 6, lambda x, y: x > 5, lambda x, y: x > 1,
    lambda x, y: (x + y) % 4 == 3, lambda x, y: (x - y) % 4 == 0, up, down, left, right, lambda x, y: up(x, y) or down(x, y),
    lambda x, y: left(x, y) or right(x, y), lambda x, y: x < 4 and y < 4, lambda x, y: x > 3 and y > 3, lambda x, y: x > 3 and y < 4,
    lambda x, y: x < 4 and y > 3, lambda x, y: (x // 2 + y // 2) % 2 == 1)]
font += [drawing(s) for s in ("44AAHV00", "44V4V440", "00ALLLA0")]
font += [points(t) for t in (lambda x, y: True, lambda x, y: y > 3, lambda x, y: x < 4, lambda x, y: x > 3, lambda x, y: y < 4)]
font += [drawing(s) for s in greek]

if "japanese" in sys.argv:
    # A Japanese MSX's: the days and numbers, card suits and the kana, from kana.txt. Rows there are two hexadecimal digits of
    # seven points, or one digit of five as above
    kana = {}
    for line in open("kana.txt", encoding="utf-8"):
        name, *rows = line.split()
        kana[name] = drawing(rows[0]) if len(rows) == 1 else [int(r, 16) << 1 for r in rows]
        kana[name] += [0] * (8 - len(kana[name]))
    kana[" "] = [0] * 8
    old, font = font, []
    font += [kana[" "]] + [kana[c] for c in "月火水木金土日年円時分秒百千万π"] + old[0x11:0x1D] + [kana[c] for c in "大中小"]
    font += old[0x20:0x5C] + [old[0x9D]] + old[0x5D:0x80]
    font += [old[c] for c in (6, 3, 5, 4, 9)] + [drawing("0EVVVE00")] + [kana[c] for c in "をぁぃぅぇぉゃゅょっ あいうえおかきくけこさしすせそ"]
    font += [kana[c] for c in " 。「」、・ヲァィゥェォャュョッーアイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワン゛゜"]
    font += [kana[c] for c in "たちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわん "] + [old[0xFF]]
if "arabic" in sys.argv:
    # An Arabic MSX's, from arabic.txt: a letter's shapes, which join on the seventh row, and up to 1Fh what goes under them
    for line in open("arabic.txt"):
        code, *rows = line.split()
        font[int(code, 16)] = font[int(rows[1], 16)] if rows[0] == "=" else [int(r, 16) for r in rows]
assert len(font) == 256 and all(len(g) == 8 for g in font), len(font)
print("; Made by font.py")
for g in font:
    print("\tdb " + ",".join(str(r & 255) for r in g))
