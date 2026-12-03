/* Camp Survivor: Defense — round-based defense ruleset.
   Loaded after rounds.js and before ui.js. Reassigns a few global functions; the life-sim code stays dormant.
   Gold is the only currency. Every night is a round. Bosses on rounds 5/10/15/20/25/30. Round 30 = victory, endless after. */
const DEFM=true;
document.documentElement.classList.add('def');
const DGV={g:1,w:1,s:1.5,u:3,i:4,a:6,c:10,o:8,e:12,d:16,b:20,m:24,token:5,ess:3};
function goldOf(c){let v=0;for(const k in c)if(c[k])v+=c[k]*(DGV[k]||2);return Math.ceil(v)}
const DWIN=100;
const D_UNLOCK={tower:1,wall:1,door:1,spike:1,torch:1,fire:1,swall:2,scarecrow:3,ballista:3,repairer:4,iwall:5,magic:6,healfire:6,catapult:7,venom:9,prism:13};
/* one lane per player: solo = 1 direction, 2 players = 2, … up to 4 */
function dPlayers(){try{if(typeof NET!=='undefined'&&NH())return Math.max(1,Math.min(4,1+Object.keys(NET.conns||{}).length));}catch(_){}return 1}
/* each direction gets its own full solo-sized wave, same monsters and same timing */
{const _pn=planNight;planNight=function(){const r=_pn();if(!r||!S.dc||!S.sides||S.sides.length<2)return r;const solo=r.q.slice(),n=S.sides.length;S.dc.soloQ={day:S.day,q:solo};const q=[];for(const t of solo)for(let k=0;k<n;k++)q.push(t);r.q=q;return r;};}
function dSplitWaves(){const sides=S.sides||[];if(sides.length<2)return;const solo=(S.dc.soloQ&&S.dc.soloQ.day===S.day)?S.dc.soloQ.q:S.spawnQ.filter(q=>!q.boss&&!q.el&&!q.awak).map(q=>q.t);
  const extra=S.spawnQ.filter(q=>q.boss||q.el),n=solo.length,win=Math.min(38,12+n*1.1),Q=[];
  sides.forEach((sd,si)=>{solo.forEach((t,k)=>Q.push({t,at:k/Math.max(1,n)*win+si*.2,side:sd}));for(const e of extra)Q.push(Object.assign({},e,{side:sd,at:e.at+si*.3}));});
  Q.sort((a,b)=>a.at-b.at);S.spawnQ=Q;}
function progFor(r){return r>=23?4:r>=17?3:r>=12?2:r>=5?1:0}

/* ---------- economy: everything costs gold ---------- */
function towerCount(){let n=0;forB(b=>{if(TOWER_T.includes(b.t))n++;});return n}
{const _cost=cost;cost=function(t){const c=_cost(t);const esc=TOWER_T.includes(t)?1+.07*towerCount():1;return {g:Math.ceil(goldOf(c)*esc*(typeof dBuildMul==='function'?dBuildMul():1))};};}
{const _me=makeEnemy;makeEnemy=function(t,x,y){_me(t,x,y);const e=S.enemies[S.enemies.length-1];if(e&&!e.wild){const m=(1+(S.day-1)*.085)*Math.pow(1.035,Math.max(0,S.day-18));e.hp*=m;e.max*=m;}};}
afford=function(c){if(FREE_BUILD)return true;return S.gold>=goldOf(c)};
pay=function(c,sign){S.gold-=goldOf(c)*sign;if(S.gold<0)S.gold=0;};
needLine=function(c){const n=goldOf(c);return n?[{t:nameOf('g')+' '+n+(S.gold<n?_T(' (보유 ')+S.gold+')':''),ok:S.gold>=n}]:[]};
costText=function(c){const n=goldOf(c);return n?nameOf('g')+' '+n:_T('무료')};
bUnlocked=function(t){return !S||S.day>=(D_UNLOCK[t]||1)};
for(const k in B)if(B[k].forge)B[k].forge=false;
BCATS.splice(1,3,{id:'make',n:L3('지원','Support','辅助'),t:['torch','fire','repairer','healfire']});
/* no towers in Defense: the hero (and allies) hold the line */
firstDayHold=function(){return false};
{const bc=document.getElementById('bcats');if(bc){bc.innerHTML='';BCATS.forEach((c,k)=>{const b=document.createElement('button');b.className='bcat';b.id='bcat-'+c.id;b.setAttribute('role','tab');b.textContent=c.n;b.addEventListener('click',()=>setBcat(k));bc.appendChild(b);});}}
for(const k in GOLD)GOLD[k]=Math.max(2,Math.round(GOLD[k]*1.25));
Object.assign(GOLD,{chief:60,hydra:90,golem:110,flame:130,frost:150,abyss:220});

