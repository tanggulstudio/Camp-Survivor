# icons.py — round skill and button medallions built from the game's own painted art on class-coloured plates
from paths import GAME,WORK,FONTS,ESR
import cairocffi as cairo, numpy as np, cv2, math, os
from up import load, A
from install import put
import qa, glob
S=168; C=S/2; R=74
HI=WORK+'hi/'
def art(p):
    if p.startswith('@'): return load(HI+p[1:]+'.png')
    return load(A+p+'.png')
def trim(o):
    ys,xs=np.where(o[...,3]>14); return o[ys.min():ys.max()+1,xs.min():xs.max()+1]
def inner(o):                                   # the picture inside an illustrated card, without its frame
    h,w=o.shape[:2]; m=int(w*.09); return o[m:h-m,m:w-m]
def over(b,o,cx,cy,al=1.):
    h,w=o.shape[:2]; x0,y0=int(round(cx-w/2)),int(round(cy-h/2)); X0,Y0=max(0,x0),max(0,y0); X1,Y1=min(S,x0+w),min(S,y0+h)
    if X1<=X0 or Y1<=Y0: return
    o=o[Y0-y0:Y1-y0,X0-x0:X1-x0].astype(np.float32); a=o[...,3:]/255.*al; b[Y0:Y1,X0:X1]=b[Y0:Y1,X0:X1]*(1-a)+o[...,:3]*a
def fit(o,size,rot=0,flip=False,crop=None):
    if crop: h,w=o.shape[:2]; o=o[int(crop[1]*h):int(crop[3]*h),int(crop[0]*w):int(crop[2]*w)]
    o=trim(o); 
    if flip: o=o[:,::-1]
    s=size/max(o.shape[:2]); pm=o.astype(np.float32); pm[...,:3]*=pm[...,3:]/255.
    h,w=o.shape[:2]; d=int(math.hypot(h,w)*s)+4; M=cv2.getRotationMatrix2D((w/2,h/2),rot,s); M[0,2]+=d/2-w/2; M[1,2]+=d/2-h/2
    q=cv2.warpAffine(pm if s>.5 else pm,M,(d,d),flags=cv2.INTER_AREA if s<1 else cv2.INTER_CUBIC); q=np.clip(q,0,255); al=np.maximum(q[...,3:],1e-3)/255.
    q[...,:3]=np.clip(q[...,:3]/al,0,255); return q.astype(np.uint8)
def hexc(h): h=h.lstrip('#'); return np.array([int(h[i:i+2],16) for i in (0,2,4)],float)
yy,xx=np.mgrid[0:S,0:S]; D=np.hypot(xx-C+.5,yy-C+.5)
def plate(c1,c2):
    d=np.hypot(xx-C,yy-C*.78)/R; t=np.clip(d,0,1.25)[...,None]/1.25
    b=hexc(c1)*(1-t)+hexc(c2)*t; ang=np.arctan2(yy-C,xx-C); ray=(.5+.5*np.sin(ang*14+.6))*np.clip(1-np.abs(d-.55)/.6,0,1); b=b*(1+.10*ray[...,None]); return np.clip(b,0,255).astype(np.float32)
