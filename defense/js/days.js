/* Defense · days.js — things to do by day, and companions instead of building.
   1. Daily contract: find supply crates, bring a lost companion home, or hunt a forest lord. Ends at nightfall.
   2. Tonight preview in the HUD, with a discount on the matching supplies at the general store.
   3. Wanted monster: an elite roams the map by day and runs away at night.
   4. Camp level: spend gold at the altar for more companions, better shop stock, a tougher campfire and bigger contract rewards.
   + Companions (warrior / archer / healer): hired at the inn or rescued by contract. By day they follow you;
     at night they hold the campfire roads, slow enemies down and heal, buying time when you are away.
   Building is removed: the build button, the B key and the build-only upgrades are gone. */

/* ---------- 0. no building ---------- */
for(const k in D_UNLOCK)D_UNLOCK[k]=1;
{const _sb=setBuild;setBuild=function(on){if(on&&S&&S.dc)return;return _sb(on);};}
for(let i=AUGS.length-1;i>=0;i--)if(['wall','spike','cheap'].includes(AUGS[i].id))AUGS.splice(i,1);
{const st=document.createElement('style');st.textContent='html.def #btnBuild{display:none!important}#dq{font-size:12px;line-height:1.45;margin-top:3px;color:#5a4630}#dq b{color:#3a2a18}#dq .ok{color:#3a8a3a}#dq .no{color:#a04a3a}';document.head.appendChild(st);}

/* ---------- helpers ---------- */
const DQ_T=()=>T;
function dqSpot(minD,maxD){for(let k=0;k<20;k++){const a=Math.random()*Math.PI*2,D=minD+Math.random()*(maxD-minD);const c=freeCellNear(idx(Math.round(CX+Math.cos(a)*D),Math.round(CY+Math.sin(a)*D)));if(c>=0){const [x,y]=cCenter(c);return {x,y};}}const [x,y]=cCenter(CI);return {x:x+minD*T,y};}
function dqNear(o,r){const p=S.p;return Math.hypot(o.x-p.x,o.y-p.y)<r}
function dqCore(){return cCenter(CI)}
function dqOn(){return S&&S.dc&&!S.tower&&!(typeof NC==='function'&&NC())}

/* ---------- 4. camp level ---------- */
function townLv(){return (S&&S.dc&&S.dc.town)||1}
const TOWN_MAX=5;
function townCost(){return Math.round((280+S.day*12)*Math.pow(1.8,townLv()-1))}
function townLine(lv){return L3('동료 '+mateCap(lv)+'명 · 상점 물건 등급 +'+Math.floor((lv-1)/2)+' · 의뢰 보상 +'+((lv-1)*15)+'% · 화톳불 체력 +'+((lv-1)*8)+'%',
  'Companions '+mateCap(lv)+' · Shop tier +'+Math.floor((lv-1)/2)+' · Contract rewards +'+((lv-1)*15)+'% · Campfire HP +'+((lv-1)*8)+'%',
  '同伴'+mateCap(lv)+'名 · 商店等级+'+Math.floor((lv-1)/2)+' · 委托奖励+'+((lv-1)*15)+'% · 篝火生命+'+((lv-1)*8)+'%')}
{const _st=shopTier;shopTier=function(){return Math.min(8,_st()+(S&&S.dc?Math.floor((townLv()-1)/2):0))};}

/* ---------- companions ---------- */
const MROLE={
  war:{ic:'🛡️',img:'warrior',col:'#d8803a',n:L3('전사','Warrior','战士'),d:L3('근접 공격, 맞은 적을 잠시 붙잡아 느리게 해요','Melee; holds enemies it hits, slowing them','近战，命中的敌人被拖住减速')},
  arc:{ic:'🏹',img:'archer',col:'#5aa04a',n:L3('궁수','Archer','弓手'),d:L3('멀리서 화살을 쏴요','Shoots arrows from range','远程射箭')},
  heal:{ic:'💚',img:'priest',col:'#3ab08a',n:L3('힐러','Healer','治疗师'),d:L3('나와 동료를 치료하고, 밤에는 화톳불도 고쳐요','Heals you and allies, and mends the campfire at night','治疗你与同伴，夜里修复篝火')}};
