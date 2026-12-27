# ground.py — seamless ground pictures: the six lands (sharpened, joined without a seam), a dirt road, cobbles and noise
import numpy as np, cv2, os
from scipy import ndimage as nd
from scipy.spatial import cKDTree
from up import x4, A
from install import put
rng=np.random.default_rng(5); N=512
def tnoise(n,freq,oct=4,seed=0,sx=1,sy=1):
    """tiling fbm in 0..1"""
    r=np.random.default_rng(seed); out=np.zeros((n,n),np.float32); amp=1;tot=0
    for o in range(oct):
        fx=max(1,int(freq*2**o*sx)); fy=max(1,int(freq*2**o*sy)); g=r.random((fy,fx)).astype(np.float32); g=np.pad(g,((2,2),(2,2)),'wrap')
        big=cv2.resize(g,None,fx=n/fx,fy=n/fy,interpolation=cv2.INTER_CUBIC); ox=int(round(2*n/fx)); oy=int(round(2*n/fy)); out+=amp*big[oy:oy+n,ox:ox+n]; tot+=amp; amp*=.5
    out/=tot; return np.clip((out-out.min())/(out.max()-out.min()),0,1)
def seamless(im,b=96):
    """the last b columns fade into what comes before the first ones, then the same for rows: no seam is left anywhere"""
    for ax in (1,0):
        if ax==0: im=im.transpose(1,0,2)
        h,w=im.shape[:2]; f=im.astype(np.float32); out=f[:,b:].copy(); t=np.linspace(0,1,b)[None,:]
        r=cv2.resize(tnoise(256,10,3,3+ax),(b,h)); m=np.clip((t-.5)*2.2+.5+(r-.5)*.9*np.minimum(t,1-t)*4,0,1); m=(m*m*(3-2*m))[...,None]
        out[:,-b:]=f[:,-b:]*(1-m)+f[:,:b]*m; im=np.clip(out,0,255).astype(np.uint8)
        if ax==0: im=im.transpose(1,0,2)
    return im
def grade(rgb,mul=(1,1,1),sat=1.):
    f=rgb.astype(np.float32); g=f.mean(2,keepdims=True); f=(g+(f-g)*sat)*np.array(mul); return np.clip(f,0,255).astype(np.uint8)
REG={'forest':'forest','swamp':'swamp','canyon':'canyon','volcano':'volcano','frost':'snow','abyss':'abyss'}
def lands():
    for r,f in REG.items():
        im=cv2.imread(A+'region/%s/ground.png'%f)[...,:3][...,::-1].copy()
        w=np.pad(im,((8,8),(8,8),(0,0)),'reflect'); hi=x4(w)[32:-32,32:-32]; hi=cv2.resize(seamless(hi,170),(N,N),interpolation=cv2.INTER_AREA)
        if r=='forest': hi=grade(hi,(.88,.92,.86),1.05)
        if r=='canyon': hi=grade(hi,(.93,.88,.84),.82)
        if r=='frost': hi=grade(hi,(.74,.80,.885),1.35)
        if r=='swamp': hi=grade(hi,(1.08,1.12,1.02),1.15)
        put(np.dstack([hi,np.full((N,N),255,np.uint8)]),'assets/ground/%s.png'%r,1,.88); print(r)
def stones(cells,jit,gap,seed,round_=.75):
    r=np.random.default_rng(seed); s=N/cells; P=[]
    for j in range(cells):
        for i in range(cells): P.append(((i+.5+(j%2)*.5+r.uniform(-jit,jit))*s%N,(j+.5+r.uniform(-jit,jit))*s%N))
    P=np.array(P); k=len(P); Q=np.concatenate([P+[dx,dy] for dx in(-N,0,N) for dy in(-N,0,N)]); I=np.tile(np.arange(k),9)
    yy,xx=np.mgrid[0:N,0:N]; wx=(tnoise(N,12,3,seed+1)-.5)*s*.5; wy=(tnoise(N,12,3,seed+2)-.5)*s*.5
    q=np.stack([(xx+wx).ravel(),(yy+wy).ravel()],1); d,ix=cKDTree(Q).query(q,k=3)
    e=(d[:,1]-d[:,0]).reshape(N,N)/s; e3=(d[:,2]-d[:,0]).reshape(N,N)/s; idx=I[ix[:,0]].reshape(N,N); c=Q[ix[:,0]].reshape(N,N,2)
    e=np.minimum(e,e3*round_); inside=np.clip((e-gap)/.10,0,1); return inside,e,idx,(xx+wx-c[...,0])/s,(yy+wy-c[...,1])/s,k