def ring(kind):
    sf=cairo.ImageSurface(cairo.FORMAT_ARGB32,S*2,S*2); c=cairo.Context(sf); c.scale(2,2)
    pal={'gold':('#fff0b8','#e0a63c','#7a4a14'),'bronze':('#e8c9a0','#a87844','#4e3018'),'steel':('#e2ebf2','#8796a6','#36424e'),'ult':('#fff6cc','#ffbf3a','#8a4a0a')}[kind]
    def rgb(h): return tuple(hexc(h)/255.)
    c.set_line_width(12); c.arc(C,C,R,0,7); c.set_source_rgba(.05,.03,.02,.95); c.stroke()
    g=cairo.LinearGradient(C-R,C-R,C+R,C+R); g.add_color_stop_rgb(0,*rgb(pal[0])); g.add_color_stop_rgb(.45,*rgb(pal[1])); g.add_color_stop_rgb(1,*rgb(pal[2]))
    c.set_source(g); c.set_line_width(7.5); c.arc(C,C,R,0,7); c.stroke()
    g=cairo.LinearGradient(C-R,C-R,C+R,C+R); g.add_color_stop_rgb(0,*rgb(pal[2])); g.add_color_stop_rgb(1,*rgb(pal[0])); c.set_source(g); c.set_line_width(1.6); c.arc(C,C,R-4.2,0,7); c.stroke()
    if kind=='ult':
        for a in (-90,0,90,180):
            r=math.radians(a); x,y=C+math.cos(r)*R,C+math.sin(r)*R
            c.save(); c.translate(x,y); c.rotate(r+math.pi/4); c.rectangle(-7.5,-7.5,15,15); c.set_source_rgb(*rgb('#3a1c06')); c.fill(); c.rectangle(-5.6,-5.6,11.2,11.2); g=cairo.LinearGradient(-6,-6,6,6); g.add_color_stop_rgb(0,1,.95,.75); g.add_color_stop_rgb(1,.95,.42,.12); c.set_source(g); c.fill(); c.restore()
    a=np.frombuffer(sf.get_data(),np.uint8).reshape(S*2,S*2,4).astype(np.float32); a=cv2.resize(a,(S,S),interpolation=cv2.INTER_AREA); al=np.maximum(a[...,3:],1e-3)/255.
    return np.dstack([np.clip(a[...,2::-1]/al,0,255),a[...,3]]).astype(np.uint8)
def medal(name,c1,c2,layers,glow=None,kind='bronze',folder='skill'):
    b=plate(c1,c2)
    if glow is not None:
        g=np.clip(1-np.hypot(xx-C,yy-C)/(R*.95),0,1)[...,None]**1.6; b=b*(1-g*.55)+hexc(glow)*g*.55+b*g*.1
    for l in layers:
        p,size=l[0],l[1]; dx,dy=(l[2] if len(l)>2 else 0),(l[3] if len(l)>3 else 0); o=l[4] if len(l)>4 else {}
        im=o['im'] if 'im' in o else art(p)
        if 'card' in o: im=inner(im); im=cv2.resize(im,(int(size),int(size)),interpolation=cv2.INTER_AREA if size<im.shape[0] else cv2.INTER_CUBIC); im=im.copy(); im[...,3]=255
        else: im=fit(im,size,o.get('rot',0),o.get('flip',False),o.get('crop'))
        if 'mul' in o: im=im.copy(); im[...,:3]=np.clip(im[...,:3]*np.array(o['mul']),0,255).astype(np.uint8)
        if 'card' not in o and o.get('sh',1):
            s=im.copy(); s[...,:3]=0; s[...,3]=cv2.GaussianBlur(s[...,3],(0,0),3); over(b,s,C+dx+2,C+dy+4,.55)
        over(b,im,C+dx,C+dy,o.get('a',1.))
    e=np.clip((D-R*.62)/(R*.38),0,1)[...,None]; b=b*(1-.50*e**2)
    gl=np.clip(1-np.hypot((xx-C)/(R*.80),(yy-C*.44)/(R*.42)),0,1)[...,None]; b=b+255*gl*.13                      # a soft shine on top
    out=np.dstack([np.clip(b,0,255),np.clip((R-D)*255,0,255)]).astype(np.float32)
    r=ring(kind); al=r[...,3:]/255.; ba=out[...,3:]/255.; o_a=al+ba*(1-al); rgb=(r[...,:3]*al+out[...,:3]*ba*(1-al))/np.maximum(o_a,1e-3)
    put(np.dstack([rgb,o_a*255]).clip(0,255).astype(np.uint8),'assets/ui/%s/%s.png'%(folder,name),1,.92)