function mateCap(lv){return 1+(lv||townLv())}
function mates(){return (S&&S.dc&&S.dc.mates)||[]}
function mateAdd(r){S.dc.mates=S.dc.mates||[];if(S.dc.mates.length>=mateCap())return false;S.dc.mates.push({r,lv:1});mateSync();hud();return true}
function mateAtk(m){return pAtk()*({war:.55,arc:.5,heal:.22}[m.r])*(1+.2*((S.dc.mlv||1)-1))*(1+(pv('summ')||0)+(S.dc.tsumm||0))}
let MATES=[];
function mateSync(){const want=mates(),p=S.p;
  if(MATES.length>want.length)MATES.length=want.length;
  for(let i=0;i<want.length;i++){if(!MATES[i]||MATES[i].r!==want[i].r)MATES[i]={r:want[i].r,x:p.x+(Math.random()-.5)*50,y:p.y+(Math.random()-.5)*50,cd:Math.random(),face:0,i};MATES[i].i=i;}}
function matePost(m){const [cx,cy]=dqCore(),sd=S.sides&&S.sides.length?S.sides:[0],side=sd[m.i%sd.length],
  base=[-Math.PI/2,0,Math.PI/2,Math.PI][side]||0,spread=(Math.floor(m.i/sd.length)-.5)*.5,a=base+spread;return {x:cx+Math.cos(a)*2.6*T,y:cy+Math.sin(a)*2.6*T}}
function mateMax(m){return Math.round(pMax()*({war:1.3,arc:.6,heal:.7}[m.r])*(1+.2*((S.dc.mlv||1)-1)))}
const MATE_DOWN=25;
function mateHurt(m,d){if(m.down)return;m.hp-=d;m.hurt=.15;if(m.hp<=0){m.hp=0;m.down=MATE_DOWN;burst(m.x,m.y,'#c0c0c0',10);toast(MROLE[m.r].ic+' '+MROLE[m.r].n+L3('이(가) 쓰러졌어요. '+MATE_DOWN+'초 뒤에 일어나요',' is down. Back up in '+MATE_DOWN+'s','倒下了，'+MATE_DOWN+'秒后起身'),2200);}}
function mateTick(dt){if(!S.dc||S.tower)return;if(MATES.length!==mates().length)mateSync();const p=S.p,night=S.phase==='night',[cx,cy]=dqCore();
  for(const m of MATES){const mx=mateMax(m);if(m.hp==null)m.hp=mx;m.max=mx;if(m.hp>mx)m.hp=mx;if(m.hurt>0)m.hurt-=dt;}
  // enemies next to a companion hit it (once per enemy attack cycle)
  for(const e of S.enemies){if(e.dead||e.burrow||e.lair||e.stun>0)continue;const E=ET[e.t];if(!E)continue;let best=null,bd=E.r*(e.sz||1)+14;
    for(const m of MATES){if(m.down)continue;const d=Math.hypot(e.x-m.x,e.y-m.y);if(d<bd){bd=d;best=m;}}
    if(best){e.mcd=(e.mcd==null?E.cd*.6:e.mcd)-dt;if(e.mcd<=0){e.mcd=E.cd*1.1;mateHurt(best,E.dmg*(e.m||1)*.9);}}}
  for(const m of MATES){if(m.down){m.down-=dt;if(m.down<=0){m.down=0;m.hp=m.max*.5;burst(m.x,m.y,'#7fe8aa',12);}continue;}
    m.cd-=dt;let home,leash;
    if(night){home=matePost(m);leash=6.5*T;}else{const k=m.i,ang=(p.face||0)+Math.PI+(k-(MATES.length-1)/2)*.7;home={x:p.x+Math.cos(ang)*44,y:p.y+Math.sin(ang)*44};leash=9*T;}
    const range=m.r==='arc'?7*T:m.r==='heal'?5*T:5.5*T;
    let tg=null,td=range;for(const e of S.enemies){if(e.dead||e.burrow||e.lair)continue;const d=Math.hypot(e.x-m.x,e.y-m.y);if(d<td&&Math.hypot(e.x-home.x,e.y-home.y)<leash){td=d;tg=e;}}
    // healer: heal the player, other companions do not have HP; at night also mend the campfire
    if(m.r==='heal'){if(!p.dead&&Math.hypot(p.x-m.x,p.y-m.y)<6*T&&p.hp<pMax()){p.hp=Math.min(pMax(),p.hp+pMax()*.025*(1+.15*((S.dc.mlv||1)-1))*dt);if(Math.random()<dt*2)float(p.x,p.y-30,'+','#7fe8aa');}
      for(const o of MATES)if(!o.down&&o.hp<o.max&&Math.hypot(o.x-m.x,o.y-m.y)<5*T)o.hp=Math.min(o.max,o.hp+o.max*.03*(1+.15*((S.dc.mlv||1)-1))*dt);
      if(night&&S.core.hp<S.core.max&&Math.hypot(cx-m.x,cy-m.y)<5*T)S.core.hp=Math.min(S.core.max,S.core.hp+S.core.max*.004*(1+.15*((S.dc.mlv||1)-1))*dt);}
    let tx=home.x,ty=home.y,sp=night?150:170;
    if(tg){m.face=Math.atan2(tg.y-m.y,tg.x-m.x);const melee=m.r==='war',reach=melee?ET[tg.t].r*(tg.sz||1)+16:range;
      if(td<=reach){tx=m.x;ty=m.y;if(m.cd<=0){
        if(melee){m.cd=.8;hitEnemy(tg,mateAtk(m));tg.held=Math.max(tg.held||0,1.3);m.atk=.2;burst(tg.x,tg.y,'#ffd9a0',4);}
        else if(m.r==='arc'){m.cd=.95;S.arrows.push({x:m.x,y:m.y-10,e:tg,dmg:mateAtk(m),kind:'parrow'});m.atk=.2;}
        else{m.cd=1.1;S.arrows.push({x:m.x,y:m.y-10,e:tg,dmg:mateAtk(m),kind:'pbolt'});m.atk=.2;}}}
      else{tx=tg.x;ty=tg.y;}}
    const dx=tx-m.x,dy=ty-m.y,d=Math.hypot(dx,dy);m.mv=d>4;if(d>4){const st=Math.min(sp*dt*(d>10*T?4:1),d);m.x+=dx/d*st;m.y+=dy/d*st;if(!tg)m.face=Math.atan2(dy,dx);}
    if(m.atk>0)m.atk-=dt;}}
