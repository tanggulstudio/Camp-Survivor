# compose.py — the six pieces of Camp Survivor, written as notes and played with the MS Basic soundfont (MIT licence).
# One tune runs through all of them: it opens the title in D, walks through the market by day in G, turns to E minor at
# night, to C minor for the bosses, and comes home in D when the hundredth round is held.
import numpy as np, struct, subprocess, sys, os, json
SR=44100; rng=np.random.default_rng(12)
N={'C':0,'D':2,'E':4,'F':5,'G':7,'A':9,'B':11}
def p(s):                                   # 'F#4' -> midi
    n=N[s[0]]; i=1
    while s[i] in '#b': n+=1 if s[i]=='#' else -1; i+=1
    return n+12*(int(s[i:])+1)
Q={'':(0,4,7),'m':(0,3,7),'7':(0,4,7,10),'m7':(0,3,7,10),'maj7':(0,4,7,11),'sus4':(0,5,7),'add9':(0,4,7,14),'m9':(0,3,7,14),'dim':(0,3,6),'5':(0,7,12)}
def ch(name):                               # 'D/F#' -> (root pc, tones, bass pc)
    b=None
    if '/' in name: name,b=name.split('/')
    r=name[0]; k=1
    if len(name)>1 and name[1] in '#b': r+=name[1]; k=2
    pc=p(r+'0')%12; return pc,Q[name[k:]],(p(b+'0')%12 if b else pc)
def near(pc,lo): return lo+((pc-lo)%12)
def voic(c,lo,n=4):                         # n chord tones upward from lo
    pc,t,_=ch(c); s=sorted({(pc+x)%12 for x in t}); out=[]; k=lo
    while len(out)<n:
        if k%12 in s: out.append(k)
        k+=1
    return out
