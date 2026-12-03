/* Camp Survivor: Defense — ember draws, the augment codex and starting augments.
   Embers are only earned by playing and only spent in the game. Nothing here is sold for real money.
   Draw odds are shown on screen exactly as used below (GX.p), with the per-card odds and both pity counters.
   Saved in the existing ember save (localStorage 'csd-meta-v1'): cx (codex levels/shards), pity, sa (starting augments), first, pulls. */
const GX={one:15,ten:135,p:{c:.60,r:.32,l:.08},pr:10,pl:40,maxLv:5};
const RAR={c:{n:L3('일반','Common','普通'),col:'#c3ccd5'},r:{n:L3('희귀','Rare','稀有'),col:'#4aa8ff'},l:{n:L3('전설','Legendary','传说'),col:'#ffc23a'}};
function augRarN(r){return RAR[r]?RAR[r].n:''}
META.cx=META.cx||{};META.pity=Object.assign({r:0,l:0},META.pity||{});META.sa=Array.isArray(META.sa)?META.sa:[];META.first=META.first||{};META.pulls=META.pulls||0;

/* ---------- effect text at a codex level ---------- */
{const f=x=>Math.round(x*10)/10,f2=x=>Math.round(x*100)/100;
  const T={atk:['공격력 +{v}%','ATK +{v}%','攻击+{v}%',M=>f(12*M)],hp:['최대 체력 +{v}%','Max HP +{v}%','最大生命+{v}%',M=>f(15*M)],aspd:['공격 속도 +{v}%','Attack speed +{v}%','攻速+{v}%',M=>f(10*M)],
    crit:['치명타 확률 +{v}%','Crit chance +{v}%','暴击率+{v}%',M=>f(8*M)],multi:['다중 공격 +{v}명 (없으면 2명부터)','Multi-attack +{v} target (starts at 2)','多重攻击+{v}（没有则从2个开始）',(M,L)=>L>=5?2:1],
    bounce:['튕기는 공격 +{v}번','Ricochet +{v} bounces','弹射+{v}次',M=>Math.round(2*M)],splash:['맞은 적 주변 {v}칸에 40% 피해 (겹치면 넓어짐)','40% splash in {v} tiles (stacks wider)','命中周围{v}格40%伤害（叠加变大）',M=>f2(.6*M)],
    leech:['준 피해의 {v}% 회복','Heal {v}% of damage dealt','回复造成伤害的{v}%',M=>f(4*M)],cdr:['재사용 대기 -{v}%','Cooldowns −{v}%','冷却-{v}%',M=>f(8*M)],
    wall:['벽 체력 +{v}%, 모든 건물 수리','Walls +{v}% HP, repair everything','墙壁生命+{v}%，修复所有建筑',M=>f(40*M)],spike:['가시 함정 피해 +{v}%','Spike traps +{v}% damage','尖刺陷阱伤害+{v}%',M=>f(60*M)],
    cheap:['건물 값 -{v}%','Buildings −{v}% cost','建筑费用-{v}%',M=>f(8*M)],guard:['계속 곁에서 싸우는 경비병 +{v}','{v} permanent guard(s) join you','{v}名守卫永久加入',(M,L,Q)=>Q],
    summ:['소환수·경비병 피해 +{v}%','Summons and guards +{v}% damage','召唤物与守卫伤害+{v}%',M=>f(20*M)],gold:['처치 금화 +{v}%','Kill gold +{v}%','击杀金币+{v}%',M=>f(15*M)],
    irate:['이자율 +{v}% (기본 5%)','Interest rate +{v}% (base 5%)','利率+{v}%（基础5%）',M=>f(2*M)],stones:['강화석 +{v} 지금 받기','Get {v} upgrade stones now','立即获得{v}个强化石',M=>Math.round(5*M)],
    soul:['보스의 혼 +{v} 지금 받기','Get {v} boss soul(s) now','立即获得{v}个首领之魂',(M,L,Q)=>Q],core:['화톳불 최대 체력 +{v}%, 전부 회복','Campfire max HP +{v}%, full heal','篝火最大生命+{v}%并回满',M=>f(20*M)],
    coreregen:['밤마다 화톳불이 초당 {v}% 회복','Campfire heals {v}%/s at night','夜间篝火每秒回复{v}%',M=>f2(.2*M)],ticket:['탑 입장권 +{v}','Tower ticket +{v}','塔入场券+{v}',(M,L,Q)=>Q],
    deal:['지금 금화 +{v}, 대신 적 수 +10%','+{v} gold now, but +10% enemies','立即+{v}金币，但敌人数量+10%',M=>Math.round(150*M)],glass:['공격력 +{v}%, 대신 최대 체력 -15%','+{v}% ATK, but −15% max HP','攻击+{v}%，但最大生命-15%',M=>f(30*M)],
    phoenix:['한 판에 한 번, 화톳불이 꺼질 때 {v}%로 되살아나요','Once per run, the campfire revives at {v}% when it goes out','每局一次，篝火熄灭时以{v}%复燃',M=>Math.min(80,f(50*M))],
    goldfire:['화톳불이 불씨를 쏠 때마다 금화 +{v}','+{v} gold every time the campfire shoots an ember','篝火每射出一枚余烬金币+{v}',(M,L,Q)=>Q],
    echo:['스킬을 쓰면 {v}% 확률로 재사용 대기 초기화','Skills have a {v}% chance to reset their cooldown','使用技能时{v}%几率重置冷却',M=>f(25*M)],
    storm:['튕기는 공격 +{v}번','Ricochet +{v} bounces','弹射+{v}次',M=>Math.round(4*M)],
    giant:['최대 체력 +{v}%, 초당 체력 {w}% 회복','Max HP +{v}%, regenerate {w}% HP per second','最大生命+{v}%，每秒回复{w}%生命',M=>f(40*M),M=>f2(M)],
    midas:['처치 금화 +{v}%, 대신 이자 없음','Kill gold +{v}%, but no interest','击杀金币+{v}%，但没有利息',M=>f(60*M)]};
  window.augDesc=function(a,lv){const t=T[a.id];if(!t)return a.d||'';const L=Math.max(1,lv||augLv(a.id)),M=(1+.15*(L-1))*AUG_X,Q=2+Math.floor((L-1)/2);
    return L3(t[0],t[1],t[2]).replace('{v}',t[3](M,L,Q)).replace('{w}',t[4]?t[4](M,L,Q):'');};}
