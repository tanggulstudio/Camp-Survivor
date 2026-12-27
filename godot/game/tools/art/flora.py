# flora.py — small plants and stones for the ground, drawn like the painted trees: dark outline, two tones, light from the upper left
import cairocffi as cairo, numpy as np, cv2, math
from install import put
S=144
def rgb(h): h=h.lstrip('#'); return tuple(int(h[i:i+2],16)/255 for i in (0,2,4))
class P:
    def __init__(s): s.sf=cairo.ImageSurface(cairo.FORMAT_ARGB32,S*2,S*2); s.c=cairo.Context(s.sf); s.c.scale(2,2); s.c.set_line_join(cairo.LINE_JOIN_ROUND); s.c.set_line_cap(cairo.LINE_CAP_ROUND)
    def shape(s,path,c0,c1,y0,y1,ol='#1c2418',w=2.6):
        c=s.c; path(c); c.set_source_rgb(*rgb(ol)); c.set_line_width(w*2); c.stroke_preserve(); g=cairo.LinearGradient(0,y0,0,y1); g.add_color_stop_rgb(0,*rgb(c0)); g.add_color_stop_rgb(1,*rgb(c1)); c.set_source(g); c.fill()
    def blade(s,x,y,h,b,w,c0,c1,ol='#1c2418'):
        def f(c): c.move_to(x-w/2,y); c.curve_to(x-w/2+b*.1,y-h*.5,x+b*.5-w*.2,y-h*.8,x+b,y-h); c.curve_to(x+b*.5+w*.5,y-h*.7,x+w*.7+b*.1,y-h*.4,x+w/2,y); c.close_path()
        s.shape(f,c0,c1,y-h,y,ol)
        c=s.c; c.move_to(x-w*.05,y-h*.1); c.curve_to(x+b*.1,y-h*.5,x+b*.45,y-h*.72,x+b*.85,y-h*.92); c.set_source_rgba(1,1,.85,.28); c.set_line_width(1.4); c.stroke()
    def ball(s,x,y,r,c0,c1,ol='#1c2418',sq=1.):
        c=s.c; c.save(); c.translate(x,y); c.scale(1,sq); c.arc(0,0,r,0,7); c.restore(); c.set_source_rgb(*rgb(ol)); c.set_line_width(4.4); c.stroke_preserve(); g=cairo.RadialGradient(x-r*.35,y-r*.4*sq,r*.1,x,y,r*1.1); g.add_color_stop_rgb(0,*rgb(c0)); g.add_color_stop_rgb(1,*rgb(c1)); c.set_source(g); c.fill()
    def poly(s,pts,c0,c1,ol='#1c2418',hi=None):
        def f(c):
            c.move_to(*pts[0]); [c.line_to(*q) for q in pts[1:]]; c.close_path()
        ys=[q[1] for q in pts]; s.shape(f,c0,c1,min(ys),max(ys),ol)
        if hi: c=s.c; c.move_to(*hi[0]); [c.line_to(*q) for q in hi[1:]]; c.close_path(); c.set_source_rgba(1,1,1,.30); c.fill()
    def glow(s,x,y,r,col,a=.5):
        g=cairo.RadialGradient(x,y,0,x,y,r); g.add_color_stop_rgba(0,*rgb(col),a); g.add_color_stop_rgba(1,*rgb(col),0); s.c.set_source(g); s.c.arc(x,y,r,0,7); s.c.fill()
    def save(s,rel):
        a=np.frombuffer(s.sf.get_data(),np.uint8).reshape(S*2,S*2,4).astype(np.float32); al=np.maximum(a[...,3:],1e-3)/255; o=np.dstack([np.clip(a[...,2::-1]/al,0,255),a[...,3]]).astype(np.uint8); ys,xs=np.where(o[...,3]>6); o=o[ys.min():ys.max()+1,xs.min():xs.max()+1]; k=.62; o=cv2.resize(o,None,fx=k,fy=k,interpolation=cv2.INTER_AREA); put(cv2.copyMakeBorder(o,3,0,3,3,cv2.BORDER_CONSTANT),rel,1,.9)
B=S-14
def tuft(p,n,h,c0,c1,sp=40,w=9,seed=1,ol='#1c2418',cx=S/2):
    r=np.random.default_rng(seed); xs=np.linspace(-1,1,n); o=np.argsort(-np.abs(xs)+r.uniform(-.2,.2,n)*0)
    for i in o: u=xs[i]; p.blade(cx+u*sp*.45,B+r.uniform(-3,2),h*(1-.38*abs(u))*r.uniform(.85,1.1),u*sp*r.uniform(.7,1.1),w*r.uniform(.85,1.15),c0,c1,ol)