class Song:
    def __init__(s,bpm,bars,beats=4,tail=3.0,loop=True): s.b=60/bpm; s.bars=bars; s.bt=beats; s.parts={}; s.loop=loop; s.tail=tail; s.len=bars*beats*s.b
    def part(s,n,prog,gain=1.,pan=0.,wet=.25,bank=0,lp=None,hp=None,hum=.008,env=None): s.parts[n]=dict(prog=prog,bank=bank,gain=gain,pan=pan,wet=wet,lp=lp,hp=hp,hum=hum,env=env,ev=[]); return n
    def n(s,part,beat,dur,key,vel=.7):
        P=s.parts[part]; j=rng.normal(0,P['hum']); v=float(np.clip(vel*(1+rng.normal(0,.05)),.05,1)); t=max(0,beat*s.b+j); P['ev'].append((t,t+max(.04,dur*s.b*.97),key,v))
    def mel(s,part,beat,txt,vel=.7,tr=0,leg=1.):      # 'F#5:1.5 E5:.5 r:1'
        for w in txt.split():
            if w=='|': continue
            k,d=w.split(':'); d=float(d)
            if k!='r': s.n(part,beat,d*leg,p(k)+tr,vel*(1.06 if abs(beat%4)<.01 else 1.))
            beat+=d
        return beat
    def render(s,out,lufs=-16.5,rt=2.0,crackle=0.):
        L=int(s.len*SR); T=int((s.len+s.tail+3)*SR); dry=np.zeros((T,2),np.float32); send=np.zeros((T,2),np.float32)
        for n,P in s.parts.items():
            if not P['ev']: continue
            ev=[]
            for a,b,k,v in P['ev']: ev.append((a,1,k,v)); ev.append((b,0,k,0.))
            ev.sort(key=lambda e:(e[0],e[1])); open('/tmp/ev.bin','wb').write(b''.join(struct.pack('<fiiiif',t,on,P['bank'],P['prog'],k,v) for t,on,k,v in ev))
            subprocess.run(['./r','msbasic.sf3','/tmp/ev.bin','/tmp/o.f32',str(s.len+s.tail+3)],check=True); a=np.fromfile('/tmp/o.f32',np.float32).reshape(-1,2)[:T]
            a=np.pad(a,((0,T-len(a)),(0,0)))
            if P['env'] is not None:
                xs,ys=zip(*P['env']); a=a*np.interp(np.arange(T)/SR/s.b,xs,ys)[:,None].astype(np.float32)
            if P['hp'] or P['lp']:
                F=np.fft.rfft(a,axis=0); f=np.fft.rfftfreq(T,1/SR)[:,None]; g=np.ones_like(f)
                if P['hp']: g*=1/np.sqrt(1+(P['hp']/np.maximum(f,1))**4)
                if P['lp']: g*=1/np.sqrt(1+(f/P['lp'])**4)
                a=np.fft.irfft(F*g,T,axis=0).astype(np.float32)
            th=(P['pan']+1)*np.pi/4; g=np.array([np.cos(th),np.sin(th)])*np.sqrt(2)*P['gain']; m=a.mean(1,keepdims=True); a=(a*.55+m*.45)*g
            dry+=a.astype(np.float32); send+=(a*P['wet']).astype(np.float32)
        # a wooden hall: noise that dies away, darker as it goes
        n=int(rt*1.6*SR); t=np.arange(n)/SR; ir=np.zeros((n,2),np.float32); r2=np.random.default_rng(3)
        for c in (0,1):
            w=r2.normal(0,1,n); F=np.fft.rfft(w); f=np.fft.rfftfreq(n,1/SR); hi=np.fft.irfft(F*(1/np.sqrt(1+(f/6500)**2))*(1/np.sqrt(1+(180/np.maximum(f,1))**4)),n); lo=np.fft.irfft(F*(1/np.sqrt(1+(f/2200)**4))*(1/np.sqrt(1+(180/np.maximum(f,1))**4)),n)
            ir[:,c]=hi*np.exp(-t*6.9/(rt*.55))*.8+lo*np.exp(-t*6.9/rt)
        ir[:int(.018*SR)]=0; ir/=np.sqrt((ir**2).sum(0))
        M=1<<int(np.ceil(np.log2(T+n))); wet=np.stack([np.fft.irfft(np.fft.rfft(send[:,c],M)*np.fft.rfft(ir[:,c],M),M)[:T] for c in (0,1)],1)
        x=dry+wet.astype(np.float32)
        if s.loop: y=x[:L].copy(); k=T-L; y[:min(k,L)]+=x[L:L+min(k,L)]; x=y        # the ringing end folds into the start: no seam
        else: x=x[:int((s.len+s.tail)*SR)]; f=int(1.5*SR); x[-f:]*=np.linspace(1,0,f)[:,None]**1.5
        if crackle:
            m=len(x); r3=np.random.default_rng(8); c=np.zeros(m,np.float32); base=r3.normal(0,1,m); F=np.fft.rfft(base); f=np.fft.rfftfreq(m,1/SR); rum=np.fft.irfft(F*np.exp(-((np.log(np.maximum(f,1)/260))**2)/1.2),m); rum/=np.abs(rum).max(); c+=rum*.10*(1+.4*np.interp(np.arange(m),np.linspace(0,m,60),np.r_[r3.random(59),0]))
            for i in range(int(m/SR*7)):
                a=int(r3.integers(0,m-2000)); l=int(r3.integers(60,900)); c[a:a+l]+=r3.normal(0,1,l)*np.exp(-np.arange(l)/(l*.22))*r3.uniform(.05,.5)**1.6
            pan=np.stack([c,np.roll(c,230)*.92],1); x=x+pan*crackle*np.sqrt((x**2).mean())
        # level, then a soft ceiling
        rms=lambda z: np.sqrt((z**2).mean()); blk=int(.4*SR); e=np.array([rms(x[i:i+blk]) for i in range(0,len(x)-blk,blk//2)]); e=e[e>e.max()*.1]; cur=20*np.log10(np.sqrt((e**2).mean()))
        x=x*10**((lufs+1.2-cur)/20); x=np.tanh(x*1.05)/1.05; pk=np.abs(x).max(); x=x*min(1.,.89/pk)
        (np.clip(x,-1,1)*32767).astype('<i2').tofile('/tmp/m.raw'); subprocess.run(['ffmpeg','-y','-loglevel','error','-f','s16le','-ar','44100','-ac','2','-i','/tmp/m.raw','-c:a','libvorbis','-q:a','4',out],check=True)
        x.astype(np.float32).tofile('/tmp/'+os.path.basename(out)+'.f32'); print(os.path.basename(out),'%.1fs'%(len(x)/SR),os.path.getsize(out)//1024,'KB peak %.2f'%np.abs(x).max(),flush=True)
def pick(s,part,bar,c,pat='pima',vel=.55,lo=52):              # guitar arpeggio, eight to the bar
    pc,t,b=ch(c); bass=near(b,40); v=voic(c,lo,4); f5=near((pc+7)%12,bass+1)
    seq={'pima':[bass,v[0],v[1],v[2],v[3],v[2],v[1],v[2]],'travis':[bass,v[2],v[0],v[3],f5,v[2],v[1],v[3]],'slow':[bass,v[0],v[1],v[2],v[3],None,v[2],None]}[pat]
    for i,k in enumerate(seq):
        if k is not None: s.n(part,bar*4+i*.5,(3.2 if i==0 else 1.6),k,vel*(1.15 if i==0 else 1. if i%2==0 else .82))
def strum(s,part,bar,c,vel=.5,pat='D-DU-UDU',lo=50):
    v=[near(ch(c)[2],40)]+voic(c,lo,5)
    for i,x in enumerate(pat):
        if x=='-': continue
        ks=v if x=='D' else v[2:][::-1]; a=vel*(1.15 if i in (0,4) else .8 if x=='U' else .95)
        for q,k in enumerate(ks): s.n(part,bar*4+i*.5+q*.022*(1 if x=='D' else .8),.42,k,a*(1-.05*q))
def pad(s,part,bar,bars,c,vel=.45,lo=55,n=3):
    for k in voic(c,lo,n): s.n(part,bar*4,bars*4,k,vel)

def title():
    s=Song(74,32); g=s.part('gtr',24,1.05,-.12,.28); fl=s.part('flute',73,.62,.18,.45,hp=250); st=s.part('str',49,.34,0,.5,hp=140,lp=5200); ce=s.part('cello',42,.55,-.3,.42); vn=s.part('vln',48,.30,.3,.5,hp=300,lp=6500); hp=s.part('harp',46,.42,.35,.5); bs=s.part('bass',32,.50,0,.12); ob=s.part('ooh',53,.20,0,.6,hp=250)
    A=['D','A/C#','Bm7','G','D/F#','G','Em7','Asus4']; A2=['D','A/C#','Bm','F#m','G','D/F#','Em7','A']; B=['Bm','G','D','A','Bm','G','Em','A']; A3=['D','A/C#','Bm7','G','Em7','A','Dadd9','A']
    for i,c in enumerate(A+A2+B+A3):
        pick(s,g,i,c,'slow' if i in (7,31) else 'pima' if i<16 or i>=24 else 'travis',.54 if i<8 else .5)
        pad(s,st,i,1,c,.30 if i<8 else .42,57,3)
        if i>=8: s.n(bs,i*4,3.6,near(ch(c)[2],33),.5)
        if i>=24: pad(s,ob,i,1,c,.4,60,3)
        if i%8 in (3,7): 
            for q,k in enumerate(voic(c,62,6)): s.n(hp,i*4+2+q*.25,1.5,k,.42+.03*q)
    s.mel(fl,7*4+3,'A4:1',.55)
    s.mel(fl,32,'F#5:1.5 E5:.5 D5:1 A4:1 | E5:1.5 D5:.5 C#5:1 A4:1 | D5:1.5 E5:.5 F#5:1 B5:1 | A5:2 F#5:1 E5:1 | D5:1 B4:.5 D5:.5 G5:1.5 F#5:.5 | F#5:1 D5:1 A4:2 | B4:1 E5:1 G5:1 F#5:.5 E5:.5 | E5:3 r:1',.62)
    s.mel(ce,64,'B4:1 D5:1 F#5:2 | G5:1 F#5:.5 E5:.5 D5:2 | F#5:1 E5:1 D5:2 | E5:1 F#5:.5 E5:.5 C#5:2 | D5:1 F#5:1 B5:2 | A5:1 G5:.5 F#5:.5 D5:2 | E5:1 G5:1 B5:1 A5:1 | A5:1.5 G5:.5 E5:1 C#5:1',.62,-12)
    s.mel(vn,80,'F#5:2 D5:2 | B4:2 D5:2 | G5:2 E5:2 | C#6:2 A5:2',.4)
    s.mel(fl,96,'F#5:1.5 E5:.5 D5:1 A4:1 | E5:1.5 D5:.5 C#5:1 A4:1 | D5:1.5 E5:.5 F#5:1 B5:1 | B5:2 A5:1 D5:1 | G5:1 F#5:.5 E5:.5 B4:2 | C#5:1 E5:1 A5:1 G5:1 | F#5:3 E5:.5 D5:.5 | E5:3 r:1',.66)
    s.mel(vn,96,'A5:3 F#5:1 | A5:2 E5:2 | F#5:2 D5:2 | G5:2 B5:2 | B5:2 G5:2 | A5:2 E5:2 | A5:4 | A5:3 r:1',.42)
    s.render('title.ogg',-18.5,2.6,crackle=.20)
def day():
    s=Song(102,48); g=s.part('gtr',25,.60,-.28,.18,hp=90); g2=s.part('gtr2',24,.55,.30,.2); oc=s.part('oca',79,.55,.05,.35); fl=s.part('flute',72,.26,.25,.4); pz=s.part('pizz',45,.62,.1,.3); bs=s.part('bass',32,.75,0,.1); gl=s.part('glock',9,.16,.4,.45); vl=s.part('fid',110,.30,-.15,.35,hp=250); dr=s.part('perc',0,.62,0,.2,bank=128); cl=s.part('cla',71,.34,-.25,.35)
    A=['G','C','G','D','Em','C','G/B','D']; A2=['G','C','G','D','Em','C','D','G']; B=['C','D','G','Em','C','D','Em','D']; C_=['Em','C','G','D','C','G/B','Am7','D']
    form=A+A2+B+A2+C_+B
    for i,c in enumerate(form):
        sec=i//8
        if sec!=4: strum(s,g,i,c,.40 if sec<2 else .44)
        if sec in (1,3,5): pick(s,g2,i,c,'travis',.40,55)
        if sec==4: pick(s,g2,i,c,'pima',.52,55)
        pc,t,b=ch(c); r=near(b,36); fifth=near((pc+7)%12,r+1)
        for q,k in ((0,r),(2,fifth if fifth-r<8 else r)): s.n(bs,i*4+q,1.2,k,.62)
        if i%2==1 and sec!=4: s.n(bs,i*4+3.5,.45,r+2 if (r+2)%12 in (0,2,4,6,7,9,11) else r,.5)
        v=voic(c,60,3)
        if sec in (0,2,4):
            for q in (1,3): 
                for k in v: s.n(pz,i*4+q,.4,k,.46)
        # hand percussion: shaker, frame drum, tambourine
        if sec!=4 or i%8>=4:
            for q in range(8): s.n(dr,i*4+q*.5,.2,82,.34 if q%2 else .22)
            for q,k,v_ in ((0,64,.62),(1.5,63,.40),(2,64,.48),(3,63,.50),(3.5,62,.34)): s.n(dr,i*4+q,.3,k,v_)
            for q in (1,3): s.n(dr,i*4+q,.3,54,.30)
    m1='D5:.5 G5:.5 B5:.5 A5:.5 G5:1 D5:1 | E5:.5 G5:.5 C6:.5 B5:.5 A5:1 G5:1 | B5:.75 A5:.25 G5:.5 A5:.5 B5:1 D6:1 | A5:2 r:.5 F#5:.5 G5:.5 A5:.5 | B5:.5 G5:.5 E5:.5 G5:.5 B5:1 A5:.5 G5:.5 | E5:.5 G5:.5 C6:1 B5:.5 A5:.5 G5:1 | '
    e1='B5:.5 D6:.5 B5:.5 G5:.5 A5:1 B5:1 | A5:1 F#5:1 D5:2'; e2='F#5:.5 A5:.5 D6:.5 C6:.5 B5:.5 A5:.5 F#5:1 | G5:3 r:1'
    mb='E5:1 G5:.5 C6:.5 B5:1 G5:1 | F#5:1 A5:.5 D6:.5 C6:1 A5:1 | B5:1.5 C6:.5 D6:1 B5:1 | G5:1 B5:1 E5:2 | C6:1 B5:.5 A5:.5 G5:1 E5:1 | A5:1 B5:.5 A5:.5 F#5:1 D5:1 | E5:.5 F#5:.5 G5:.5 A5:.5 B5:2 | A5:3 r:1'
    s.mel(oc,0,m1+e1,.62); s.mel(oc,32,m1+e2,.66); s.mel(vl,64,mb,.55,-12); s.mel(cl,64,mb,.4,-12); s.mel(oc,96,m1+e2,.68); s.mel(fl,96,m1+e2,.45)
    s.mel(cl,128,'E5:1.5 F#5:.5 G5:2 | E5:1.5 D5:.5 C5:2 | D5:1.5 E5:.5 G5:2 | F#5:2 D5:2 | E5:1.5 G5:.5 C6:2 | B5:1.5 A5:.5 G5:2 | A5:1 G5:1 E5:1 C5:1 | D5:3 r:1',.55,-12)
    for i,c in enumerate(C_):
        for q,k in enumerate(voic(c,79,4)): s.n(gl,(32+i)*4+q*.5+(0 if i%2 else 2),1.,k,.5)
    s.mel(oc,160,mb,.64); s.mel(vl,160,mb,.45,-12)
    s.render('day.ogg',-18.5,1.5)
def drums_drive(s,dr,tk,tm,i,lvl=1.,fill=False):
    for q,v in ((0,.95),(1.5,.55),(2.5,.62),(3,.5)): s.n(tk,i*4+q,.8,43 if q in (0,2.5) else 48,v*lvl)
    for q in range(16):
        a=(.46 if q%4==0 else .24 if q%2==0 else .15)*lvl
        s.n(tm,i*4+q*.25,.25,45 if q%8<4 else 48,a+(.12*lvl if q in (6,14) else 0))
    for q in (1,3): s.n(dr,i*4+q,.3,54,.20*lvl)
    if fill:
        for q in range(8): s.n(tm,i*4+2+q*.25,.3,[52,52,50,50,47,47,43,43][q],(.4+.06*q)*lvl)
def night():
    s=Song(136,64); lo=s.part('low',48,.62,-.2,.25,hp=60,lp=4500); vc=s.part('spic',45,.40,.25,.22); hi=s.part('hi',44,.22,.1,.4,hp=250); hn=s.part('horn',60,.52,-.15,.42); fl=s.part('flute',73,.50,.2,.42); st=s.part('mel',48,.44,.12,.4,hp=220); tk=s.part('taiko',116,.80,0,.25,hp=45); tm=s.part('tom',117,.42,.1,.22,hp=70); dr=s.part('perc',0,.45,0,.2,bank=128); hp=s.part('harp',46,.46,.3,.45); cb=s.part('cb',43,.60,0,.12,hp=38); oo=s.part('ooh',52,.24,0,.6,hp=200)
    A=['Em','Em','C','D','Em','Em','Am','B7']; B=['C','D','Em','G','Am','Bm','C','B7']; BR=['Em','Cmaj7','G','D','Am7','Em','C','B7']; BU=['Em','Em','D','D','C','C','B7','B7']
    form=[('A',A),('A2',A),('B',B),('A3',A),('BR',BR),('BU',BU),('B',B),('A2',A)]
    mel='B4:1.5 E5:.5 F#5:1 G5:1 | F#5:1.5 E5:.5 B4:2 | C5:1.5 E5:.5 G5:1 A5:1 | F#5:3 E5:.5 D5:.5 | E5:1.5 F#5:.5 G5:1 B5:1 | A5:1 G5:.5 F#5:.5 E5:2 | C6:1 B5:.5 A5:.5 E5:2 | D#5:1 F#5:1 B5:2'
    mb='G5:2 E5:1 G5:1 | A5:2 F#5:1 A5:1 | B5:3 A5:.5 G5:.5 | D6:2 B5:2 | C6:1.5 B5:.5 A5:1 E5:1 | B5:1.5 A5:.5 F#5:2 | G5:1 A5:1 B5:1 C6:1 | B5:2 A5:.5 G5:.5 F#5:.5 D#5:.5'
    for k,(nm,cs) in enumerate(form):
        for j,c in enumerate(cs):
            i=k*8+j; pc,t,b=ch(c); r=near(b,40); f=near((pc+7)%12,r+1); th=near((pc+t[1])%12,r+1)
            if nm!='BR':
                pat=[r,r,f,r,th,r,f,r] if nm!='BU' else [r]*8
                for q,x in enumerate(pat): s.n(lo,i*4+q*.5,.30,x,(.66 if q%2==0 else .5)*(1 if nm!='BU' else .55+.05*j)); 
                s.n(cb,i*4,1.6,near(b,28),.62); s.n(cb,i*4+2.5,1.2,near(b,28),.5)
                drums_drive(s,dr,tk,tm,i,{'A':.78,'BU':.55+.055*j}.get(nm,.92),j==7)
            else:
                for q,x in enumerate(voic(c,52,4)+voic(c,64,4)): s.n(hp,i*4+q*.5,1.6,x,.5)
                pad(s,oo,i,1,c,.5,57,3); s.n(cb,i*4,3.8,near(b,28),.42)
                for q,v in ((0,.5),(2,.3),(2.5,.36)): s.n(tk,i*4+q,.8,43,v)
            if nm in ('A2','B','A3'):
                v=voic(c,64,3)
                for q in range(16): s.n(vc,i*4+q*.25,.2,v[[0,1,2,1][q%4]],.42 if q%4==0 else .28)
            if nm in ('B','BU'): pad(s,hi,i,1,c,.42 if nm=='B' else .25+.04*j,62,3)
            if nm=='B': pad(s,oo,i,1,c,.5,60,3)
        t0=k*32
        if nm=='A2': s.mel(hn,t0,mel,.72,-12); s.mel(st,t0,mel,.50,0) if k==7 else None
        if nm=='B': s.mel(st,t0,mb,.70); s.mel(hn,t0,mb,.45,-12)
        if nm=='A3': s.mel(fl,t0,mel,.62)
        if nm=='BR': s.mel(fl,t0,'B4:1.5 E5:.5 F#5:1 G5:1 | E5:4 | D5:1.5 G5:.5 B5:1 A5:1 | F#5:4 | E5:1.5 G5:.5 A5:1 C6:1 | B5:4 | G5:2 E5:2 | D#5:3 r:1',.5)
    s.render('night.ogg',-18.5,1.5)
def boss():
    s=Song(144,56); br=s.part('brass',61,.42,.0,.35,hp=60,lp=5200); tb=s.part('tbn',57,.52,-.2,.32); tu=s.part('tuba',58,.58,0,.2); hn=s.part('horn',60,.50,.22,.42); ch_=s.part('choir',52,.52,0,.6,hp=140); lo=s.part('low',48,.60,-.25,.25,hp=55); hi=s.part('hi',48,.34,.28,.35,hp=250); tk=s.part('taiko',116,1.0,0,.3,hp=40); ti=s.part('timp',47,.62,.1,.3); tm=s.part('tom',117,.40,-.1,.22,hp=70); dr=s.part('perc',0,.36,0,.3,bank=128); be=s.part('bell',14,.22,.3,.6); cb=s.part('cb',43,.55,0,.1,hp=36)
    A=['Cm','Ab','Fm','G','Cm','Bb','Ab','G']; B=['Ab','Bb','Cm','Eb','Fm','Ab','Bb','G']; I=['Cm','Cm','Ab','Ab','Fm','Fm','G','G']; C_=['Cm','G','Ab','Eb','Fm','Cm','Ab','G']
    form=[('I',I),('A',A),('B',B),('C',C_),('A',A),('B',B),('B2',B)]
    ma='C4:1.5 D4:.5 Eb4:1 G4:1 | Ab4:2 G4:1 Eb4:1 | F4:1.5 G4:.5 Ab4:1 C5:1 | G4:3 F4:.5 D4:.5 | Eb4:1.5 D4:.5 C4:1 G4:1 | F4:2 D4:1 Bb3:1 | C4:1 Eb4:1 Ab4:2 | G4:2 B4:2'
    mb='C5:2 Bb4:1 Ab4:1 | D5:2 C5:1 Bb4:1 | Eb5:3 D5:.5 C5:.5 | G5:2 Eb5:2 | F5:1.5 Eb5:.5 C5:2 | Eb5:1 C5:1 Ab4:2 | D5:1.5 Eb5:.5 F5:2 | D5:2 B4:2'
    for k,(nm,cs) in enumerate(form):
        for j,c in enumerate(cs):
            i=k*8+j; pc,t,b=ch(c); r=near(b,36); f=near((pc+7)%12,r+1); th=near((pc+t[1])%12,r+1); big=nm in('B','B2'); q0=nm=='C'
            pat=[r,r,r+12,r,f,r,r+12,f] 
            for q,x in enumerate(pat): s.n(lo,i*4+q*.5,.28,x,(.70 if q%4==0 else .5)*(.7 if q0 else 1))
            v=voic(c,62,3)
            if not q0:
                for q in range(16): s.n(hi,i*4+q*.25,.2,v[[0,1,2,1][q%4]],.46 if q%4==0 else .28)
            s.n(cb,i*4,3.6,near(b,26),.6)
            if not q0:
                s.n(tu,i*4,1.7,near(b,34),.62); s.n(tu,i*4+2.5,1.2,near(b,34),.5)
                for x in voic(c,48,3): s.n(br,i*4,.9,x,.62); s.n(br,i*4+2.5,.5,x,.46)
            pad(s,ch_,i,1,c,.62 if big else .48,55 if not big else 60,4)
            L=.62 if q0 else 1.
            for q,x in ((0,1.),(.75,.42),(2.5,.62),(3,.86)): s.n(tk,i*4+q,1,41 if x>.8 else 45,min(1,x*L))
            for q in range(8): s.n(tm,i*4+q*.5,.3,43 if q%4<2 else 47,(.42 if q%2==0 else .24)*L)
            s.n(ti,i*4,1.2,near(b,40),.62*L)
            if j==7:
                for q in range(8): s.n(ti,i*4+2+q*.25,.3,near(b,40),.32+.07*q)
            if j%4==0: s.n(dr,i*4,2.5,49 if big else 55,.42 if big else .22)
            if nm in('I','C') and j%2==0: s.n(be,i*4,4,near(pc,72),.5)
        t0=k*32
        if nm=='A': s.mel(tb,t0,ma,.80); s.mel(hn,t0,ma,.6)
        if big: s.mel(hn,t0,mb,.78,-0); s.mel(tb,t0,mb,.62,-12)
        if nm=='B2': s.mel(hi,t0,mb,.72,12)
        if nm=='C': s.mel(hn,t0,'G4:1.5 C5:.5 D5:1 Eb5:1 | D5:3 C5:.5 B4:.5 | C5:1.5 Eb5:.5 Ab5:1 G5:1 | G5:2 Eb5:2 | F5:1.5 Eb5:.5 C5:2 | Eb5:1.5 D5:.5 C5:2 | C5:1 Eb5:1 Ab4:1 C5:1 | B4:3 r:1',.62)
    s.render('boss.ogg',-18.,1.9)
def victory():
    s=Song(104,11,tail=4.5,loop=False); hn=s.part('horn',60,.6,-.2,.4); tp=s.part('tpt',56,.42,.2,.4); st=s.part('str',48,.5,0,.4,hp=120); br=s.part('brass',61,.34,0,.35); g=s.part('gtr',25,.45,-.3,.2); ti=s.part('timp',47,.6,0,.3); be=s.part('bell',9,.22,.3,.5); fl=s.part('fl',73,.4,.25,.4); bs=s.part('bs',43,.6,0,.1,hp=38); dr=s.part('perc',0,.45,0,.3,bank=128); co=s.part('choir',52,.34,0,.55,hp=160)
    cs=['D','A/C#','Bm','G','D/F#','G','Em7','A','D','D','D']
    for i,c in enumerate(cs):
        last=i>=8
        if i<8: strum(s,g,i,c,.42); pad(s,st,i,1,c,.55,57,4); pad(s,co,i,1,c,.45,60,3); s.n(bs,i*4,3.6,near(ch(c)[2],33),.6)
        if i<8:
            for q,v in ((0,.7),(2,.45),(3,.4)): s.n(ti,i*4+q,.8,near(ch(c)[2],40),v)
    m='A4:1 D5:.5 E5:.5 F#5:1.5 E5:.5 | E5:1.5 D5:.5 C#5:1 A4:1 | D5:1.5 E5:.5 F#5:1 B5:1 | B5:2 A5:1 D5:1 | F#5:1.5 E5:.5 D5:1 A5:1 | G5:1 A5:.5 B5:.5 D6:2 | B5:1 A5:.5 G5:.5 F#5:1 E5:1 | A5:2 E5:1 C#6:1 | D6:4'
    s.mel(hn,0,m,.75,-12); s.mel(tp,16,m.split('| ',4)[4],.62); s.mel(fl,0,' | '.join(m.split(' | ')[:4]),.6)
    for q in range(12): s.n(ti,31+q*.083*1.0,.2,45,.3+.05*q)
    for k in ['D2','A2','D3','F#3','A3','D4','F#4','A4','D5']: s.n(st,32,9,p(k),.62)
    for k in ['D3','A3','D4','F#4']: s.n(br,32,3.5,p(k),.66)
    for k in ['F#4','A4','D5','F#5']: s.n(co,32,9,p(k),.55)
    s.n(ti,32,3,38,.85); s.n(dr,32,4,49,.6); s.n(bs,32,8,p('D2'),.7)
    for q,k in enumerate(['D5','F#5','A5','D6','F#6','A6','D7']): s.n(be,32+q*.25,3,p(k),.6)
    s.mel(fl,36,'A5:.5 B5:.5 D6:3',.45)
    s.render('victory.ogg',-17.,2.2)
def defeat():
    s=Song(64,5,tail=4.,loop=False); g=s.part('gtr',24,1.0,-.1,.35); st=s.part('str',49,.42,0,.5,hp=130,lp=4500); fl=s.part('fl',73,.45,.2,.5); ce=s.part('ce',42,.5,-.25,.4)
    for i,c in enumerate(['Am','F','C','E7']): pick(s,g,i,c,'pima',.52); pad(s,st,i,1,c,.40,57,3)
    s.mel(fl,0,'E5:1.5 D5:.5 C5:1 A4:1 | C5:1.5 D5:.5 A4:2 | G4:1 C5:1 E5:1 D5:1 | B4:2 E5:1 D5:1 | C#5:4',.52); s.mel(ce,0,'A3:4 | F3:4 | E3:4 | G#3:4 | A3:4',.5)
    for q,k in enumerate(['A2','E3','A3','C#4','E4','A4']): s.n(g,16+q*.14,4.5,p(k),.56)
    for k in ['A3','C#4','E4']: s.n(st,16,4.5,p(k),.42)
    s.render('defeat.ogg',-19.5,2.4)
if __name__=='__main__':
    for n in (sys.argv[1:] or ['title','day','night','boss','victory','defeat']): globals()[n]()
