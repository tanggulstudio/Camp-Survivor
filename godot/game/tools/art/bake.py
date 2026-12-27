# bake.py — cuts every character into body / weapon arm / other arm, fills the hole behind, builds a small mesh with
# per-corner weights (legs, arms, head, cloth, depth) and writes  assets/rig/<dir>_<name>.png  +  data/rigs.bin
from paths import GAME,WORK,FONTS,ESR
import numpy as np, cv2, os, sys, struct, json, math
from scipy import ndimage as nd
from up import load, save, bleed
from rigs import R
TRASH=[]
def ss(a,b,x): t=np.clip((x-a)/(b-a+1e-9),0,1); return t*t*(3-2*t)
def caps(sh,pts,rad):
    m=np.zeros(sh,np.uint8)
    for a,b in zip(pts[:-1],pts[1:]): cv2.line(m,(int(a[0]),int(a[1])),(int(b[0]),int(b[1])),1,max(1,int(round(rad*2))))
    for a in pts: cv2.circle(m,(int(a[0]),int(a[1])),max(1,int(round(rad))),1,-1)
    return m>0
def cut(img,pts,rad,tail,solid):
    """watershed between the arm's core line and everything outside a fat capsule: the border settles on the drawn outline"""
    sh=solid.shape; core=caps(sh,pts,rad*.42); outer=caps(sh,pts,rad*1.45)
    if tail: core|=caps(sh,tail,rad*.22); outer|=caps(sh,tail,rad*.8)
    mk=np.zeros(sh,np.int32); mk[~outer]=2; mk[core]=1; mk[~solid]=3
    im=cv2.GaussianBlur(img,(0,0),.8)
    cv2.watershed(im,mk)
    a=(mk==1)
    a=cv2.morphologyEx(a.astype(np.uint8),cv2.MORPH_CLOSE,np.ones((3,3),np.uint8))>0
    a=nd.binary_fill_holes(a)
    lb,n=nd.label(a)
    if n>1:
        keep=set(np.unique(lb[core]))-{0}; a=np.isin(lb,list(keep))
    # outline slivers left behind next to the arm go with the arm
    H=sh[0]; rest=(solid&~a).astype(np.uint8); kk=int(H*.030)|1
    op=cv2.dilate(cv2.morphologyEx(rest,cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(kk,kk))),np.ones((3,3),np.uint8))>0
    wide=caps(sh,pts,rad*1.9)
    if tail: wide|=caps(sh,tail,rad*1.2)
    thin=(rest>0)&~op&wide&~caps(sh,[pts[0]],H*.06)
    j=a|thin; lb,n=nd.label(j,np.ones((3,3)))
    if n>1: j=np.isin(lb,list(set(np.unique(lb[core&j]))-{0}))
    # and tiny islands cut loose from the body
    rest=solid&~j; lb,n=nd.label(rest)
    if n>1:
        s=nd.sum(rest,lb,range(1,n+1)); sm=[i+1 for i,v in enumerate(s) if v<H*H*.0018]; j|=np.isin(lb,sm)&wide
    # threads of outline that hang off the arm belong to nobody: drop them
    fat=cv2.dilate(cv2.morphologyEx(j.astype(np.uint8),cv2.MORPH_OPEN,cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(kk|1,kk|1))),np.ones((3,3),np.uint8))>0
    near=caps(sh,pts,rad*.95)
    if tail: near|=caps(sh,tail,rad*.6)
    keep=j&(fat|near); lb,n=nd.label(keep,np.ones((3,3)))
    if n>1: keep=np.isin(lb,list(set(np.unique(lb[core&keep]))-{0}))
    TRASH.append(j&~keep)
    return keep
def fill_soft(mask,solid,alpha):
    """soft edge pixels belong to whichever solid pixel is nearest"""
    idx=nd.distance_transform_edt(~solid,return_distances=False,return_indices=True)
    return mask[idx[0],idx[1]]
def layer(img,m):
    o=img.copy(); fm=cv2.GaussianBlur(m.astype(np.float32),(0,0),.7)
    o[...,3]=(img[...,3]*np.clip(fm*2,0,1)*m).astype(np.uint8) ; return o
