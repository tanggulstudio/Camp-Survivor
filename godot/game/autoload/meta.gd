## Meta — embers, the augment codex and starting augments (web defense/js/gacha.js, localStorage csd-meta-v1).
## Saved in user://meta.cfg through Store. Embers are only earned by playing and only spent here:
## nothing is sold for real money. The draw odds below are the ones shown on the draw screen.
##   em / tot      embers now / ever
##   cx            card id -> [level 1–5, shards]   (common cards count as Lv 1 until drawn)
##   pity          draws since the last Rare-or-better ("r") and since the last Legendary ("l")
##   sa            starting augments (Rare / Legendary card ids), slots = 1 + aslot
##   first         "first time" rewards already paid (p2, p3, hid, ch1…ch10)
##   up            Ember Altar levels (world.js MUP, Defense list), incl. "aslot" = extra starting-augment slots
##   hair / hairs  name tag colour picked / bought (web META.hair / META.hairs — once a hair colour)
##   cape / capes  aura colour at the hero's feet picked / bought (web META.cape / META.capes — once a cape colour)
##   story         story scenes seen at least once (scripts/story.gd), to watch again from the codex
##   mon           the monster codex: monsters, forest lords and bosses beaten at least once (scripts/bestiary.gd)
##   ach / title   achievements earned (id -> true) and the title worn above the name tag (scripts/achievements.gd)
##   daily         Today's Challenge records: date -> {c class, r rounds held, t seconds, k kills} (scripts/daily.gd)
##   rel           relics found at least once (relics.gd codex): id -> true
##   hist          the last 10 finished runs (results screen, codex "Records"): [{date, c class, tr tier, r rounds,
##                 k kills, l level, em embers, w won, d difficulty, sk top skill}], newest first
##   dwin          round 100 cleared once: challenge rules unlocked (defense.js META.dwin)
## The run being set up (title → difficulty and rules → class) lives here too: diff, mut, and "pending" — what
## main.gd must do after the scene reloads (continue a saved run, or go back to this morning after losing a life).
extends Node

const ONE := 15
const TEN := 135
const P := {"c": 0.60, "r": 0.32, "l": 0.08}
const PITY_R := 10
const PITY_L := 40
const MAX_LV := 5
const SLOT_COST := [60, 150]
const RCOL := {"c": Color("#c3ccd5"), "r": Color("#4aa8ff"), "l": Color("#ffc23a")}
## nights.js: the pick of 3 comes only after every 5th round (the boss rounds), so each card is stronger:
## ×AUG_X to its effect and +1 to counts (augM / augQ)
const AUG_EVERY := 5
const AUG_X := 1.75
## in-run pick of 3: rarer cards come up a little less often
const OFFER_W := {"c": 1.0, "r": 0.75, "l": 0.4}

var em := 0
var tot := 0
var cx := {}
var pity := {"r": 0, "l": 0}
var sa: Array = []
var first := {}
var pulls := 0
var up := {}
var dwin := false
var rel := {}
var daily := {}
var hist: Array = []
var ach := {}
var mon := {}
var story := {}
var title := ""
var daily_run := ""      # this run is Today's Challenge for that date (not saved; Daily)
var best := 0
var guide := false     # the first-run guide was finished or skipped
var hair := ""
var hairs := {}
var cape := ""
var capes := {}
var diff := "normal"     # this run's difficulty (net.js DIFF)
var mut: Array = []     # this run's challenge rules (net.js MUTS)
var pending := {}       # {"mode": "continue"|"life", ...} read once by main.gd after a scene reload
var net_after_pick := false   # title "Play with friends": open the room panel once the class is picked
var run := 0            # embers earned in this run (game over / victory screens)
var _frac := 0.0


func _ready() -> void:
	load_meta()