for(const a of AUGS)if(!a.d)a.d=augDesc(a,1);

/* ---------- embers ---------- */
/* everything earned in a run goes through here: ×1.5 with challenge rules on, and it is counted for the result screen */
function emGive(n){if(!n)return 0;const mul=S&&S.mut&&S.mut.length?1.5:1,dc=S&&S.dc;let v=n*mul+(dc?dc.emFrac||0:0);const k=Math.floor(v+1e-9);if(dc)dc.emFrac=v-k;if(!k)return 0;
  META.em+=k;META.tot+=k;saveMeta();if(dc)dc.emRun=(dc.emRun||0)+k;try{if(S&&S.p&&running)float(S.p.x+14,S.p.y-48,'+'+k+' '+L3('불씨','embers','余烬'),'#ff9a4a');}catch(_){}try{updMetaBtn();gxBtn();}catch(_){}return k}
metaAdd=function(n){if(!n||(typeof NET!=='undefined'&&NET.role==='client'))return;emGive(n);};
function emPulls(){return Math.floor(META.em/GX.one)}
function emRunLine(){const run=S&&S.dc?S.dc.emRun||0:0;return L3('이번 판 불씨 +'+run+' · 뽑기 '+emPulls()+'회 가능 (모은 불씨 '+META.em+')','Embers this run +'+run+' · '+emPulls()+' draw(s) available ('+META.em+' total)','本局余烬 +'+run+' · 可抽'+emPulls()+'次（共'+META.em+'）')}
function emFirst(k,label){if(META.first[k])return;META.first[k]=1;saveMeta();const g=emGive(5);setTimeout(()=>{if(S)toast('🔥 '+L3('처음 달성! ','First time! ','首次达成！')+label+' · '+L3('불씨 +','Embers +','余烬 +')+g,4200);},900);}
function emChapter(r){if(r%10===0&&r>=10&&r<=100)emFirst('ch'+(r/10),L3((r/10)+'장 돌파','Chapter '+(r/10)+' cleared','第'+(r/10)+'章突破'));}
/* bosses: raid boss +1, awakened boss +2, forest lord +2. A kill made by a participant pays them instead of the host */
{const _k=killEnemy;killEnemy=function(e){const was=!e.dead;_k(e);if(!was||!S.dc||e.arena)return;
  if(NH()&&e.lastBy&&NET.conns&&NET.conns[e.lastBy])return;
  if(e.fb)metaAdd(2);else if(e.awak)metaAdd(2);else if(e.nightBoss&&!e.wild)metaAdd(1);};}
{const _ck=clientKill;clientKill=function(k){_ck(k);if(!S.dc)return;if(k.fb||k.awak)emGive(2);else if(k.boss)emGive(1);};}
/* participants: +1 for every round held (the host is paid at the end of the run, like before) */
{const _cd=clientDawn;clientDawn=function(m){_cd(m);if(!S.dc)return;emGive(1);emChapter(m.r);};}
{const _dw=dawn;dawn=function(){const r=S.day,won=S.dc&&S.dc.won;_dw();if(!S.dc)return;emChapter(r);
  if(!won&&S.dc.won)setTimeout(()=>{if(S)toast('🏆 '+emRunLine(),7000);},6400);};}
{const _pr=promote;promote=function(to){const dc=S.dc,t0=dc?dc.tier:0,c0=dc?dc.cls:null;_pr(to);if(!S.dc||S.dc.tier<=t0)return;
  if(S.dc.tier===2)emFirst('p2',L3('첫 전직','First promotion','首次转职'));if(S.dc.tier===3)emFirst('p3',L3('첫 3차 전직','First 3rd promotion','首次三转'));
  if(DCLS[S.dc.cls]&&DCLS[S.dc.cls].hid&&!(DCLS[c0]&&DCLS[c0].hid))emFirst('hid',L3('첫 히든 직업','First hidden class','首个隐藏职业'));};}