def flower(p,x,y,h,b,col,cen='#ffd84a',r=6):
    c=p.c; c.move_to(x,y); c.curve_to(x,y-h*.5,x+b*.5,y-h*.8,x+b,y-h); c.set_source_rgb(*rgb('#1c2418')); c.set_line_width(6); c.stroke_preserve(); c.set_source_rgb(*rgb('#5a8a34')); c.set_line_width(3); c.stroke()
    for k in range(5): a=k*2*math.pi/5-.3; p.ball(x+b+math.cos(a)*r*1.05,y-h+math.sin(a)*r*1.05,r*.72,'#ffffff',col,'#2a2430')
    p.ball(x+b,y-h,r*.55,'#fff2a0',cen,'#5a3a10')
def shroom(p,x,y,h,r,c0,c1,dot='#fff4e0',ol='#2a1814'):
    p.shape(lambda c:(c.move_to(x-r*.28,y),c.curve_to(x-r*.2,y-h*.5,x-r*.25,y-h*.7,x-r*.25,y-h),c.line_to(x+r*.25,y-h),c.curve_to(x+r*.25,y-h*.7,x+r*.25,y-h*.4,x+r*.32,y),c.close_path()),'#fff0d8','#c8a888',y-h,y,ol)
    p.shape(lambda c:(c.move_to(x-r,y-h),c.curve_to(x-r*.95,y-h-r*1.25,x+r*.95,y-h-r*1.25,x+r,y-h),c.curve_to(x+r*.5,y-h+r*.22,x-r*.5,y-h+r*.22,x-r,y-h),c.close_path()),c0,c1,y-h-r,y-h+r*.2,ol)
    for dx,dy,q in ((-.45,-.42,.15),(.1,-.62,.18),(.52,-.32,.12)): p.c.arc(x+dx*r,y-h+dy*r,q*r,0,7); p.c.set_source_rgb(*rgb(dot)); p.c.fill()
def shard(p,x,y,h,w,t,c0,c1,ol):
    d=t*h; p.poly([(x-w/2,y),(x-w*.42+d*.75,y-h*.75),(x+d,y-h),(x+w*.45+d*.7,y-h*.68),(x+w/2,y)],c0,c1,ol,[(x-w*.34,y-3),(x-w*.28+d*.75,y-h*.72),(x+d*.95,y-h*.93),(x-w*.02+d*.4,y-h*.45),(x-w*.05,y-3)])
F='assets/region/%s/f%d.png'
def go(r,k,fn): p=P(); fn(p); p.save(F%(r,k))
g=('#a8d84a','#3f7a24')
go('forest',1,lambda p:tuft(p,7,62,*g,seed=1)); go('forest',2,lambda p:(tuft(p,6,50,'#8cc83e','#35701f',seed=2),flower(p,56,B,66,-12,'#d8e4ff'),flower(p,80,B,78,6,'#ffd8ec'),flower(p,94,B,54,14,'#fff0c0')))
go('forest',3,lambda p:(tuft(p,4,34,*g,sp=46,seed=3),shroom(p,58,B,30,22,'#ff7a5a','#b8281c'),shroom(p,92,B+2,18,14,'#ff8a62','#c0301e'))); go('forest',4,lambda p:tuft(p,9,84,'#b8e05a','#2f6a20',sp=54,w=8,seed=4))
def reeds(p):
    tuft(p,7,92,'#8a9a4a','#2e3e20',sp=30,w=8,seed=5)
    for x,h,b in ((58,104,-6),(82,118,5),(98,92,10)):
        c=p.c; c.move_to(x,B); c.line_to(x+b,B-h); c.set_source_rgb(*rgb('#1c2016')); c.set_line_width(6); c.stroke_preserve(); c.set_source_rgb(*rgb('#6a7a3a')); c.set_line_width(3); c.stroke(); p.shape(lambda c:(c.save(),c.translate(x+b,B-h+8),c.scale(.42,1),c.arc(0,0,15,0,7),c.restore()),'#a86a3a','#4a2a16',B-h-8,B-h+24,'#1e140c')
go('swamp',1,reeds); go('swamp',2,lambda p:tuft(p,8,54,'#7a8e4a','#26361e',sp=50,seed=6)); go('swamp',3,lambda p:(p.glow(66,B-40,44,'#7affc0',.35),shroom(p,60,B,42,18,'#9affd8','#2a8a7a','#eafff6','#12302c'),shroom(p,88,B,26,13,'#9affd8','#2a8a7a','#eafff6','#12302c'))); go('swamp',4,lambda p:tuft(p,5,40,'#8a8a4a','#3a3a20',sp=56,w=10,seed=7))
go('canyon',1,lambda p:tuft(p,8,56,'#f0cc7a','#9a6a2c',sp=48,w=7,seed=8,ol='#4a2a12'))
def cactus(p):
    def arm(x,y,h,w): p.shape(lambda c:(c.move_to(x-w/2,y),c.line_to(x-w/2,y-h+w/2),c.arc(x,y-h+w/2,w/2,math.pi,0),c.line_to(x+w/2,y),c.close_path()),'#9ac45a','#3f6e30',y-h,y,'#20301a')
    arm(46,B-34,30,14); p.poly([(46,B-40),(66,B-40),(66,B-27),(46,B-27)],'#7aa84a','#4a7a36','#20301a'); arm(94,B-46,34,14); p.poly([(74,B-52),(96,B-52),(96,B-39),(74,B-39)],'#7aa84a','#4a7a36','#20301a'); arm(70,B,92,26)
    for y in range(12,80,14):
        for x in (62,70,78): p.c.move_to(x-3,B-y); p.c.line_to(x+3,B-y-3); p.c.set_source_rgba(1,1,.85,.8); p.c.set_line_width(1.4); p.c.stroke()
    p.ball(70,B-94,7,'#ffd0e0','#e0508a','#4a1a2a')