AT='fx/attack/'
card=dict(card=1)
SK=dict(
 charge=('#e0634a','#4a1210',[(AT+'slash_white',120,-18,6,dict(rot=30,a=.6)),('i/boots',84,6,8)],'#ffb27a'),
 skewer=('#c0473a','#3a0e0c',[('i/sword',128,0,0,dict(rot=0)),(AT+'spark',60,34,-34)],'#ffd0a0'),
 warcry=('#d86a3a','#46160c',[('relic/drum',150,0,0,card)],None),
 judgment=('#ffe08a','#6a3a10',[('fx/holy',150,0,16),('i/sword2',112,0,-10,dict(rot=-138))],'#fff2b0'),
 rain=('#5fae5a','#12331a',[('fx/arrows',146,0,-14,dict(rot=-22)),('fx/arrows',110,10,34,dict(rot=-22))],None),
 pierce=('#4f9a54','#10301a',[(AT+'arrow',134,0,0)],'#ffe6a0'),
 snipe=('#4a8a50','#0e2a18',[('aug/crit',150,0,0,card)],None),
 arrowstorm=('#7ac86a','#103a1c',[('aug/multi',150,0,0,card),('fx/arrows',120,0,-30,dict(a=.85))],None),
 mine=('#e0a040','#40240a',[('relic/keg',150,0,0,card),(AT+'spark',62,24,-34)],None),
 drone=('#d8b060','#3c2a10',[('relic/stormcore',150,0,0,card)],None),
 overclock=('#f0b040','#4a2a08',[('fx/bolt',150,0,-6),('b/workshop',84,2,28)],'#ffe88a'),
 orbital=('#ff9a40','#4a1808',[('fx/firering',150,0,34),(AT+'fireball',108,-4,-16,dict(rot=-20))],'#ffce7a'),
 gobsum=('#8ac04a','#1e3410',[('@en/goblin',120,0,8)],None),
 gobbomb=('#a0a03a','#34280c',[('relic/keg',150,0,0,card)],None),
 gobhorde=('#7ab044','#1a300e',[('@en/goblin',78,-30,-12),('@en/goblin',78,30,-12,dict(flip=1)),('@en/goblin',98,0,20)],None),
 gobking=('#d8c040','#3a2a08',[('@en/chief',134,0,8),('aug/midas',44,2,-48,dict(crop=(.2,.18,.82,.72),sh=0))],'#ffe88a'),
 coinshot=('#f0c84a','#4a300a',[(AT+'coin',118,0,0)],'#fff0a0'),
 hire=('#d0a850','#382408',[('@mate/war_2',128,-4,14)],None),
 bribe=('#e0b040','#40280a',[('aug/gold',150,0,0,card)],None),
 goldrain=('#ffe070','#5a380a',[('fx/coins',150,0,-20),('i/gold',88,0,28)],'#fff6b0'),
 rage=('#e04030','#3a0808',[('relic/mask',150,0,0,card)],None),
 whirl=('#c02a2a','#2c0606',[(AT+'slash_red',116,-18,-8),(AT+'slash_red',116,18,10,dict(rot=180))],'#ff9a7a'),
 bloodlust=('#b01e2a','#2a0408',[('aug/leech',150,0,0,card)],None),
 ragnarok=('#ff6a30','#3e0a06',[('fx/firering',156,0,30),(AT+'axe',118,0,-6)],'#ffb060'),
 wolfform=('#8ab0a4','#1c302c',[('@en/wolf',132,-4,6)],None),
 bearform=('#a07a50','#2c1c10',[('@en/yeti',132,0,10,dict(mul=(.72,.5,.33)))],None),
 thornfield=('#5a9a5a','#14301a',[('relic/thorn',150,0,0,card)],None),
 dragonform=('#ff7a4a','#3e0c0a',[('@en/dragon',150,0,8)],'#ffb27a'),
 summon=('#9a78e0','#221444',[('@en/snowwolf',132,-2,6)],'#b0a0ff'),
 sgolem=('#a08ac0','#241a3a',[('@en/golem',128,0,10)],None),
 sfairy=('#e0a0e0','#3a1a48',[('@en/wisp',116,0,2,dict(mul=(1.5,.95,1.3)))],'#ffd0ff'),
 legion=('#b088ff','#241048',[('fx/rune',156,0,30),('@en/golem',84,-26,-8),('@en/snowwolf',82,28,12),('@en/wisp',52,18,-38)],'#d0b0ff'),
 heal=('#f0dca0','#5a4a22',[('aug/hp',150,0,0,card)],None),
 holybolt=('#ffeeb0','#5e4a1a',[('fx/holy',150,0,22),(AT+'holy_orb',92,0,-16)],'#ffffff'),
 sanctuary=('#f6e2a8','#52421c',[('fx/holy',156,0,12,dict(rot=0)),('b/altar',92,0,0)],'#fff6d0'),
 divine=('#fff2c0','#6a4e18',[('fx/holy',160,0,28),('relic/heart',150,0,0,dict(card=1,a=.0)),('i/ember',84,0,-8,dict(mul=(1.2,1.6,2.2)))],'#ffffff'),
 iceshard=('#8ad4ff','#123a5c',[(AT+'ice_shard',132,0,0)],'#d8f4ff'),
 blizzard=('#a8dcff','#1a3e62',[('fx/frostring',150,0,20),('fx/ice',116,0,-14)],'#e8faff'),
 frostnova=('#7ac8f8','#0e3050',[('fx/ice',148,0,0)],'#ffffff'),
 glacier=('#b8ecff','#143c60',[('relic/frost',150,0,0,card),('fx/ice',120,0,34)],None),
 spark=('#a0a8ff','#1c1c50',[('fx/bolt',150,0,0)],'#dadcff'),
 chainbolt=('#98a4ff','#181a4c',[('aug/bounce',150,0,0,card)],None),
 thunder=('#8a98f0','#141844',[('aug/storm',150,0,0,card)],None),
 overload=('#b8b4ff','#1e1658',[('relic/stormcore',150,0,0,card)],None),
 shadow=('#7a6a9a','#16101e',[(AT+'shadow_dagger',134,0,0)],'#a080e0'),
 venomblade=('#7ab04a','#16240e',[(AT+'dagger',112,-10,-10),('relic/vial',150,0,0,dict(card=1,a=0)),('fx/poison',110,8,30)],None),
 smokebomb=('#8a8a9a','#1c1c24',[(AT+'ground_crack',150,0,4)],None),
 execute=('#a04060','#1a0812',[(AT+'dagger',116,-14,0),(AT+'dagger',116,14,0,dict(flip=1)),(AT+'crit_burst',54,0,-4)],'#ff7a8a'),
 hymn=('#f09ac8','#4a1a3a',[(AT+'notes',122,0,0)],'#ffd8f0'),
 lullaby=('#9a8ae0','#201a4a',[('relic/moon',150,0,0,card)],None),
 march=('#f0a080','#4a2020',[('relic/drum',150,0,0,card)],None),
 encore=('#ffb8e0','#4c1440',[('aug/echo',150,0,0,card),(AT+'notes',64,34,-34)],None),
 fireball=('#ff9a40','#4a1408',[(AT+'fireball',128,0,0)],'#ffe0a0'),
 inferno=('#ff8030','#420e06',[('fx/firering',156,0,24),('aug/goldfire',150,0,0,dict(card=1,a=0)),('i/ember',84,0,-10)],'#ffc070'),
 emberwall=('#f07a30','#3a1208',[('aug/core',150,0,0,card)],None),
 sunfall=('#ffd060','#5a1c08',[('fx/fireball',132,0,2,dict(rot=-40)),(AT+'holy_orb',74,24,-26,dict(a=.9))],'#fff0b0'),
 fan=('#8a68c8','#180e2c',[(AT+'dagger',92,-26,-6,dict(rot=62)),(AT+'dagger',92,26,-6,dict(rot=-28)),(AT+'dagger',98,0,-12,dict(rot=17))],'#b090ff'),
 clone=('#7a5ab8','#160c28',[('@cls/shadow_2',112,-22,6,dict(a=.55)),('@cls/shadow_2',112,22,6,dict(a=.55,flip=1)),('@cls/shadow_2',128,0,10)],None),
 eclipse=('#6a40b0','#0c0618',[('fx/void',150,0,0)],'#a070ff'),
 midas=('#ffd850','#4e340a',[('aug/deal',150,0,0,dict(card=1,mul=(1.25,1.3,.7)))],None),
 treasury=('#ffe880','#58380a',[('i/chest',116,0,8),('fx/coins',130,0,-34)],'#fff6c0'),
 packcall=('#b08a5a','#2c1c0e',[('@en/wolf',84,-30,-10),('@en/wolf',84,30,-10,dict(flip=1)),('@en/wolf',100,0,22)],None),
 roar=('#c88a4a','#301a0a',[('relic/fang',150,0,0,card)],None),
 primal=('#ffb050','#40200a',[('@en/lord_wolf',138,0,6,dict(mul=(1.25,.95,.6)))],'#ffd890'),
)
ULT={'judgment','arrowstorm','orbital','gobking','goldrain','ragnarok','dragonform','legion','divine','glacier','overload','execute','encore','sunfall','eclipse','treasury','primal'}
def glyph(fn):
    """a drawn sign (cairo, 168 px) as an art layer"""
    sf=cairo.ImageSurface(cairo.FORMAT_ARGB32,S,S); c=cairo.Context(sf); c.translate(C,C); fn(c)
    a=np.frombuffer(sf.get_data(),np.uint8).reshape(S,S,4).astype(np.float32); al=np.maximum(a[...,3:],1e-3)/255.; return np.dstack([np.clip(a[...,2::-1]/al,0,255),a[...,3]]).astype(np.uint8)