window.addEventListener('load',()=>{const _b=buildSave;buildSave=function(){const o=_b();if(S.dc&&o.dfn){o.dfn.emRun=S.dc.emRun||0;o.dfn.emFrac=S.dc.emFrac||0;o.dfn.phx=S.dc.phx||0;}return o;};});

/* ---------- starting augments ---------- */
function augSlots(){return 1+mlv('aslot')}
function grantAug(a){const dc=S.dc;dc.aug=dc.aug||{};dc.aug[a.id]=(dc.aug[a.id]||0)+1;if(a.fn)a.fn();}
function startAugOk(a){return a&&a.r!=='c'&&augOk(a)}
function applyStartAugs(){if(!S||!S.dc)return [];const got=[];
  for(const id of META.sa.slice(0,augSlots())){const a=AUGS.find(x=>x.id===id);if(!startAugOk(a)||(a.max&&augN(id)>=a.max))continue;if(NC()&&typeof WORLD_AUG!=='undefined'&&WORLD_AUG[id])continue;grantAug(a);got.push(a);}
  if(got.length){S.p.hp=pMax();setTimeout(()=>{if(S)toast('🃏 '+L3('시작 증강: ','Starting augments: ','初始增强：')+got.map(a=>a.ic+' '+a.n).join(', '),4600);},2400);}return got;}
{const _ac=applyClass;applyClass=function(c){_ac(c);applyStartAugs();if(DCLS[c]&&DCLS[c].hid)emFirst('hid',L3('첫 히든 직업','First hidden class','首个隐藏职业'));};}

/* ---------- the six legendaries ---------- */
{const _cf=coreFall;coreFall=function(){
  if(S&&S.dc&&!NC()&&augN('phoenix')&&!S.dc.phx&&!coreFall.on){S.dc.phx=1;const pct=Math.min(.8,.5*augM('phoenix'));S.core.hp=Math.round(S.core.max*pct);
    const [x,y]=cCenter(CI);burst(x,y,'#ffb040',44);burst(x,y,'#fff0a0',26);try{shake(8);}catch(_){}sfx('achieve');float(x,y-46,'🪶 '+Math.round(pct*100)+'%','#ffd27a');
    toast('🪶 '+L3('불사조의 불씨! 화톳불이 다시 타올랐어요','Phoenix Ember! The campfire blazes back','不死鸟余烬！篝火重新燃起'),3600);return;}
  return _cf();};}
{const _cw=castW;castW=function(n){const sk=S&&S.dc&&!S.p.dead?wSkills()[n||0]:null,k=sk?'w_'+sk:null,was=k?(S.acd[k]||0):1;const r=_cw(n);
  if(k&&was<=0&&(S.acd[k]||0)>0&&augN('echo')&&Math.random()<Math.min(.9,.25*augM('echo')*augN('echo'))){S.acd[k]=0;float(S.p.x,S.p.y-56,'🔔 '+L3('메아리!','Echo!','回响！'),'#ffe08a');sfx('level');try{renderAbil();}catch(_){}}return r;};}
{const _u=update;update=function(dt){_u(dt);if(S&&S.dc&&S.p&&!S.p.dead&&augN('giant')){const m=pMax();if(S.p.hp<m)S.p.hp=Math.min(m,S.p.hp+m*.01*augM('giant')*augN('giant')*dt);}};}

/* ---------- ember altar: no gathering in Defense; starting augment slots ---------- */
{const gi=MUP.findIndex(u=>u.id==='gather');if(gi>=0)MUP.splice(gi,1);
  {const su=MUP.find(u=>u.id==='start');if(su)su.d=L3('새 게임 시작 금화 +20','New games start with +20 gold','新游戏开局金币+20');}
  MUP.push({id:'aslot',g:2,n:L3('시작 증강 칸','Starting augment slot','初始增强栏位'),d:L3('시작 증강을 하나 더 들고 가요 (기본 1칸)','Carry one more starting augment (1 slot by default)','多带一个初始增强（默认1格）'),max:2,cost:[60,150]});}
{const _rm=renderMeta;renderMeta=function(){_rm();const d=$('metaD');if(d)d.textContent=L3('게임이 끝날 때 막은 라운드 수만큼, 그리고 보스·숲의 고정 보스를 쓰러뜨릴 때, 첫 전직·첫 히든 직업·장 첫 돌파 같은 "처음 달성" 때 불씨가 모여요. 도전 규칙을 켠 판은 1.5배. 불씨는 게임 안에서만 벌고 써요. 증강 뽑기는 타이틀의 "증강 도감"에서 해요.',
  'Embers come from the rounds you held (paid when the run ends), from bosses and forest lords, and from firsts like your first promotion, first hidden class or a chapter cleared for the first time. Runs with challenge rules pay 1.5×. Embers are earned and spent only in the game. Draw augments from "Augment Codex" on the title screen.',
  '游戏结束时按守住的回合数获得余烬，击败首领与森林首领、首次转职·首个隐藏职业·首次突破章节等"首次达成"也会获得。开启挑战规则的一局×1.5。余烬只能在游戏中获得和使用。增强抽取请在标题画面的"增强图鉴"中进行。');};}

