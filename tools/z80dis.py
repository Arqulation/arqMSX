#!/usr/bin/env python3
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
"""A Z80 disassembler, whose table z80asm.py turns round."""
R='b c d e h l (hl) a'.split();RP='bc de hl sp'.split();RP2='bc de hl af'.split();CC='nz z nc c po pe p m'.split();AL=['add a,','adc a,','sub ','sbc a,','and ','xor ','or ','cp ']
def dis(m,p):
    s=p; f=lambda:0
    def b():
        nonlocal p; v=m[p&0xffff]; p+=1; return v
    def w(): a=b(); return a|b()<<8
    def rel(): d=b(); d-=256*(d>127); return '%04x'%(p+d&0xffff)
    o=b(); ix=None
    while o in(0xdd,0xfd): ix='ix' if o==0xdd else 'iy'; o=b()
    disp=''
    x,y,z=o>>6,o>>3&7,o&7
    def idx(t):
        return t
    r=list(R); rp=list(RP); rp2=list(RP2); hl='hl'
    if ix:
        hl=ix; rp[2]=rp2[2]=ix
        if o==0xcb or 6 in((y,z) if x==1 else (z,) if x==2 else (y,) if x==0 and z in(4,5,6) else ()):
            d=b(); r[6]=f'({ix}+{d:02x})'
        else: r[4],r[5]=ix+'h',ix+'l'
    if o==0xcb:
        o=b();x,y,z=o>>6,o>>3&7,o&7
        t=[['rlc','rrc','rl','rr','sla','sra','sll','srl'][y]+' '+r[z]][0] if x==0 else ['','bit','res','set'][x]+f' {y},{r[z]}'
    elif o==0xed:
        o=b();x,y,z=o>>6,o>>3&7,o&7;q=y&1;P=RP[y>>1]
        if x==1: t=[f'in {R[y]},(c)',f'out (c),{R[y]}',('adc' if q else 'sbc')+' hl,'+P,None,'neg','reti' if y==1 else 'retn',f'im {[0,0,1,2][y&3]}',['ld i,a','ld r,a','ld a,i','ld a,r','rrd','rld','nop','nop'][y]][z]; 
        else: t={0xa0:'ldi',0xb0:'ldir',0xa8:'ldd',0xb8:'lddr',0xa1:'cpi',0xb1:'cpir',0xa3:'outi',0xb3:'otir',0xa2:'ini',0xb2:'inir',0xab:'outd',0xbb:'otdr'}.get(o,'ed %02x'%o)
        if t is None: n=w(); t=f'ld {P},({n:04x})' if q else f'ld ({n:04x}),{P}'
    elif x==1: t='halt' if o==0x76 else f'ld {r[y] if z!=6 or not ix else R[y]},{r[z] if y!=6 or not ix else R[z]}'
    elif x==2: t=AL[y]+r[z]
    elif x==0:
        q=y&1;P=y>>1
        if z==0: t=['nop',"ex af,af'"][y] if y<2 else ('djnz ' if y==2 else 'jr ' if y==3 else 'jr '+CC[y-4]+',')+rel()
        elif z==1: t=f'add {hl},{rp[P]}' if q else f'ld {rp[P]},{w():04x}'
        elif z==2: t=['ld (bc),a','ld a,(bc)','ld (de),a','ld a,(de)'][y] if y<4 else [f'ld (%04x),{hl}',f'ld {hl},(%04x)','ld (%04x),a','ld a,(%04x)'][y-4]%w()
        elif z==3: t=('dec ' if q else 'inc ')+rp[P]
        elif z==4: t='inc '+r[y]
        elif z==5: t='dec '+r[y]
        elif z==6: t=f'ld {r[y]},{b():02x}'
        else: t=['rlca','rrca','rla','rra','daa','cpl','scf','ccf'][y]
    else:
        q=y&1;P=y>>1
        if z==0: t='ret '+CC[y]
        elif z==1: t=['ret','exx',f'jp ({hl})',f'ld sp,{hl}'][P] if q else 'pop '+rp2[P]
        elif z==2: t=f'jp {CC[y]},{w():04x}'
        elif z==3: t=[lambda:f'jp {w():04x}',f,lambda:f'out ({b():02x}),a',lambda:f'in a,({b():02x})',lambda:f'ex (sp),{hl}',lambda:'ex de,hl',lambda:'di',lambda:'ei'][y]()
        elif z==4: t=f'call {CC[y]},{w():04x}'
        elif z==5: t=f'call {w():04x}' if q and P==0 else 'push '+rp2[P]
        elif z==6: t=AL[y]+'%02x'%b()
        else: t='rst %02x'%(y*8)
    return p,f'{s:04x} {" ".join("%02x"%m[k&0xffff] for k in range(s,p)):12s} {t}'
if __name__=='__main__':
    import sys,gzip
    op=gzip.open if sys.argv[1].endswith('gz') else open
    m=op(sys.argv[1],'rb').read()
    for a in sys.argv[2:]:
        p,n=a.split(',');p=int(p,16)
        for _ in range(int(n)):
            p,t=dis(m,p);print(t)
        print()