/* ---------- no gathering world ---------- */
{const _gen=genMap;genMap=function(s){_gen(s);const keep={1:1,5:1,7:1,8:1,14:1,16:1,18:1,19:1};for(let i=0;i<s.res.length;i++)if(s.res[i]&&!keep[s.res[i]]){s.res[i]=0;s.rhp[i]=0;}s.digs=[];s.chests=[];};}
spawnWild=function(){S.enemies=S.enemies.filter(e=>!e.wild||e.arena);};
topUpWild=function(){};
regrow=function(){};
openBarrier=function(){};
storyLater=function(){};
showStory=function(id,after){if(after)after();};
dayLen=function(){return ((S.day===1?45:S.day%5===0?40:30)+4*mlv('day'))*(hasMut('short')?.7:1)};
{const _drop=drop;drop=function(x,y,kind,n){n=n||1;
  if(kind==='g'){S.gold+=n;float(x,y-30,'+'+n+'G','#ffd23a');return;}
  if(kind==='estone'||kind==='soul'){S.items[kind]=(S.items[kind]||0)+n;float(x,y-34,'+'+n+' '+ITEM_NAME[kind],kind==='soul'?'#c9a6ff':'#9fe8ff');return;}
  if(DGV[kind]&&kind!=='token'){const v=Math.max(1,Math.round(DGV[kind]*n*.5));S.gold+=v;float(x,y-30,'+'+v+'G','#ffd23a');return;}
  if(kind.slice(0,3)==='eq:'||kind==='token')return _drop(x,y,kind,n);};}
setupDay=function(){
  S.phase='day';S.t=0;S.warned=false;S.bossWarn=0;S.raided=false;S.merchant=null;S.event=null;S.restBonus=0;S.restNext=0;S.lost=null;S.digs=[];
  const before=progFor(S.day-1);S.prog=Math.max(S.prog||0,progFor(S.day));
  if(S.day>=6&&S.day%5!==0&&Math.random()<.15)S.event=EVENTS.find(e=>e.id==='blood')||null;
  const n=dPlayers(),pool=[0,1,2,3];S.sides=[];
  for(let k=0;k<n;k++)S.sides.push(pool.splice(Math.floor(Math.random()*pool.length),1)[0]);
  const nu=Object.keys(D_UNLOCK).filter(t=>D_UNLOCK[t]===S.day&&S.day>1);
  if(nu.length)setTimeout(()=>{if(S)toast(L3('새 건물 해금: ','New build unlocked: ','新建筑解锁：')+nu.map(t=>B[t].n).join(', '),3600);},2600);
  if(progFor(S.day)>before)setTimeout(()=>{if(S)toast(L3('더 강한 종족이 몰려오기 시작해요!','Tougher monsters are joining the raids!','更强的怪物开始来袭！'),3400);},4200);
  if(S.day%5===0)setTimeout(()=>{if(S&&S.phase==='day')toast(L3('⚠ 보스 라운드! 장비와 벽을 정비하고 체력을 채워 두세요','⚠ Boss round! Gear up, fix walls and top up HP','⚠ 首领回合！整顿装备和墙，补满生命'),4200);},1200);
  planNight();
};
beginDay=function(msg){setupDay();save();try{localStorage.setItem(SAVE_KEY+'-am',localStorage.getItem(SAVE_KEY)||'');}catch(_){}
  toast(S.day===1?L3('밤이 오면 화톳불을 지키세요! 스킬(R)로 싸우고, 금화로 대장장이에서 장비를 사요. 벽(B)으로 시간을 벌 수도 있어요','When night falls, guard the campfire! Fight with skills (R) and buy gear at the blacksmith. Walls (B) can buy time','夜幕降临时守护篝火！用技能(R)战斗，用金币在铁匠处买装备。墙(B)可以拖延时间'):(msg||''),4200);};