let RF_BACK=0;{const _rm2=renderMeta;renderMeta=function(){_rm2();if(META.rf1back){RF_BACK=META.rf1back;delete META.rf1back;saveMeta();}const d=$('metaD');if(d&&RF_BACK){const n=document.createElement('p');n.className='dim2';n.textContent='🔥 '+L3('디펜스에서 효과가 없던 제단 항목(귀환의 지혜·첫 이웃·숲의 친구·시작 장비)을 새 항목으로 바꾸면서, 쓴 불씨 '+RF_BACK+'개를 돌려드렸어요.','Altar items that did nothing in Defense (Way Home, First Neighbor, Forest Friend, starting kits) were replaced; the '+RF_BACK+' embers you spent on them were returned.','对塔防中无效的祭坛项目（归途智慧·第一位邻居·森林之友·初始装备）已替换为新项目，已退还花费的余烬'+RF_BACK+'个。');d.after(n);}};}
/* ---------- drawing ---------- */
function gxNeed(lv){return lv*2}
function gxRoll(){const P=META.pity;let r;
  if(P.l>=GX.pl-1)r='l';
  else{const x=Math.random();r=x<GX.p.l?'l':x<GX.p.l+GX.p.r?'r':'c';if(r==='c'&&P.r>=GX.pr-1)r=Math.random()<GX.p.l/(GX.p.l+GX.p.r)?'l':'r';}
  P.r=r==='c'?P.r+1:0;P.l=r==='l'?0:P.l+1;
  const pool=AUGS.filter(a=>a.r===r),a=pool[(Math.random()*pool.length)|0],out={id:a.id,r};let c=META.cx[a.id];
  if(!c&&r!=='c'){META.cx[a.id]={lv:1,sh:0};out.nw=1;}
  else{if(!c)c=META.cx[a.id]={lv:1,sh:0};if(c.lv>=GX.maxLv)out.max=1;else{c.sh++;out.sh=1;while(c.lv<GX.maxLv&&c.sh>=gxNeed(c.lv)){c.sh-=gxNeed(c.lv);c.lv++;out.up=c.lv;}if(c.lv>=GX.maxLv)c.sh=0;}}
  return out;}
function gxDraw(n){const cost=n===10?GX.ten:GX.one*n;if(META.em<cost)return null;META.em-=cost;const res=[];for(let k=0;k<n;k++)res.push(gxRoll());META.pulls+=n;saveMeta();return res}

/* ---------- screens ---------- */
let GX_TAB='draw',GX_RV=null;
function gxBtn(){const b=$('btnCodex');if(b)b.textContent='🃏 '+L3('증강 도감','Augment Codex','增强图鉴')+(emPulls()?' · '+L3('뽑기 ','draws ','可抽')+emPulls():'');}
function gxCard(a,o){o=o||{};const c=META.cx[a.id],own=augOk(a),lv=own?augLv(a.id):0;
  if(!own)return '<div class="gxc r-'+a.r+' lock"><span class="gi">?</span><b>???</b><em>'+augRarN(a.r)+'</em><small>'+L3('뽑기로 해금','Unlock by drawing','通过抽取解锁')+'</small></div>';
  const sh=c?c.sh:0,mx=lv>=GX.maxLv,need=gxNeed(lv);
  return '<'+(o.btn?'button type="button"':'div')+' class="gxc r-'+a.r+(o.sel?' sel':'')+'"'+(o.btn?' data-gxsa="'+a.id+'" aria-pressed="'+(o.sel?'true':'false')+'"':'')+'><span class="gi">'+a.ic+'</span><b>'+a.n+'</b><em>'+augRarN(a.r)+' · Lv '+lv+(mx?' MAX':'')+'</em>'+
    '<i class="gxbar" title="'+L3('조각','Shards','碎片')+'"><i style="width:'+(mx?100:Math.round(sh/need*100))+'%"></i></i><span class="gxsh">'+(mx?L3('최대 레벨','Max level','满级'):L3('조각 ','Shards ','碎片 ')+sh+'/'+need)+'</span><small>'+augDesc(a,lv)+'</small>'+
    (o.btn&&typeof WORLD_AUG!=='undefined'&&WORLD_AUG[a.id]?'<span class="gxhost">'+L3('함께하기 참가 중엔 적용 안 됨','Not applied when joining a friend','参加联机时不生效')+'</span>':'')+'</'+(o.btn?'button':'div')+'>';}