def paint(c,w=5):
    c.set_line_join(cairo.LINE_JOIN_ROUND); c.set_line_width(w); c.set_source_rgb(.10,.06,.03); c.stroke_preserve()
    g=cairo.LinearGradient(0,-50,0,50); g.add_color_stop_rgb(0,1,.97,.86); g.add_color_stop_rgb(1,.86,.70,.44); c.set_source(g); c.fill()
def gear(c):
    n=8
    for k in range(n*4):
        a=2*math.pi*k/(n*4)-.1; r=50 if k%4 in (1,2) else 37; (c.line_to if k else c.move_to)(math.cos(a)*r,math.sin(a)*r)
    c.close_path(); c.new_sub_path(); c.arc_negative(0,0,16,7,0); c.close_path(); paint(c,7)
def ff(n):
    def f(c):
        w=34 if n==2 else 44; x0=-w*n/2+ (4 if n==2 else 6)
        for k in range(n):
            x=x0+k*w; c.move_to(x,-34); c.line_to(x+w+4,0); c.line_to(x,34); c.close_path(); paint(c,7)
    return f
def people(c):
    for x,y,s in ((-26,-4,.82),(26,-4,.82),(0,6,1.)):
        c.arc(x,y-20*s,15*s,0,7); c.close_path(); paint(c,7); c.move_to(x-25*s,y+34*s); c.curve_to(x-25*s,y-4*s,x+25*s,y-4*s,x+25*s,y+34*s); c.close_path(); paint(c,7)
