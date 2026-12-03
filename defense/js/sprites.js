/* Defense: illustrated sprites for enemies, lords, bosses, town buildings, campfire and shop icons.
   Art: generated with ChatGPT (OpenAI image generation), sliced into img/en, img/b, img/i, img/fx.
   Every draw falls back to the original canvas art while an image is still loading or missing. */
const SPR={};
function sprImg(path){let im=SPR[path];if(!im){im=SPR[path]=new Image();im.src='img/'+path+'.png';}return im.complete&&im.naturalWidth?im:null}
const SPR_EN=['goblin','wolf','boar','archer','burrower','toad','bee','leafkin','sporebat','bat','mimic','shard','imp','magma','yeti','wisp','scorp','cinder','snowwolf','chief','hydra','golem','flame','frost','abyss'];
const SPR_LORD={boar:'lord_boar',wolf:'lord_wolf',toad:'lord_toad',crystal:'lord_shard'};
const SPR_LEFT={scorp:1,thief:1}; // sprites drawn facing left; the rest face right or forward
/* height in px per unit of enemy radius; bosses are a little shorter per radius because their radius is large */
const SPR_H={hydra:4.2,golem:4.2,flame:4.2,frost:4.4,abyss:4.6,bee:4.4,bat:4.4,sporebat:4.6,wisp:4.2};
const SPR_STYLE={bee:'fly',bat:'fly',sporebat:'fly',wisp:'float',cinder:'float',abyss:'float',frost:'float',toad:'hop',mimic:'hop',leafkin:'hop',wolf:'quad',boar:'quad',snowwolf:'quad',burrower:'quad',scorp:'quad',golem:'heavy',magma:'heavy',yeti:'heavy',hydra:'heavy',flame:'heavy',shard:'heavy'};
function sprStyle(e){if(e.totem)return 'static';if(e.fb==='crystal')return 'heavy';return SPR_STYLE[e.t]||'walk';}
function enemySpr(e){
  if(e.fb&&SPR_LORD[e.fb])return 'en/'+SPR_LORD[e.fb];
  if(e.totem)return 'en/totem';
  if(e.thief)return 'en/thief';
  return SPR_EN.includes(e.t)?'en/'+e.t:null;
}
{const _de=drawEnemy;drawEnemy=function(e,now){
  if(!S||!S.dc||e.dig||e.burrow||e.lair)return _de(e,now);
  const key=enemySpr(e),im=key&&sprImg(key);if(!im)return _de(e,now);
  const E=ET[e.t];if(!E)return _de(e,now);
  const r=E.r;if(typeof mvUpd==='function')mvUpd(e);
  const bs=ENEMY_BOSS_SCALE[e.t]||1,sz=e.sz||1,h=r*(SPR_H[e.t]||4.4)*bs*sz,w=h*im.naturalWidth/im.naturalHeight;
  // motion: phase from real distance moved, so steps match speed (also on clients in multiplayer)
  const dx=e.x-(e.spx??e.x),dy=e.y-(e.spy??e.y),dd=Math.hypot(dx,dy);e.spx=e.x;e.spy=e.y;
  const mv=dd>.05&&!e.totem;e.smv=(e.smv||0)+((mv?1:0)-(e.smv||0))*.15;e.sph=(e.sph||0)+dd*.22+(mv?0:.0);
  const c=Math.abs(dx)>.08?Math.sign(dx):Math.cos(e.face||0);if(Math.abs(c)>.25)e.sdir=c<0?-1:1;
  const want=(e.sdir||1)*(SPR_LEFT[e.totem?'totem':e.thief?'thief':e.t]?-1:1);e.sflip=(e.sflip??want)+(want-(e.sflip??want))*.25; // turn by squeezing, not snapping
  const st=sprStyle(e),ph=e.sph,m=e.smv,t=now/1000+(e.id||0)*.37;
  let lift=0,rot=0,sx=1,sy=1,lean=0;
  if(st==='fly'){lift=7+Math.sin(t*3.2)*3;const fl=Math.sin(t*(e.t==='bee'?40:18));sx=1+fl*.06;sy=1-fl*.08;rot=Math.sin(t*2)*.06+(mv?.1*Math.sign(dx||1)*-.0:0);}
  else if(st==='float'){lift=4+Math.sin(t*2.4)*3;rot=Math.sin(t*1.7)*.05;sx=1+Math.sin(t*3)*.03;sy=1-Math.sin(t*3)*.03;}
  else if(st==='hop'){const hp=(ph*.55)%1,arc=Math.sin(hp*Math.PI);lift=m*arc*9;const land=m*Math.max(0,1-hp*6)*.15;sx=1+land-arc*m*.05;sy=1-land+arc*m*.07;if(!mv){const br=Math.sin(t*2.2)*.03;sx+=br;sy-=br;}}
  else if(st==='quad'){const g=Math.sin(ph);lift=m*Math.abs(g)*3.5;rot=m*g*.06;lean=m*.08;sx=1+m*Math.abs(Math.cos(ph))*.05;sy=1-m*Math.abs(Math.cos(ph))*.04;if(!mv){const br=Math.sin(t*2)*.02;sy+=br;}}
  else if(st==='heavy'){const g=Math.sin(ph*.6);lift=m*Math.abs(g)*2;rot=m*g*.05;const stomp=m*Math.max(0,1-Math.abs(g)*4)*.06;sx=1+stomp;sy=1-stomp;if(!mv){const br=Math.sin(t*1.3)*.02;sy+=br;sx-=br*.5;}}
  else if(st==='static'){const pu=Math.sin(t*2.5)*.03;sx=1+pu;sy=1+pu;}
  else{const g=Math.sin(ph);lift=m*Math.abs(g)*3;rot=m*g*.09;lean=m*.05;const ft=m*Math.max(0,1-Math.abs(g)*3)*.05;sx=1+ft;sy=1-ft;if(!mv){const br=Math.sin(t*2.3)*.025;sy+=br;rot+=Math.sin(t*1.1)*.02;}}
  // attack lunge and hit recoil
  const E2=ET[e.t],atk=E2&&e.cd>E2.cd-.22?Math.sin((E2.cd-e.cd)/.22*Math.PI):0,hurt=e.hurt>0;
  const fx=Math.cos(e.face||0),fy=Math.sin(e.face||0),lx=atk*6*fx,ly=atk*3*fy;
  if(atk>0){sx*=1+atk*.1;sy*=1-atk*.06;}
  if(hurt){rot-=.12*Math.sign(e.sflip||1);sx*=1.06;sy*=.94;}
  const gy=e.y+r*.8*sz;
  // ground shadow shrinks while airborne
  const ss=1-Math.min(.45,lift/30);
  ctx.fillStyle='rgba(0,0,0,'+(.3*ss)+')';ctx.beginPath();ctx.ellipse(e.x+lx,gy,w*.36*ss,w*.12*ss,0,0,Math.PI*2);ctx.fill();
  if(e.fb||e.awak||e.nightBoss){const pu=.5+.5*Math.sin(now/300);ctx.fillStyle='rgba(255,200,90,'+(.12+.1*pu)+')';ctx.beginPath();ctx.ellipse(e.x,gy,w*.5,w*.17,0,0,Math.PI*2);ctx.fill();}
  ctx.save();ctx.translate(e.x+lx,gy+ly-lift);ctx.rotate(rot+lean*(e.sdir||1));ctx.scale(e.sflip*sx,sy);
  if(hurt)ctx.filter='brightness(2.2)';else if(e.chill>0||e.slow>0)ctx.filter='hue-rotate(160deg) saturate(.8)';
  ctx.drawImage(im,-w/2,-h,w,h);ctx.restore();
  const top=gy-lift-h;e.stop=top;
  if(e.bleedT>0){ctx.fillStyle='#d8404c';ctx.beginPath();ctx.arc(e.x-6,top-2+((now/120)%6),2.2,0,Math.PI*2);ctx.fill();}
  if(e.stun>0){ctx.fillStyle='#ffe08a';for(let k=0;k<3;k++){const a=now/200+k*2.1;ctx.beginPath();ctx.arc(e.x+Math.cos(a)*9,top+Math.sin(a)*3,2,0,Math.PI*2);ctx.fill();}}
  if(e.poison>0){ctx.fillStyle='rgba(127,208,106,.75)';ctx.beginPath();ctx.arc(e.x+Math.sin(now/100)*4,top-5,2.5,0,Math.PI*2);ctx.fill();}
  const big=ENEMY_BOSS_SCALE[e.t]||e.fb;
  if(e.hp<e.max&&!e.fb)hpBar(e.x,top-4,big?52:22,e.hp/e.max,'#e0573f');
};}

