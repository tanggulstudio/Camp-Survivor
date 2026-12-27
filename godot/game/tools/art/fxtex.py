# fxtex.py — light for the fights: a blade's half-moon, a shock ring, a spark, a flare, a tail, smoke, a light column
import numpy as np, cv2
from install import put
from ground import tnoise
def out(n,rgb,a): put(np.dstack([np.clip(rgb,0,255),np.clip(a,0,1)*255]).astype(np.uint8),'assets/fx/light/%s.png'%n,0)
W=lambda n:np.full((n,n,3),255.)
def arc():
    n=320; yy,xx=np.mgrid[0:n,0:n]; x=(xx-n/2+.5)/(n/2); y=(yy-n/2+.5)/(n/2); r=np.hypot(x,y); a=np.degrees(np.arctan2(y,x))      # head at +75°, tail at −105°
    u=np.clip((a+105)/180,0,1); on=(a>-105)&(a<75); R=.80; w=.46*np.sin(np.clip(u,0,1)**.75*np.pi)**.8*(.35+.65*u); inner=R-w; k=np.clip((r-inner)/np.maximum(w,1e-3),0,1.4)
    body=np.where(on,np.clip(k,0,1)**.95*np.clip((R+.018-r)/.022,0,1),0)*(.12+.88*u**1.3)
    nz=tnoise(n,20,3,5); st=.72+.55*(cv2.resize(tnoise(256,40,2,6,.15,1),(n,n))-.5); body*=np.clip(st,.3,1.1)
    edge=np.where(on,np.exp(-((r-R+.012)/.014)**2),0)*np.clip(np.sin(u*np.pi),0,1)**.4*(.25+.75*u); al=np.clip(body*.85+edge,0,1); al=cv2.GaussianBlur(al.astype(np.float32),(0,0),1.1)
    out('arc',W(n),al)
def ring():
    n=256; yy,xx=np.mgrid[0:n,0:n]; r=np.hypot(xx-n/2+.5,yy-n/2+.5)/(n/2); al=np.exp(-((r-.93)/.022)**2)+.42*np.clip((r-.45)/.48,0,1)**2.6*(r<.94); out('ring',W(n),al*(r<.995))
def soft():
    n=128; yy,xx=np.mgrid[0:n,0:n]; r=np.hypot(xx-n/2+.5,yy-n/2+.5)/(n/2); out('soft',W(n),np.clip(1-r,0,1)**2.0)
def flare():
    n=192; yy,xx=np.mgrid[0:n,0:n]; x=(xx-n/2+.5)/(n/2); y=(yy-n/2+.5)/(n/2); r=np.hypot(x,y); a=np.arctan2(y,x); s=np.zeros((n,n))
    for k,(w,l) in enumerate([(.030,.95),(.030,.95),(.022,.62),(.022,.62)]):
        t=k*np.pi/2/1 if k<2 else np.pi/4+(k-2)*np.pi/2; u=np.abs(x*np.cos(t)+y*np.sin(t)); v=np.abs(-x*np.sin(t)+y*np.cos(t)); s=np.maximum(s,np.exp(-(v/(w*np.clip(1-u/l,.02,1)))**2)*np.clip(1-u/l,0,1)**.7)
    out('flare',W(n),np.clip(s+np.exp(-(r/.16)**2)+.35*np.clip(1-r/.6,0,1)**2,0,1))
def streak():
    h,w=32,128; yy,xx=np.mgrid[0:h,0:w]; u=xx/(w-1); v=np.abs((yy-h/2+.5)/(h/2)); al=u**1.6*np.exp(-(v/(.10+.42*u*(1-np.clip((u-.86)/.14,0,1)**2)))**2)*np.clip((1-u)/.04,0,1); put(np.dstack([np.full((h,w,3),255.),np.clip(al,0,1)*255]).astype(np.uint8),'assets/fx/light/streak.png',0)
def smoke():
    n=128; o=np.zeros((n,n*4,4),np.uint8)
    for k in range(4):
        yy,xx=np.mgrid[0:n,0:n]; r=np.hypot(xx-n/2,yy-n/2)/(n/2); z=tnoise(n,5,4,40+k); d=np.clip((1-r-.42*(z-.35)*1.6)/.42,0,1); al=d*d*(3-2*d); sh=np.clip(.80+.30*(tnoise(n,6,3,60+k)-.5)-.28*(yy/n-.4),0,1)*255; o[:,k*n:(k+1)*n]=np.dstack([sh,sh,sh,al*235]).astype(np.uint8)
    put(o,'assets/fx/light/smoke.png',0)
def beam():
    h,w=256,64; yy,xx=np.mgrid[0:h,0:w]; v=np.abs((xx-w/2+.5)/(w/2)); al=(np.exp(-(v/.16)**2)+.45*np.clip(1-v,0,1)**1.5)*np.clip(yy/h/.55,0,1)**1.2*np.clip((h-yy)/h/.05,0,1); put(np.dstack([np.full((h,w,3),255.),np.clip(al,0,1)*255]).astype(np.uint8),'assets/fx/light/beam.png',0)
for f in (arc,ring,soft,flare,streak,smoke,beam): f()
import qa,glob
from install import G
qa.sheet(sorted(glob.glob(G+'assets/fx/light/*.png')),'fxt.png',7,230,250)