def lock(c):
    c.new_path(); c.set_line_width(17); c.set_source_rgb(.10,.06,.03); c.arc(0,-14,22,math.pi,0); c.stroke(); c.set_line_width(9); c.set_source_rgb(.86,.82,.74); c.arc(0,-14,22,math.pi,0); c.stroke()
    c.rectangle(-34,-14,68,52); paint(c,7); c.arc(0,8,8,0,7); c.set_source_rgb(.15,.09,.05); c.fill(); c.rectangle(-3.5,8,7,17); c.fill()
def menu(c):
    for y in (-26,0,26): c.rectangle(-36,y-7,72,14); paint(c,6)
def cross(c):
    c.rotate(math.pi/4)
    c.move_to(-9,-42);
    for x,y in ((9,-42),(9,-9),(42,-9),(42,9),(9,9),(9,42),(-9,42),(-9,9),(-42,9),(-42,-9),(-9,-9)): c.line_to(x,y)
    c.close_path(); paint(c,7)
def flag(c):
    c.rectangle(-34,-46,9,94); paint(c,6); c.move_to(-25,-44); c.curve_to(0,-56,14,-30,42,-42); c.line_to(42,-4); c.curve_to(14,8,0,-18,-25,-6); c.close_path(); paint(c,6)
def steps(c):
    c.move_to(-44,14); c.line_to(6,14); c.line_to(6,-10+44); c.line_to(48,0); c.line_to(6,-34); c.line_to(6,-14); c.line_to(-44,-14); c.close_path(); paint(c,7)