/* warriors hold enemies: held enemies move at a quarter speed */
{const _mv=moveE;moveE=function(e,tx,ty,sp,dt){if(e.held>0){e.held-=dt;sp*=.25;}return _mv(e,tx,ty,sp,dt);};}
function mateTier(){return Math.min(3,1+Math.floor(((S.dc.mlv||1)-1)/3))}
function drawMate(m,now){const R=MROLE[m.r],tr=m.st?1:mateTier(),im=sprImg('mate/'+m.r+'_'+tr)||clsImg(R.img,tr);const h=44+tr*3;
  if(m.down){ctx.save();ctx.globalAlpha=.55;if(im){const w=h*im.naturalWidth/im.naturalHeight;ctx.translate(m.x,m.y+8);ctx.rotate(Math.PI/2*.9);ctx.drawImage(im,-w/2,-h*.6,w*.9,h*.9);}ctx.restore();ctx.font='bold 10px "Gowun Dodum",sans-serif';ctx.textAlign='center';ctx.fillStyle='#e8e0d0';ctx.fillText('💤 '+Math.ceil(m.down)+'s',m.x,m.y-14);ctx.textAlign='left';return;}
  ctx.fillStyle='rgba(0,0,0,.28)';ctx.beginPath();ctx.ellipse(m.x,m.y+12,10,3.5,0,0,Math.PI*2);ctx.fill();
  if(im){const w=h*im.naturalWidth/im.naturalHeight,bob=m.mv?Math.abs(Math.sin(now/95+m.i))*2:Math.sin(now/600+m.i)*.6,dir=Math.cos(m.face||0)<0?-1:1;
    ctx.save();ctx.translate(m.x+(m.atk>0?dir*3:0),m.y+13-bob);if(m.hurt>0)ctx.filter='brightness(2)';ctx.rotate(m.mv?Math.sin(now/95+m.i)*.07:0);ctx.scale(-dir,1);ctx.drawImage(im,-w/2,-h,w,h);ctx.restore();}
  if(m.max&&m.hp<m.max)hpBar(m.x,m.y-h+14,22,m.hp/m.max,'#5ad06a');
  ctx.font='bold 10px "Gowun Dodum",sans-serif';ctx.textAlign='center';const t=R.ic+' '+R.n;ctx.fillStyle='rgba(0,0,0,.55)';ctx.fillText(t,m.x+1,m.y-h+10);ctx.fillStyle=R.col;ctx.fillText(t,m.x,m.y-h+9);ctx.textAlign='left';}