func load_meta() -> void:
	var c: ConfigFile = Store.load_cfg(Store.META)
	if c == null:
		return
	em = int(c.get_value("meta", "em", 0))
	tot = int(c.get_value("meta", "tot", 0))
	cx = c.get_value("meta", "cx", {})
	pity = c.get_value("meta", "pity", {"r": 0, "l": 0})
	sa = c.get_value("meta", "sa", [])
	first = c.get_value("meta", "first", {})
	pulls = int(c.get_value("meta", "pulls", 0))
	up = c.get_value("meta", "up", {})
	# the first codex build kept the slot count on its own
	var old_slots := int(c.get_value("meta", "aslot", 0))
	if old_slots > int(up.get("aslot", 0)):
		up["aslot"] = old_slots
	dwin = bool(c.get_value("meta", "dwin", false))
	rel = c.get_value("meta", "rel", {})
	daily = c.get_value("meta", "daily", {})
	ach = c.get_value("meta", "ach", {})
	mon = c.get_value("meta", "mon", {})
	story = c.get_value("meta", "story", {})
	title = str(c.get_value("meta", "title", ""))
	best = int(c.get_value("meta", "best", 0))
	guide = bool(c.get_value("meta", "guide", false))
	hair = str(c.get_value("meta", "hair", ""))
	hairs = c.get_value("meta", "hairs", {})
	cape = str(c.get_value("meta", "cape", ""))
	capes = c.get_value("meta", "capes", {})
	hist = c.get_value("meta", "hist", [])


func save_meta() -> void:
	var c := ConfigFile.new()
	for k in ["em", "tot", "cx", "pity", "sa", "first", "pulls", "up", "dwin", "best", "hair", "hairs", "cape", "capes", "rel", "daily", "ach", "title", "mon", "story", "guide", "hist"]:
		c.set_value("meta", k, get(k))
	Store.save_cfg(Store.META, c)


## After "Delete my data": back to a fresh start in memory too.
func reset() -> void:
	em = 0; tot = 0; cx = {}; pity = {"r": 0, "l": 0}; sa = []; first = {}; pulls = 0; up = {}; dwin = false; best = 0; hair = ""; hairs = {}; cape = ""; capes = {}; rel = {}; daily = {}; ach = {}; title = ""; mon = {}; story = {}; guide = false; hist = []; run = 0; _frac = 0.0


# ---------- cards ----------

func cards() -> Array:
	# days.js: no building, so no wall / spike / cheap cards in the codex or the draws either
	return Data.get_table("augments").filter(func(a): return not ["wall", "spike", "cheap"].has(a["id"]))


func card(id: String) -> Dictionary:
	for a in cards():
		if a["id"] == id:
			return a
	return {}


func rar_name(r: String) -> String:
	match r:
		"l": return Data.L3("전설", "Legendary", "传说")
		"r": return Data.L3("희귀", "Rare", "稀有")
	return Data.L3("일반", "Common", "普通")


func lv(id: String) -> int:
	if cx.has(id):
		return int(cx[id][0])
	return 1 if card(id).get("r", "c") == "c" else 0


func m(id: String) -> float:
	return (1.0 + 0.15 * (maxi(1, lv(id)) - 1)) * AUG_X


func q(id: String) -> int:
	return 2 + (maxi(1, lv(id)) - 1) / 2


func ok(a: Dictionary) -> bool:
	return a.get("r", "c") == "c" or cx.has(a["id"])


## nights.js augAmt: what one copy of a stat card adds at its codex level.
func amt(a: Dictionary) -> float:
	var id: String = a["id"]
	if id == "multi":
		return 1.0 + (1.0 if lv("multi") >= 5 else 0.0)
	if a.get("pk", "") == "bounce":
		return float(roundi(float(a["v"]) * m(id)))
	return float(a["v"]) * m(id)


static func _f(x: float) -> String:
	var v := snappedf(x, 0.1)
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(v)


static func _f2(x: float) -> String:
	var v := snappedf(x, 0.01)
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(v)


