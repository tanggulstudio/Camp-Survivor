import numpy as np, cv2
from scipy import ndimage as nd
from skimage.segmentation import watershed
from up import save, load, A
U='/mnt/user-data/uploads/'
src=load(U+'63614dfb-17_______________.png')
K=1.024
rows=[(0,248),(250,494),(498,748),(748,1000)]
C=[ [('warrior',72,180,302),('archer',440,560,690),('engineer',820,930,1050),('tamer',1200,1305,1425)],
    [('merchant',72,180,305),('berserker',445,560,680),('shifter',825,940,1050),('summoner',1195,1310,1420)],
    [('priest',70,180,303),('frostmage',445,565,682),('stormcaller',820,930,1050),('assassin',1195,1305,1425)],
    [('bard',70,180,300),('ember',435,555,680),None,('beast',1190,1300,1425)]]
for r,(y0,y1) in enumerate(rows):
    y0=int(y0*K);y1=min(1024,int(y1*K)); S=src[y0:y1]; a=S[...,3]
    cx=[];nm=[]
    for g in C[r]:
        g=g or ('_x',830,945,1060)
        for t in range(3): cx.append(int(g[1+t]*K)); nm.append('%s_%d'%(g[0],t+1))
    mask=a>10
    mk=np.zeros(a.shape,np.int32); H=a.shape[0]
    for i,x in enumerate(cx): mk[int(H*.25):int(H*.85),x-10:x+10]=i+1
    mk[~mask]=0
    lab=watershed(255-a.astype(np.int32),mk,mask=mask)
    # detached bits go to the nearest hero
    comp,n=nd.label(mask&(lab==0))
    if n:
        cms=nd.center_of_mass(mask,comp,range(1,n+1))
        for k,(yy,xx) in enumerate(cms): lab[comp==k+1]=1+int(np.argmin([abs(xx-c) for c in cx]))
    for i,n_ in enumerate(nm):
        if n_[0]=='_': continue
        m=lab==i+1; o=S.copy(); o[...,3]=np.where(m,o[...,3],0)
        ys,xs=np.where(o[...,3]>24); p=6
        X0,X1=xs.min(),xs.max()+1; Y0,Y1=ys.min(),ys.max()+1
        out=np.zeros((Y1-Y0+2*p,X1-X0+2*p,4),np.uint8); out[p:-p,p:-p]=o[Y0:Y1,X0:X1]
        save('raw/cls/%s.png'%n_,out)
def unwhite(rgb,body=None,hard=215,cream=150):
    im=rgb.astype(np.float32); mn=im.min(2); mx=im.max(2)
    # flood from the border through light pixels
    light=(mn>hard)&((mx-mn)<34); lb,_=nd.label(light)
    b=set(np.unique(np.concatenate([lb[0],lb[-1],lb[:,0],lb[:,-1]])))-{0}
    bg=np.isin(lb,list(b)); pure=(mn>246)&((mx-mn)<9); pl,pn=nd.label(pure)
    if pn:
        s=nd.sum(pure,pl,range(1,pn+1)); bg|=np.isin(pl,[i+1 for i,v in enumerate(s) if v>40])
    zone=nd.binary_dilation(bg,iterations=2)
    if body is not None:
        gl=(mx>236)&(mn>cream); seed=(~body)|bg
        g2,gn=nd.label(gl|seed); ids=set(np.unique(g2[seed]))-{0}; extra=np.isin(g2,list(ids))&body
        zone|=nd.binary_dilation(extra,iterations=1)
    al=np.clip(1-mn/255.,0,1)
    if body is not None: zone|=~body                      # outside the body everything is glow over white
    a=np.where(zone,np.clip(al*1.25,0,1),1.0); a[bg&(mn>247)]=0
    s=np.maximum(a,1e-3)[...,None]
    col=np.where(zone[...,None],np.clip(255-(255-im)/s,0,255),im)
    return np.dstack([col,a*255]).astype(np.uint8)
def trim(o,p=6):
    ys,xs=np.where(o[...,3]>20); o=o[ys.min():ys.max()+1,xs.min():xs.max()+1]
    out=np.zeros((o.shape[0]+2*p,o.shape[1]+2*p,4),np.uint8); out[p:-p,p:-p]=o; return out
def drop_specks(o,area=30):
    m=o[...,3]>24; lb,n=nd.label(nd.binary_dilation(m,iterations=2))
    if n:
        s=nd.sum(m,lb,range(1,n+1)); bad=[i+1 for i,v in enumerate(s) if v<area]; o[np.isin(lb,bad),3]=0
    return o
