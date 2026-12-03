/* Defense · trials.js — promotion trials.
   Reaching the promotion level (Lv 10 / Lv 20) opens a 3-step trial for your class:
     1) a class task (the old promotion quest), 2) a day-life task (contracts or wanted monsters),
     3) a duel with your own future self: a dark copy of your next-tier look roams the forest by day.
   Progress counts only from when each step starts. Beating the duel gives the promotion token;
   level, boss souls and gold are still needed, as before. Hidden-class promotions with pieces are unchanged. */
const PQ2={warrior:[['bty',1],['dq',3]],archer:[['bty',1],['bty',3]],engineer:[['dq',2],['dq',4]],tamer:[['dq',2],['bty',2]],
  merchant:[['dq',2],['dq',4]],berserker:[['bty',2],['bty',3]],shifter:[['bty',1],['dq',3]],summoner:[['dq',2],['bty',2]],
  priest:[['dq',2],['dq',3]],frostmage:[['bty',1],['dq',3]],stormcaller:[['dq',2],['bty',3]],assassin:[['bty',2],['bty',3]],
  bard:[['dq',2],['dq',4]],ember:[['bty',1],['bty',3]],shadow:[['bty',2],['dq',3]],goldking:[['dq',2],['dq',4]],beast:[['bty',1],['bty',3]]};
const TRIAL_LINE={
  warrior:L3('검을 든 이유를 증명하라','Prove why you hold the sword','证明你持剑的理由'),archer:L3('바람보다 먼저 닿는 화살이 되어라','Be the arrow that outruns the wind','成为快过风的箭'),
  engineer:L3('불을 지키는 손이 곧 무기다','Hands that guard the fire are weapons','守火之手即是武器'),tamer:L3('숲의 짐승이 너를 따르게 하라','Make the beasts of the forest follow you','让森林的野兽追随你'),
  merchant:L3('금화의 무게를 견뎌라','Bear the weight of gold','承受金币之重'),berserker:L3('분노를 길들여라','Tame your fury','驯服你的狂怒'),
  shifter:L3('또 다른 모습의 너를 받아들여라','Accept your other shape','接纳另一个你'),summoner:L3('부름에 답하는 자를 늘려라','Gather more who answer your call','让更多回应者聚集'),
  priest:L3('꺼지지 않는 빛을 보여라','Show a light that never fades','展现不灭之光'),frostmage:L3('흔들리지 않는 얼음이 되어라','Become ice that never wavers','成为不动之冰'),
  stormcaller:L3('하늘의 소리를 들어라','Listen to the voice of the sky','聆听天空之声'),assassin:L3('그림자 속에서 한 번에 끝내라','End it in one strike from the shadows','于暗影中一击了结'),
  bard:L3('모두의 노래가 되어라','Become everyone\'s song','成为众人之歌'),ember:L3('불씨가 불길이 되는 순간','The moment an ember becomes a blaze','余烬化为烈焰之时'),
  shadow:L3('너의 그림자를 넘어서라','Surpass your own shadow','超越你的影子'),goldking:L3('왕관은 스스로 쓰는 것','A crown is something you put on yourself','王冠要自己戴上'),
  beast:L3('짐승의 피를 다스려라','Master the blood of the beast','驾驭野兽之血')};
function pqRaw(q){const [k]=q,st=dst(),[a,b]=k.split(':');
  if(a==='kill')return b.split(',').reduce((s2,t)=>s2+(st.k[t]||0),0);if(a==='kills')return S.kills;if(a==='lord')return b==='any'?Object.values(st.lord).reduce((x,y)=>x+y,0):(st.lord[b]||0);
  if(a==='gold')return S.gold;if(a==='floor')return S.towerBest||0;if(a==='nocore')return st.nc;return st[a]||0}
