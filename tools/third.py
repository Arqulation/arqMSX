#!/usr/bin/env python3
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
"""third.py ROM SYMBOLS [NAME...]: fails when something in BASIC's third part comes to a stub for the third part again, for it has
one stack and one place to go back to; or to a hook, as what a program has there may be in the RAM that's away. The NAMEs look for themselves whether they're there already. It doesn't see what's called by an address in a register."""
import sys,re,os,bisect
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from z80dis import dis
m=open(sys.argv[1],'rb').read(); m=m+bytes(65536-len(m)); S={}; A={}
for l in open(sys.argv[2]):
    n,_,v=l.split()[:3]; v=int(v.rstrip('h'),16); A[n]=v
    if v<0xC000: S.setdefault(v,n)
K=sorted(S)
def name(a):
    i=bisect.bisect_right(K,a)-1; return '%s+%d'%(S[K[i]],a-K[i])
stop={A[n] for n in['error','errgo']+sys.argv[3:] if n in A}	# these leave it
call=bytes((0xCD,A['xrom']&255,A['xrom']>>8)); todo=[]; seen={}
at=m.find(call)
while at>=0:
    to=m[at+3]|m[at+4]<<8
    if to>=0x8000 and to not in seen: seen[to]=None; todo.append(to)
    at=m.find(call,at+1)
bad=[]
while todo:
    p=start=todo.pop()
    while p<0xC000 and p not in stop:
        if m[p:p+3]==call: bad.append(start); break
        if m[p] in(0xCD,0xC3) and 0xFD9A<=(m[p+1]|m[p+2]<<8)<0xFFCF: bad.append(start); break
        r=dis(m,p); t,n=r if isinstance(r[1],int) else (r[1],r[0]); n=n if n>p else p+n
        t=re.sub(r'^[0-9a-f]{4} (?:[0-9a-f]{2} )+ *','',t).strip(); c=m[p]
        to=m[p+1]|m[p+2]<<8 if c in(0xCD,0xC3) or c&0xC7 in(0xC4,0xC2) else n+(m[n-1]^128)-128 if c in(0x10,0x18,0x20,0x28,0x30,0x38) else c&0x38 if c&0xC7==0xC7 else None
        if to is not None and to not in seen: seen[to]=start; todo.append(to)
        if c in(0xC3,0x18,0xC9,0xE9) or c in(0xDD,0xFD) and m[p+1]==0xE9: break
        p=n
for b in bad:
    way=[]
    while b is not None: way.append(name(b)); b=seen[b]
    print('the third part again, or a hook:',' < '.join(way))
sys.exit(bool(bad))