/* inn: hire companions and train them (replaces the old guard hire) */
{const _di=dShopItems;dShopItems=function(){const L2=_di(),dc=S.dc,d=S.day;
  if(DSHOP==='inn'){for(let i=L2.length-1;i>=0;i--)if(L2[i].k==='guard')L2.splice(i,1);
    const n=mates().length,cap=mateCap(),full=n>=cap,price=Math.round((110+d*6)*Math.pow(1.5,n));
    for(const r in MROLE){const R=MROLE[r];L2.push({k:'mate_'+r,ic:R.ic,n:R.n+' '+L3('고용','hire','雇佣')+' ('+n+'/'+cap+')',d:R.d+(full?L3(' · 자리가 꽉 찼어요 (제단에서 캠프를 키우면 늘어요)',' · No room (raise the camp level at the altar)',' · 名额已满（在祭坛提升营地等级）'):''),g:price,off:full,fn:()=>{mateAdd(r);}});}
    if(n){const lv=dc.mlv||1;L2.push({k:'mtrain',ic:'📖',n:L3('동료 훈련','Train companions','同伴训练')+' Lv '+lv+(lv>=10?' (MAX)':''),d:L3('모든 동료의 공격·치유 +20%','All companions +20% damage and healing','所有同伴伤害与治疗+20%'),g:Math.round((90+d*5)*Math.pow(1.45,lv-1)),off:lv>=10,fn:()=>{dc.mlv=lv+1;}});}}
  if(DSHOP==='altar'){const lv=townLv();L2.push({k:'town',ic:'🏕️',n:L3('캠프 키우기','Grow the camp','扩建营地')+' Lv '+lv+(lv>=TOWN_MAX?' (MAX)':' → '+(lv+1)),d:lv>=TOWN_MAX?townLine(lv):townLine(lv+1),g:townCost(),off:lv>=TOWN_MAX,
    fn:()=>{dc.town=lv+1;S.core.max=Math.round(S.core.max*1.08);S.core.hp=S.core.max;const [cx,cy]=dqCore();burst(cx,cy,'#ffd27a',30);sfx('achieve');toast('🏕️ '+L3('캠프가 커졌어요! Lv ','The camp grew! Lv ','营地扩建了！Lv ')+(lv+1)+' · '+townLine(lv+1),4200);}});}
  if(DSHOP==='shop'&&tonightHard()){for(const it of L2)if(it.k==='potion'||it.k==='kit'){it.g=Math.round(it.g*.7);it.n+=' · '+L3('오늘 밤 대비 30% 할인','30% off for tonight','今晚备战7折');}}
  return L2;};}