go('canyon',2,cactus); go('canyon',3,lambda p:(p.ball(56,B-10,16,'#f0b088','#a85a3c','#4a2014',.75),p.ball(88,B-7,11,'#e8a078','#9a4e34','#4a2014',.75),tuft(p,4,30,'#e8c06a','#9a6a2c',sp=60,w=6,seed=9,ol='#4a2a12'))); go('canyon',4,lambda p:tuft(p,6,40,'#e0b860','#8a5a24',sp=60,w=7,seed=10,ol='#4a2a12'))
go('volcano',1,lambda p:(p.glow(72,B-14,40,'#ff7a2a',.45),p.ball(58,B-11,17,'#5a5058','#2a2228','#120c10',.75),p.ball(90,B-8,12,'#5a5058','#2a2228','#120c10',.75),[ (p.c.move_to(a,b),p.c.line_to(c_,d),p.c.set_source_rgb(*rgb('#ffa03a')),p.c.set_line_width(2.4),p.c.stroke()) for a,b,c_,d in ((48,B-16,58,B-8),(58,B-8,64,B-17),(86,B-12,93,B-5))]))
go('volcano',2,lambda p:tuft(p,6,58,'#5a4a4a','#1c1416',sp=52,w=6,seed=11,ol='#0c080a')); go('volcano',3,lambda p:(p.glow(72,B-30,52,'#ff6a20',.4),shard(p,58,B,50,20,-.2,'#ffb05a','#8a1e10','#2a0a08'),shard(p,86,B,38,17,.25,'#ff9a4a','#7a180e','#2a0a08'),shard(p,72,B+2,66,22,.02,'#ffc86a','#a02a12','#2a0a08'))); go('volcano',4,lambda p:tuft(p,5,34,'#6a5a56','#241a1a',sp=60,w=6,seed=12,ol='#0c080a'))
go('snow',1,lambda p:(tuft(p,7,52,'#f4fbff','#5a8a9a',sp=46,seed=13,ol='#2a4454'))); go('snow',2,lambda p:(shard(p,56,B,52,19,-.22,'#e8faff','#5aaad8','#1c4468'),shard(p,90,B,42,17,.25,'#e0f6ff','#4a9ad0','#1c4468'),shard(p,72,B+2,72,23,.03,'#ffffff','#6ab8e4','#1c4468')))
def berry(p):
    tuft(p,5,44,'#d8e8ea','#4a6a72',sp=54,w=6,seed=14,ol='#24363e')
    for x,y in ((52,44),(66,58),(80,50),(92,38),(72,38)): p.ball(x,B-y,6.5,'#ff9a9a','#c0202c','#4a0c14')
go('snow',3,berry); go('snow',4,lambda p:(p.ball(60,B-9,18,'#ffffff','#b8d8ec','#5a7a94',.62),p.ball(92,B-6,13,'#ffffff','#b8d8ec','#5a7a94',.62)))
go('abyss',1,lambda p:(p.glow(72,B-34,56,'#a05aff',.4),shard(p,56,B,48,18,-.25,'#e8c8ff','#6a2ab0','#1c0a34'),shard(p,90,B,38,16,.28,'#e0b8ff','#5a20a0','#1c0a34'),shard(p,72,B+2,70,21,.03,'#f4e0ff','#8038d0','#1c0a34'))); go('abyss',2,lambda p:tuft(p,7,66,'#9a6ad0','#24103e',sp=46,w=7,seed=15,ol='#10061c'))
go('abyss',3,lambda p:(p.glow(70,B-46,46,'#ff5ad0',.35),tuft(p,4,36,'#7a4ab0','#1e0c34',sp=50,w=7,seed=16,ol='#10061c'),shroom(p,70,B,46,18,'#ff9af0','#7a1c9a','#ffe8ff','#200a30'))); go('abyss',4,lambda p:tuft(p,5,38,'#8a5ac0','#241040',sp=58,w=7,seed=17,ol='#10061c'))
import qa,glob
from install import G
qa.sheet(sorted(glob.glob(G+'assets/region/*/f*.png')),'flora.png',8,150,150)
