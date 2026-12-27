# faces.py — round portraits of every hero and companion picture, and the plain portraits used in menus (assets/cls, mate)
from paths import GAME,WORK,FONTS,ESR
from icons import *
from rigs import R as RIG
import json
CL={k:v['col'] for k,v in json.load(open(GAME+'data/classes.json'))['ko'].items()}
def dark(h,k): return '#%02x%02x%02x'%tuple(int(v*k) for v in hexc(h))
def lite(h,k): return '#%02x%02x%02x'%tuple(int(v+(255-v)*k) for v in hexc(h))
P=GAME+'assets/ui/face/'
names=[]
for key,g in RIG.items():
    d,n=key.split('/')
    if d not in('cls','mate'): continue
    im=load(HI+key+'.png'); H,W=im.shape[:2]; nx,ny=g['neck'][0]*W/10,g['neck'][1]*H/10; fy=max(f[1] for f in g['feet'])*H/10
    r=(fy-ny)*(.50 if d=='cls' else .46); cx=nx; cy=ny-r*.62
    x0,y0,x1,y1=int(cx-r),int(cy-r),int(cx+r),int(cy+r); q=np.zeros((y1-y0,x1-x0,4),np.uint8)
    sx0,sy0,sx1,sy1=max(0,x0),max(0,y0),min(W,x1),min(H,y1); q[sy0-y0:sy1-y0,sx0-x0:sx1-x0]=im[sy0:sy1,sx0:sx1]
    q=cv2.resize(q,(R*2,R*2),interpolation=cv2.INTER_AREA)
    c=CL.get(n.rsplit('_',1)[0],'#6a7a5a'); t=n[-1]
    # drawn by hand here: a square crop must not be trimmed again
    b=plate(lite(c,.35),dark(c,.28)); over(b,q,C,C+3)
    e=np.clip((D-R*.66)/(R*.34),0,1)[...,None]; b*=(1-.42*e**2)
    rg=ring({'1':'bronze','2':'steel','3':'gold'}[t]); al=rg[...,3:]/255.; ba=np.clip((R-D),0,1)[...,None]; o=al+ba*(1-al); rgb=(rg[...,:3]*al+np.clip(b,0,255)*ba*(1-al))/np.maximum(o,1e-3)
    put(np.dstack([rgb,o*255]).clip(0,255).astype(np.uint8),'assets/ui/face/%s.png'%n,1,.92); names.append(P+n+'.png')
    # menu portraits: the clean cut at its old size
    k=min(1.,330./H); fl=cv2.resize(im,None,fx=k,fy=k,interpolation=cv2.INTER_AREA) if k<1 else im
    rel='assets/%s/%s.png'%(d,n); imp=GAME+rel+'.import'
    if os.path.exists(imp): os.remove(imp)
    put(fl,rel,1,.88)
# monsters in the codex
for f in sorted(glob.glob(WORK+'hi/en/*.png')) if False else []: pass
qa.sheet(names,'face.png',15,120,130)