/* ---------- 2. tonight preview ---------- */
function affIco(k){return '<img class="affi" src="img/aff/'+k+'.png" alt="">'}
{const st=document.createElement('style');st.textContent='img.affi{width:18px;height:18px;vertical-align:-4px;margin-right:1px}';document.head.appendChild(st);}
function tonightHard(){return S&&S.dc&&(S.day%5===0||!!S.dc.aff)}
function tonightLine(){if(!S||!S.dc)return '';const parts=[];if(S.day%5===0)parts.push(L3('👹 보스 라운드','👹 Boss round','👹 首领回合'));if(S.dc.aff&&AFF[S.dc.aff])parts.push(affIco(S.dc.aff)+' '+AFF[S.dc.aff].n);
  return parts.length?L3('🌙 오늘 밤: ','🌙 Tonight: ','🌙 今晚：')+parts.join(' · ')+L3(' — 잡화점 물약·수리 키트 30% 할인',' — potions and repair kits 30% off',' — 杂货店药水与修理包7折'):L3('🌙 오늘 밤: 평범한 습격','🌙 Tonight: a normal raid','🌙 今晚：普通袭击')}

/* ---------- 1 + 3. daily contract and wanted monster ---------- */
let DQ=null;
const BTY_T=[[1,['boar','wolf','toad']],[12,['scorp','imp','magma']],[25,['yeti','snowwolf','wisp','cinder']],[45,['magma','yeti','snowwolf']]];
const BTY_N={boar:L3('멧돼지','Boar','野猪'),wolf:L3('늑대','Wolf','狼'),toad:L3('두꺼비','Toad','蟾蜍'),scorp:L3('전갈','Scorpion','蝎子'),imp:L3('임프','Imp','小恶魔'),magma:L3('용암 덩어리','Magma Chunk','熔岩块'),yeti:L3('설인','Yeti','雪人'),snowwolf:L3('설원 늑대','Snow Wolf','雪原狼'),wisp:L3('도깨비불','Wisp','鬼火'),cinder:L3('잿불 정령','Cinder Spirit','余烬精灵')};
function dqNew(){DQ=null;if(!dqOn()||S.day<2)return;const r=S.day,ks=['crates','rescue'];
  const lords=FBOSS.filter(b=>fbAlive(b.id));if(r>=3&&lords.length)ks.push('lord');
  let k=ks[(Math.random()*ks.length)|0];if(k==='rescue'&&mates().length>=mateCap())k='crates';
  DQ={k,done:0};
  if(k==='crates'){DQ.crates=[0,1,2].map(()=>Object.assign(dqSpot(7,14),{got:0}));}
  else if(k==='rescue'){const rs=Object.keys(MROLE);DQ.npc=Object.assign(dqSpot(11,16),{r:rs[(Math.random()*rs.length)|0],st:'wait',face:Math.PI/2,i:0});}
  else{const b=lords[(Math.random()*lords.length)|0];DQ.lord=b.id;DQ.lordN=b.ic+' '+b.n;}
  if(r>=3){let pool=BTY_T[0][1];for(const [m,l] of BTY_T)if(r>=m)pool=l;const t=pool[(Math.random()*pool.length)|0],s=dqSpot(10,15);
    const e=makeWild(t,s.x,s.y);e.bounty=1;e.elite=1;e.sz=1.45;e.max=e.hp=e.hp*6;e.m=(e.m||1)*1.35;DQ.bty={e,t,done:0};}
  setTimeout(()=>{if(S&&DQ&&S.phase==='day')toast('📜 '+L3('오늘의 의뢰: ','Today\'s contract: ','今日委托：')+dqText(true)+(DQ.bty?' · 🎯 '+L3('현상수배: ','Wanted: ','通缉：')+BTY_N[DQ.bty.t]:''),4800);},2600);hud();}
function dqText(short){if(!DQ)return '';const k=DQ.k;
  if(k==='crates'){const n=DQ.crates.filter(c=>c.got).length;return L3('📦 보급 상자 찾기 ','📦 Find supply crates ','📦 寻找补给箱 ')+n+'/3';}
  if(k==='rescue'){if(!DQ.npc)return L3('🧭 동료 구출','🧭 Companion rescue','🧭 救援同伴');const R=MROLE[DQ.npc.r];return DQ.npc.st==='wait'?L3('🧭 길 잃은 '+R.n+' 찾기','🧭 Find the lost '+R.n,'🧭 寻找迷路的'+R.n):L3('🧭 '+R.n+'를 화톳불까지 데려오기','🧭 Bring the '+R.n+' to the campfire','🧭 把'+R.n+'带回篝火');}
  return L3('👑 '+DQ.lordN+' 처치','👑 Defeat '+DQ.lordN,'👑 击败'+DQ.lordN);}