def body_without(img,m,rad,torso=None,kf=.055):
    """take the arm out and paint in what it was hiding"""
    H,W=m.shape; yy_=np.arange(H); a=img[...,3].copy(); md=cv2.dilate(m.astype(np.uint8),np.ones((5,5) if kf<.08 else (19,19),np.uint8))>0
    rest=((a>60)&~m).astype(np.uint8); k=int(H*kf)|1
    ker=cv2.getStructuringElement(cv2.MORPH_ELLIPSE,(k,k)); pad=k
    r2=cv2.copyMakeBorder(rest,pad,pad,pad,pad,cv2.BORDER_CONSTANT,value=0)
    clo=cv2.morphologyEx(r2,cv2.MORPH_CLOSE,ker)[pad:-pad,pad:-pad]>0
    if torso is not None: clo|=torso&(a>0)
    clo=cv2.GaussianBlur(clo.astype(np.float32),(0,0),1.6)
    hid=m if kf<.08 else (m|(md&(yy_[:, None]>H*.55))); na=a.astype(np.float32); na[hid]=np.minimum(a[hid],255*np.clip(clo[hid]*1.6-.3,0,1))
    # colours: fast inpaint at half size, then a little shade (it was behind the arm)
    rgb=bleed(np.dstack([img[...,:3],np.where(md,0,a)]))
    sm=cv2.resize(rgb,None,fx=.5,fy=.5,interpolation=cv2.INTER_AREA); mm=cv2.resize(md.astype(np.uint8),(sm.shape[1],sm.shape[0]),interpolation=cv2.INTER_NEAREST)
    ip=cv2.inpaint(sm,mm,4,cv2.INPAINT_TELEA); ip=cv2.resize(ip,(W,H),interpolation=cv2.INTER_CUBIC)
    o=img.copy(); o[...,:3]=np.where(hid[...,None],(ip*.86).astype(np.uint8),img[...,:3]); o[...,3]=na.astype(np.uint8); return o