def cobble():
    ins,e,idx,dx,dy,k=stones(11,.27,.075,11)
    r=np.random.default_rng(4); val=r.uniform(.80,1.10,k)[idx]; hue=r.normal(0,1,(k,3))[idx]*2.2
    base=np.array([150,143,130.]); st=base*val[...,None]+hue
    dome=np.clip(e/.55,0,1); light=np.clip(-(dx+dy*1.4)*1.0,-1,1); rimw=np.clip(1-(e-.075)/.16,0,1)*ins
    n1=tnoise(N,26,3,21)-.5; n2=tnoise(N,70,2,22)-.5
    st*= (1+.16*light*(1-.4*dome)+.26*rimw*np.sign(light)*np.abs(light)**.6 + .13*n1+.10*n2)[...,None]
    cr=np.abs(tnoise(N,7,4,33)-.5); st*=(1-.22*np.clip(1-cr/.012,0,1)*(r.random(k)[idx]<.4))[...,None]       # hairline cracks on some
    gapc=np.array([74,68,52.])*(1+.3*(tnoise(N,40,2,8)-.5))[...,None]; moss=np.array([88,98,56.])*(1+.5*(tnoise(N,60,2,9)-.5))[...,None]
    mm=np.clip((tnoise(N,5,3,14)-.50)*5,0,1)[...,None]; gapc=gapc*(1-mm)+moss*mm
    shade=np.clip(1-np.clip((.075-e)/.075,0,1)*.0,0,1)
    out=gapc*(1-ins[...,None])+st*ins[...,None]
    dark=cv2.GaussianBlur((1-ins).astype(np.float32),(0,0),2.2); out*=(1-.22*dark*ins)[...,None]
    mg=np.clip((tnoise(N,6,4,44)-.66)*7,0,1)*np.clip(n2*4+.5,0,1); out=out*(1-.55*mg[...,None])+moss*.55*mg[...,None]
    out=cv2.bilateralFilter(np.clip(out,0,255).astype(np.uint8),5,22,3)
    a=np.clip(e*255*1.6,0,255).astype(np.uint8)                   # alpha = height: lets the edge eat into the gaps first
    put(np.dstack([out,a]),'assets/ground/cobble.png',1,.9)
def dirt():
    a=tnoise(N,4,5,51); b=tnoise(N,18,4,52); c=tnoise(N,80,2,53); trk=tnoise(N,5,3,54,1,.35)
    v=.82+.26*(a-.5)+.20*(b-.5)+.10*(c-.5)
    base=np.array([150,117,80.]); red=np.array([172,134,90.]); dk=np.array([120,91,62.])
    t=np.clip((a-.35)*2,0,1)[...,None]; col=base*(1-t)+red*t; t=np.clip((b-.62)*3.2,0,1)[...,None]; col=col*(1-t)+dk*t
    col*=(v*1.12)[...,None]; H=a*.5+b*.35+c*.15
    # pebbles: small shaded stones sunk in the earth
    r=np.random.default_rng(6)
    H=H.copy()
    for k in range(95):
        x,y=r.uniform(0,N,2); s=r.uniform(2.2,7.5)*(1 if k%9 else 1.5); an=r.uniform(0,3.1); asp=r.uniform(.6,.95); g=r.uniform(.85,1.25); cc=np.array([150,130,104.])*g+r.normal(0,3,3)
        R=int(s*1.8)+2; ys=np.arange(int(y)-R,int(y)+R+1); xs=np.arange(int(x)-R,int(x)+R+1); yy,xx=np.meshgrid(ys,xs,indexing='ij'); u=(xx-x)*np.cos(an)+(yy-y)*np.sin(an); w=(-(xx-x)*np.sin(an)+(yy-y)*np.cos(an))/asp
        d=np.hypot(u,w)/s; m=np.clip((1-d)*s*.7,0,1)[...,None]; sh=np.clip(1-np.hypot((xx-x-1.2),(yy-y-1.8)/asp)/(s*1.25),0,1)[...,None]
        lit=np.clip(.92-((xx-x)+(yy-y)*1.4)/(s*3.2),.55,1.35)[...,None]
        ii,jj=yy%N,xx%N; col[ii,jj]*=1-.38*np.clip(sh*2,0,1); col[ii,jj]=col[ii,jj]*(1-m)+cc*lit*m; H[ii,jj]=np.maximum(H[ii,jj],m[...,0]*.95)
    # short scratches and cracks
    cr=np.abs(tnoise(N,6,4,61)-.5); col*=(1-.20*np.clip(1-cr/.010,0,1)*(tnoise(N,4,2,62)>.5))[...,None]
    out=cv2.bilateralFilter(np.clip(col,0,255).astype(np.uint8),5,18,3); put(np.dstack([out,np.clip(H*255,0,255).astype(np.uint8)]),'assets/ground/dirt.png',1,.9)
def noise():
    n=256; blades=np.zeros((n,n),np.float32); r=np.random.default_rng(9)
    for k in range(900):
        x,y=r.uniform(0,n,2); h=r.uniform(7,20); l=r.uniform(-4,4); v=r.uniform(.5,1)
        for t in np.linspace(0,1,int(h*2)):
            px=x+l*t*t; py=y-h*t; w=1.4*(1-t)+.4
            for dx in (-1,0,1): 
                i,j=int(round(py))%n,int(round(px+dx))%n; blades[i,j]=max(blades[i,j],v*(1-t*.4)*np.clip(w-abs(dx)+.4,0,1))
    blades=cv2.GaussianBlur(blades,(0,0),.7); blades/=blades.max()
    a=np.dstack([tnoise(n,3,5,71),tnoise(n,16,4,72),blades,tnoise(n,6,3,73)*.98+.02]); put((a*255).astype(np.uint8),'assets/ground/noise.png',0)
if __name__=='__main__':
    import sys
    lands(); cobble(); dirt(); noise()