function dqReward(mul){const r=S.day,m=(mul||1)*(1+.15*(townLv()-1)),g=Math.round((30+8*r)*m),es=1+Math.floor(r/15);S.gold+=g;S.items.estone=(S.items.estone||0)+es;let em=0;try{em=emGive(1);}catch(_){}
  return '+'+g+'G · '+ITEM_NAME.estone+' +'+es+(em?' · '+L3('불씨 +','Embers +','余烬 +')+em:'')}
function dqFinish(){if(!DQ||DQ.done)return;DQ.done=1;let extra='';
  if(DQ.k==='rescue'){const r=DQ.npc.r;DQ.npc=null;if(mateAdd(r))extra=' · '+MROLE[r].ic+' '+MROLE[r].n+L3(' 합류!',' joined!','加入！');}
  if(DQ.k==='lord'){S.items.soul=(S.items.soul||0)+1;extra=' · '+ITEM_NAME.soul+' +1';}
  const rw=dqReward(DQ.k==='lord'?1.5:1);sfx('achieve');toast('📜 '+L3('의뢰 완료! ','Contract done! ','委托完成！')+rw+extra,4200);hud();}
function dqTick(dt){if(!DQ||S.phase!=='day'||DQ.done&&(!DQ.bty||DQ.bty.done))return;const p=S.p;
  if(DQ.k==='crates'&&!DQ.done){for(const c of DQ.crates)if(!c.got&&dqNear(c,.9*T)){c.got=1;burst(c.x,c.y,'#ffd27a',14);sfx('chest');float(c.x,c.y-20,'📦','#ffd27a');hud();}if(DQ.crates.every(c=>c.got))dqFinish();}
  if(DQ.k==='rescue'&&!DQ.done&&DQ.npc){const n=DQ.npc;
    if(n.st==='wait'){if(dqNear(n,1.3*T)){n.st='follow';sfx('level');toast('🧭 '+MROLE[n.r].n+L3(': 고마워요! 화톳불까지 데려다 주세요',': Thank you! Take me to the campfire','：谢谢！请带我去篝火'),3000);hud();}}
    else{const d=Math.hypot(p.x-n.x,p.y-n.y);n.mv=d>1.4*T;if(n.mv){const st=Math.min(175*dt*(d>8*T?2.5:1),d-1.2*T);n.x+=(p.x-n.x)/d*st;n.y+=(p.y-n.y)/d*st;n.face=Math.atan2(p.y-n.y,p.x-n.x);}
      const [cx,cy]=dqCore();if(Math.hypot(cx-n.x,cy-n.y)<3*T)dqFinish();}}
  if(DQ.k==='lord'&&!DQ.done&&!fbAlive(DQ.lord)&&DQ.lordKill)dqFinish();}
{const _sd=setupDay;setupDay=function(){_sd();try{if(S&&S.dc)dqNew();}catch(e){console.warn('dq',e);}};}
{const _sn=startNight;startNight=function(){if(S&&S.dc&&S.phase==='day'&&DQ){
    if(!DQ.done)setTimeout(()=>{if(S)toast('📜 '+L3('의뢰 실패 — 밤이 와 버렸어요','Contract failed — night fell','委托失败——夜晚来临'),2600);},300);
    if(DQ.bty&&!DQ.bty.done&&!DQ.bty.e.dead){DQ.bty.e.dead=true;S.enemies=S.enemies.filter(e=>e!==DQ.bty.e);setTimeout(()=>{if(S)toast('🎯 '+L3('현상수배 몬스터가 도망쳤어요','The wanted monster ran away','通缉怪物逃走了'),2400);},1200);}
    DQ=null;}return _sn();};}
{const _k=killEnemy;killEnemy=function(e){const was=!e.dead;_k(e);if(!was||!S||!S.dc)return;
  if(e.bounty&&DQ&&DQ.bty&&DQ.bty.e===e){DQ.bty.done=1;const rw=dqReward(1.3);sfx('achieve');toast('🎯 '+L3('현상수배 처치! ','Wanted monster down! ','击败通缉怪物！')+rw,3800);hud();}
  if(e.fb&&DQ&&DQ.k==='lord'&&e.fb===DQ.lord){DQ.lordKill=1;dqFinish();}};}
{const _u=update;update=function(dt){_u(dt);if(!running||!S||!S.dc)return;try{if(!(typeof NC==='function'&&NC()))dqTick(dt);mateTick(dt);}catch(e){console.warn('days',e);}};}