function gxRender(){$('gxT').textContent=L3('증강 도감','Augment Codex','增强图鉴');$('gxEm').textContent='🔥 '+L3('불씨 ','Embers ','余烬 ')+META.em;
  const tabs=[['draw',L3('뽑기','Draw','抽取')],['codex',L3('도감','Codex','图鉴')],['start',L3('시작 증강','Starting','初始增强')]];
  $('gxTabs').innerHTML=tabs.map(([k,n])=>'<button type="button" class="tab'+(GX_TAB===k?' on':'')+'" role="tab" aria-selected="'+(GX_TAB===k)+'" data-gxtab="'+k+'">'+n+'</button>').join('');
  const cnt={c:0,r:0,l:0};for(const a of AUGS)cnt[a.r]++;const pc=(r)=>Math.round(GX.p[r]/cnt[r]*10000)/100;let h='';
  if(GX_TAB==='draw'){const P=META.pity;
    h='<div class="gxrates"><b>'+L3('뽑기 확률','Draw odds','抽取概率')+'</b><div class="gxrr">'+['c','r','l'].map(r=>'<span class="r-'+r+'"><i></i>'+augRarN(r)+' <b>'+Math.round(GX.p[r]*100)+'%</b></span>').join('')+'</div>'+
      '<small>'+L3('같은 등급 안에서는 모든 카드가 같은 확률이에요: ','Every card in a rarity is equally likely: ','同一等级内每张卡概率相同：')+['c','r','l'].map(r=>augRarN(r)+' '+cnt[r]+L3('장 각 ',' cards, ','张，各')+pc(r)+'%'+(LANG==='en'?' each':'')).join(' · ')+'</small>'+
      '<small>'+L3('천장: 10회 안에 희귀 이상이 안 나오면 10번째는 희귀 이상 확정, 40회 안에 전설이 안 나오면 40번째는 전설 확정','Pity: if 9 draws in a row give no Rare or better, the 10th is Rare or better; if 39 draws give no Legendary, the 40th is Legendary','保底：连续9次未出稀有以上，第10次必出稀有以上；连续39次未出传说，第40次必出传说')+'</small>'+
      '<div class="gxpity"><span>'+L3('희귀 이상 확정까지 ','Rare+ guaranteed in ','距稀有以上保底 ')+'<b>'+(GX.pr-P.r)+'</b>'+L3('회',' draw(s)','次')+'</span><span>'+L3('전설 확정까지 ','Legendary guaranteed in ','距传说保底 ')+'<b>'+(GX.pl-P.l)+'</b>'+L3('회',' draw(s)','次')+'</span></div></div>'+
      '<div class="row gxbtns"><button type="button" class="big pri" data-gxdraw="1"'+(META.em<GX.one?' disabled':'')+'>'+L3('1회 뽑기','Draw ×1','抽1次')+' · 🔥'+GX.one+'</button><button type="button" class="big pri" data-gxdraw="10"'+(META.em<GX.ten?' disabled':'')+'>'+L3('10회 뽑기','Draw ×10','抽10次')+' · 🔥'+GX.ten+'</button></div>'+
      '<p class="gxnote">'+L3('새 카드는 도감에 해금돼 판 중 강화 3택1(5라운드마다)에 나와요. 이미 있는 카드는 조각 1개가 되고, 조각이 모이면 레벨업(레벨×2개, 최대 Lv 5, 레벨마다 효과 +15%). 일반 카드는 처음부터 모두 해금돼 있어요. 불씨는 게임 안에서만 벌고 써요. 실제 돈으로 사거나 파는 방법은 없어요. 지금까지 '+META.pulls+'회 뽑았어요.',
        'New cards unlock in the codex and can appear in the in-run pick of 3. Duplicates become 1 shard; shards level a card up (level×2 shards, max Lv 5, +15% effect per level). Common cards are unlocked from the start. Embers are earned and spent only in the game. There is no way to buy or sell them for real money. Draws so far: '+META.pulls+'.',
        '新卡会在图鉴中解锁，并出现在局内三选一强化中。重复的卡变为1个碎片，碎片集满即升级（等级×2个，最高Lv5，每级效果+15%）。普通卡一开始就全部解锁。余烬只能在游戏中获得和使用，无法用真实货币购买或出售。累计抽取'+META.pulls+'次。')+'</p>';}
  else if(GX_TAB==='codex'){const got=AUGS.filter(augOk).length;
    h='<p class="gxnote">'+L3('해금 ','Unlocked ','已解锁 ')+got+'/'+AUGS.length+'</p>';
    for(const r of ['l','r','c'])h+='<h3 class="gxh r-'+r+'">'+augRarN(r)+'</h3><div class="gxg">'+AUGS.filter(a=>a.r===r).map(a=>gxCard(a)).join('')+'</div>';}
  else{const n=augSlots(),sel=META.sa.slice(0,n);
    h='<p class="gxnote">'+L3('새 게임을 시작하면 고른 카드를 처음부터 고른 것처럼 적용해요. 희귀·전설 카드만 고를 수 있어요. 칸은 불씨 제단에서 늘려요 (2칸째 🔥60, 3칸째 🔥150).','Chosen cards are applied as if picked at the start of a new game. Only Rare and Legendary cards. Get more slots at the Ember Altar (2nd 🔥60, 3rd 🔥150).','开始新游戏时，所选卡如同一开始就选过一样生效。只能选稀有·传说卡。栏位可在余烬祭坛扩展（第2格🔥60，第3格🔥150）。')+'</p>'+
      '<div class="gxslots">'+[0,1,2].map(k=>{const a=k<n&&sel[k]?AUGS.find(x=>x.id===sel[k]):null;return '<div class="gxslot'+(k>=n?' lock':'')+(a?' r-'+a.r:'')+'">'+(k>=n?'🔒 '+L3('불씨 제단','Ember Altar','余烬祭坛'):a?a.ic+' '+a.n:L3('빈 칸','Empty','空栏'))+'</div>';}).join('')+'</div>';
    const ok=AUGS.filter(startAugOk);h+=ok.length?'<div class="gxg">'+ok.map(a=>gxCard(a,{btn:1,sel:sel.includes(a.id)})).join('')+'</div>':'<p class="gxnote">'+L3('아직 희귀·전설 카드가 없어요. 뽑기에서 해금해 보세요','No Rare or Legendary cards yet. Unlock some by drawing','还没有稀有·传说卡。去抽取解锁吧')+'</p>';}
  $('gxBody').innerHTML=h;gxBtn();}