if __name__=='__main__':
    for n,(c1,c2,l,g) in SK.items(): medal(n,c1,c2,l,g,'ult' if n in ULT else 'bronze')
    G=lambda fn:('',104,0,0,dict(im=glyph(fn)))
    B='#4a5a50','#141c18'
    U=dict(night=('#5a6ac0','#10143a',[('aug/h_moon',156,0,0,card)],None,'gold'), risk=('#a03a3a','#220808',[('relic/mask',150,0,0,card)],None,'bronze'),
      fast1=(*B,[G(ff(1))],None,'steel'), fast2=('#c0803a','#30180a',[G(ff(2))],None,'gold'), cls=('#7a5a3a','#22160c',[('aug/guard',150,0,0,card)],None,'steel'),
      bag=('#7a5a3a','#22160c',[('i/chest',108,0,2)],None,'steel'), gear=(*B,[G(gear)],None,'steel'), team=('#4a6a90','#101c2c',[G(people)],None,'steel'),
      bomb=('#a05a30','#2a1008',[('relic/keg',150,0,0,card)],None,'bronze'), shop=('#8a5a3a','#24140a',[('@b/store',118,0,0)],None,'steel'), lock=('#3a403c','#121614',[G(lock)],None,'steel'),
      menu=(*B,[G(menu)],None,'steel'), close=('#8a3a30','#260c08',[G(cross)],None,'steel'), fire=('#ff9a40','#3a1408',[('aug/core',150,0,0,card)],None,'gold'),
      o_follow=('#5a8a5a','#12241a',[G(steps)],None,'steel'), o_hold=('#8a7a4a','#241e0e',[G(flag)],None,'steel'), o_fire=('#c0703a','#2e140a',[('aug/core',150,0,0,card)],None,'steel'),
      sun=('#ffe08a','#c06a20',[(AT+'spark',118,0,0)],'#fff6c0','gold'), altar=('#7a5ab0','#1a0e30',[('i/ember',104,0,0)],'#ffb060','gold'), book=('#6a7a90','#141c28',[('i/scroll',104,0,0)],None,'gold'), star=('#ffd23a','#5a3a0a',[('aff/elite',160,0,0,dict(sh=0))],None,'gold'))
    for n,(c1,c2,l,g,k) in U.items(): medal(n,c1,c2,l,g,k,'ic')
    P=GAME+'assets/ui/'
    qa.sheet([P+'skill/%s.png'%n for n in SK]+[P+'ic/%s.png'%n for n in U],'ic2.png',14,132,140)