## The card's effect at a codex level (web gacha.js augDesc).
func desc(a: Dictionary, at := 0) -> String:
	var L := maxi(1, at if at > 0 else lv(a["id"]))
	var M := (1.0 + 0.15 * (L - 1)) * AUG_X
	var Q := 2 + (L - 1) / 2
	var t: Array
	match a["id"]:
		"atk": t = ["공격력 +{v}%", "ATK +{v}%", "攻击+{v}%", _f(12 * M)]
		"hp": t = ["최대 체력 +{v}%", "Max HP +{v}%", "最大生命+{v}%", _f(15 * M)]
		"aspd": t = ["공격 속도 +{v}%", "Attack speed +{v}%", "攻速+{v}%", _f(10 * M)]
		"crit": t = ["치명타 확률 +{v}%", "Crit chance +{v}%", "暴击率+{v}%", _f(8 * M)]
		"multi": t = ["다중 공격 +{v}명 (없으면 2명부터)", "Multi-attack +{v} target (starts at 2)", "多重攻击+{v}（没有则从2个开始）", str(2 if L >= 5 else 1)]
		"bounce": t = ["튕기는 공격 +{v}번", "Ricochet +{v} bounces", "弹射+{v}次", str(roundi(2 * M))]
		"splash": t = ["맞은 적 주변 {v}칸에 40% 피해 (겹치면 넓어짐)", "40% splash in {v} tiles (stacks wider)", "命中周围{v}格40%伤害（叠加变大）", _f2(0.6 * M)]
		"leech": t = ["준 피해의 {v}% 회복", "Heal {v}% of damage dealt", "回复造成伤害的{v}%", _f(4 * M)]
		"cdr": t = ["재사용 대기 -{v}%", "Cooldowns −{v}%", "冷却-{v}%", _f(8 * M)]
		"wall": t = ["벽 체력 +{v}%, 모든 건물 수리", "Walls +{v}% HP, repair everything", "墙壁生命+{v}%，修复所有建筑", _f(40 * M)]
		"spike": t = ["가시 함정 피해 +{v}%", "Spike traps +{v}% damage", "尖刺陷阱伤害+{v}%", _f(60 * M)]
		"cheap": t = ["건물 값 -{v}%", "Buildings −{v}% cost", "建筑费用-{v}%", _f(8 * M)]
		"guard": t = ["계속 곁에서 싸우는 경비병 +{v}", "{v} permanent guard(s) join you", "{v}名守卫永久加入", str(Q)]
		"summ": t = ["소환수·경비병 피해 +{v}%", "Summons and guards +{v}% damage", "召唤物与守卫伤害+{v}%", _f(20 * M)]
		"gold": t = ["처치 금화 +{v}%", "Kill gold +{v}%", "击杀金币+{v}%", _f(15 * M)]
		"irate": t = ["이자율 +{v}% (기본 5%)", "Interest rate +{v}% (base 5%)", "利率+{v}%（基础5%）", _f(2 * M)]
		"stones": t = ["강화석 +{v} 지금 받기", "Get {v} upgrade stones now", "立即获得{v}个强化石", str(roundi(5 * M))]
		"soul": t = ["보스의 혼 +{v} 지금 받기", "Get {v} boss soul(s) now", "立即获得{v}个首领之魂", str(Q)]
		"core": t = ["화톳불 최대 체력 +{v}%, 전부 회복", "Campfire max HP +{v}%, full heal", "篝火最大生命+{v}%并回满", _f(20 * M)]
		"coreregen": t = ["밤마다 화톳불이 초당 {v}% 회복", "Campfire heals {v}%/s at night", "夜间篝火每秒回复{v}%", _f2(0.2 * M)]
		"ticket": t = ["탑 입장권 +{v}", "Tower ticket +{v}", "塔入场券+{v}", str(Q)]
		"deal": t = ["지금 금화 +{v}, 대신 적 수 +10%", "+{v} gold now, but +10% enemies", "立即+{v}金币，但敌人数量+10%", str(roundi(150 * M))]
		"glass": t = ["공격력 +{v}%, 대신 최대 체력 -15%", "+{v}% ATK, but −15% max HP", "攻击+{v}%，但最大生命-15%", _f(30 * M)]
		"phoenix": t = ["한 판에 한 번, 화톳불이 꺼질 때 {v}%로 되살아나요", "Once per run, the campfire revives at {v}% when it goes out", "每局一次，篝火熄灭时以{v}%复燃", _f(minf(80.0, 50 * M))]
		"goldfire": t = ["화톳불이 불씨를 쏠 때마다 금화 +{v}", "+{v} gold every time the campfire shoots an ember", "篝火每射出一枚余烬金币+{v}", str(Q)]
		"echo": t = ["스킬을 쓰면 {v}% 확률로 재사용 대기 초기화", "Skills have a {v}% chance to reset their cooldown", "使用技能时{v}%几率重置冷却", _f(25 * M)]
		"storm": t = ["튕기는 공격 +{v}번", "Ricochet +{v} bounces", "弹射+{v}次", str(roundi(4 * M))]
		"giant": t = ["최대 체력 +{v}%, 초당 체력 {w}% 회복", "Max HP +{v}%, regenerate {w}% HP per second", "最大生命+{v}%，每秒回复{w}%生命", _f(40 * M), _f2(M)]
		"midas": t = ["처치 금화 +{v}%, 대신 이자 없음", "Kill gold +{v}%, but no interest", "击杀金币+{v}%，但没有利息", _f(60 * M)]
		_: return str(a.get("d", ""))
	var s: String = Data.L3(t[0], t[1], t[2]).replace("{v}", t[3])
	return s.replace("{w}", t[4]) if t.size() > 4 else s


