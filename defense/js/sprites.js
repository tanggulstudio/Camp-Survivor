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
  // ground shadow
  ctx.fillStyle='rgba(0,0,0,.3)';ctx.beginPath();ctx.ellipse(e.x,e.y+r*.8*sz,w*.36,w*.12,0,0,Math.PI*2);ctx.fill();
  if(e.fb||e.awak||e.nightBoss){const pu=.5+.5*Math.sin(now/300);ctx.fillStyle='rgba(255,200,90,'+(.12+.1*pu)+')';ctx.beginPath();ctx.ellipse(e.x,e.y+r*.8*sz,w*.5,w*.17,0,0,Math.PI*2);ctx.fill();}
  // facing: keep the last horizontal direction so sprites do not flicker
  const c=Math.cos(e.face||0);if(Math.abs(c)>.25)e.sdir=c<0?-1:1;const dir=(e.sdir||1)*(SPR_LEFT[e.totem?'totem':e.thief?'thief':e.t]?-1:1);
  const hurt=e.hurt>0,mv=e.moving,bob=e.totem?0:mv?Math.abs(Math.sin((e.walk||now/90)*.9))*2:Math.sin(now/420+(e.id||e.x))*1;
  const sq=mv?Math.sin((e.walk||0)*.9)*.04:0;
  ctx.save();ctx.translate(e.x,e.y+r*.8*sz-bob);ctx.scale(dir*(1+sq+(hurt?.08:0)),1-sq-(hurt?.06:0));
  if(hurt)ctx.filter='brightness(2.2)';else if(e.chill>0||e.slow>0)ctx.filter='hue-rotate(160deg) saturate(.8)';
  ctx.drawImage(im,-w/2,-h,w,h);ctx.restore();
  const top=e.y+r*.8*sz-h;
  if(e.bleedT>0){ctx.fillStyle='#d8404c';ctx.beginPath();ctx.arc(e.x-6,top-2+((now/120)%6),2.2,0,Math.PI*2);ctx.fill();}
  if(e.stun>0){ctx.fillStyle='#ffe08a';for(let k=0;k<3;k++){const a=now/200+k*2.1;ctx.beginPath();ctx.arc(e.x+Math.cos(a)*9,top+Math.sin(a)*3,2,0,Math.PI*2);ctx.fill();}}
  if(e.poison>0){ctx.fillStyle='rgba(127,208,106,.75)';ctx.beginPath();ctx.arc(e.x+Math.sin(now/100)*4,top-5,2.5,0,Math.PI*2);ctx.fill();}
  const big=ENEMY_BOSS_SCALE[e.t]||e.fb;
  if(e.hp<e.max)hpBar(e.x,top-4,big?52:22,e.hp/e.max,'#e0573f');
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
  const im=S&&S.dc&&sprImg('b/core');if(!im)return _dc(x,y,now,f);
  const w=62,h=w*im.naturalHeight/im.naturalWidth,by=y+14;
  const g=ctx.createRadialGradient(x,y-4,2,x,y-4,46);g.addColorStop(0,'rgba(255,170,70,'+(.32*f)+')');g.addColorStop(1,'rgba(255,140,50,0)');
  ctx.fillStyle=g;ctx.beginPath();ctx.arc(x,y-4,46,0,Math.PI*2);ctx.fill();
  ctx.save();ctx.translate(x,by);ctx.scale(1,.97+.03*f);ctx.drawImage(im,-w/2,-h,w,h);ctx.restore();
  if(typeof artFlame==='function'){const fh=10+8*f;artFlame(x,y-1,6.5,fh,'#ff8a2a');artFlame(x,y-1,4.4,fh*.75,'#ffc24a');artFlame(x,y-1,2.4,fh*.5,'#fff2b0');}
};}

/* shop icons: swap the emoji in shop lists for the illustrated icons */
const SPR_ICON={'🧪':'potion','💰':'gold','🪙':'coin','💎':'estone','🔴':'gem_r','🔵':'gem_b','🟢':'gem_g','🟡':'gem_y','🕯️':'ember','🔥':'ember','🎟️':'ticket','⚔️':'sword','🗡️':'sword2','🛡️':'armor','👑':'medal','📖':'scroll','🧰':'chest'};
function sprIconHtml(html){return html.replace(/<span class="k">([^<]{1,4})<\/span>/g,(m,ic)=>SPR_ICON[ic]?'<span class="k"><img class="sic" src="img/i/'+SPR_ICON[ic]+'.png" alt=""></span>':m);}
{const _rs=renderDShop;renderDShop=function(){_rs();const el=$('clsBody');if(el&&DSHOP)el.innerHTML=sprIconHtml(el.innerHTML);};}
{const st=document.createElement('style');st.textContent='img.sic{width:28px;height:28px;object-fit:contain;vertical-align:middle;image-rendering:auto}';document.head.appendChild(st);}

/* preload so the first night does not pop in */
window.addEventListener('load',()=>{for(const t of SPR_EN)sprImg('en/'+t);for(const k in SPR_LORD)sprImg('en/'+SPR_LORD[k]);sprImg('en/totem');sprImg('en/thief');for(const k in SPR_TOWN)sprImg(SPR_TOWN[k]);sprImg('b/core');});