const PQ_ABS={gold:1,floor:1};
/* counts tuned so every step can be done by day (hunting grounds below help with kill steps) */
const TRIAL_N={kill:v=>Math.max(15,Math.round(v*.3)),kills:v=>Math.round(v*.2),crit:v=>Math.round(v*.5),skill:v=>Math.round(v*.4),summon:v=>Math.round(v*.5),form:v=>Math.max(5,Math.round(v*.4)),nocore:v=>Math.min(v,3),boss:v=>Math.min(v,2),floor:v=>Math.min(v,8)};
function trialQ(q){const a=q[0].split(':')[0],f=TRIAL_N[a];return f?[q[0],f(q[1])]:q}
function trialSteps(t){const c=S.dc.cls,i=t-2;return [trialQ(PQ[c][i]),PQ2[c]?PQ2[c][i]:['dq',2+i],['duel',1]]}
function trialProg(){const dc=S.dc,tr=dc.pq;if(!tr)return [0,1];const q=trialSteps(tr.t)[tr.step];if(q[0]==='duel')return [tr.won?1:0,1];
  const a=q[0].split(':')[0],v=pqRaw(q)-(PQ_ABS[a]?0:(tr.base||0));return [Math.max(0,Math.min(v,q[1])),q[1]]}
{const _pt=pqText;pqText=function(q){const [k,n]=q;
  if(k==='dq')return L3('오늘의 의뢰 '+n+'번 완료','Complete '+n+' daily contracts','完成'+n+'次每日委托');
  if(k==='bty')return L3('현상수배 몬스터 '+n+'마리 처치','Defeat '+n+' wanted monsters','击败'+n+'只通缉怪物');
  if(k==='duel')return L3('숲에 나타난 「미래의 나」와 결투','Duel your "future self" in the forest','与森林中出现的「未来的自己」决斗');
  return _pt(q);};}
function trialStart(t){const dc=S.dc;dc.pq={t,step:0,base:0};dc.pq.base=pqRaw(trialSteps(t)[0]);sfx('horn');shake(5);
  try{phaseTitle(L3('전직의 시련','Promotion Trial','转职试炼'),clsOf().ic+' '+(TRIAL_LINE[dc.cls]||''),true);}catch(_){}
  setTimeout(()=>{if(S&&S.dc&&S.dc.pq)toast('⚔️ '+L3('시련 1/3: ','Trial 1/3: ','试炼 1/3：')+pqText(trialSteps(t)[0]),5200);},2600);hud();}
function trialNext(){const dc=S.dc,tr=dc.pq;tr.step++;sfx('achieve');
  if(tr.step>=3){S.items[tokKey(tr.t)]=1;ITEM_NAME[tokKey(tr.t)]=tokName(tr.t);IC[tokKey(tr.t)]=PTOK_IC;dc.pq=null;shake(6);
    try{phaseTitle(L3('시련 통과!','Trial cleared!','试炼通过！'),'📜 '+tokName(tr.t),true);}catch(_){}
    toast(L3('「'+tokName(tr.t)+'」 획득! 재료가 모이면 직업 창(K)에서 전직하세요','"'+tokName(tr.t)+'" obtained! Promote in the class panel (K) when materials are ready','获得「'+tokName(tr.t)+'」！材料齐了在职业面板(K)转职'),5600);hud();return;}
  const q=trialSteps(tr.t)[tr.step];tr.base=q[0]==='duel'?0:pqRaw(q);tr.won=0;
  toast('⚔️ '+L3('시련 '+(tr.step+1)+'/3: ','Trial '+(tr.step+1)+'/3: ','试炼 '+(tr.step+1)+'/3：')+pqText(q),5200);hud();}
