#!/usr/bin/env python3
# Copyright (c) 2026 Magnominus
# SPDX-License-Identifier: GPL-2.0-or-later
"""z80asm.py IN.asm OUT [NAME=VALUE...]: a small Z80 assembler, which bios/build.sh uses. It knows equ, org, db, dw, ds, if, else,
endif, include, rept, and phase and dephase for what's copied elsewhere before it runs, and capitals don't matter in names.
hole N leaves everything up to address N free, and each chunk (up to the next one or endchunk) goes where there's room in the
holes; part is a chunk below 2680h where PARTS isn't 0, and low one below 1780h (see lowcheck.py), and jumps between parts can be as far as they like; chunk 0 only below 4000h, chunk N only below N, and none from 8000h on (what stays free is filled with ret's); quiet N is a chunk N
at an address whose two bytes are instructions that change no more than A and the flags. Without a hole in the source they stay in order."""
import sys,re,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from z80dis import dis
QUIET={0,7,15,23,31,39,47,55,63,60,61,64,73,82,91,100,109,127,*(b for b in range(120,192) if b&7!=6)}
T={}   # text with N/NN/R/D holes -> bytes with holes
def add(pre,post):
    m=bytes(pre)+bytes(post)+bytes(65536-len(pre)-len(post))
    try: p,t=dis(m,0)
    except Exception: return
    if ' ed ' in t[18:19+4]: return
    t=t[18:]; b=list(m[:p]); holes={}
    if 'None' in t: return
    k=t
    if re.search(r'^(jr|djnz)',t):
        i=p-1; k=re.sub(r'[0-9a-f]{4}$','{n}',t); b[i]='R'
    else:
        if '+91' in k: k=k.replace('+91','{d}'); b[b.index(0x91)]='D'; w1,w2='92','9392'
        else: w1,w2='91','9291'
        if w2 in k and p>=2:
            k=k.replace(w2,'{n}'); b[p-2:p]=['L','H']
        elif re.search(r'(?<![0-9a-f])'+w1+r'(?![0-9a-f])',k) and b[-1]==int(w1,16): k=re.sub(r'(?<![0-9a-f])'+w1+r'(?![0-9a-f])','{n}',k); b[-1]='N'
    k='|'.join(x.replace(' ','') for x in k.split(None,1))   # (cp l isn't cpl)
    if k not in T or len(b)<len(T[k]): T[k]=b
for pre in ([],[0xdd],[0xfd]):
    for o in range(256):
        if o in (0xdd,0xfd,0xed,0xcb): continue
        add(pre+[o],[0x91,0x92,0x93])
for o in range(256):
    add([0xcb,o],[]); add([0xed,o],[0x91,0x92])
    for x in (0xdd,0xfd): add([x,0xcb,0x91,o],[])
