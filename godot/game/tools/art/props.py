from paths import GAME,WORK,FONTS,ESR
import sys; sys.path.insert(0,'.')
from up import *
from install import put
from scipy import ndimage as nd
import qa
p='hi/region/volcano/tree.png'; o=load(p); rgb=o[...,:3].astype(int); w=(rgb.min(2)>150)&((rgb.max(2)-rgb.min(2))<40)&(o[...,3]>0); w=nd.binary_dilation(w,iterations=3)
o[w,3]=0; lb,n=nd.label(o[...,3]>30); s=nd.sum(o[...,3]>30,lb,range(1,n+1))
for i,v in enumerate(s):
    if v<900: o[lb==i+1,3]=0
save(p,o)
for f in glob.glob('hi/b/*.png')+glob.glob('hi/core/*.png')+glob.glob('hi/npc/*.png'):
    o=load(f); m=o[...,3]>24; lb,n=nd.label(m,np.ones((3,3))); H,W=m.shape; s=nd.sum(m,lb,range(1,n+1))
    for i in range(1,n+1):
        ys,xs=np.where(lb==i)
        if s[i-1]<H*W*.012 and (ys.min()<5 or ys.max()>H-6 or xs.min()<4 or xs.max()>W-5) and '/core/5' not in f: o[lb==i,3]=0
    if '/core/3' in f or '/npc/' in f:
        rgb=o[...,:3].astype(int); w=(rgb.min(2)>232); lb,n=nd.label(w); s=nd.sum(w,lb,range(1,n+1)); w=np.isin(lb,[i+1 for i,v in enumerate(s) if v>60]); w=nd.binary_dilation(w,iterations=2); o[w,3]=0
    save(f,o)
fs=[f for f in sorted(glob.glob('hi/b/*.png')+glob.glob('hi/core/*.png')+glob.glob('hi/npc/*.png')+glob.glob('hi/region/*/*.png'))]
for f in fs:
    rel='assets/'+f[3:]; imp=GAME+rel+'.import'
    if os.path.exists(imp): os.remove(imp)
    put(load(f),rel,1,.9)
qa.sheet(fs,'props.png',8,230,230); print(len(fs))