/* the duel: a dark copy of your next-tier look */
let TRIAL_E=null;
function trialSpawn(){const dc=S.dc,s=dqSpot(9,13),e=makeWild('goblin',s.x,s.y);const t=dc.pq.t;e.trial=1;e.elite=1;e.sz=1.5;
  e.max=e.hp=Math.round(pAtk()*(t===2?28:45));e.m=pMax()*(t===2?.07:.09)/ET.goblin.dmg;e.spd=ET.goblin.spd*1.25;e.tcls=dc.cls;e.ttier=Math.min(3,t);TRIAL_E=e;
  toast('⚔️ '+L3('숲 어딘가에 「미래의 나」가 나타났어요!','Your "future self" appeared somewhere in the forest!','「未来的自己」出现在森林某处！'),3600);}
{const _pc=pqCheck;pqCheck=function(){const dc=S.dc;if(!dc||dc.tier>=3)return;const t=dc.tier+1;if(S.items[tokKey(t)])return;
  if(!dc.pq||dc.pq.t!==t){if(S.p.lvl>=PROMO[t].lv)trialStart(t);return;}
  const tr=dc.pq,q=trialSteps(t)[tr.step];
  if(q[0]==='duel'){if(S.phase==='day'&&!S.tower&&(!TRIAL_E||TRIAL_E.dead||!S.enemies.includes(TRIAL_E))&&!tr.won)trialSpawn();return;}
  const [v,n]=trialProg();if(v>=n)trialNext();};}
{const _pn=promoNeed;promoNeed=function(){const n=_pn();if(!n)return n;const dc=S.dc,t=dc.tier+1;if(n.tk)return n;const r=PROMO[t];
  let txt,frac;if(!dc.pq||dc.pq.t!==t){txt='🔒 '+L3('Lv '+r.lv+'이 되면 전직의 시련이 열려요','The promotion trial opens at Lv '+r.lv,'Lv '+r.lv+'时开启转职试炼');frac=0;}
  else{const q=trialSteps(t)[dc.pq.step],[v,m]=trialProg();txt='⚔️ '+L3('시련 ','Trial ','试炼 ')+(dc.pq.step+1)+'/3 · '+pqText(q)+(q[0]==='duel'?'':' ('+v+'/'+m+')');frac=(dc.pq.step+v/m)/3;}
  n.d=n.d.replace(/📜 [^·]*$/,txt);const parts=[Math.min(1,S.p.lvl/r.lv),Math.min(1,(S.items.soul||0)/r.soul),Math.min(1,S.gold/r.g),frac];n.p=parts.reduce((a,b)=>a+b,0)/4;n.ok=false;return n;};}
/* counters for the day-life steps, and the duel result */
{const _f=dqFinish;dqFinish=function(){const was=DQ&&!DQ.done;_f();if(was&&S.dc){const st=dst();st.dq=(st.dq||0)+1;}};}
{const _k=killEnemy;killEnemy=function(e){const was=!e.dead;_k(e);if(!was||!S||!S.dc)return;
  if(e.bounty){const st=dst();st.bty=(st.bty||0)+1;}
  if(e.trial&&S.dc.pq){S.dc.pq.won=1;TRIAL_E=null;burst(e.x,e.y,'#fff6c0',40);trialNext();}};}
{const _sn=startNight;startNight=function(){if(TRIAL_E&&!TRIAL_E.dead){TRIAL_E.dead=true;S.enemies=S.enemies.filter(x=>x!==TRIAL_E);TRIAL_E=null;setTimeout(()=>{if(S)toast('⚔️ '+L3('「미래의 나」가 사라졌어요. 내일 낮에 다시 나타나요','Your "future self" faded. It returns tomorrow by day','「未来的自己」消失了，明天白天再现'),2600);},900);}return _sn();};}
/* draw the duel opponent as your next-tier sprite, darkened, with a violet aura */
{const _es=enemySpr;enemySpr=function(e){if(e.trial)return 'cls/'+e.tcls+'_'+e.ttier;return _es(e);};}
SPR_H.goblin=SPR_H.goblin||4.4;
{const _de=drawEnemy;drawEnemy=function(e,now){if(!e.trial)return _de(e,now);
  const im=clsImg(e.tcls,e.ttier);if(!im)return _de(e,now);const h=72,w=h*im.naturalWidth/im.naturalHeight,gy=e.y+12,pu=.5+.5*Math.sin(now/260);
  ctx.fillStyle='rgba(120,60,200,'+(.18+.12*pu)+')';ctx.beginPath();ctx.ellipse(e.x,gy,30,10,0,0,Math.PI*2);ctx.fill();
  const c=Math.cos(e.face||0);if(Math.abs(c)>.25)e.sdir=c<0?-1:1;const dir=e.sdir||1,bob=e.moving?Math.abs(Math.sin(now/90))*2:Math.sin(now/500);
  ctx.save();ctx.translate(e.x,gy-bob);ctx.scale(-dir,1);ctx.filter=e.hurt>0?'brightness(1.6)':'brightness(.45) saturate(.5) hue-rotate(220deg)';ctx.globalAlpha=.92;ctx.drawImage(im,-w/2,-h,w,h);ctx.restore();
  e.stop=gy-h;hpBar(e.x,gy-h-4,40,e.hp/e.max,'#b070ff');
  ctx.font='bold 11px "Gowun Dodum",sans-serif';ctx.textAlign='center';const t='⚔️ '+L3('미래의 나','Future Self','未来的自己');ctx.fillStyle='rgba(0,0,0,.6)';ctx.fillText(t,e.x+1,gy-h-9);ctx.fillStyle='#d8b0ff';ctx.fillText(t,e.x,gy-h-10);ctx.textAlign='left';};}
{const _pe=planEdges;planEdges=function(now){_pe(now);try{if(TRIAL_E&&!TRIAL_E.dead&&S.phase==='day')edgeArrow(TRIAL_E.x,TRIAL_E.y,'#b070ff',now,1.3);}catch(_){}};}
window.addEventListener('load',()=>{
  {const _b=buildSave;buildSave=function(){const o=_b();if(S&&S.dc&&o.dfn)o.dfn.pq=S.dc.pq||null;return o;};}
  {const _l=loadGame;loadGame=function(o){TRIAL_E=null;const r=_l(o);if(S&&S.dc&&S.dc.pq)S.dc.pq.won=0;return r;};}});

