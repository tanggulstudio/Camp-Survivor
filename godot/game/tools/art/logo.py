# logo.py — the title logo in three languages: hammered gold letters with ember light under them
from paths import GAME,WORK,FONTS,ESR
import numpy as np, cv2
from PIL import Image, ImageDraw, ImageFont
from install import put
from ground import tnoise
F=FONTS
def mask(txt,font,px,sp=0,W=1400,H=420,y=None):
    f=ImageFont.truetype(F+font,px); im=Image.new('L',(W,H),0); d=ImageDraw.Draw(im); ws=[d.textlength(c,font=f) for c in txt]; w=sum(ws)+sp*(len(txt)-1); x=(W-w)/2
    b=d.textbbox((0,0),txt,font=f); yy=(H-(b[3]-b[1]))/2-b[1] if y is None else y
    for c,cw in zip(txt,ws): d.text((x,yy),c,font=f,fill=255); x+=cw+sp
    return np.array(im)
def letters(m,c0,c1,c2,ol,seed=1,glow=(255,120,30),gs=26):
    H,W=m.shape; a=m.astype(np.float32)/255; ys=np.where(a.max(1)>.5)[0]; t=np.clip((np.arange(H)-ys[0])/(ys[-1]-ys[0]),0,1)[:,None,None]
    col=np.where(t<.5,np.array(c0)*(1-t*2)+np.array(c1)*t*2,np.array(c1)*(2-t*2)+np.array(c2)*(t*2-1)); col=np.repeat(col,W,1).astype(np.float32)
    n=cv2.resize(tnoise(512,24,4,seed),(W,W))[:H]; n2=cv2.resize(tnoise(512,60,2,seed+1),(W,W))[:H]; col*=(1+.16*(n-.5)+.10*(n2-.5))[...,None]
    d=cv2.distanceTransform((a>.5).astype(np.uint8),cv2.DIST_L2,5); hgt=np.clip(d/9,0,1); hgt=cv2.GaussianBlur(hgt,(0,0),1.6); gx=cv2.Sobel(hgt,cv2.CV_32F,1,0); gy=cv2.Sobel(hgt,cv2.CV_32F,0,1); L=np.clip((gx*.5+gy*.9)*1.5,-1,1)
    col=np.where(L[...,None]>0,col+(255-col)*np.clip(L,0,1)[...,None]*.75,col*(1+.62*L[...,None]))
    k1=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(ol*2+1,ol*2+1)); o1=cv2.GaussianBlur(cv2.dilate(m,k1),(0,0),1.).astype(np.float32)/255; k2=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(int(ol*3.1)|1,int(ol*3.1)|1)); o2=cv2.GaussianBlur(cv2.dilate(m,k2),(0,0),1.).astype(np.float32)/255
    g=cv2.GaussianBlur(np.roll(cv2.dilate(m,k2),10,0),(0,0),gs).astype(np.float32)/255
    out=np.zeros((H,W,4),np.float32)
    def lay(c,al):
        al=al[...,None]; A=out[...,3:]; o=al+A*(1-al); out[...,:3]=(np.array(c,np.float32)*al+out[...,:3]*A*(1-al))/np.maximum(o,1e-4); out[...,3:]=o
    lay(glow,np.clip(g*.85,0,1)); lay((96,58,22),o2); lay((28,12,6),o1); lay(col.clip(0,255),a); out[...,3]*=255; return out
def comp(a,b,dx,dy):
    H,W=a.shape[:2]; h,w=b.shape[:2]; r=a.copy(); y0,x0=dy,dx; s=r[y0:y0+h,x0:x0+w]; A=b[...,3:]/255; B=s[...,3:]/255; o=A+B*(1-A); s[...,:3]=(b[...,:3]*A+s[...,:3]*B*(1-A))/np.maximum(o,1e-4); s[...,3:]=o*255; return r
for lang,main,sub,mf,sf,px,sp in (('ko','캠프 서바이버','디 펜 스','blackhansans_BlackHanSans-Regular.ttf','blackhansans_BlackHanSans-Regular.ttf',232,2),('en','CAMP SURVIVOR','D E F E N S E','lilitaone_LilitaOne-Regular.ttf','lilitaone_LilitaOne-Regular.ttf',164,2),('zh','营地幸存者','防  御','zcoolqingkehuangyou_ZCOOLQingKeHuangYou-Regular.ttf','zcoolqingkehuangyou_ZCOOLQingKeHuangYou-Regular.ttf',240,8)):
    M=letters(mask(main,mf,px,sp),(255,246,196),(250,186,62),(196,84,22),9); S=letters(mask(sub,sf,74,2,1400,150),(255,226,190),(255,140,60),(200,50,24),6,5,gs=12)
    o=np.zeros((500,1400,4),np.float32); o=comp(o,M,0,0); o=comp(o,S,0,316); al=o[...,3]; ys,xs=np.where(al>6); o=o[ys.min():ys.max()+1,xs.min():xs.max()+1]; put(o.clip(0,255).astype(np.uint8),'assets/ui/logo_%s.png'%lang,1,.92); print(lang,o.shape)