/* ---------- drawing ---------- */
function dqDraw(now){if(S.tower)return;
  if(DQ&&S.phase==='day'){
    if(DQ.crates)for(const c of DQ.crates){if(c.got)continue;const im=sprImg('i/chest'),b=Math.sin(now/300+c.x)*2;const g=ctx.createRadialGradient(c.x,c.y,2,c.x,c.y,26);g.addColorStop(0,'rgba(255,210,120,.45)');g.addColorStop(1,'rgba(255,210,120,0)');ctx.fillStyle=g;ctx.beginPath();ctx.arc(c.x,c.y,26,0,7);ctx.fill();
      if(im)ctx.drawImage(im,c.x-14,c.y-18+b,28,28*im.naturalHeight/im.naturalWidth);else{ctx.fillStyle='#a8743a';ctx.fillRect(c.x-10,c.y-10+b,20,14);}}
    if(DQ.npc){const n=DQ.npc;drawMate(n,now);if(n.st==='wait'){ctx.font='bold 16px "Black Han Sans",sans-serif';ctx.textAlign='center';ctx.fillStyle='#ffe08a';ctx.fillText('?',n.x,n.y-44+Math.sin(now/200)*2);ctx.textAlign='left';}}
    if(DQ.bty&&!DQ.bty.done){const e=DQ.bty.e;if(!e.dead){const y=(e.stop!=null?e.stop:e.y-30)-10;ctx.font='bold 11px "Gowun Dodum",sans-serif';ctx.textAlign='center';const t='🎯 '+L3('현상수배','Wanted','通缉');ctx.fillStyle='rgba(0,0,0,.6)';ctx.fillText(t,e.x+1,y+1);ctx.fillStyle='#ff8a5a';ctx.fillText(t,e.x,y);ctx.textAlign='left';}}}
  for(const m of MATES)drawMate(m,now);}
{const _dp=drawPlayer;drawPlayer=function(now){if(S&&S.dc&&!S.p.ghost&&!S.p.remote)try{dqDraw(now);}catch(e){}return _dp(now);};}
{const _pe=planEdges;planEdges=function(now){_pe(now);if(!S||!S.dc||!DQ||S.phase!=='day'||S.tower)return;
  try{if(DQ.crates&&!DQ.done)for(const c of DQ.crates)if(!c.got)edgeArrow(c.x,c.y,'#ffd27a',now,.9);
    if(DQ.npc&&!DQ.done)edgeArrow(DQ.npc.st==='wait'?DQ.npc.x:dqCore()[0],DQ.npc.st==='wait'?DQ.npc.y:dqCore()[1],'#8fd3ff',now,1.1);
    if(DQ.k==='lord'&&!DQ.done){const e=fbAlive(DQ.lord);if(e)edgeArrow(e.x,e.y,'#ffb04a',now,1.2);}
    if(DQ.bty&&!DQ.bty.done&&!DQ.bty.e.dead)edgeArrow(DQ.bty.e.x,DQ.bty.e.y,'#ff6a4a',now,1.1);}catch(_){}};}