/* ---------- hunting ground: by day, a pack of the right monsters for kill-type trial steps ---------- */
const HUNT_K={kill:1,kills:1,crit:1,skill:1,summon:1,form:1};
let HUNT=null;
function huntType(q){const [a,b]=q[0].split(':');if(a==='kill'){const ts=b.split(',');return S.day>=25&&ts.includes('snowwolf')?'snowwolf':ts[0];}
  let pool=BTY_T[0][1];for(const [m,l] of BTY_T)if(S.day>=m)pool=l;return pool[(Math.random()*pool.length)|0]}
function huntAlive(){return HUNT?HUNT.es.filter(e=>!e.dead&&S.enemies.includes(e)):[]}
function huntSpawn(q){const s=dqSpot(8,12),t=huntType(q),n=6+Math.min(4,Math.floor(S.day/10));const es=[];
  for(let k=0;k<n;k++){const a=k/n*Math.PI*2,e=makeWild(t,s.x+Math.cos(a)*40,s.y+Math.sin(a)*40,s.x,s.y);e.hunt=1;es.push(e);}
  HUNT={es,x:s.x,y:s.y,cd:0};}
function huntTick(dt){const dc=S.dc;const tr=dc&&dc.pq;const q=tr&&trialSteps(tr.t)[tr.step];
  const want=q&&HUNT_K[q[0].split(':')[0]]&&S.phase==='day'&&!S.tower;
  if(!want){if(HUNT&&S.phase!=='day'){for(const e of huntAlive())e.dead=true;S.enemies=S.enemies.filter(e=>!e.hunt);HUNT=null;}return;}
  if(!HUNT){huntSpawn(q);toast('🏹 '+L3('시련의 사냥터가 열렸어요! 화살표를 따라가세요','A trial hunting ground opened! Follow the arrow','试炼猎场开启了！跟着箭头走'),3200);return;}
  if(!huntAlive().length){HUNT.cd+=dt;if(HUNT.cd>3)huntSpawn(q);}}
{const _u=update;update=function(dt){_u(dt);if(running&&S&&S.dc&&!(typeof NC==='function'&&NC()))try{huntTick(dt);}catch(e){console.warn('hunt',e);}};}
{const _pe=planEdges;planEdges=function(now){_pe(now);try{if(HUNT&&S.phase==='day'){const a=huntAlive();if(a.length){let best=a[0],bd=1e9;for(const e of a){const d=Math.hypot(e.x-S.p.x,e.y-S.p.y);if(d<bd){bd=d;best=e;}}edgeArrow(best.x,best.y,'#c9a6ff',now,1);}}}catch(_){}};}
window.addEventListener('load',()=>{{const _l=loadGame;loadGame=function(o){HUNT=null;return _l(o);};}{const _sn=startNew;startNew=function(...a){HUNT=null;TRIAL_E=null;return _sn(...a);};}});