/* town buildings behind the shop keepers */
const SPR_TOWN={shop:'b/store',smith:'b/forge',gem:'b/jeweler',inn:'b/inn',altar:'b/altar',tower:'b/tower'};
const SPR_TOWN_H={shop:54,smith:54,gem:54,inn:66,altar:62,tower:86};
{const _dt=drawTownArt;drawTownArt=function(n,now,px,py,x,y){
  const k=S&&S.dc&&SPR_TOWN[n.id],im=k&&sprImg(k);if(!im)return _dt(n,now,px,py,x,y);
  const h=SPR_TOWN_H[n.id],w=h*im.naturalWidth/im.naturalHeight,by=y+16;
  ctx.fillStyle='rgba(0,0,0,.28)';ctx.beginPath();ctx.ellipse(x,by-2,w*.42,7,0,0,Math.PI*2);ctx.fill();
  ctx.drawImage(im,x-w/2,by-h,w,h);
  if(n.id==='altar'||n.id==='tower'){const pu=.5+.5*Math.sin(now/400);ctx.fillStyle='rgba(180,140,255,'+(.08+.08*pu)+')';ctx.beginPath();ctx.ellipse(x,by-h*.35,w*.45,h*.4,0,0,Math.PI*2);ctx.fill();}
};}

/* campfire (the core) */
{const _dc=drawCoreArt;drawCoreArt=function(x,y,now,f){
  const lv=typeof townLv==='function'?townLv():1,im=S&&S.dc&&(sprImg('core/'+lv)||sprImg('b/core'));if(!im)return _dc(x,y,now,f);
  const w=[0,58,74,72,74,80][lv]||62,h=w*im.naturalHeight/im.naturalWidth,by=y+14;
  const g=ctx.createRadialGradient(x,y-4,2,x,y-4,46);g.addColorStop(0,'rgba(255,170,70,'+(.32*f)+')');g.addColorStop(1,'rgba(255,140,50,0)');
  ctx.fillStyle=g;ctx.beginPath();ctx.arc(x,y-4,46,0,Math.PI*2);ctx.fill();
  ctx.save();ctx.translate(x,by);ctx.scale(1,.97+.03*f);ctx.drawImage(im,-w/2,-h,w,h);ctx.restore();
  if(typeof artFlame==='function'&&lv<5){const fh=10+8*f;artFlame(x,y-1,6.5,fh,'#ff8a2a');artFlame(x,y-1,4.4,fh*.75,'#ffc24a');artFlame(x,y-1,2.4,fh*.5,'#fff2b0');}
};}