rollFoe=function(d,howl){const r=Math.random();let t='goblin';
  if(d>=2&&r<(howl?.6:.25))t='wolf';else if(d>=3&&r>.82)t='boar';else if(d>=4&&r>.68)t='archer';else if(d>=7&&r>.6)t='burrower';
  const r2=Math.random(),pg=progFor(d);
  if(pg>=4&&r2<.16)t=r2<.08?'yeti':'wisp';else if(pg>=3&&r2<.24)t=r2<.14?'magma':'imp';else if(pg>=2&&r2<.3)t='shard';else if(pg>=1&&r2<.3)t='toad';
  return t;};
{const _sn=startNight;startNight=function(){
  if(!S.dc||NC()||S.phase!=='day'||S.tower)return _sn();
  const left=Math.max(0,dayLen()-S.t),hd=S.hiddenDone;S.hiddenDone=0;S.dc.coreN=S.core.hp;_sn();S.hiddenDone=hd;
  if(S.phase!=='night')return;
  dSplitWaves();
  if(S.day>1&&left>4){const b=Math.round(left*.6);S.gold+=b;float(S.p.x,S.p.y-40,'+'+b+'G','#ffd23a');setTimeout(()=>toast(L3('빨리 부른 보너스 +'+b+'G','Early call bonus +'+b+'G','提前开战奖励 +'+b+'G'),2200),400);}
  const d=S.day;if(d%5===0&&d>=10){const i=d/5-2,t=d>=DWIN?'abyss':AWAK[i%AWAK.length],last=S.spawnQ.length?S.spawnQ[S.spawnQ.length-1].at:10;
    S.spawnQ.push({t,at:last*.6,side:S.sides[0],awak:1});S.spawnQ.sort((a,b)=>a.at-b.at);
    setTimeout(()=>{if(S&&S.phase==='night')toast(L3('⚠ 각성한 '+(BOSS_NAME[t]||'')+'이(가) 온다!','⚠ The awakened '+(BOSS_NAME[t]||'')+' is coming!','⚠ 觉醒的'+(BOSS_NAME[t]||'')+'来了！'),4200);},3000);}
};}
{const _dawn=dawn;dawn=function(){
  if(!S.dc)return _dawn();
  const r=S.day,dc=S.dc;
  if(S.core.hp>=(dc.coreN||0)-.5){dst().nc++;if(r%5===0)givePiece('ember');}
  const rew=20+6*r,cap=(10+r*2)*Math.max(1,pv('interest')),intr=augN('midas')?0:Math.min(Math.floor(S.gold*.05),cap),es=1+Math.floor(r/4);
  S.gold+=rew+intr;S.items.estone=(S.items.estone||0)+es;gainXp(10+r*4);
  if(dc.oc){S.mods.towerDmg/=(dc.ocm||1.6);dc.oc=0;}
  _dawn();
  S.core.max+=8;S.core.hp=Math.min(S.core.max,S.core.hp+S.core.max*.3);
  setTimeout(()=>{if(!S)return;toast(L3('라운드 '+r+' 방어 성공! 보상 +'+rew+'G · 이자 +'+intr+'G · 강화석 +'+es,'Round '+r+' cleared! Reward +'+rew+'G · Interest +'+intr+'G · Upgrade stones +'+es,'第'+r+'回合防守成功！奖励 +'+rew+'G · 利息 +'+intr+'G · 强化石 +'+es),4200);},300);
  if(S.gold>=2000)givePiece('gold');
  if(r===DWIN&&!dc.won){dc.won=1;metaAdd(40);if(!META.dwin){META.dwin=1;saveMeta();setTimeout(()=>{if(S)toast(L3('도전 규칙이 해금됐어요! 다음 판부터 난이도 화면에서 켤 수 있어요','Challenge rules unlocked! Turn them on from the difficulty screen next run','挑战规则已解锁！下局可在难度界面开启'),5200);},5200);}setTimeout(()=>{try{phaseTitle(L3('승리!','VICTORY!','胜利！'),L3('100라운드를 모두 막아 냈어요. 이제부터는 무한 라운드!','All 100 rounds held. Endless rounds from here!','守住了全部100回合。之后是无尽回合！'),true);}catch(_){}sfx('level');},1200);}
};}
nextGoals=function(){const g=[],dc=S.dc;if(!dc)return g;
  const nb=Math.ceil(S.day/5)*5;g.push({t:L3('라운드 '+S.day+(S.day>DWIN?' (무한)':' / '+DWIN),'Round '+S.day+(S.day>DWIN?' (endless)':' / '+DWIN),'第'+S.day+'回合'+(S.day>DWIN?'（无尽）':' / '+DWIN)),d:S.day%5===0?L3('오늘 밤은 보스 라운드!','Boss round tonight!','今晚是首领回合！'):L3('보스까지 '+(nb-S.day)+'라운드','Boss in '+(nb-S.day)+' rounds','距离首领还有'+(nb-S.day)+'回合'),p:Math.min(1,S.day/DWIN)});
  const pr=promoNeed();if(pr)g.push({t:pr.t,d:pr.d,p:pr.p});
  else if(dc.wt<WLINE_LEN()-1){const lv=S.enh[dc.wid]||0;g.push({t:L3('무기 강화 (K)','Upgrade weapon (K)','强化武器 (K)'),d:itemName(dc.wid)+(lv>=5?L3(' · 상위 무기로 합성 가능',' · Ready to fuse',' · 可合成上位武器'):''),p:lv/5});}
  return g.slice(0,2);};