# ---------- embers ----------

## Everything earned in a run: ×1.5 with challenge rules on, counted for the result screen.
func give(n: int) -> int:
	if n <= 0:
		return 0
	var v := n * (1.5 if not mut.is_empty() else 1.0) + _frac
	var k := floori(v + 1e-9)
	_frac = v - k
	em += k
	tot += k
	run += k
	save_meta()
	return k


## "First time" rewards (+5 once per device): first promotion, first 3rd promotion, first hidden class, each chapter.
func first_time(key: String) -> int:
	if first.has(key):
		return 0
	first[key] = 1
	return give(5)


func draws_left() -> int:
	return em / ONE


## A finished run into the history (newest first, at most 10).
func add_hist(h: Dictionary) -> void:
	hist.push_front(h)
	while hist.size() > 10:
		hist.pop_back()
	save_meta()


func diff_name(id: String) -> String:
	for d in diffs():
		if d["id"] == id:
			return d["n"]
	return id


func run_line() -> String:
	return Data.L3("이번 판 불씨 +%d · 뽑기 %d회 가능 (모은 불씨 %d)" % [run, draws_left(), em],
		"Embers this run +%d · %d draw(s) available (%d total)" % [run, draws_left(), em],
		"本局余烬 +%d · 可抽%d次（共%d）" % [run, draws_left(), em])


# ---------- drawing ----------

func need(l: int) -> int:
	return l * 2


func roll() -> Dictionary:
	var r := "c"
	if int(pity["l"]) >= PITY_L - 1:
		r = "l"
	else:
		var x := randf()
		r = "l" if x < P["l"] else ("r" if x < P["l"] + P["r"] else "c")
		if r == "c" and int(pity["r"]) >= PITY_R - 1:
			r = "l" if randf() < P["l"] / (P["l"] + P["r"]) else "r"
	pity["r"] = int(pity["r"]) + 1 if r == "c" else 0
	pity["l"] = 0 if r == "l" else int(pity["l"]) + 1
	var pool := cards().filter(func(a): return a.get("r", "c") == r)
	var a: Dictionary = pool[randi() % pool.size()]
	var id: String = a["id"]
	var out := {"id": id, "r": r}
	if not cx.has(id) and r != "c":
		cx[id] = [1, 0]
		out["new"] = true
	else:
		if not cx.has(id):
			cx[id] = [1, 0]
		var c: Array = cx[id]
		if c[0] >= MAX_LV:
			out["max"] = true
		else:
			c[1] += 1
			out["shard"] = true
			while c[0] < MAX_LV and c[1] >= need(c[0]):
				c[1] -= need(c[0])
				c[0] += 1
				out["up"] = c[0]
			if c[0] >= MAX_LV:
				c[1] = 0
	return out


## n = 1 or 10. Returns the results, or [] when there are not enough embers.
func draw(n: int) -> Array:
	var cost := TEN if n == 10 else ONE * n
	if em < cost:
		return []
	em -= cost
	var res := []
	for k in n:
		res.append(roll())
	pulls += n
	save_meta()
	return res


func slots() -> int:
	return 1 + mlv("aslot")


# ---------- Ember Altar (world.js MUP, the Defense list) ----------

func mlv(id: String) -> int:
	# Today's Challenge is the same for everyone: no Ember Altar bonuses in it
	if daily_run != "":
		return 0
	return int(up.get(id, 0))


