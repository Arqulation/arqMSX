#!/usr/bin/env python3
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
# Works out what BASIC's functions add up (bfuncs.asm): polynomials through each function's values at the best places for
# that, so they're off by less than the 14th digit all along the way
from decimal import Decimal as D, getcontext
getcontext().prec = 50


def pi():
    a, b, t, p = D(1), 1 / D(2).sqrt(), D(".25"), D(1)
    for _ in range(7):
        n = (a + b) / 2
        b = (a * b).sqrt()
        t -= p * (a - n) ** 2
        a, p = n, p * 2
    return (a + b) ** 2 / (4 * t)


PI, L10 = pi(), D(10).ln()


def sin(x):
    t = s = x
    k = 1
    while abs(t) > D("1e-45"):
        t = -t * x * x / ((k + 1) * (k + 2))
        s += t
        k += 2
    return s


def cos(x):
    return sin(x + PI / 2)


def atan(x):
    n = 0
    while abs(x) > D(".05"):
        x = x / (1 + (1 + x * x).sqrt())
        n += 1
    t = s = x
    k = 1
    while abs(t) > D("1e-45"):
        t = -t * x * x
        k += 2
        s += t / k
    return s * 2 ** n


def fit(f, high, n):
    m = []
    for i in range(n):
        u = high / 2 + high / 2 * cos(PI * (2 * i + 1) / (2 * n))
        m.append([u ** k for k in range(n)] + [f(u)])
    for i in range(n):
        p = max(range(i, n), key=lambda r: abs(m[r][i]))
        m[i], m[p] = m[p], m[i]
        for r in range(n):
            if r != i:
                q = m[r][i] / m[i][i]
                m[r] = [a - q * b for a, b in zip(m[r], m[i])]
    return [m[i][n] / m[i][i] for i in range(n)]


def odd(f):
    return lambda u: f(u.sqrt()) / u.sqrt()


def bcd(x):
    sign, x, e = 128 if x < 0 else 0, abs(x), 0
    while x >= 1:
        x, e = x / 10, e + 1
    while x < D(".1"):
        x, e = x * 10, e - 1
    m = str(int((x * 10 ** 14).to_integral_value()))
    if len(m) == 15:
        m, e = m[:14], e + 1
    return "\tdb " + ",".join([str(sign | 64 + e)] + [m[i:i + 2] + "h" for i in range(0, 14, 2)])


def table(name, c, what):
    print(f"; {what}\n{name}: db {len(c)}")
    print("\n".join(bcd(x) for x in reversed(c)))


T = sin(PI / 12) / cos(PI / 12)
M = (D(10).sqrt() - 1) / (D(10).sqrt() + 1)
print("; Made by bcoef.py")
table("sincoef", fit(odd(lambda x: sin(2 * PI * x)), D(1) / 16, 9), "The sine of up to a quarter of a turn, by its part's odd powers")
table("atncoef", fit(odd(atan), T * T, 8), "An angle by its tangent, up to that of a twelfth of pi")
table("logcoef", fit(odd(lambda z: ((1 + z) / (1 - z)).ln()), M * M, 13), "The logarithm of (1+z)/(1-z), for z up to .52")
table("expcoef", [D(1)] + [k for k in fit(lambda u: ((u * L10).exp() - 1) / u, D(".5"), 13)], "10 to the power of up to .5")
for name, x in {"turninv": 1 / (2 * PI), "halfpi": PI / 2, "pi6": PI / 6, "root3": D(3).sqrt(), "tan12": T, "ln10": L10, "log10e": 1 / L10,
        "quarter": D(".25"), "mquarter": D("-.25"), "half5": D(".5"), "c75": D(".75"), "c28": D(".28"), "c316": D(".316")}.items():
    print(name + ":" + bcd(x))