function openCodex(){GX_TAB=GX_TAB||'draw';gxRender();$('ovCodex').hidden=false;$('ovStart').hidden=true;setTimeout(()=>{const b=$('gxTabs').querySelector('.on');if(b)b.focus();},0);}
function closeCodex(){if(GX_RV)gxRvClose();$('ovCodex').hidden=true;if(!running)$('ovStart').hidden=false;gxBtn();updMetaBtn();const b=$('btnCodex');if(b&&!running)b.focus();}
/* the flip: one card at a time; Legendary flips glow gold with a fanfare */
function gxReveal(res){const rv=$('gxReveal'),reduce=matchMedia('(prefers-reduced-motion: reduce)').matches;GX_RV={res,k:0,t:null};
  rv.innerHTML='<div class="gxrvg'+(res.length>1?' ten':'')+'">'+res.map((o,i)=>{const a=AUGS.find(x=>x.id===o.id),c=META.cx[o.id];
    const tag=o.nw?'<span class="nw">NEW!</span>':o.up?'<span class="up">Lv '+o.up+'!</span>':o.max?'<span class="sh">MAX</span>':'<span class="sh">'+L3('조각 +1','Shard +1','碎片 +1')+'</span>';
    return '<div class="gxf r-'+o.r+'" data-i="'+i+'"><div class="gxin"><div class="gxbk">🔥</div><div class="gxfr"><span class="gi">'+a.ic+'</span><b>'+a.n+'</b><em>'+augRarN(o.r)+' · Lv '+(c?c.lv:1)+'</em>'+tag+'</div></div></div>';}).join('')+'</div>'+
    '<div class="row"><button type="button" class="big" id="gxRvSkip">'+L3('모두 뒤집기','Reveal all','全部翻开')+'</button><button type="button" class="big pri" id="gxRvOk" hidden>'+L3('확인','OK','确定')+'</button></div>';
  rv.hidden=false;$('gxRvSkip').focus();
  const flip=()=>{if(!GX_RV)return;const i=GX_RV.k++;const el=rv.querySelector('.gxf[data-i="'+i+'"]');if(!el){gxRvDone();return;}el.classList.add('on');const r=res[i].r;
    if(r==='l'){sfx('achieve');setTimeout(()=>sfx('upgrade'),260);el.classList.add('lg');rv.classList.remove('flash');void rv.offsetWidth;rv.classList.add('flash');}else sfx(r==='r'?'level':'ui');
    GX_RV.t=setTimeout(flip,reduce?60:(r==='l'?900:res.length>1?260:420));};
  GX_RV.t=setTimeout(flip,reduce?0:350);}
function gxRvDone(){if(!GX_RV)return;clearTimeout(GX_RV.t);const rv=$('gxReveal');rv.querySelectorAll('.gxf').forEach(e=>{if(!e.classList.contains('on')){e.classList.add('on');if(e.classList.contains('r-l'))e.classList.add('lg');}});
  GX_RV.k=1e9;$('gxRvSkip').hidden=true;$('gxRvOk').hidden=false;$('gxRvOk').focus();}