## g 1 = always on, g 2 = new-game bonuses.
func mups() -> Array:
	return [
		{"id": "body", "g": 1, "max": 3, "cost": [8, 16, 30], "n": Data.L3("강인한 몸", "Hardy Body", "强韧体魄"), "d": Data.L3("최대 체력 +8%", "Max HP +8%", "最大生命+8%")},
		{"id": "blade", "g": 1, "max": 3, "cost": [10, 20, 35], "n": Data.L3("날 선 손", "Keen Edge", "锋利之手"), "d": Data.L3("공격력 +6%", "ATK +6%", "攻击+6%")},
		{"id": "xp", "g": 1, "max": 3, "cost": [10, 20, 35], "n": Data.L3("빠른 깨달음", "Quick Study", "快速领悟"), "d": Data.L3("경험치 +5%", "XP +5%", "经验+5%")},
		{"id": "speed", "g": 1, "max": 3, "cost": [8, 16, 28], "n": Data.L3("날쌘 발", "Fleet Feet", "敏捷步伐"), "d": Data.L3("이동 속도 +3%", "Move speed +3%", "移动速度+3%")},
		{"id": "luck", "g": 1, "max": 3, "cost": [12, 24, 40], "n": Data.L3("행운의 별", "Lucky Star", "幸运之星"), "d": Data.L3("희귀 장비가 나올 확률 +15%", "Rare gear drop chance +15%", "稀有装备掉落率+15%")},
		{"id": "wind", "g": 1, "max": 1, "cost": [45], "n": Data.L3("두 번째 숨", "Second Wind", "第二口气"), "d": Data.L3("하루에 한 번, 쓰러질 피해를 받아도 체력 30%로 버텨요", "Once a day, survive a fatal blow with 30% HP", "每天一次，受到致命伤害时以30%生命撑住")},
		{"id": "day", "g": 1, "max": 3, "cost": [10, 20, 35], "n": Data.L3("긴 하루", "Long Days", "漫长白昼"), "d": Data.L3("낮이 4초 길어져요", "Days last 4s longer", "白天延长4秒")},
		{"id": "start", "g": 2, "max": 3, "cost": [5, 10, 20], "n": Data.L3("넉넉한 짐", "Full Pack", "充足行囊"), "d": Data.L3("새 게임 시작 금화 +20", "New games start with +20 gold", "新游戏开局金币+20")},
		{"id": "gold", "g": 2, "max": 3, "cost": [5, 10, 20], "n": Data.L3("두둑한 주머니", "Heavy Purse", "鼓鼓钱袋"), "d": Data.L3("새 게임 시작 금화 +40", "New games start with +40 gold", "新游戏开局金币+40")},
		{"id": "core", "g": 2, "max": 3, "cost": [8, 16, 30], "n": Data.L3("든든한 화톳불", "Stout Bonfire", "坚实篝火"), "d": Data.L3("새 게임 화톳불 최대 체력 +10%", "Bonfire max HP +10% in new games", "新游戏篝火最大生命+10%")},
		{"id": "life", "g": 2, "max": 2, "cost": [30, 60], "n": Data.L3("끈질긴 불꽃", "Stubborn Flame", "顽强火焰"), "d": Data.L3("새 게임 목숨 +1", "+1 life in new games", "新游戏生命数+1")},
		{"id": "wall", "g": 2, "max": 3, "cost": [8, 16, 28], "n": Data.L3("튼튼한 울타리", "Sturdy Walls", "坚固围栏"), "d": Data.L3("새 게임 벽 내구도 +10%", "Wall HP +10% in new games", "新游戏墙壁耐久+10%")},
		{"id": "tower", "g": 2, "max": 3, "cost": [10, 20, 35], "n": Data.L3("정밀 장치", "Sharpshooter Devices", "精密装置"), "d": Data.L3("새 게임 기술자 장치(지뢰·드론·포격) 공격력 +6%", "Engineer devices (mines, drones, strikes) +6% damage in new games", "新游戏工程师装置（地雷·无人机·炮击）攻击+6%")},
		{"id": "bomb", "g": 2, "max": 2, "cost": [6, 12], "n": Data.L3("폭탄 주머니", "Bomb Pouch", "炸弹袋"), "d": Data.L3("새 게임 시작 폭탄 +2", "Start new games with +2 bombs", "新游戏开局炸弹+2")},
		{"id": "estone", "g": 2, "max": 3, "cost": [8, 16, 28], "n": Data.L3("든든한 시작", "Solid Start", "稳健开局"), "d": Data.L3("새 게임 시작 강화석 +2", "Start new games with +2 upgrade stones", "新游戏开局强化石+2")},
		{"id": "ticket", "g": 2, "max": 2, "cost": [15, 35], "n": Data.L3("탑의 단골", "Tower Regular", "塔的常客"), "d": Data.L3("새 게임 시작 탑 입장권 +1", "Start new games with +1 tower ticket", "新游戏开局塔入场券+1")},
		{"id": "reroll", "g": 2, "max": 3, "cost": [20, 40, 70], "n": Data.L3("다시 뽑기", "Reroll", "重新抽取"), "d": Data.L3("판마다 강화 카드를 1번 더 다시 뽑을 수 있어요", "One more reroll of the upgrade cards per run", "每局可多重抽一次强化卡")},
		{"id": "lvl", "g": 2, "max": 2, "cost": [25, 60], "n": Data.L3("빠른 출발", "Quick Start", "快速出发"), "d": Data.L3("새 게임 시작 레벨 +1", "Start new games one level higher", "新游戏开局等级+1")},
		{"id": "aslot", "g": 2, "max": 2, "cost": SLOT_COST, "n": Data.L3("시작 증강 칸", "Starting augment slot", "初始增强栏位"), "d": Data.L3("시작 증강을 하나 더 들고 가요 (기본 1칸)", "Carry one more starting augment (1 slot by default)", "多带一个初始增强（默认1格）")},
	]