lifeGoal=function(){return null};
/* night wording → rounds */
function dRoundTxt(t){return typeof t!=='string'?t:t.replace(/(,\s*)?(나무|돌|마력석|Wood|Stone|Mana Stone|木头|石头|魔力石) \+\d+[,，]?\s*/g,' ').replace(/\s*(이제 마법탑도 세울 수 있어|Now you can build mage towers too|现在也能建造法师塔了)/,'').replace(/[!！]\s+[.。]/,'!').replace(/(\d+)일째 밤/g,'라운드 $1').replace(/(\d+)일째/g,'라운드 $1').replace(/\bNight (\d+)\b/g,'Round $1').replace(/\bDay (\d+)\b/g,'Round $1').replace(/第 ?(\d+) ?夜/g,'第$1回合').replace(/第 ?(\d+) ?天/g,'第$1回合')}
{const _pt=phaseTitle;phaseTitle=function(a,b,c){return _pt(dRoundTxt(a),dRoundTxt(b),c);};}
{const _t=toast;toast=function(m,ms){return _t(dRoundTxt(m),ms);};}

/* challenge rules unlock after the first full clear (round 30) */
{const _rm=renderMut;renderMut=function(){if(META.dwin)return _rm();MUTSEL=[];const b=$('mutBox');if(!b)return;
  b.innerHTML='<b>'+L3('도전 규칙 🔒','Challenge rules 🔒','挑战规则 🔒')+'</b><p>'+L3('100라운드를 한 번 끝까지 막아 내면 열려요','Unlocks after you clear all 100 rounds once','完整守住100回合一次后解锁')+'</p>';};}
