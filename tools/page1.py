#!/usr/bin/env python3
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
"""page1.py ROM SYMBOLS [NAME...]: fails when something that the main ROM's entries call is in 4000h-7FFFh, where a cartridge can
have its own ROM, but for the NAMEs, which only BASIC gets to, and what they call. It doesn't see what's called by an address in a register."""
import sys,re,os,bisect
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from z80dis import dis
m=open(sys.argv[1],'rb').read(); m=m+bytes(65536-len(m)); S={}
for l in open(sys.argv[2]):
    n,_,v=l.split()[:3]; v=int(v.rstrip('h'),16)
    if v<0xC000: S.setdefault(v,n)
K=sorted(S)
def name(a):
    i=bisect.bisect_right(K,a)-1; return '%s+%d'%(S[K[i]],a-K[i]) if i>=0 else '%04X'%a
def ins(p):
    r=dis(m,p); t,n=r if isinstance(r[1],int) else (r[1],r[0])
    return t,n
def size(p):
    t,n=ins(p); return t,(n if n>p else p+n)
start=[a for a in range(0,0x1BF,3)]+[0x38]
seen={}; todo=[]
for a in start:
    if a in (0x159,0) or m[a]!=0xC3 and a not in(0x38,): continue
    todo.append((a,None)); seen[a]=None
bad={}
while todo:
    p,_=todo.pop()
    while True:
        t,n=size(p); t=re.sub(r'^[0-9a-f]{4} (?:[0-9a-f]{2} )+ *','',t).strip()
        g=re.search(r'^(call|jp|jr|djnz)\s+(?:(\w+),)?([0-9a-f]{4})$',t); r=re.match(r'rst\s+([0-9a-f]{2})',t); go=None
        if g: go=int(g[3],16)
        if r: go=int(r[1],16)
        if go is not None:
            if 0x4000<=go<0x8000: bad.setdefault(go,p)
            elif S.get(go) in sys.argv[3:]: pass
            elif go<0x4000 and go not in seen: seen[go]=p; todo.append((go,p))
        if t.startswith('ret') and t=='ret' or t in('reti','retn') or t.startswith('jp (') or (g and g[1] in('jp','jr') and not g[2]) : break
        if n>0x3FFF: break
        if n in seen: break
        seen[n]=p; p=n
wrong=0
for b,p in sorted(bad.items()):
    if name(b).split('+')[0] in sys.argv[3:]: continue
    wrong=1
    path=[]; q=p
    while q is not None and len(path)<400: path.append(q); q=seen[q]
    P=[]; 
    for q in path[::-1]:
        x=name(q).split('+')[0]
        if not P or P[-1]!=x: P.append(x)
    print('%04X %-10s from %-12s: entry %04X %s'%(b,name(b),name(p),path[-1],' '.join(P)[-110:]))
sys.exit(wrong)