func mup_cost(u: Dictionary) -> int:
	var lv := mlv(u["id"])
	return 0 if lv >= int(u["max"]) else int(u["cost"][lv])


func buy_mup(id: String) -> bool:
	for u in mups():
		if u["id"] == id:
			var c := mup_cost(u)
			if c <= 0 or em < c:
				return false
			em -= c
			up[id] = mlv(id) + 1
			save_meta()
			return true
	return false


# ---------- name tag and aura colours (world.js HAIRS / CAPES: the class pictures hide hair and cape) ----------

func hair_list() -> Array:
	return [
		{"id": "", "c": Color("#ffe6a8"), "cost": 0, "n": Data.L3("기본 크림색", "Default cream", "默认奶油色")},
		{"id": "black", "c": Color("#22202a"), "cost": 8, "n": Data.L3("검은색", "Black", "黑色")},
		{"id": "gold", "c": Color("#d8a840"), "cost": 8, "n": Data.L3("금빛", "Golden", "金色")},
		{"id": "red", "c": Color("#a8402a"), "cost": 8, "n": Data.L3("붉은빛", "Red", "红色")},
		{"id": "silver", "c": Color("#c8d0d8"), "cost": 12, "n": Data.L3("은빛", "Silver", "银色")},
		{"id": "pink", "c": Color("#e890b4"), "cost": 12, "n": Data.L3("벚꽃빛", "Cherry Blossom", "樱花色")},
		{"id": "blue", "c": Color("#4a7ac8"), "cost": 12, "n": Data.L3("바다빛", "Ocean Blue", "海蓝色")},
		{"id": "flame", "c": Color("#ff7a3a"), "cost": -1, "n": Data.L3("불꽃빛", "Flame", "火焰色")},
	]


func cape_list() -> Array:
	return [
		{"id": "", "c": Color("#2f6a54"), "cost": 0, "n": Data.L3("직업 색", "Class color", "职业颜色")},
		{"id": "red", "c": Color("#b8423a"), "cost": 15, "n": Data.L3("노을빛", "Sunset", "晚霞色")},
		{"id": "blue", "c": Color("#3a5aa8"), "cost": 15, "n": Data.L3("밤하늘빛", "Night Sky", "夜空色")},
		{"id": "violet", "c": Color("#7a4ab0"), "cost": 25, "n": Data.L3("별꽃빛", "Starflower", "星花色")},
		{"id": "white", "c": Color("#dfe8ee"), "cost": 25, "n": Data.L3("눈꽃빛", "Snowflake", "雪花色")},
		{"id": "gold", "c": Color("#e0a830"), "cost": 40, "n": Data.L3("태양빛", "Sun", "太阳色")},
		{"id": "abyss", "c": Color("#6a2a9a"), "cost": -1, "n": Data.L3("심연빛", "Abyss", "深渊色")},
	]