/* shop icons: swap the emoji in shop lists for the illustrated icons */
const SPR_ICON={'🧪':'potion','💰':'gold','🪙':'coin','💎':'estone','🔴':'gem_r','🔵':'gem_b','🟢':'gem_g','🟡':'gem_y','🕯️':'ember','🔥':'ember','🎟️':'ticket','⚔️':'sword','🗡️':'sword2','🛡️':'armor','👑':'medal','📖':'scroll','🧰':'chest'};
function sprIconHtml(html){return html.replace(/<span class="k">([^<]{1,4})<\/span>/g,(m,ic)=>SPR_ICON[ic]?'<span class="k"><img class="sic" src="img/i/'+SPR_ICON[ic]+'.png" alt=""></span>':m);}
{const _rs=renderDShop;renderDShop=function(){_rs();const el=$('clsBody');if(el&&DSHOP)el.innerHTML=sprIconHtml(el.innerHTML);};}
{const st=document.createElement('style');st.textContent='img.sic{width:28px;height:28px;object-fit:contain;vertical-align:middle;image-rendering:auto}';document.head.appendChild(st);}

/* skill effect pictures (img/fx): each class skill gets the picture of its element, popped on top of the canvas effect:
   it grows quickly, then fades (≈0.5 s); the pictures are flat ground discs, so they are never rotated. at: 'self' = on the hero, 'tgt' = where the skill aims (dTgt), big = area skills.
   Fire → fireball/firering, ice → ice/frostring, lightning → bolt, poison → poison, holy/healing → holy, magic → rune/void,
   arrows → arrows, melee → slash, gold → coins. At most 24 on screen; pictures are drawn only when on screen. */
