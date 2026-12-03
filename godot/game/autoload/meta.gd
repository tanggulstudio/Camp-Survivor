## Meta — embers, the augment codex and starting augments (web defense/js/gacha.js, localStorage csd-meta-v1).
## Saved in user://meta.cfg through Store. Embers are only earned by playing and only spent here:
## nothing is sold for real money. The draw odds below are the ones shown on the draw screen.
##   em / tot      embers now / ever
##   cx            card id -> [level 1–5, shards]   (common cards count as Lv 1 until drawn)
##   pity          draws since the last Rare-or-better ("r") and since the last Legendary ("l")
##   sa            starting augments (Rare / Legendary card ids), slots = 1 + aslot
##   first         "first time" rewards already paid (p2, p3, hid, ch1…ch10)
extends Node

const ONE := 15
const TEN := 135
const P := {"c": 0.60, "r": 0.32, "l": 0.08}
const PITY_R := 10
const PITY_L := 40
const MAX_LV := 5
const SLOT_COST := [60, 150]
const RCOL := {"c": Color("#c3ccd5"), "r": Color("#4aa8ff"), "l": Color("#ffc23a")}
## in-run pick of 3: rarer cards come up a little less often
const OFFER_W := {"c": 1.0, "r": 0.75, "l": 0.4}

var em := 0
var tot := 0
var cx := {}
var pity := {"r": 0, "l": 0}
var sa: Array = []
var first := {}
var pulls := 0
var aslot := 0
var best := 0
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
	aslot = int(c.get_value("meta", "aslot", 0))
	best = int(c.get_value("meta", "best", 0))


func save_meta() -> void:
	var c := ConfigFile.new()
	for k in ["em", "tot", "cx", "pity", "sa", "first", "pulls", "aslot", "best"]:
		c.set_value("meta", k, get(k))
	Store.save_cfg(Store.META, c)


## After "Delete my data": back to a fresh start in memory too.
func reset() -> void:
	em = 0; tot = 0; cx = {}; pity = {"r": 0, "l": 0}; sa = []; first = {}; pulls = 0; aslot = 0; best = 0; run = 0; _frac = 0.0


# ---------- cards ----------

func cards() -> Array:
	return Data.get_table("augments")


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
	return 1.0 + 0.15 * (maxi(1, lv(id)) - 1)


func q(id: String) -> int:
	return 1 + (maxi(1, lv(id)) - 1) / 2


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
	var M := 1.0 + 0.15 * (L - 1)
	var Q := 1 + (L - 1) / 2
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

## Everything earned in a run: counted for the result screen. (The web's ×1.5 for challenge rules has no
## Godot counterpart yet: this port has no challenge rules.)
func give(n: int) -> int:
	if n <= 0:
		return 0
	var v := n + _frac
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
	return 1 + aslot


func slot_cost() -> int:
	return SLOT_COST[aslot] if aslot < SLOT_COST.size() else 0


func buy_slot() -> bool:
	var c := slot_cost()
	if c <= 0 or em < c:
		return false
	em -= c
	aslot += 1
	save_meta()
	return true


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