func tag_col() -> Color:
	for h in hair_list():
		if h["id"] == hair:
			return h["c"]
	return Color("#ffe6a8")


## The aura at the hero's feet: the picked colour, or the class colour by default.
func aura_col(class_col: Color) -> Color:
	for c in cape_list():
		if c["id"] == cape and cape != "":
			return c["c"]
	return class_col


## kind "hair" or "cape": buy once with embers, then pick it. False when there are not enough embers.
func use_color(kind: String, id: String) -> bool:
	var own: Dictionary = hairs if kind == "hair" else capes
	for it in (hair_list() if kind == "hair" else cape_list()):
		if it["id"] != id:
			continue
		var cost: int = it["cost"]
		# cost -1: only an achievement gives it
		if cost < 0 and not own.has(id):
			return false
		if cost > 0 and not own.has(id):
			if em < cost:
				return false
			em -= cost
			own[id] = 1
		set(kind, id)
		save_meta()
		return true
	return false


# ---------- difficulty and challenge rules (net.js DIFF / MUTS) ----------

func diffs() -> Array:
	return [
		{"id": "easy", "col": Color("#7fd06a"), "n": Data.L3("쉬움", "Easy", "简单"), "d": Data.L3("몬스터 체력·공격력 -30%, 수 -25%. 화톳불 체력 +150. 처음이라면 이걸 추천해요!", "Monsters −30% HP and damage, 25% fewer. Campfire +150 HP. Recommended for your first run!", "怪物生命和攻击-30%，数量-25%。篝火生命+150。第一次玩推荐这个！")},
		{"id": "normal", "col": Color("#ffd27a"), "n": Data.L3("보통", "Normal", "普通"), "d": Data.L3("만든 사람이 생각한 기본 난이도예요. 적당히 긴장되고 적당히 버틸 만해요.", "The intended difficulty. Tense, but you can hold.", "制作者设想的基础难度。适度紧张，也能撑住。")},
		{"id": "hard", "col": Color("#ff8a6a"), "n": Data.L3("어려움", "Hard", "困难"), "d": Data.L3("몬스터 체력 +35%, 공격력 +25%, 수 +30%. 단단히 준비하세요!", "Monsters +35% HP, +25% damage, 30% more. Prepare well!", "怪物生命+35%，攻击+25%，数量+30%。做好准备！")},
	]


func muts() -> Array:
	return [
		{"id": "glass", "n": Data.L3("유리 대포", "Glass Cannon", "玻璃大炮"), "d": Data.L3("공격력 ×1.5 · 최대 체력 ×0.6", "ATK ×1.5 · Max HP ×0.6", "攻击×1.5 · 最大生命×0.6")},
		{"id": "horde", "n": Data.L3("몰려오는 밤", "Endless Horde", "汹涌之夜"), "d": Data.L3("밤 몬스터 수 ×1.4", "Night monsters ×1.4", "夜晚怪物数量×1.4")},
		{"id": "tough", "n": Data.L3("단단한 몬스터", "Tough Hides", "坚硬怪物"), "d": Data.L3("몬스터 체력 ×1.4", "Monster HP ×1.4", "怪物生命×1.4")},
		{"id": "short", "n": Data.L3("짧은 낮", "Short Days", "短暂白昼"), "d": Data.L3("낮 길이 -30%", "Days 30% shorter", "白天缩短30%")},
	]


func has_mut(id: String) -> bool:
	return mut.has(id)


## net.js dif(): the difficulty's numbers with the rules folded in.
func dif() -> Dictionary:
	var d: Dictionary = Rules.DIFF.get(diff, Rules.DIFF["normal"]).duplicate()
	d["hp"] *= 1.4 if has_mut("tough") else 1.0
	d["cnt"] *= 1.4 if has_mut("horde") else 1.0
	return d


## net.js mutXp: +20 % XP per rule.
func mut_xp() -> float:
	return 1.0 + 0.2 * mut.size()


func start_ok(a: Dictionary) -> bool:
	return not a.is_empty() and a.get("r", "c") != "c" and ok(a)


func toggle_start(id: String) -> void:
	var s := sa.slice(0, slots())
	if s.has(id):
		s.erase(id)
	else:
		if s.size() >= slots():
			s.pop_front()
		s.append(id)
	sa = s
	save_meta()