const SKILL_FX={
  charge:['slash','self'],skewer:['slash','tgt'],warcry:['rune','self',1],judgment:['holy','tgt',1],
  rain:['arrows','tgt',1],pierce:['arrows','tgt'],snipe:['arrows','tgt'],arrowstorm:['arrows','tgt',1],
  overclock:['bolt','self'],mech:['fireball','self',1],gobbomb:['fireball','tgt'],
  coinshot:['coins','tgt'],hire:['coins','self'],bribe:['coins','self',1],goldrain:['coins','self',1],midas:['coins','self',1],treasury:['coins','self',1],
  rage:['firering','self'],whirl:['slash','self',1],bloodlust:['void','self'],ragnarok:['firering','self',1],
  wolfform:['rune','self'],bearform:['rune','self'],thornfield:['poison','tgt',1],dragonform:['fireball','self',1],
  summon:['rune','self'],sgolem:['rune','self'],sfairy:['rune','self'],legion:['void','self',1],
  heal:['holy','self'],holybolt:['holy','tgt'],sanctuary:['holy','self',1],divine:['holy','self',1],
  iceshard:['ice','tgt'],blizzard:['frostring','tgt',1],frostnova:['frostring','self',1],glacier:['ice','tgt',1],
  spark:['bolt','tgt'],chainbolt:['bolt','tgt'],thunder:['bolt','tgt',1],overload:['bolt','self',1],
  shadow:['void','self'],venomblade:['poison','self'],smokebomb:['void','self',1],execute:['slash','self',1],
  hymn:['rune','self'],lullaby:['rune','self',1],march:['rune','self'],encore:['holy','self',1],
  fireball:['fireball','tgt'],inferno:['firering','self',1],emberwall:['firering','self',1],sunfall:['fireball','tgt',1],
  fan:['slash','self'],clone:['void','self'],eclipse:['void','self',1],packcall:['rune','self'],roar:['rune','self',1],primal:['void','self',1]};
function fxSpr(name,x,y,big){if(!S||!S.fx)return;let n=0;for(const f of S.fx)if(f.k==='spr')n++;if(n>=24)return;
  S.fx.push({k:'spr',im:'fx/'+name,x,y,sz:big?140:84,t:0,life:big?.6:.45});}
function fxSprDraw(f){const im=sprImg(f.im);if(!im)return;const u=Math.min(1,f.t/f.life),e=1-Math.pow(1-Math.min(1,u/.35),3);
  const sc=.5+.65*e,al=u<.12?u/.12:Math.max(0,1-(u-.35)/.65),w=f.sz*sc,h=w*im.naturalHeight/im.naturalWidth;
  ctx.save();ctx.globalAlpha=al;ctx.drawImage(im,f.x-w/2,f.y-h/2,w,h);ctx.restore();}
{const _cw=castW;castW=function(n){const sk=S&&S.dc&&S.p&&!S.p.dead?wSkills()[n||0]:null,k=sk?'w_'+sk:null,was=k?(S.acd[k]||0):1;
  let at=null;try{at=sk&&SKILL_FX[sk]&&SKILL_FX[sk][1]==='tgt'?dTgt():null;}catch(_){}
  const r=_cw(n);
  if(k&&was<=0&&(S.acd[k]||0)>0&&SKILL_FX[sk]){const [nm,w,big]=SKILL_FX[sk];const [x,y]=at||[S.p.x,S.p.y-8];fxSpr(nm,x,y,big);}
  return r;};}

/* preload so the first night does not pop in */
window.addEventListener('load',()=>{for(const t of SPR_EN)sprImg('en/'+t);for(const k in SPR_LORD)sprImg('en/'+SPR_LORD[k]);sprImg('en/totem');sprImg('en/thief');for(const k in SPR_TOWN)sprImg(SPR_TOWN[k]);sprImg('b/core');for(let i=1;i<=5;i++)sprImg('core/'+i);for(const k in SKILL_FX)sprImg('fx/'+SKILL_FX[k][0]);});