g=load(U+'cf92825d-Gemini_Generated_Image_w6v2mtw6v2mtw6v2.png')[...,:3]
H,W=g.shape[:2]
yy,xx=np.mgrid[0:H,0:W]
def poly(pts,sh):
    m=np.zeros(sh,np.uint8); cv2.fillPoly(m,[np.array(pts,np.int32)],1); return m>0
cells={'shadow_1':(60,80,440,410),'shadow_2':(450,30,840,412),'shadow_3':(842,0,1264,412),'goldking_1':(90,470,440,848),'goldking_2':(480,460,830,848),'goldking_3':(900,420,1264,848)}
bodies={'shadow_2':[(590,60),(740,60),(745,200),(770,270),(740,300),(745,395),(590,395),(590,300),(480,300),(480,200),(585,150)],
 'shadow_3':[(955,45),(1165,45),(1160,130),(1190,170),(1205,240),(1180,310),(1130,320),(1140,390),(985,390),(995,320),(940,310),(920,240),(950,170),(975,130)],
 'goldking_3':[(995,435),(1120,435),(1165,520),(1140,600),(1215,625),(1210,770),(1150,830),(1010,845),(990,770),(930,800),(960,690),(980,610),(985,520)]}
for n,(x0,y0,x1,y1) in cells.items():
    c=g[y0:y1,x0:x1]; b=None
    if n in bodies: b=poly([(px-x0,py-y0) for px,py in bodies[n]],c.shape[:2])
    save('raw/cls/%s.png'%n,trim(drop_specks(unwhite(c,b))))
g=load(U+'b85c8255-Gemini_Generated_Image_41aiu141aiu141ai.png')[...,:3]; H,W=g.shape[:2]
bod={(2,1):[(620,580),(705,580),(745,700),(760,745),(745,840),(740,848),(590,848),(590,800),(545,780),(600,690)],
     (2,2):[(1010,600),(1130,600),(1140,690),(1190,700),(1165,848),(960,848),(980,770),(1010,700)]}
for r,ro in enumerate(('war','arc','heal')):
    for c in range(3):
        x0,x1,y0,y1=c*W//3,(c+1)*W//3,r*H//3,(r+1)*H//3
        if r==0 and c==2: y1+=0
        cell=g[y0:y1,x0:x1]; b=None
        if (r,c) in bod: b=poly([(px-x0,py-y0) for px,py in bod[(r,c)]],cell.shape[:2])
        if (r,c) in ((2,1),(2,2)):                         # the staff is solid too
            sx=[(735,600),(790,600),(775,700),(745,835),(725,835),(735,700)] if c==1 else [(1155,580),(1218,580),(1212,650),(1190,700),(1165,838),(1145,838),(1165,650)]
            b|=poly([(px-x0,py-y0) for px,py in sx],cell.shape[:2])
        o=drop_specks(unwhite(cell,b),40)
        # bits of the row above / below
        m=o[...,3]>24; lb,n=nd.label(m)
        s=nd.sum(m,lb,range(1,n+1)); big=int(np.argmax(s))+1
        for k in range(1,n+1):
            ys=np.where(lb==k)[0]
            if k!=big and (ys.max()<14 or ys.min()>cell.shape[0]-14): o[lb==k,3]=0
        save('raw/mate/%s_%d.png'%(ro,c+1),trim(o))
# monsters: drop bits of a neighbour at the picture's edge
import glob,os
keep_all={'cinder','wisp','abyss','totem','shard','lord_shard','frost','hydra','lord_toad','snowwolf','lord_wolf','yeti','flame'}
for f in sorted(glob.glob(A+'en/*.png')):
    n=os.path.basename(f)[:-4]; o=load(f); m=o[...,3]>24; lb,k=nd.label(m,np.ones((3,3))); s=nd.sum(m,lb,range(1,k+1)); big=int(np.argmax(s))+1; h,w=m.shape
    for i in range(1,k+1):
        ys,xs=np.where(lb==i)
        if i!=big and s[i-1]<220 and (xs.min()<=4 or xs.max()>=w-5 or ys.max()>=h-5 or ys.min()<=3):
            o[lb==i,3]=0; print('drop',n,int(s[i-1]),(xs.min(),ys.min()))
    save('raw/en/%s.png'%n,trim(o,4))