KIND={'wings':1,'beat':2,'lid':3}
def bake(key,hi,rig,qa=None):
    img=load(hi); H,W=img.shape[:2]; k=H/10.; kx=W/10.
    P=lambda p:(p[0]*kx,p[1]*k)
    img[...,:3]=bleed(img); a=img[...,3]; solid=a>110
    layers=[]; kind=0; body=img
    yy,xx=np.mgrid[0:H,0:W]; nx,ny=P(rig['neck']); hx,hy=P(rig['hip'])
    ax0=nx+(hx-nx)*np.clip((yy-ny)/max(1,hy-ny),0,1.3)
    big=key.split('/')[1] in ('golem','magma','yeti','flame','shard','lord_shard','abyss','chief','goldking_2')
    mid=(ny+hy)/2; hh=(hy-ny)/2+.25*k; torso=np.abs(xx-ax0)<(1.8 if big else 1.05)*k*np.sqrt(np.clip(1-np.abs((yy-mid)/hh)**3,0,1))
    U=W and H                                     # unit
    arm,off=rig['arm'],rig['off']; sh=[None,None]; tips=[0,0]; lens=[0,0]
    if arm=='wl': kind=1
    elif arm=='lid':
        kind=3; m=np.zeros((H,W),bool); m=(yy<5.15*k+ (xx-5*kx)*.0)&(a>0)
        layers.append((0,layer(img,m))); body=body_without(img,m,k*1.2)
        yb=int(5.15*k); body[:yb,:,3]=0
        body[yb-int(k*.9):yb+int(k*.1),int(2.2*kx):int(8.4*kx)]=(40,14,18,255)
        sh[0]=(1.7*kx,5.3*k)
    else:
        ms=[]
        for i,(p,r_) in enumerate(((arm,rig['ar']),(off,rig['of']))):
            if not p: continue
            pp=[P(q) for q in p]; tl=[P(q) for q in rig['tail']] if (i==0 and rig.get('tail')) else None
            if len(pp)==1: pp=pp*2
            m=cut(img[...,:3],pp,r_*k,tl,solid); tr=fill_soft(TRASH.pop(),solid,a); m=fill_soft(m,solid,a)&(a>0)&~tr
            if tr.any(): body=body.copy(); body[tr,3]=0; img=img.copy(); img[tr,3]=0
            for q in ms: m&=~q
            ms.append(m); sh[i]=pp[0]; t=pp[-1]; tips[i]=math.atan2(t[1]-pp[0][1],t[0]-pp[0][0]); lens[i]=math.hypot(t[1]-pp[0][1],t[0]-pp[0][0])
            layers.append((i,layer(img,m))); body=body_without(body,m,r_*k,torso,rig.get('fill',.055))
        if 'wx' not in rig and rig.get('float') and key=='en/bee': kind=2
    if layers and not rig.get('aura') and not rig.get('float') and kind!=3:
        lb,n=nd.label(body[...,3]>40)
        if n>1:
            q=nd.sum(body[...,3]>40,lb,range(1,n+1)); bad=[i+1 for i,v in enumerate(q) if v<H*H*.0042]; body=body.copy(); body[nd.binary_dilation(np.isin(lb,bad),iterations=2)&~nd.binary_dilation(np.isin(lb,[i+1 for i,v in enumerate(q) if v>=H*H*.0042]),iterations=1),3]=0
    # atlas: body, then the arm crops to its right
    crops=[]; pad=5
    for i,l in layers:
        ys,xs=np.where(l[...,3]>8)
        if len(ys)==0: print('EMPTY',key,i); continue
        x0,x1,y0,y1=max(0,xs.min()-2),min(W,xs.max()+3),max(0,ys.min()-2),min(H,ys.max()+3); crops.append((i,x0,y0,l[y0:y1,x0:x1]))
    AW=W+pad*2; col=0; place=[]; x=W+pad*2; y=pad; cw=0; AH=H+pad*2
    for i,x0,y0,c in sorted(crops,key=lambda q:-q[3].shape[0]):
        h,w=c.shape[:2]
        if y+h+pad>AH and y>pad: x+=cw+pad; y=pad; cw=0
        place.append((i,x0,y0,c,x,y)); y+=h+pad; cw=max(cw,w)
    if place: AW=x+cw+pad
    AT=np.zeros((AH,AW,4),np.uint8); AT[pad:pad+H,pad:pad+W]=body
    for i,x0,y0,c,ax,ay in place: AT[ay:ay+c.shape[0],ax:ax+c.shape[1]]=c
    AT[...,:3]=bleed(AT)
    # ---- weights
    feet=rig['feet']; gx=rig['hip'][0]*kx; gy=H*.97
    if feet: gx=(feet[0][0]+feet[1][0])/2*kx; gy=max(feet[0][1],feet[1][1])*k+k*.08
    hip=P(rig['hip']); neck=P(rig['neck'])
    def weights(X,Y):
        n=len(X); C=np.zeros((n,8),np.float32)
        if feet:
            segs=[]
            for i,f in enumerate(feet): segs.append((i,P(f)))
            for q in rig.get('quad',[]): segs.append((0,P(q)))
            ds=[];ts=[]
            for i,f in segs:
                hx=f[0]+(hip[0]-f[0])*(.55 if len(segs)==2 else .15); hy=hip[1]
                t=np.clip((Y-hy)/max(1,f[1]-hy),0,1.15); lx=hx+(f[0]-hx)*np.clip(t,0,1)
                ds.append(np.abs(X-lx)); ts.append(t)
            ds=np.array(ds); sg=.55*k; g=np.exp(-(ds/sg)**2*1.0)+1e-6; far=np.exp(-(np.maximum(0,ds.min(0)-.55*k)/(.7*k))**2)
            g/=g.sum(0)
            for j,(i,f) in enumerate(segs): C[:,i]+=g[j]*ss(0,.8,ts[j])*far
        if kind==1:
            wl,wr=rig['wx']; C[:,2]=np.clip((wl*kx-X)/(wl*kx),0,1); C[:,3]=np.clip((X-wr*kx)/(W-wr*kx),0,1)
        hd=rig.get('head')
        if hd: C[:,4]=ss(hd[2]*1.25*k,hd[2]*.55*k,np.hypot((X-hd[0]*kx),(Y-hd[1]*k)))
        elif rig.get('puff'): q=rig['puff']; C[:,4]=ss(q[2]*1.3*k,q[2]*.3*k,np.hypot(X-q[0]*kx,Y-q[1]*k))
        else: C[:,4]=ss(neck[1]+.35*k,neck[1]-.45*k,Y)
        fm=((feet[0][0]+feet[1][0])/2*kx if feet else hip[0]); ax=np.interp(Y,[neck[1],max(neck[1]+1,gy)],[neck[0],fm])
        d=np.abs(X-ax)/(1.55*k); low=ss(neck[1]-.6*k,gy,Y); s=ss(.75,2.2,d)*(.25+.75*low)
        if feet: s*=1-np.clip(C[:,0]+C[:,1],0,1)*.8
        s=np.where(Y<neck[1]-.6*k,ss(1.0,2.4,d)*.35,s)
        if rig.get('flame'): s=np.maximum(s,ss(gy,0,Y)**1.3*.9*ss(.0,1.1,d+ss(neck[1]+k,0,Y)))
        if rig.get('aura'): s=np.maximum(s,ss(1.5,2.6,d)*.8)
        if kind in (1,2,3): s*=.2
        if hd or rig.get('quad') is not None or rig.get('puff'): s*=.35
        C[:,5]=s
        hw=np.where(Y<neck[1],2.0*k,1.7*k); u=np.clip((X-ax)/hw,-1.6,1.6)
        z=np.where(np.abs(u)<1,np.cos(u*np.pi/2),-(np.abs(u)-1)*.6)*np.where(Y<neck[1],1.0,.75)
        C[:,6]=np.clip(.5+z*.5,0,1)
        C[:,7]=0
        return C
    V=[];UV=[];CC=[];I=[]
    def grid(c,x0,y0,ax,ay,nx,ny,li,base):
        h,w=c.shape[:2]; al=c[...,3]
        xs=np.linspace(0,w,nx+1); ys=np.linspace(0,h,ny+1); gxv,gyv=np.meshgrid(xs,ys); X=(gxv+x0).ravel(); Y=(gyv+y0).ravel()
        C=weights(X,Y)
        if li>=0:
            sx,sy=sh[li]; Cs=weights(np.array([sx]),np.array([sy]))[0]
            C[:]=Cs; C[:,0:4]=0; C[:,2+li]=1; C[:,5]=0
            C[:,7]=np.clip(np.hypot(X-sx,Y-sy)/max(1,lens[li] or H*.4),0,1)
            C[:,6]=np.clip(Cs[6]+.12,0,1)
        used=np.zeros(len(X),bool); q=[]
        for j in range(ny):
            for i in range(nx):
                if al[int(ys[j]):int(math.ceil(ys[j+1])),int(xs[i]):int(math.ceil(xs[i+1]))].max(initial=0)>6:
                    a0=j*(nx+1)+i; b0=a0+1; c0=a0+nx+1; d0=c0+1; q+=[a0,b0,d0,a0,d0,c0]; used[[a0,b0,c0,d0]]=True
        mp=np.cumsum(used)-1+len(V)
        for t in np.where(used)[0]:
            V.append(((X[t]-gx)/2.,(Y[t]-gy)/2.)); UV.append(((X[t]-x0+ax)/AW,(Y[t]-y0+ay)/AH)); CC.append(C[t])
        I.extend(int(mp[t]) for t in q)
    grid(body,0,0,pad,pad,12,18,-1,0)
    for i,x0,y0,c,ax,ay in place:
        grid(c,x0,y0,ax,ay,max(2,min(5,round(c.shape[1]/(k*.9)))),max(2,min(6,round(c.shape[0]/(k*.9)))),i,0)
    rel=lambda p:((p[0]-gx)/2.,(p[1]-gy)/2.) if p else (0.,0.)
    # facts: height, half width, pivots, rest angles, lengths, kind, scale unit
    top=np.where(a>60)[0].min()
    info=[(gy-0)/2.,W/2.,*rel(sh[0]),*rel(sh[1]),*rel(neck),*rel(hip),tips[0],tips[1],lens[0]/2.,lens[1]/2.,float(kind),float(len(layers)),1.0 if any(i==0 for i,_ in layers) else 0.,1.0 if any(i==1 for i,_ in layers) else 0.,(gy-top)/2.,.17*H/2.*(.8 if rig.get('aura') else 1.),2.6 if rig.get('flame') else 1.25 if rig.get('aura') else 1.]
    return AT,V,UV,CC,I,info
def main(only=None,out=WORK+'out'):
    os.makedirs(out,exist_ok=True); blob=[]
    for key in R:
        hi=WORK+'hi/%s.png'%key
        if not os.path.exists(hi) or (only and key not in only): continue
        AT,V,UV,CC,I,info=bake(key,hi,R[key]); save(out+'/'+key.replace('/','_')+'.png',AT)
        n=key.encode(); b=struct.pack('<B',len(n))+n+struct.pack('<HHB',len(V),len(I),len(info))+struct.pack('<%df'%len(info),*info)
        b+=np.clip(np.round(np.array(V)*32),-32767,32767).astype('<i2').tobytes()+np.round(np.array(UV)*65535).astype('<u2').tobytes()
        C=np.clip(np.round(np.array(CC)*255),0,255).astype(np.uint8); b+=C[:,:4].tobytes()+C[:,4:].tobytes()+np.array(I,'<u2').tobytes()
        blob.append(b); print(key,AT.shape,len(V),len(I)//3,flush=True)
    open(out+'/rigs.bin','wb').write(struct.pack('<4sH',b'RIG1',len(blob))+b''.join(blob))
if __name__=='__main__': main(set(sys.argv[1:]) or None)