/* chests give defense rewards: gold, upgrade stones, sometimes a boss soul or gear */
openChest=function(c){sfx('chest');burst(c.x,c.y,'#ffe08a',16);
  if(c.kind==='cursed'){makeEnemy('mimic',c.x,c.y);toast(_T('앗, 상자가 입을 쩍 벌렸어! 미믹이야!'),2600);return;}
  const big=c.kind==='gold'||c.kind==='legend'||c.kind==='rare',g=Math.round((big?60:20)*(1+S.day*.1)),es=big?3:1;
  S.gold+=g;S.items.estone=(S.items.estone||0)+es;const lines=[nameOf('g')+' +'+g,ITEM_NAME.estone+' +'+es];
  if(Math.random()<(big?.35:.05)){S.items.soul=(S.items.soul||0)+1;lines.push(ITEM_NAME.soul+' +1');}
  if(Math.random()<(big?.4:.05))dropRare(c.x,c.y,false);
  gainXp(big?20:6+S.day);if(big){sfx('achieve');shake(3);}
  toast((big?L3('귀한 상자! ','A rich chest! ','珍贵的宝箱！'):L3('상자를 열었어: ','Chest: ','打开宝箱：'))+lines.join(', '),4200);};

/* challenge tower: open from round 1. Solo: time outside stops. Multiplayer host: time keeps running outside. */
towerUp=function(){return true};
{const _tc=towerClear;towerClear=function(){_tc();if(!S.dc)return;const f=S.tower?S.tower.floor:1,es=1+Math.floor(f/3);S.items.estone=(S.items.estone||0)+es;
  let extra=' · '+ITEM_NAME.estone+' +'+es;if(f%10===0&&!(S.dc.twSoul||{})[f]){S.dc.twSoul=S.dc.twSoul||{};S.dc.twSoul[f]=1;S.items.soul=(S.items.soul||0)+1;extra+=' · '+ITEM_NAME.soul+' +1';}
  const el=$('floorSum');if(el)el.textContent+=extra;};}
/* fixed lords at 11, 1, 5 and 7 o'clock: carve a clearing and a path from the nearest lane */
const FBOSS=[{id:'boar',clock:11,t:'boar',ic:'🐗',n:L3('멧돼지 대장','Boar Chieftain','野猪首领')},{id:'wolf',clock:1,t:'snowwolf',ic:'🐺',n:L3('서리 늑대 우두머리','Frost Alpha','霜狼头领')},
  {id:'toad',clock:5,t:'toad',ic:'🐸',n:L3('늪 두꺼비 왕','Bog Toad King','沼泽蟾蜍王')},{id:'crystal',clock:7,t:'shard',ic:'💠',n:L3('수정 거인','Crystal Giant','水晶巨人')}];
function fbCell(b){const a=(b.clock/12)*Math.PI*2,D=Math.round(24*RS/2.15);return [Math.round(CX+Math.sin(a)*D),Math.round(CY-Math.cos(a)*D)]}
{const _g2=genMap;genMap=function(s){_g2(s);for(const b of FBOSS){const [bx,by]=fbCell(b),clr=(x,y)=>{if(x<1||y<1||x>=W-1||y>=H-1)return;const i=idx(x,y),v=s.res[i];if(v===7||v===8)return;s.res[i]=0;s.rhp[i]=0;s.water[i]=0;};
  for(let y=-4;y<=4;y++)for(let x=-4;x<=4;x++)if(x*x+y*y<=18)clr(bx+x,by+y);
  const x0=Math.min(CX,bx),x1=Math.max(CX,bx);for(let x=x0;x<=x1;x++)for(let w=-1;w<=1;w++)clr(x,by+w);}};}
{const _sb=setBuild;setBuild=function(on){_sb(on);if(on&&S)try{setBcat(bcat);}catch(_){}};}