/* ---------- HUD, save, load ---------- */
window.addEventListener('load',()=>{
  {const _h=hud;hud=function(){_h();if(!S||!S.dc)return;{const ev=document.getElementById('ev');if(ev&&S.dc.aff&&AFF[S.dc.aff]){const h0=affIco(S.dc.aff)+' '+AFF[S.dc.aff].n;if(ev.innerHTML!==h0)ev.innerHTML=h0;}}let el=document.getElementById('dq');if(!el){const ev=document.getElementById('ev');if(!ev)return;el=document.createElement('div');el.id='dq';ev.after(el);}
    const L2=[];if(S.phase==='day'){if(DQ)L2.push(hIco('scroll')+dqText().replace(/^\S+ /,'')+(DQ.done?' <span class="ok">✔</span>':''));if(DQ&&DQ.bty)L2.push(hIco('wanted')+L3('현상수배: ','Wanted: ','通缉：')+BTY_N[DQ.bty.t]+(DQ.bty.done?' <span class="ok">✔</span>':''));L2.push(hIco('moon')+tonightLine().replace(/^🌙 /,''));}
    L2.push(hIco('camp')+L3('캠프 Lv ','Camp Lv ','营地 Lv ')+townLv()+' · '+L3('동료 ','Companions ','同伴 ')+mates().length+'/'+mateCap());
    const h=L2.join('<br>');if(el.innerHTML!==h)el.innerHTML=h;};}
  {const _b=buildSave;buildSave=function(){const o=_b();if(S&&S.dc&&o.dfn){o.dfn.mates=S.dc.mates||[];o.dfn.mlv=S.dc.mlv||1;o.dfn.town=S.dc.town||1;}return o;};}
  {const _l=loadGame;loadGame=function(o){MATES=[];DQ=null;return _l(o);};}
  {const _sn=startNew;startNew=function(...a){MATES=[];DQ=null;return _sn(...a);};}
});
DSHOP_N.inn[1]=L3('휴식, 동료 고용과 훈련','Rest, hire and train companions','休息、雇佣与训练同伴');

{const _dw=dawn;dawn=function(){_dw();for(const m of MATES){m.down=0;m.hp=m.max||mateMax(m);}};}
{const _di2=dShopItems;dShopItems=function(){const L2=_di2();if(DSHOP==='inn'){const r=L2.find(x=>x.k==='rest');if(r){const f=r.fn;r.off=r.off&&MATES.every(m=>!m.down&&m.hp>=(m.max||0));r.d=L3('나와 동료의 체력을 모두 채우고, 쓰러진 동료도 일으켜요','Fully heal you and your companions, and revive the fallen','回满你与同伴的生命并扶起倒下的同伴');r.fn=()=>{f();for(const m of MATES){m.down=0;m.hp=m.max||mateMax(m);}};}}return L2;};}

/* ---------- illustrated icons: upgrade cards, codex, HUD ---------- */
function hIco(k){return '<img class="hico" src="img/aug/h_'+k+'.png" alt=""> '}
const AUG_IMG='atk hp aspd crit multi bounce splash leech cdr guard summ gold irate stones soul core coreregen ticket deal glass phoenix goldfire echo storm giant midas'.split(' ');
function augImg(id){return AUG_IMG.includes(id)?'<img class="augi" src="img/aug/'+id+'.png" alt="">':null}
{const st=document.createElement('style');st.textContent='img.hico{width:16px;height:16px;vertical-align:-3px;border-radius:3px}img.augi{width:44px;height:44px;border-radius:8px;display:block;margin:0 auto}.gxc img.augi,.gxf img.augi{width:40px;height:40px}';document.head.appendChild(st);}
window.addEventListener('load',()=>{
  {const _oa=openAug;openAug=function(){_oa();try{for(const b of document.querySelectorAll('#augList [data-aug]')){const h=augImg(b.dataset.aug),pi=b.querySelector('.pi');if(h&&pi)pi.innerHTML=h;}}catch(_){}};}
  if(typeof gxCard==='function'){const _gc=gxCard;gxCard=function(a,o){const h=_gc(a,o),im=augImg(a.id);return im?h.replace('<span class="gi">'+a.ic+'</span>','<span class="gi">'+im+'</span>'):h;};}
  if(typeof gxReveal==='function'){const _gr=gxReveal;gxReveal=function(res){_gr(res);try{for(const el of document.querySelectorAll('#gxReveal .gxf[data-i]')){const o=res[+el.dataset.i],im=o&&augImg(o.id),gi=el.querySelector('.gi');if(im&&gi)gi.innerHTML=im;}}catch(_){}};}
});