function gxRvClose(){if(GX_RV)clearTimeout(GX_RV.t);GX_RV=null;const rv=$('gxReveal');rv.hidden=true;rv.innerHTML='';rv.classList.remove('flash');gxRender();const b=$('gxBody').querySelector('[data-gxdraw]');if(b&&!b.disabled)b.focus();}

window.addEventListener('load',()=>{
  const css=document.createElement('style');css.textContent=`
#ovCodex .panel{max-width:980px}
.gx .gxrates{border:1px solid var(--line);border-radius:12px;padding:12px 14px;margin:10px 0;display:grid;gap:6px}
.gx .gxrr{display:flex;gap:16px;flex-wrap:wrap;font-size:17px}.gx .gxrr i{display:inline-block;width:12px;height:12px;border-radius:3px;margin-right:6px;vertical-align:-1px}
.gx .gxrr .r-c i{background:#c3ccd5}.gx .gxrr .r-r i{background:#4aa8ff}.gx .gxrr .r-l i{background:#ffc23a}
.gx .gxpity{display:flex;gap:14px;flex-wrap:wrap}.gx .gxpity span{background:rgba(255,190,90,.14);border-radius:8px;padding:5px 10px}
.gx .gxnote{opacity:.85;font-size:14px;margin:8px 0}.gx .gxbtns{justify-content:center}
.gx .gxh{margin:14px 0 6px;font-size:16px}.gx .gxh.r-l{color:#e0a020}.gx .gxh.r-r{color:#3f97ea}
.gxg{display:grid;grid-template-columns:repeat(auto-fill,minmax(150px,1fr));gap:8px}
.gxc{position:relative;display:flex;flex-direction:column;gap:3px;text-align:left;padding:10px;border-radius:12px;border:2px solid #c3ccd5;background:rgba(127,127,127,.12);color:inherit;font:inherit;min-height:120px}
.gxc.r-r{border-color:#4aa8ff}.gxc.r-l{border-color:#ffc23a;box-shadow:0 0 12px rgba(255,194,58,.35)}
.gxc .gi{font-size:26px;line-height:1}.gxc b{font-size:15px}.gxc em{font-style:normal;font-size:12px;opacity:.8}.gxc small{font-size:12.5px;opacity:.92}
.gxc.lock{opacity:.6;align-items:center;justify-content:center;text-align:center}.gxc.lock .gi{font-size:38px;width:52px;height:52px;border-radius:50%;background:rgba(0,0,0,.35);display:flex;align-items:center;justify-content:center;color:#ddd}
.gxbar{display:block;height:6px;border-radius:3px;background:rgba(0,0,0,.3);overflow:hidden}.gxbar i{display:block;height:100%;background:#ff9a4a}
.gxsh{font-size:12px;opacity:.85}.gxhost{font-size:11px;opacity:.7}
button.gxc{cursor:pointer}button.gxc.sel{outline:3px solid #ffd27a;outline-offset:1px;background:rgba(255,200,90,.2)}button.gxc.sel::after{content:'✔';position:absolute;top:6px;right:9px;font-size:18px;color:#ffd27a}
.gxslots{display:grid;grid-template-columns:repeat(3,1fr);gap:8px;margin:8px 0 12px}.gxslot{border:2px dashed var(--line);border-radius:10px;padding:10px;text-align:center;font-size:14px}
.gxslot.r-r{border:2px solid #4aa8ff}.gxslot.r-l{border:2px solid #ffc23a}.gxslot.lock{opacity:.5}
#gxReveal{position:fixed;inset:0;z-index:60;background:rgba(8,10,14,.9);display:flex;flex-direction:column;align-items:center;justify-content:flex-start;gap:16px;padding:16px;overflow:auto}
#gxReveal>.gxrvg{margin-top:auto}#gxReveal>.row{margin-bottom:auto}
#gxReveal[hidden]{display:none}#gxReveal.flash{animation:gxflash .9s ease-out}
@keyframes gxflash{0%{background:rgba(255,214,110,.75)}100%{background:rgba(8,10,14,.9)}}
.gxrvg{display:grid;grid-template-columns:repeat(1,150px);gap:12px;justify-content:center}.gxrvg.ten{width:100%;max-width:680px;grid-template-columns:repeat(5,1fr)}
.gxf{height:190px;perspective:700px}.gxrvg.ten .gxf{height:160px}
.gxin{position:relative;width:100%;height:100%;transition:transform .45s ease;transform-style:preserve-3d}.gxf.on .gxin{transform:rotateY(180deg)}
.gxbk,.gxfr{position:absolute;inset:0;border-radius:12px;backface-visibility:hidden;-webkit-backface-visibility:hidden;display:flex;flex-direction:column;align-items:center;justify-content:center;gap:4px;text-align:center;color:#fff;padding:6px}
.gxbk{background:linear-gradient(135deg,#3a2a1c,#1e1510);border:2px solid #7a5a3a;font-size:34px}
.gxfr{transform:rotateY(180deg);background:linear-gradient(160deg,#25303a,#141a20);border:3px solid #c3ccd5}
.gxf.r-r .gxfr{border-color:#4aa8ff;background:linear-gradient(160deg,#1c3550,#121c28)}
.gxf.r-l .gxfr{border-color:#ffc23a;background:linear-gradient(160deg,#5a4210,#21180a)}
.gxf.lg .gxfr{animation:gxgold 1.6s ease-in-out infinite alternate}
@keyframes gxgold{from{box-shadow:0 0 10px 2px rgba(255,200,70,.6)}to{box-shadow:0 0 30px 10px rgba(255,214,110,.95)}}
.gxfr .gi{font-size:36px}.gxfr b{font-size:14px;color:#fff}.gxfr em{font-style:normal;font-size:12px;opacity:.85}
.gxfr span.nw,.gxfr span.up{background:#ff9a4a;color:#2a1608;border-radius:6px;padding:1px 6px;font-size:12px;font-weight:700}.gxfr span.sh{font-size:12px;opacity:.85}
.picks .pk.rar-r{border-color:#4aa8ff}.picks .pk.rar-l{border-color:#ffc23a;box-shadow:0 0 14px rgba(255,194,58,.45)}.picks .pk em.rt{font-style:normal;font-size:12px;opacity:.8}
@media (max-width:640px),(max-height:480px){#gxReveal{gap:8px;padding:8px}.gxrvg.ten{gap:6px}.gxrvg.ten .gxf{height:112px}.gxrvg.ten .gxfr{padding:3px;gap:2px}.gxrvg.ten .gxfr b{font-size:11px}.gxrvg.ten .gxfr em,.gxrvg.ten .gxfr span:not(.gi){font-size:10.5px}.gxrvg.ten .gi{font-size:22px}}
@media (max-width:420px){.gxrvg.ten{grid-template-columns:repeat(3,1fr)}.gxslots{grid-template-columns:1fr}.gxg{grid-template-columns:repeat(auto-fill,minmax(130px,1fr))}}
@media (prefers-reduced-motion:reduce){.gxin{transition:none}.gxf.lg .gxfr,#gxReveal.flash{animation:none}}`;document.head.appendChild(css);
  const ov=document.createElement('div');ov.className='overlay';ov.id='ovCodex';ov.hidden=true;ov.setAttribute('role','dialog');ov.setAttribute('aria-labelledby','gxT');
  ov.innerHTML='<div class="panel wide gx" style="position:relative"><button class="xbtn" id="gxX" aria-label="'+L3('닫기','Close','关闭')+'"><svg viewBox="0 0 24 24"><path d="M6 6l12 12M18 6L6 18" stroke="currentColor" stroke-width="2.4" stroke-linecap="round"/></svg></button>'+
    '<div class="hhead"><span class="pg" id="gxEm"></span><h2 id="gxT"></h2></div><div class="tabs" role="tablist" id="gxTabs"></div><div id="gxBody"></div><div id="gxReveal" hidden aria-live="polite"></div></div>';
  document.body.appendChild(ov);
  const bm=$('btnMeta');if(bm){const b=document.createElement('button');b.className='big';b.id='btnCodex';b.type='button';bm.insertAdjacentElement('afterend',b);b.addEventListener('click',openCodex);gxBtn();}
  $('gxX').addEventListener('click',closeCodex);
  ov.addEventListener('click',e=>{const t=e.target.closest('button');if(!t)return;
    if(t.dataset.gxtab){GX_TAB=t.dataset.gxtab;sfx('tab');gxRender();const b=$('gxTabs').querySelector('.on');if(b)b.focus();return;}
    if(t.dataset.gxdraw){const res=gxDraw(+t.dataset.gxdraw);if(!res){sfx('err');return;}sfx('chest');gxRender();gxReveal(res);return;}
    if(t.dataset.gxsa){const id=t.dataset.gxsa,n=augSlots();let sa=META.sa.slice(0,n);if(sa.includes(id))sa=sa.filter(x=>x!==id);else{if(sa.length>=n)sa.shift();sa.push(id);}META.sa=sa;saveMeta();sfx('ui');gxRender();const nb=$('gxBody').querySelector('[data-gxsa="'+id+'"]');if(nb)nb.focus();return;}
    if(t.id==='gxRvSkip'){gxRvDone();return;}if(t.id==='gxRvOk'){gxRvClose();return;}});
  {const _ct=closeTopOverlay;closeTopOverlay=function(){if(!$('ovCodex').hidden){if(GX_RV){if(GX_RV.k<1e9)gxRvDone();else gxRvClose();}else closeCodex();return true;}return _ct();};}
  {const _ub=updMetaBtn;updMetaBtn=function(){_ub();gxBtn();};}
});