if __name__=='__main__':
    for k in list(T):
        if k.startswith('rst'): v=int(k[4:],16); T['rst{n}#%d'%v]=T.pop(k)
    pats=[(re.compile(re.escape(k).replace(r'\{n\}','(?P<n>.+)').replace(r'\{d\}','(?P<d>[+-].+?)')+'$'),b,k) for k,b in T.items() if '#' not in k and '{' in k]
    pats.sort(key=lambda t:('{d}' not in t[2],t[2].count('(')==0,-len(t[2])))
    src=[]
    def load(f):
        text=open(f,encoding='latin1').read()
        if re.search(r'^\s+local\s*$',text,re.M):     # its short labels, two letters and a number, are its own
            own=set(re.findall(r'^([a-z]{2}\d+[a-z]?):',text,re.M)); tag='@'+os.path.basename(f).split('.')[0]
            text=re.sub(r'(?m)^\s+local\s*$','',text)
            text=re.sub(r'"[^"\n]*"|(?<![fF])\'[^\'\n]\'|;[^\n]*|\b[a-z]{2}\d+[a-z]?\b',lambda m:m[0]+tag if m[0] in own else m[0],text)
        for l in text.split('\n'):
            q=None; out=''
            for c in l.rstrip():
                if q: q=None if c==q else q
                elif c==';': break
                elif c in '"\'' and not (c=="'" and out[-2:].lower()=='af'): q=c
                out+=c
            m=re.match(r'\s+include\s+["\']?([\w./-]+)',out,re.I)
            if m: load(os.path.join(os.path.dirname(f),m[1]))
            else: src.append((f,out))
    load(sys.argv[1])
    sym={}
    for d in sys.argv[3:]: k,v=d.split('='); sym[k.lower()]=int(v,0)
    fixed=dict(sym)
    def ev(e,here,last):
        e=e.strip()
        s=[]
        def h(m):
            t=m[0]
            if t[0] in '"\'': return str(ord(t[1]))
            if t[0] in '#$&' and len(t)>1: return str(int(t[1:],16))
            if t=='$': return str(here)
            l=t.lower()
            if re.fullmatch(r'[0-9][0-9a-f]*h',l): return str(int(l[:-1],16))
            if l.startswith('0x'): return str(int(l,16))
            if re.fullmatch(r'[01]+b',l): return str(int(l[:-1],2))
            if l.isdigit(): return l
            if l in('and','or','xor','not','mod','shr','shl'): return {'and':'&','or':'|','xor':'^','not':'~','mod':'%','shr':'>>','shl':'<<'}[l]
            if l=='low': return '255&'
            if l=='high': return '(1/256)*'
            if l in sym: return '(%d)'%sym[l]
            if last: raise SystemExit('unknown '+t+' in '+e)
            return '(0x4000)'
        x=re.sub(r'"[^"]"|\'[^\']\'|[#$&][0-9A-Fa-f]+|\$|0x[0-9a-fA-F]+|[A-Za-z_.?@0-9][\w.?@]*',h,e)
        x=re.sub(r'(?<!<)(?<![=<>!])=(?!=)','==',x.replace('/','//')).replace('<>','!=')
        x=x.replace('(1//256)*','(1/256)*')
        return int(eval(x,{'__builtins__':{}}))
    def split(a):
        o=[];c='';q=None;d=0
        for ch in a:
            if q:
                q=None if ch==q else q
            elif ch in '"\'': q=ch
            elif ch=='(': d+=1
            elif ch==')': d-=1
            elif ch==',' and not d: o.append(c.strip()); c=''; continue
            c+=ch
        return o+[c.strip()]
    packing=any(l.split()[:1]==['hole'] for _,l in src); place={}; holes=[]; sizes=[]
    def pack():
        free=sorted(list(h) for h in holes if h[1]>h[0] and h[0]<0x8000); place.clear(); left=0
        for k in sorted(range(len(sizes)),key=lambda k:(not sizes[k][3],sizes[k][1],-sizes[k][0])):
            z,low,what,quiet=sizes[k]
            if quiet=='quiet':
                at=min(((min(a-h[0],h[1]-z-a),a,h) for h in free for a in range(h[0],min(h[1],low)-z+1) if a&255 in QUIET and a>>8 in QUIET),default=None)
                if not at: left+=z; print('no quiet room for',what,file=sys.stderr); place[k]=0x4000; continue
                _,a,h=at; place[k]=a; free.append([a+z,h[1]]); h[1]=a; free.sort(); continue
            fit=[h for h in free if h[1]-h[0]>=z and h[0]+z<=low and (quiet!='page1' or h[0]>=0x4000)]
            if not fit: left+=z; print('no room for',what,z,file=sys.stderr); place[k]=0x4000; continue
            h=min(fit,key=lambda h:h[1]-h[0]); place[k]=h[0]; h[0]+=z
        if left: raise SystemExit('too long by %d bytes'%left)
        return free
    far=[]
    longer=set(); more=set(); n=-1   # (the jr's of a source in parts that have to be jp's)
    while n<3:
        n+=1
        if n and packing: free=pack()
        holes=[]; sizes=[]; main=None
        last=n==3; pc=0; away=0; out={}; cond=[]; seen=set(); rep=None; i=0; lines=src
        def emit(b):
            global pc
            for v in b: out[(pc+away)&0xffff]=v&255; pc+=1
        def one(f,l):
            global pc,away,main,start
            m=re.match(r'^([A-Za-z_.?@][\w.?@]*)(:|\s|$)(.*)$',l)
            lab=None; rest=l.strip()
            if m: lab,rest=m[1].lower(),m[3].strip()
            else:
                m=re.match(r'^\s+([A-Za-z_.?@][\w.?@]*):\s*(.*)$',l)
                if m: lab,rest=m[1].lower(),m[2].strip()
            op=(rest.split(None,1)+[''])[0].lower(); arg=rest[len(op):].strip()
            if op=='if': cond.append(bool(ev(arg,pc,last))); return
            if op=='else': cond[-1]=not cond[-1]; return
            if op=='endif': cond.pop(); return
            if not all(cond): return
            if op=='hole':
                if main is not None: sizes[-1][0]=pc-start; pc=main; main=None
                to=ev(arg,pc,last)
                if last and to<pc: raise SystemExit('%s: %04x is %d too far for %s'%(f,pc,pc-to,l))
                holes.append((pc,to)); pc=to; return
            if op in('part','low'):
                if not sym.get('parts'): return
                op,arg='chunk','2680h' if op=='part' else '1780h'
            if op in('chunk','quiet','page1','endchunk'):
                if not packing: return
                if main is None: main=pc
                else: sizes[-1][0]=pc-start
                if op=='endchunk': pc=main; main=None; return
                start=pc=place.get(len(sizes),0x4000); sizes.append([0,ev(arg,pc,last) or 0x4000 if arg else 0x8000,f'{f}: chunk {len(sizes)}',op!='chunk' and op]); return
            if op=='equ':
                if lab in seen: raise ValueError(f'{f}: {lab} is there twice')
                seen.add(lab)
                if lab not in fixed: sym[lab]=ev(arg,pc,last)
                return
            if lab:
                if lab in seen: raise ValueError(f'{f}: {lab} is there twice')
                seen.add(lab); sym[lab]=pc
            if not op: return
            if op=='phase': to=ev(arg,pc,last); away+=pc-to; pc=to; return
            if op=='dephase': pc+=away; away=0; return
            if op=='org':
                to=ev(arg,pc,last)
                if to<pc and not os.environ.get('PATCHES'): raise ValueError('org %04x is behind %04x'%(to,pc))
                pc=to; return
            if op in('db','defb','defm'):
                for a in split(arg):
                    if len(a)>3 and a[0] in '"\'' and a[-1]==a[0] and a[0] not in a[1:-1]: emit(a[1:-1].encode('latin1'))
                    elif a in('""',"''"): pass
                    else: emit([ev(a,pc,last)])
                return
            if op in('dw','defw'):
                for a in split(arg): v=ev(a,pc,last); emit([v,v>>8])
                return
            if op in('ds','defs'):
                a=split(arg); v=ev(a[1],pc,last) if len(a)>1 else 0; c=ev(a[0],pc,last)
                if last and c<0: raise SystemExit('%s: too long by %d: %s'%(f,-c,l))
                emit([v]*max(c,0)); return
            if op in('end','output'): return
            q=[]; t=''
            def keep(m): q.append(m[0]); return '\0%d\0'%(len(q)-1)
            t=re.sub(r'"[^"]"|(?<![fF])\'[^\']\'',keep,rest)
            t=re.sub(r'\b(and|or|xor|cp|sub)\s+a\s*,\s*',r'\1 ',t,flags=re.I) if op in('and','or','xor','cp','sub') else t
            head=re.sub(r'\s+','',op)
            body=re.sub(r'\s*([,()+*-])\s*',r'\1',t[len(op):].strip())
            lo=head+('|' if body else '')+body.lower()
            if op in('add','adc','sbc') and ',' not in body: lo=head+'|a,'+body.lower()
            if op=='rst': emit([0xc7|ev(body,pc,last)]); return
            lo=lo.replace(' ','') if lo.replace(' ','') in T else lo
            if lo in T: emit(T[lo]); return
            for rx,b,k in pats:
                m=rx.match(lo)
                if not m: continue
                g=m.groupdict(); e=g.get('n')
                if i in longer and b[-1]=='R' and lo.startswith('jr'): b=[{0x18:0xC3,0x20:0xC2,0x28:0xCA,0x30:0xD2,0x38:0xDA}[b[0]],'L','H']
                if e is not None:
                    if not k.count('('):
                        if re.fullmatch(r'\((?:[^()]|\([^()]*\))*\)',e): continue
                    if re.fullmatch(r'\(?(a|b|c|d|e|h|l|i|r|af|bc|de|hl|sp|ix|iy|ixh|ixl|iyh|iyl)\)?',e): continue
                    if re.match(r'\((ix|iy)',e): continue
                    e=re.sub('\0(\\d+)\0',lambda x:q[int(x[1])],e)
                    # (names were made lower case, and are looked up so)
                    v=ev(e,pc,last)
                o=[]
                for x in b:
                    if x=='N': o.append(v)
                    elif x=='L': o.append(v)
                    elif x=='H': o.append(v>>8)
                    elif x=='D': o.append(ev('0'+g['d'],pc,last))
                    elif x=='R':
                        r=v-(pc+len(b))
                        if last and not -128<=r<=127:
                            if sym.get('parts') and lo.startswith('jr'): more.add(i)
                            else: far.append(f'{f}: too far: {l}')
                            r=0
                        o.append(r)
                    else: o.append(x)
                emit(o); return
            raise SystemExit(f'{f}: ? {l}')
        while i<len(lines):
            f,l=lines[i]; i+=1
            w=l.split()
            if w and w[-2:-1] and w[-2].lower()=='rept':
                if len(w)>2: one(f,w[0].rstrip(':')+':')
                c=ev(w[-1],pc,last); j=i
                while lines[j][1].strip().lower()!='endm': j+=1
                for _ in range(c):
                    for x in lines[i:j]: one(*x)
                i=j+1
            else: one(f,l)
        if last and more: longer|=more; more.clear(); far.clear(); n=-1
    if far: raise SystemExit('\n'.join(far))
    lo,hi=min(out),max([*out]+[h[1]-1 for h in holes])
    if packing: print('free: '+' '.join('%04x+%d'%(a,b-a) for a,b in free if b>a)+', %d in all'%sum(b-a for a,b in free))
    open(sys.argv[2],'wb').write(bytes(out.get(a,0xC9 if packing else 0) for a in range(lo,hi+1)))
    print(os.path.basename(sys.argv[1]),'%04x-%04x'%(lo,hi))
    if os.environ.get('PATCHES'): open(os.environ['PATCHES'],'wb').write(b''.join(a.to_bytes(2,'little')+bytes([out[a]]) for a in sorted(out)))
    if os.environ.get('SYMBOLS'): open(os.environ['SYMBOLS'],'w').write(''.join('%s equ %04Xh\n'%(k,v&0xffff) for k,v in sorted(sym.items(),key=lambda t:t[1])))
