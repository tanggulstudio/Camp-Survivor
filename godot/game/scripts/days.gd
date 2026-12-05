## Days — things to do by day, companions instead of building, and the promotion trials (web defense/js/days.js,
## trials.js).
##  1. Daily contract (from round 2): find 3 supply crates, bring a lost companion home, or defeat a forest lord.
##     It ends at nightfall. Reward: gold, upgrade stones and an ember, +15 % per camp level.
##  2. Tonight preview: boss round or the night rule, and 30 % off potions and repair kits on those days.
##  3. Wanted monster (from round 3): an elite roams the forest by day and runs away at night.
##  4. Camp level (altar, max 5): more companions, better shop stock, a tougher campfire, bigger rewards.
##  + Companions (warrior / archer / healer), hired at the inn or rescued: they follow the hero by day and hold the
##    campfire roads at night. Warriors slow what they hit, healers mend the hero, companions and the campfire.
##    Enemies next to a companion hit it; a fallen one gets up after 25 s, at dawn or after a rest at the inn.
##  + Promotion trial: at the promotion level, 3 steps (class task → contracts / wanted monsters → a duel with your
##    "future self", a dark copy of your next look that roams by day). Kill-type steps open a hunting ground.
##  + Companion personality: each one has a name (nm) and counts the rounds held together (rd). Short speech bubbles
##    on hiring, falling and at dawn (at most one every 25 s, falls excepted). After 10 rounds together a companion
##    is a veteran (★, +15 % attack and HP). Three of one role: warriors' shield wall (hero and companions take
##    −20 %), archers' volley (an arrow rain every 5 s at night), healers' sanctuary (their healing ×2).
##  + Orders (one button, G / pad RB / the touch row): follow the hero · hold this spot · guard the campfire, day and
##    night; a small icon over each companion shows the order (arrow, flag, flame). By itself the order is "follow"
##    by day and "guard the fire" at night; an order given by hand stays until the next morning.
## Saved with the hero: mates (r, nm, rd), mlv, town, pq, morder (HeroSave).
class_name Days
extends Node2D

const T := WorldMap.T
const TOWN_MAX := 5
const MATE_DOWN := 25.0
const ROLES := ["war", "arc", "heal"]
const MATE_NAMES := [["보리", "Bori", "宝莉"], ["다온", "Daon", "多温"], ["하람", "Haram", "夏蓝"], ["누리", "Nuri", "努丽"],
	["솔", "Sol", "索尔"], ["가람", "Garam", "伽蓝"], ["로아", "Roa", "罗雅"], ["새벽", "Saebyeok", "晨曦"], ["단비", "Danbi", "丹碧"],
	["윤슬", "Yunseul", "允瑟"], ["마루", "Maru", "玛露"], ["별", "Byeol", "星"], ["이든", "Eden", "伊登"], ["나래", "Narae", "娜莱"],
	["한결", "Hangyeol", "韩洁"], ["초롱", "Chorong", "初珑"]]
const SAY := {
	"hire": [["잘 부탁해요!", "Glad to be here!", "请多关照！"], ["불은 제가 지킬게요.", "I'll guard the fire.", "篝火交给我。"], ["같이 가요!", "Let's go together!", "一起走吧！"]],
	"order": [["알겠어요!", "Got it!", "明白！"], ["맡겨 주세요.", "Leave it to me.", "交给我吧。"], ["그렇게 할게요!", "On it!", "这就去！"]],
	"fall": [["으윽… 조금만 쉴게요", "Ugh... need a moment", "呜……让我歇一下"], ["먼저 쓰러져서 미안해요…", "Sorry for going down...", "抱歉先倒下了……"]],
	"win": [["오늘 밤도 버텼어요!", "We held another night!", "今晚也撑过来了！"], ["아침이다! 해냈어요.", "Morning! We did it.", "天亮了！成功了。"], ["다들 무사하죠?", "Everyone all right?", "大家都没事吧？"]],
	"vet": [["이제 손발이 척척 맞네요.", "We really work well together now.", "现在配合得很默契了。"]],
}
const VET := 10
const BTY_T := [[1, ["boar", "wolf", "toad"]], [12, ["scorp", "imp", "magma"]], [25, ["yeti", "snowwolf", "wisp", "cinder"]], [45, ["magma", "yeti", "snowwolf"]]]
## trials.js PQ2: the day-life step of each class (tier 2, tier 3)
const PQ2 := {"warrior": [["bty", 1], ["dq", 3]], "archer": [["bty", 1], ["bty", 3]], "engineer": [["dq", 2], ["dq", 4]],
	"tamer": [["dq", 2], ["bty", 2]], "merchant": [["dq", 2], ["dq", 4]], "berserker": [["bty", 2], ["bty", 3]],
	"shifter": [["bty", 1], ["dq", 3]], "summoner": [["dq", 2], ["bty", 2]], "priest": [["dq", 2], ["dq", 3]],
	"frostmage": [["bty", 1], ["dq", 3]], "stormcaller": [["dq", 2], ["bty", 3]], "assassin": [["bty", 2], ["bty", 3]],
	"bard": [["dq", 2], ["dq", 4]], "ember": [["bty", 1], ["bty", 3]], "shadow": [["bty", 2], ["dq", 3]],
	"goldking": [["dq", 2], ["dq", 4]], "beast": [["bty", 1], ["bty", 3]]}
const PQ_ABS := {"gold": 1, "floor": 1}
const HUNT_K := {"kill": 1, "kills": 1, "crit": 1, "skill": 1, "summon": 1, "form": 1}

var game: Node
var town := 1
var mlv := 1                       # companion training level (inn)
var mgw := 0                       # companion weapon tier 0..GEAR_MAX (inn, gold + stones): ATK +15 % each
var mga := 0                       # companion armour tier 0..GEAR_MAX: HP +15 % and damage taken -4 % each
const GEAR_MAX := 5
var mates: Array = []              # saved: [{r, nm, rd}]
const ORDERS := ["follow", "hold", "fire"]
var order := "follow"              # saved (morder): what the companions do
var order_manual := false          # an order given by hand today: kept until the next morning
var hold_at := Vector2.INF         # "hold": the spot they were told to keep (around it, one place each)
var _say_cd := 0.0
var _volley_t := 5.0
var M: Array = []                  # live companions: {r, pos, cd, face, i, hp, max, down, hurt, atk, mv}
var dq := {}                       # today's contract (empty = none)
var pq := {}                       # promotion trial {t, step, base, won}
var trial_e: Enemy = null
var hunt := {}                     # {es, at, cd}
var held := {}                     # Enemy -> seconds held by a warrior (moves at ¼ speed)


static func L(a: String, b: String, c: String) -> String:
	return Data.L3(a, b, c)


static func role_name(r: String) -> String:
	match r:
		"war": return L("전사", "Warrior", "战士")
		"arc": return L("궁수", "Archer", "弓手")
	return L("힐러", "Healer", "治疗师")


static func role_desc(r: String) -> String:
	match r:
		"war": return L("근접 공격, 맞은 적을 잠시 붙잡아 느리게 해요", "Melee; holds enemies it hits, slowing them", "近战，命中的敌人被拖住减速")
		"arc": return L("멀리서 화살을 쏴요", "Shoots arrows from range", "远程射箭")
	return L("나와 동료를 치료하고, 밤에는 화톳불도 고쳐요", "Heals you and allies, and mends the campfire at night", "治疗你与同伴，夜里修复篝火")


static func role_col(r: String) -> Color:
	return Color({"war": "#d8803a", "arc": "#5aa04a", "heal": "#3ab08a"}[r])


static func bty_name(t: String) -> String:
	return Names.enemy(t)


func reset() -> void:
	town = 1
	mlv = 1
	mgw = 0
	mga = 0
	mates = []
	pq = {}
	clear_live()


func clear_live() -> void:
	M = []
	dq = {}
	trial_e = null
	hunt = {}
	held = {}


func on() -> bool:
	return game.cls.cls != "" and not game.tower.active() and not game.net.is_client()


func day() -> int:
	return game.director.day


func core_pos() -> Vector2:
	return game.core.position


func spot(min_d: float, max_d: float) -> Vector2:
	var w: WorldMap = game.world
	for k in 20:
		var a := randf() * TAU
		var D := min_d + randf() * (max_d - min_d)
		var c := w.free_cell_near(w.idx(roundi(WorldMap.CX + cos(a) * D), roundi(WorldMap.CY + sin(a) * D)))
		if c >= 0:
			return w.cell_center(c)
	return core_pos() + Vector2(min_d * T, 0)


# ---------- camp level ----------
func mate_cap(lv := 0) -> int:
	return 1 + (lv if lv > 0 else town)


func town_cost() -> int:
	return roundi((280 + day() * 12) * pow(1.8, town - 1))


func town_line(lv: int) -> String:
	return L("동료 %d명 · 상점 물건 등급 +%d · 의뢰 보상 +%d%% · 화톳불 체력 +%d%%" % [mate_cap(lv), (lv - 1) / 2, (lv - 1) * 15, (lv - 1) * 8],
		"Companions %d · Shop tier +%d · Contract rewards +%d%% · Campfire HP +%d%%" % [mate_cap(lv), (lv - 1) / 2, (lv - 1) * 15, (lv - 1) * 8],
		"同伴%d名 · 商店等级+%d · 委托奖励+%d%% · 篝火生命+%d%%" % [mate_cap(lv), (lv - 1) / 2, (lv - 1) * 15, (lv - 1) * 8])


func tonight_hard() -> bool:
	return day() % 5 == 0 or game.nights.aff != ""


func tonight_line() -> String:
	var parts := []
	if day() % 5 == 0:
		parts.append(L("보스 라운드", "Boss round", "首领回合"))
	if game.nights.aff != "":
		parts.append(Hud.clean(game.nights.aff_name()))
	if parts.is_empty():
		return L("오늘 밤: 평범한 습격", "Tonight: a normal raid", "今晚：普通袭击")
	return L("오늘 밤: ", "Tonight: ", "今晚：") + " · ".join(parts) + L(" — 물약·수리 키트 30% 할인", " — potions, kits 30% off", " — 药水与修理包7折")


# ---------- shop rows (shops.gd items) ----------
func shop_rows(id: String, L2: Array) -> void:
	var d := day()
	if id == "inn":
		for i in range(L2.size() - 1, -1, -1):
			if L2[i]["k"] == "guard":
				L2.remove_at(i)
			elif L2[i]["k"] == "rest":
				L2[i]["d"] = L("나와 동료의 체력을 모두 채우고, 쓰러진 동료도 일으켜요", "Fully heal you and your companions, and revive the fallen", "回满你与同伴的生命并扶起倒下的同伴")
				var hurt := false
				for m in M:
					if m["down"] > 0.0 or m["hp"] < m["max"]:
						hurt = true
				if hurt:
					L2[i]["off"] = false
		var n := mates.size()
		var cap := mate_cap()
		var full := n >= cap
		var price := roundi((110 + d * 6) * pow(1.5, n))
		for r in ROLES:
			L2.append({"k": "mate_" + r, "n": role_name(r) + L(" 고용", " hire", " 雇佣") + " (%d/%d)" % [n, cap],
				"d": role_desc(r) + (L(" · 자리가 꽉 찼어요 (제단에서 캠프를 키우면 늘어요)", " · No room (raise the camp level at the altar)", " · 名额已满（在祭坛提升营地等级）") if full else ""),
				"g": price, "off": full})
		if n > 0:
			L2.append({"k": "mtrain", "n": L("동료 훈련", "Train companions", "同伴训练") + " Lv %d" % mlv + (" (MAX)" if mlv >= 10 else ""),
				"d": L("모든 동료의 공격·치유 +20%", "All companions +20% damage and healing", "所有同伴伤害与治疗+20%"),
				"g": roundi((90 + d * 5) * pow(1.45, mlv - 1)), "off": mlv >= 10})
			var gw := gear_cost(mgw)
			L2.append({"k": "mgw", "n": L("동료 무기", "Companion weapons", "同伴武器") + " %d/%d" % [mgw, GEAR_MAX] + (" (MAX)" if mgw >= GEAR_MAX else ""),
				"d": L("모든 동료 공격·치유 +15%", "All companions +15% damage and healing", "所有同伴伤害与治疗+15%"),
				"g": gw["g"], "es": gw["es"], "off": mgw >= GEAR_MAX})
			var ga := gear_cost(mga)
			L2.append({"k": "mga", "n": L("동료 갑옷", "Companion armour", "同伴护甲") + " %d/%d" % [mga, GEAR_MAX] + (" (MAX)" if mga >= GEAR_MAX else ""),
				"d": L("모든 동료 체력 +15%, 받는 피해 -4%", "All companions +15% HP, -4% damage taken", "所有同伴生命+15%，受到伤害-4%"),
				"g": ga["g"], "es": ga["es"], "off": mga >= GEAR_MAX})
	elif id == "altar":
		L2.append({"k": "town", "n": L("캠프 키우기", "Grow the camp", "扩建营地") + " Lv %d" % town + (" (MAX)" if town >= TOWN_MAX else " → %d" % (town + 1)),
			"d": town_line(town if town >= TOWN_MAX else town + 1), "g": town_cost(), "off": town >= TOWN_MAX})
	elif id == "shop" and tonight_hard():
		for it in L2:
			if it["k"] == "potion" or it["k"] == "kit":
				it["g"] = roundi(it["g"] * 0.7)
				it["n"] += L(" · 오늘 밤 대비 30% 할인", " · 30% off for tonight", " · 今晚备战7折")


## Returns true when the row was one of ours.
func shop_buy(k: String) -> bool:
	if k.begins_with("mate_"):
		mate_add(k.substr(5))
		return true
	match k:
		"mtrain":
			mlv += 1
			return true
		"mgw", "mga":
			if k == "mgw":
				mgw += 1
			else:
				mga += 1
			game.sfx.play("upgrade")
			return true
		"town":
			town += 1
			var c: Campfire = game.core
			c.max_hp = roundf(c.max_hp * 1.08)
			c.hp = c.max_hp
			game.fx.burst(c.position, Color("#ffd27a"), 30)
			game.sfx.play("achieve")
			game.toast(L("캠프가 커졌어요! Lv %d" % town, "The camp grew! Lv %d" % town, "营地扩建了！Lv %d" % town), 3.0)
			return true
		"rest":
			for m in M:
				m["down"] = 0.0
				m["hp"] = m["max"]
	return false


## Companion weapon / armour, tier n → n + 1 (BALANCE.md "쓸 곳").
func gear_cost(n: int) -> Dictionary:
	return {"g": 500 * (n + 1) * (n + 1), "es": 12 * (n + 1)}


func shop_tier_add() -> int:
	return (town - 1) / 2


# ---------- companions ----------
func mate_add(r: String) -> bool:
	if mates.size() >= mate_cap():
		return false
	mates.append({"r": r, "nm": _free_name(), "rd": 0})
	_sync()
	say(M[M.size() - 1], "hire", true)
	var n := role_n(r)
	if n == 3:
		game.hud.note(trio_name(r) + " — " + trio_desc(r))
	return true


func _free_name() -> int:
	var used := mates.map(func(x): return int(x.get("nm", -1)))
	var free := range(MATE_NAMES.size()).filter(func(i): return not used.has(i))
	return free.pick_random() if not free.is_empty() else randi() % MATE_NAMES.size()


func mate_name(m: Dictionary) -> String:
	var i: int = int(mates[m["i"]].get("nm", 0)) if m["i"] < mates.size() else 0
	var n: Array = MATE_NAMES[i % MATE_NAMES.size()]
	return L(n[0], n[1], n[2])


func vet(m: Dictionary) -> bool:
	return m["i"] < mates.size() and int(mates[m["i"]].get("rd", 0)) >= VET


## A short bubble over a companion's head (2.6 s). Not more than one every 25 s unless forced (hire, fall).
func say(m: Dictionary, kind: String, force := false) -> void:
	if not force and _say_cd > 0.0:
		return
	_say_cd = 25.0
	# one bubble on screen at a time
	for o in M:
		o["say_t"] = 0.0
	var l: Array = SAY[kind].pick_random()
	m["say"] = L(l[0], l[1], l[2])
	m["say_t"] = 2.6


func role_n(r: String) -> int:
	return mates.filter(func(x): return x["r"] == r).size()


func trio(r: String) -> bool:
	return role_n(r) >= 3


func trio_name(r: String) -> String:
	match r:
		"war": return L("방패벽", "Shield wall", "盾墙")
		"arc": return L("일제 사격", "Volley", "齐射")
	return L("성역", "Sanctuary", "圣域")


func trio_desc(r: String) -> String:
	match r:
		"war": return L("전사 3명: 나와 동료가 받는 피해 −20%", "3 warriors: you and companions take −20% damage", "3名战士：你和同伴受到的伤害−20%")
		"arc": return L("궁수 3명: 밤마다 5초에 한 번 화살비", "3 archers: an arrow rain every 5 s at night", "3名弓手：夜晚每5秒一次箭雨")
	return L("치유사 3명: 치유사의 회복 ×2", "3 healers: healers' healing ×2", "3名治疗师：治疗师的回复×2")


## Player.hurt: the warriors' shield wall.
func hurt_mul() -> float:
	return 0.8 if trio("war") else 1.0


## Dawn: one more round together; a companion that reaches 10 becomes a veteran; someone cheers.
func on_dawn() -> void:
	for i in mates.size():
		mates[i]["rd"] = int(mates[i].get("rd", 0)) + 1
		if int(mates[i]["rd"]) == VET and i < M.size():
			say(M[i], "vet", true)
			game.hud.note(mate_name(M[i]) + L(" 베테랑! 공격력·체력 +15%", " is a veteran! +15% ATK and HP", " 成为老兵！攻击·生命+15%"))
	var up: Array = M.filter(func(m): return m["down"] <= 0.0)
	if not up.is_empty() and randf() < 0.5:
		say(up.pick_random(), "win")


func _sync() -> void:
	var p: Player = game.player
	if M.size() > mates.size():
		M.resize(mates.size())
	for i in mates.size():
		var r: String = mates[i]["r"]
		if not mates[i].has("nm"):
			mates[i]["nm"] = _free_name()
			mates[i]["rd"] = int(mates[i].get("rd", 0))
		if i >= M.size() or M[i]["r"] != r:
			var m := {"r": r, "pos": p.position + Vector2(randf() - 0.5, randf() - 0.5) * 50.0, "cd": randf(), "face": 0.0, "i": i,
				"hp": -1.0, "max": 1.0, "down": 0.0, "hurt": 0.0, "atk": 0.0, "mv": false}
			if i < M.size():
				M[i] = m
			else:
				M.append(m)
		M[i]["i"] = i


func mate_tier() -> int:
	return mini(3, 1 + (mlv - 1) / 3)


func _atk(m: Dictionary) -> float:
	return game.player.attack_power() * {"war": 0.55, "arc": 0.5, "heal": 0.22}[m["r"]] * (1.0 + 0.2 * (mlv - 1)) * (1.0 + game.cls.summ()) * (1.15 if vet(m) else 1.0) * (1.0 + 0.15 * mgw)


func _mmax(m: Dictionary) -> float:
	return roundf(game.player.pmax() * {"war": 1.3, "arc": 0.6, "heal": 0.7}[m["r"]] * (1.0 + 0.2 * (mlv - 1)) * (1.15 if vet(m) else 1.0) * (1.0 + 0.15 * mga))


func _post(m: Dictionary) -> Vector2:
	var sd: Array = game.director.sides if not game.director.sides.is_empty() else [0]
	var side: int = sd[int(m["i"]) % sd.size()]
	var base: float = [-PI / 2.0, 0.0, PI / 2.0, PI][side] if side < 4 else 0.0
	var a := base + (floorf(float(m["i"]) / sd.size()) - 0.5) * 0.5
	return core_pos() + Vector2.from_angle(a) * 2.6 * T


func _hurt(m: Dictionary, d: float) -> void:
	if m["down"] > 0.0:
		return
	m["hp"] -= d * hurt_mul() * (1.0 - 0.04 * mga)
	m["hurt"] = 0.15
	if m["hp"] <= 0.0:
		m["hp"] = 0.0
		m["down"] = MATE_DOWN
		game.fx.burst(m["pos"], Color("#c0c0c0"), 10)
		say(m, "fall", true)
		game.hud.note(mate_name(m) + L(" 쓰러짐 (25초)", " down (25s)", " 倒下（25秒）"))


func revive_all() -> void:
	for m in M:
		m["down"] = 0.0
		m["hp"] = _mmax(m)


func is_held(e: Enemy) -> bool:
	return held.has(e)


func _mates_tick(dt: float) -> void:
	if M.size() != mates.size():
		_sync()
	if M.is_empty():
		return
	var p: Player = game.player
	var night: bool = game.director.phase == "night"
	var c: Campfire = game.core
	_say_cd = maxf(0.0, _say_cd - dt)
	if _top != null:
		_top.queue_redraw()
	for m in M:
		if m.get("say_t", 0.0) > 0.0:
			m["say_t"] -= dt
		var mx := _mmax(m)
		if m["hp"] < 0.0:
			m["hp"] = mx
		m["max"] = mx
		m["hp"] = minf(m["hp"], mx)
		m["hurt"] = maxf(0.0, m["hurt"] - dt)
	var live: Array = game.live_enemies()
	# enemies next to a companion hit it (once per attack cycle)
	for e in live:
		if e.wild and not e.trial and not e.bounty and not e.hunt:
			continue
		if e.stun > 0.0:
			continue
		var best = null
		var bd: float = e.r * e.sz + 14.0
		for m in M:
			if m["down"] > 0.0:
				continue
			var d: float = e.position.distance_to(m["pos"])
			if d < bd:
				bd = d
				best = m
		if best != null:
			e.mcd = (float(e.st.get("cd", 1)) * 0.6 if e.mcd < 0.0 else e.mcd) - dt
			if e.mcd <= 0.0:
				e.mcd = float(e.st.get("cd", 1)) * 1.1
				_hurt(best, float(e.st.get("dmg", 5)) * e.m * 0.9)
	var hm := (1.0 + 0.15 * (mlv - 1)) * (2.0 if trio("heal") else 1.0)
	# three archers: an arrow rain on the thickest spot near the fire, every 5 s at night
	if night and trio("arc"):
		_volley_t -= dt
		if _volley_t <= 0.0:
			_volley_t = 5.0
			_volley(live)
	for m in M:
		if m["down"] > 0.0:
			m["down"] -= dt
			if m["down"] <= 0.0:
				m["down"] = 0.0
				m["hp"] = m["max"] * 0.5
				game.fx.burst(m["pos"], Color("#7fe8aa"), 12)
			continue
		m["cd"] -= dt
		# strike.gd: the blow chosen at the start lands at the end of the wind-up
		if not (m.get("stk") is Strike):
			m["stk"] = Strike.new()
		var stk: Strike = m["stk"]
		if stk.step(dt) and m.get("pend", Callable()).is_valid():
			var f: Callable = m["pend"]
			m["pend"] = Callable()
			f.call()
		var home: Vector2
		var leash: float
		if order == "fire":
			home = _post(m)
			# BALANCE.md 2026-12-05: 6.5 tiles left the bot losing more often than "follow"; they go out as far now
			leash = 9.0 * T
		elif order == "hold" and hold_at != Vector2.INF:
			home = hold_at + Vector2.from_angle(float(m["i"]) * TAU / maxf(1.0, M.size())) * 30.0
			leash = 5.0 * T
		else:
			var ang := p.face + PI + (float(m["i"]) - (M.size() - 1) / 2.0) * 0.7
			home = p.position + Vector2.from_angle(ang) * 44.0
			leash = 9.0 * T
		var r: String = m["r"]
		var rng := 7.0 * T if r == "arc" else (5.0 * T if r == "heal" else 5.5 * T)
		var tg: Enemy = null
		var td := rng
		var mp: Vector2 = m["pos"]
		for e in live:
			var d: float = e.position.distance_to(mp)
			if d < td and e.position.distance_to(home) < leash:
				td = d
				tg = e
		if r == "heal":
			if p.dead <= 0.0 and p.position.distance_to(mp) < 6.0 * T and p.hp < p.pmax():
				p.hp = minf(p.pmax(), p.hp + p.pmax() * 0.025 * hm * dt)
			for o in M:
				if o["down"] <= 0.0 and o["hp"] < o["max"] and mp.distance_to(o["pos"]) < 5.0 * T:
					o["hp"] = minf(o["max"], o["hp"] + o["max"] * 0.03 * hm * dt)
			if night and c.hp < c.max_hp and c.position.distance_to(mp) < 5.0 * T:
				c.hp = minf(c.max_hp, c.hp + c.max_hp * 0.004 * hm * dt)
		var to := home
		var sp := 150.0 if night else 170.0
		if tg != null:
			m["face"] = (tg.position - mp).angle()
			var melee := r == "war"
			var reach := tg.r * tg.sz + 16.0 if melee else rng
			if td <= reach:
				to = mp
				if m["cd"] <= 0.0:
					m["atk"] = 0.2
					var wr: WeakRef = weakref(tg)    # the target may be freed before the blow lands
					var dm := _atk(m)
					# turn to the target at once
					if m.get("mo") is Motion:
						var mo2: Motion = m["mo"]
						mo2.want = 1.0 if cos(m["face"]) < 0.0 else -1.0
						mo2.flip = mo2.want
					if melee:
						m["cd"] = 0.8
						stk.start("melee", 0.8)
						m["pend"] = func():
							if wr.get_ref() != null and not (wr.get_ref() as Enemy).dead:
								game.dmg_src = "mate:%d" % m["i"]
								(wr.get_ref() as Enemy).hit(dm)
								held[wr.get_ref()] = maxf(held.get(wr.get_ref(), 0.0), 1.3)
								game.fx.arc(m["pos"] + Vector2(0, -8), m["face"], 24.0, "slash_white", 0.16)
								game.sfx.play("swing", m["pos"])
					elif r == "arc":
						m["cd"] = 0.95
						stk.start("bow", 0.95)
						m["pend"] = func():
							if wr.get_ref() != null and not (wr.get_ref() as Enemy).dead:
								game.dmg_src = "mate:%d" % m["i"]
								game.shots.shoot(m["pos"] + Vector2(0, -10), wr.get_ref() as Enemy, dm, "arrow")
					else:
						m["cd"] = 1.1
						stk.start("magic", 1.1)
						m["pend"] = func():
							if wr.get_ref() != null and not (wr.get_ref() as Enemy).dead:
								game.dmg_src = "mate:%d" % m["i"]
								game.shots.shoot(m["pos"] + Vector2(0, -10), wr.get_ref() as Enemy, dm, "pbolt")
			else:
				to = tg.position
		var dv := to - mp
		var d := dv.length()
		m["mv"] = d > 4.0
		if d > 4.0:
			var stp := minf(sp * dt * (4.0 if d > 10.0 * T else 1.0), d)
			m["pos"] = mp + dv / d * stp
			if tg == null:
				m["face"] = dv.angle()
		m["atk"] = maxf(0.0, m["atk"] - dt)
	for m in M:
		_motion(m, dt)
	for e in held.keys():
		if not is_instance_valid(e) or e.dead:
			held.erase(e)
			continue
		held[e] -= dt
		if held[e] <= 0.0:
			held.erase(e)


# ---------- contract and wanted monster ----------
func new_day() -> void:
	# every morning the companions follow the hero again (an order given by hand lasts until now)
	order_manual = false
	_set_order("follow")
	dq = {}
	if not on() or day() < 2:
		return
	var ks := ["crates", "rescue"]
	var lords := []
	for b in game.lords.list():
		if game.lords.alive(b["id"]) != null:
			lords.append(b)
	if day() >= 3 and not lords.is_empty():
		ks.append("lord")
	var k: String = ks.pick_random()
	if k == "rescue" and mates.size() >= mate_cap():
		k = "crates"
	dq = {"k": k, "done": false}
	if k == "crates":
		var cs := []
		for i in 3:
			cs.append({"pos": spot(7, 14), "got": false})
		dq["crates"] = cs
	elif k == "rescue":
		dq["npc"] = {"r": ROLES.pick_random(), "pos": spot(11, 16), "st": "wait", "face": PI / 2.0, "i": 0, "mv": false,
			"hp": 1.0, "max": 1.0, "down": 0.0, "hurt": 0.0, "atk": 0.0, "npc": true}
	else:
		var b: Dictionary = lords.pick_random()
		dq["lord"] = b["id"]
		dq["lord_n"] = Hud.clean(str(b.get("n", b["id"])))
	if day() >= 3:
		var pool: Array = BTY_T[0][1]
		for row in BTY_T:
			if day() >= row[0]:
				pool = row[1]
		var t: String = pool.pick_random()
		var e: Enemy = game.make_wild(t, spot(10, 15))
		e.bounty = true
		e.elite = true
		e.sz = 1.45
		e.set_max(e.hp * 6.0)
		e.m *= 1.35
		dq["bty"] = {"e": e, "t": t, "done": false}
	game.toast_later(L("오늘의 의뢰: ", "Contract: ", "今日委托：") + dq_text(), 2.6, 2.0)


func dq_text() -> String:
	if dq.is_empty():
		return ""
	match dq["k"]:
		"crates":
			var n := 0
			for c in dq["crates"]:
				if c["got"]:
					n += 1
			return L("보급 상자 %d/3", "Supply crates %d/3", "补给箱 %d/3") % n
		"rescue":
			if not dq.has("npc"):
				return L("동료 구출", "Rescue", "救援同伴")
			var nm := role_name(dq["npc"]["r"])
			return L("길 잃은 %s 찾기" % nm, "Find the lost %s" % nm, "寻找迷路的%s" % nm) if dq["npc"]["st"] == "wait" \
				else L("%s 데려오기" % nm, "Bring the %s home" % nm, "把%s带回篝火" % nm)
	return L("%s 처치" % dq["lord_n"], "Defeat %s" % dq["lord_n"], "击败%s" % dq["lord_n"])


func _reward(mul: float) -> String:
	var r := day()
	var m := mul * (1.0 + 0.15 * (town - 1))
	var g := roundi((30 + 8 * r) * m)
	var es := 1 + r / 15
	game.gold += g
	game.estone += es
	game.ember_give(1)
	return "+%dG +%d" % [g, es]


func _finish() -> void:
	if dq.is_empty() or dq["done"]:
		return
	dq["done"] = true
	if dq["k"] == "rescue" and dq.has("npc"):
		var r: String = dq["npc"]["r"]
		dq.erase("npc")
		mate_add(r)
	if dq["k"] == "lord":
		game.soul += 1
	var rw := _reward(1.5 if dq["k"] == "lord" else 1.0)
	game.cls.stt["dq"] = int(game.cls.stt.get("dq", 0)) + 1
	game.sfx.play("achieve")
	game.toast(L("의뢰 완료! ", "Contract done! ", "委托完成！") + rw, 2.0)


func _dq_tick(dt: float) -> void:
	if dq.is_empty() or game.director.phase != "day" or dq["done"]:
		return
	var p: Player = game.player
	match dq["k"]:
		"crates":
			var all := true
			for c in dq["crates"]:
				if not c["got"] and p.position.distance_to(c["pos"]) < 0.9 * T:
					c["got"] = true
					game.fx.burst(c["pos"], Color("#ffd27a"), 14)
					game.sfx.play("coin")
				all = all and c["got"]
			if all:
				_finish()
		"rescue":
			var n: Dictionary = dq.get("npc", {})
			if n.is_empty():
				return
			if n["st"] == "wait":
				if p.position.distance_to(n["pos"]) < 1.3 * T:
					n["st"] = "follow"
					game.sfx.play("level")
			else:
				_motion(n, dt)
				var np: Vector2 = n["pos"]
				var d := p.position.distance_to(np)
				n["mv"] = d > 1.4 * T
				if n["mv"]:
					var stp := minf(175.0 * dt * (2.5 if d > 8.0 * T else 1.0), d - 1.2 * T)
					n["pos"] = np + (p.position - np) / d * stp
					n["face"] = (p.position - np).angle()
				if (n["pos"] as Vector2).distance_to(core_pos()) < 3.0 * T:
					_finish()
		"lord":
			if dq.get("lord_kill", false):
				_finish()


func on_night() -> void:
	if not order_manual:
		_set_order("fire")
	if not dq.is_empty():
		if not dq["done"]:
			game.toast_later(L("의뢰 실패", "Contract failed", "委托失败"), 0.3, 2.0)
		var b: Dictionary = dq.get("bty", {})
		if not b.is_empty() and not b["done"] and is_instance_valid(b["e"]) and not b["e"].dead:
			b["e"].queue_free()
		dq = {}
	if trial_e != null and is_instance_valid(trial_e) and not trial_e.dead:
		trial_e.queue_free()
		game.toast_later(L("「미래의 나」가 사라졌어요", "Your future self faded", "「未来的自己」消失了"), 0.9, 2.0)
	trial_e = null
	_hunt_clear()


func on_kill(e: Enemy) -> void:
	if e.bounty:
		game.cls.stt["bty"] = int(game.cls.stt.get("bty", 0)) + 1
		var b: Dictionary = dq.get("bty", {})
		if not b.is_empty() and b["e"] == e:
			b["done"] = true
			var rw := _reward(1.3)
			game.sfx.play("achieve")
			game.toast(L("현상수배 처치! ", "Wanted down! ", "击败通缉！") + rw, 2.0)
	if e.fb != "" and not dq.is_empty() and dq["k"] == "lord" and e.fb == dq["lord"]:
		dq["lord_kill"] = true
		_finish()
	if e.trial and not pq.is_empty():
		pq["won"] = true
		trial_e = null
		game.fx.burst(e.position, Color("#fff6c0"), 40)
		trial_next()


# ---------- promotion trial (trials.js) ----------
static func trial_n(a: String, v: int) -> int:
	match a:
		"kill": return maxi(15, roundi(v * 0.3))
		"kills": return roundi(v * 0.2)
		"crit": return roundi(v * 0.5)
		"skill": return roundi(v * 0.4)
		"summon": return roundi(v * 0.5)
		"form": return maxi(5, roundi(v * 0.4))
		"nocore": return mini(v, 3)
		"boss": return mini(v, 2)
		"floor": return mini(v, 8)
	return v


static func trial_line(c: String) -> String:
	var t := {"warrior": ["검을 든 이유를 증명하라", "Prove why you hold the sword", "证明你持剑的理由"],
		"archer": ["바람보다 먼저 닿는 화살이 되어라", "Be the arrow that outruns the wind", "成为快过风的箭"],
		"engineer": ["불을 지키는 손이 곧 무기다", "Hands that guard the fire are weapons", "守火之手即是武器"],
		"tamer": ["숲의 짐승이 너를 따르게 하라", "Make the beasts of the forest follow you", "让森林的野兽追随你"],
		"merchant": ["금화의 무게를 견뎌라", "Bear the weight of gold", "承受金币之重"],
		"berserker": ["분노를 길들여라", "Tame your fury", "驯服你的狂怒"],
		"shifter": ["또 다른 모습의 너를 받아들여라", "Accept your other shape", "接纳另一个你"],
		"summoner": ["부름에 답하는 자를 늘려라", "Gather more who answer your call", "让更多回应者聚集"],
		"priest": ["꺼지지 않는 빛을 보여라", "Show a light that never fades", "展现不灭之光"],
		"frostmage": ["흔들리지 않는 얼음이 되어라", "Become ice that never wavers", "成为不动之冰"],
		"stormcaller": ["하늘의 소리를 들어라", "Listen to the voice of the sky", "聆听天空之声"],
		"assassin": ["그림자 속에서 한 번에 끝내라", "End it in one strike from the shadows", "于暗影中一击了结"],
		"bard": ["모두의 노래가 되어라", "Become everyone's song", "成为众人之歌"],
		"ember": ["불씨가 불길이 되는 순간", "The moment an ember becomes a blaze", "余烬化为烈焰之时"],
		"shadow": ["너의 그림자를 넘어서라", "Surpass your own shadow", "超越你的影子"],
		"goldking": ["왕관은 스스로 쓰는 것", "A crown is something you put on yourself", "王冠要自己戴上"],
		"beast": ["짐승의 피를 다스려라", "Master the blood of the beast", "驾驭野兽之血"]}
	var r: Array = t.get(c, ["", "", ""])
	return L(r[0], r[1], r[2])


func trial_steps(t: int) -> Array:
	var c: String = game.cls.cls
	var i := t - 2
	var q: Array = game.cls.pq(t)
	var a: String = str(q[0]).split(":")[0]
	var q2: Array = PQ2[c][i] if PQ2.has(c) else ["dq", 2 + i]
	return [[q[0], trial_n(a, int(q[1]))], q2, ["duel", 1]]


func _raw(q: Array) -> int:
	return int(game.cls.pq_raw(q))


func trial_prog() -> Array:
	if pq.is_empty():
		return [0, 1]
	var q: Array = trial_steps(pq["t"])[pq["step"]]
	if q[0] == "duel":
		return [1 if pq.get("won", false) else 0, 1]
	var a: String = str(q[0]).split(":")[0]
	var v := _raw(q) - (0 if PQ_ABS.has(a) else int(pq.get("base", 0)))
	return [clampi(v, 0, int(q[1])), int(q[1])]


func trial_start(t: int) -> void:
	pq = {"t": t, "step": 0, "base": 0, "won": false}
	pq["base"] = _raw(trial_steps(t)[0])
	game.sfx.play("horn")
	game.shake(5)
	game.banner(L("전직의 시련", "Promotion Trial", "转职试炼"), trial_line(game.cls.cls), true)
	game.toast_later(L("시련 1/3", "Trial 1/3", "试炼 1/3"), 2.6, 2.0)


func trial_next() -> void:
	pq["step"] = int(pq["step"]) + 1
	game.sfx.play("achieve")
	var t: int = pq["t"]
	if pq["step"] >= 3:
		var cs: ClassSys = game.cls
		cs.tok[cs.tok_key(t)] = true
		pq = {}
		game.shake(6)
		game.banner(L("시련 통과!", "Trial cleared!", "试炼通过！"), cs.tok_name(t), true)
		return
	var q: Array = trial_steps(t)[pq["step"]]
	pq["base"] = 0 if q[0] == "duel" else _raw(q)
	pq["won"] = false
	game.toast(L("시련 %d/3", "Trial %d/3", "试炼 %d/3") % (int(pq["step"]) + 1), 2.0)


## class_sys pq_check: start the trial at the promotion level, move the steps on, spawn the duel by day.
func trial_check() -> void:
	var cs: ClassSys = game.cls
	if cs.cls == "" or cs.tier >= 3 or game.net.is_client():
		return
	var t := cs.tier + 1
	if cs.tok.get(cs.tok_key(t), false):
		return
	if pq.is_empty() or int(pq["t"]) != t:
		if game.player.lvl >= int(Data.get_table("promo")[t]["lv"]):
			trial_start(t)
		return
	var q: Array = trial_steps(t)[pq["step"]]
	if q[0] == "duel":
		if game.director.phase == "day" and not game.tower.active() and not pq.get("won", false) \
				and (trial_e == null or not is_instance_valid(trial_e) or trial_e.dead):
			_trial_spawn()
		return
	var pr := trial_prog()
	if pr[0] >= pr[1]:
		trial_next()


func _trial_spawn() -> void:
	var cs: ClassSys = game.cls
	var t: int = pq["t"]
	var e: Enemy = game.make_wild("goblin", spot(9, 13))
	e.trial = true
	e.elite = true
	e.sz = 1.5
	e.set_max(roundf(game.player.attack_power() * (28.0 if t == 2 else 45.0)))
	e.m = game.player.pmax() * (0.07 if t == 2 else 0.09) / float(e.st.get("dmg", 5))
	e.spd *= 1.25
	e.tcls = cs.cls
	e.ttier = mini(3, t)
	trial_e = e
	game.toast(L("「미래의 나」 등장!", "Future self appeared!", "「未来的自己」出现！"), 2.0)


func trial_text() -> String:
	if pq.is_empty():
		return ""
	var q: Array = trial_steps(pq["t"])[pq["step"]]
	var pr := trial_prog()
	var s: String
	if q[0] == "dq":
		s = L("오늘의 의뢰 %d번 완료", "Complete %d daily contracts", "完成%d次每日委托") % q[1]
	elif q[0] == "bty":
		s = L("현상수배 몬스터 %d마리 처치", "Defeat %d wanted monsters", "击败%d只通缉怪物") % q[1]
	elif q[0] == "duel":
		s = L("숲에 나타난 「미래의 나」와 결투", "Duel your \"future self\" in the forest", "与森林中出现的「未来的自己」决斗")
	else:
		s = game.cls.pq_text(q)
	return L("시련 %d/3 · ", "Trial %d/3 · ", "试炼 %d/3 · ") % (int(pq["step"]) + 1) + s + ("" if q[0] == "duel" else " (%d/%d)" % pr)


# ---------- hunting ground ----------
func _hunt_type(q: Array) -> String:
	var ab := str(q[0]).split(":")
	if ab[0] == "kill":
		var ts := ab[1].split(",")
		return "snowwolf" if day() >= 25 and ts.has("snowwolf") else ts[0]
	var pool: Array = BTY_T[0][1]
	for row in BTY_T:
		if day() >= row[0]:
			pool = row[1]
	return pool.pick_random()


func hunt_alive() -> Array:
	var out := []
	for e in hunt.get("es", []):
		if is_instance_valid(e) and not e.dead:
			out.append(e)
	return out


func _hunt_spawn(q: Array) -> void:
	var s := spot(8, 12)
	var t := _hunt_type(q)
	var n := 6 + mini(4, day() / 10)
	var es := []
	for k in n:
		var e: Enemy = game.make_wild(t, s + Vector2.from_angle(float(k) / n * TAU) * 40.0)
		e.home = s
		e.hunt = true
		es.append(e)
	hunt = {"es": es, "at": s, "cd": 0.0}


func _hunt_clear() -> void:
	for e in hunt_alive():
		e.queue_free()
	hunt = {}


func _hunt_tick(dt: float) -> void:
	var want := false
	var q: Array = []
	if not pq.is_empty():
		q = trial_steps(pq["t"])[pq["step"]]
		want = HUNT_K.has(str(q[0]).split(":")[0]) and game.director.phase == "day"
	if not want:
		if not hunt.is_empty() and game.director.phase != "day":
			_hunt_clear()
		return
	if hunt.is_empty():
		_hunt_spawn(q)
		return
	if hunt_alive().is_empty():
		hunt["cd"] += dt
		if hunt["cd"] > 3.0:
			_hunt_spawn(q)


# ---------- tick, arrows, drawing ----------
func tick(dt: float) -> void:
	if not on():
		return
	_dq_tick(dt)
	_mates_tick(dt)
	_hunt_tick(dt)
	queue_redraw()


## Screen-edge arrows by day: [world position, colour].
func arrows() -> Array:
	var out := []
	if game.director.phase != "day" or not on():
		return out
	if not dq.is_empty() and not dq["done"]:
		if dq.has("crates"):
			for c in dq["crates"]:
				if not c["got"]:
					out.append([c["pos"], Color("#ffd27a")])
		if dq.has("npc"):
			out.append([dq["npc"]["pos"] if dq["npc"]["st"] == "wait" else core_pos(), Color("#8fd3ff")])
		if dq["k"] == "lord":
			var e: Enemy = game.lords.alive(dq["lord"])
			if e != null:
				out.append([e.position, Color("#ffb04a")])
	var b: Dictionary = dq.get("bty", {})
	if not b.is_empty() and not b["done"] and is_instance_valid(b["e"]) and not b["e"].dead:
		out.append([b["e"].position, Color("#ff6a4a")])
	if trial_e != null and is_instance_valid(trial_e) and not trial_e.dead:
		out.append([trial_e.position, Color("#b070ff")])
	var ha := hunt_alive()
	if not ha.is_empty():
		var best: Enemy = ha[0]
		for e in ha:
			if e.position.distance_to(game.player.position) < best.position.distance_to(game.player.position):
				best = e
		out.append([best.position, Color("#c9a6ff")])
	out.append_array(game.events.arrows())
	return out


func _draw() -> void:
	if not on():
		return
	var now := Time.get_ticks_msec()
	if not dq.is_empty() and game.director.phase == "day":
		if dq.has("crates"):
			var im := SpriteArt.tex("i/chest")
			for c in dq["crates"]:
				if c["got"]:
					continue
				var cp: Vector2 = c["pos"]
				for k in 4:
					draw_circle(cp, 26.0 - k * 6.0, Color(1.0, 0.82, 0.47, 0.1))
				var b := sin(now / 300.0 + cp.x) * 2.0
				if im != null:
					var h := 28.0 * im.get_height() / im.get_width()
					draw_texture_rect(im, Rect2(cp + Vector2(-14, -18 + b), Vector2(28, h)), false)
				else:
					draw_rect(Rect2(cp + Vector2(-10, -10 + b), Vector2(20, 14)), Color("#a8743a"))
		if dq.has("npc"):
			var n: Dictionary = dq["npc"]
			_draw_mate(n, now)
			if n["st"] == "wait":
				var f := ThemeDB.fallback_font
				draw_string(f, n["pos"] + Vector2(-4, -44 + sin(now / 200.0) * 2.0), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color("#ffe08a"))
	for m in M:
		_draw_mate(m, now)


## motion.gd for a companion: turns, steps, lean and breath like the hero (dust only for the first two).
func _motion(m: Dictionary, dt: float) -> void:
	if not m.has("mo"):
		m["mo"] = Motion.new()
	var mo: Motion = m["mo"]
	var dir := -1.0 if cos(m["face"]) < 0.0 else 1.0
	mo.step(m["pos"], dt, -dir, 170.0, game.fx if int(m.get("i", 0)) < 2 else null, float(m.get("i", 0)) * 1.7)


func _volley(live: Array) -> void:
	var best: Enemy = null
	var bn := 0
	for e in live:
		if e.wild or e.position.distance_to(core_pos()) > 9.0 * T:
			continue
		var n := 0
		for o in live:
			if o.position.distance_to(e.position) < 2.2 * T:
				n += 1
		if n > bn:
			bn = n
			best = e
	if best == null:
		return
	var at := best.position
	var arc: Array = M.filter(func(m): return m["r"] == "arc")
	var dm: float = _atk(arc[0]) * 1.2 if not arc.is_empty() else game.player.attack_power() * 0.5
	for k in 8:
		var x := at + Vector2.from_angle(randf() * TAU) * randf() * 2.0 * T
		game.fx.thrust(x + Vector2(0, -80), PI / 2.0, 80, 0.2)
	for e in live:
		if is_instance_valid(e) and not e.dead and e.position.distance_to(at) < 2.2 * T + e.r:
			e.hit(dm)
	game.sfx.play("shoot", at)


func _draw_mate(m: Dictionary, now: int) -> void:
	var tr := 1 if m.get("npc", false) else mate_tier()
	var im := SpriteArt.tex("mate/%s_%d" % [m["r"], tr])
	var h := 44.0 + tr * 3.0
	var mp: Vector2 = m["pos"]
	if m["down"] > 0.0:
		if im != null:
			var w := h * im.get_width() / im.get_height()
			draw_set_transform(mp + Vector2(0, 8), PI / 2.0 * 0.9, Vector2.ONE)
			draw_texture_rect(im, Rect2(-w / 2.0, -h * 0.6, w * 0.9, h * 0.9), false, Color(1, 1, 1, 0.55))
			draw_set_transform(Vector2.ZERO)
		var f := ThemeDB.fallback_font
		draw_string(f, mp + Vector2(-10, -14), "%ds" % ceili(m["down"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#e8e0d0"))
		_draw_say(m, mp, 20.0)
		return
	if not m.has("mo"):
		m["mo"] = Motion.new()
	var mo: Motion = m["mo"]
	_ell(mp + Vector2(mo.off.x, 12), 10 * mo.shadow, 3.5 * mo.shadow, Color(0, 0, 0, 0.28))
	if im != null:
		var w := h * im.get_width() / im.get_height()
		var dir := -1.0 if cos(m["face"]) < 0.0 else 1.0
		var hk := clampf(float(m["hurt"]) / 0.15, 0.0, 1.0)
		var so = m.get("stk")
		var pz: Dictionary = so.pose() if so is Strike else {"f": 0.0, "up": 0.0, "rot": 0.0, "sx": 1.0, "sy": 1.0}
		var fw := Vector2.from_angle(m["face"]) * float(pz["f"])
		var lx := fw.x - dir * hk * 2.0
		draw_set_transform(mp + Vector2(lx, 13.0 + fw.y * 0.5 - float(pz["up"])) + mo.off, mo.rot + dir * float(pz["rot"]) - dir * hk * 0.15, Vector2(mo.sx * float(pz["sx"]), mo.sy * float(pz["sy"])))
		draw_texture_rect(im, Rect2(-w / 2.0, -h, w, h), false, Color(2, 2, 2) if m["hurt"] > 0.0 else Color.WHITE)
		draw_set_transform(Vector2.ZERO)
	var f2 := ThemeDB.fallback_font
	if not m.get("npc", false) and vet(m):
		draw_string(f2, mp + Vector2(-4, -h + 6.0), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("#ffd27a"))
	if not m.get("npc", false):
		order_icon(self, order, mp + Vector2(10, -h + 2.0), 10.0)
	_draw_say(m, mp, h)
	if not m.get("npc", false) and m["max"] > 0.0 and m["hp"] < m["max"]:
		var y := mp.y - h + 10.0
		draw_rect(Rect2(mp.x - 12, y, 24, 4), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(mp.x - 11, y + 1, 22.0 * clampf(m["hp"] / m["max"], 0.0, 1.0), 2), Color("#5ad06a"))


## The speech bubble: "Name: line" on a white strip over the head, drawn on a layer above everyone (_top).
var _top: Node2D


func _draw_say(m: Dictionary, mp: Vector2, h: float) -> void:
	if m.get("say_t", 0.0) <= 0.0 or m.get("npc", false):
		return
	m["say_at"] = Vector2(mp.x, mp.y - h - 12.0)
	if _top == null:
		_top = Node2D.new()
		_top.z_index = 100
		_top.draw.connect(_draw_top)
		add_child(_top)
	_top.queue_redraw()


func _draw_top() -> void:
	var f2 := ThemeDB.fallback_font
	for m in M:
		if m.get("say_t", 0.0) <= 0.0 or not m.has("say_at"):
			continue
		var at: Vector2 = m["say_at"]
		var tx: String = mate_name(m) + ": " + str(m["say"])
		var tw := f2.get_string_size(tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		_top.draw_rect(Rect2(at.x - tw / 2.0 - 6.0, at.y - 13.0, tw + 12.0, 18.0), Color(1, 1, 1, 0.9))
		_top.draw_string(f2, Vector2(at.x - tw / 2.0, at.y), tx, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#2a2418"))


func _ell(c: Vector2, rx: float, ry: float, col: Color) -> void:
	draw_set_transform(c, 0.0, Vector2(rx, ry))
	draw_circle(Vector2.ZERO, 1.0, col)
	draw_set_transform(Vector2.ZERO)


# ---------- save ----------
func state() -> Dictionary:
	return {"mates": mates, "mlv": mlv, "town": town, "pq": pq, "mgw": mgw, "mga": mga}


## The next order (follow → hold → guard the fire → follow). "Hold" keeps the spot where the hero stands now.
func next_order() -> void:
	order_manual = true
	order = ORDERS[(ORDERS.find(order) + 1) % ORDERS.size()]
	hold_at = game.player.position if order == "hold" else Vector2.INF
	if order == "hold":
		game.fx.ring(hold_at, 1.2 * T, Color("#ffd27a"), 0.4)
	game.sfx.play("equip")
	game.toast(order_line(), 2.0)
	if not M.is_empty():
		say(M[randi() % M.size()], "order", true)


## The automatic change at dawn / nightfall (no speech, a short note only when there are companions).
func _set_order(o: String) -> void:
	if order == o:
		return
	order = o
	hold_at = Vector2.INF
	if not M.is_empty():
		game.toast_later(order_line(), 0.6, 1.8)


## The bard's song: companions standing within r of `at` heal a share (frac) of their max HP.
func heal_near(at: Vector2, r: float, frac: float) -> void:
	for m in M:
		if m["down"] <= 0.0 and m["hp"] < m["max"] and (m["pos"] as Vector2).distance_to(at) < r:
			m["hp"] = minf(m["max"], m["hp"] + m["max"] * frac)


static func order_name(o: String) -> String:
	match o:
		"hold": return L("자리 지키기", "Hold here", "原地坚守")
		"fire": return L("화톳불 지키기", "Guard the fire", "守护篝火")
	return L("따라오기", "Follow me", "跟随我")


func order_line() -> String:
	return L("동료: ", "Companions: ", "同伴：") + order_name(order)


## Arrow (follow), flag (hold), flame (guard the fire): shape + colour, drawn on any canvas item.
static func order_icon(ci: CanvasItem, o: String, c: Vector2, s: float) -> void:
	ci.draw_circle(c, s * 0.7, Color(0, 0, 0, 0.6))
	var h := s * 0.45
	match o:
		"hold":
			ci.draw_line(c + Vector2(-h * 0.5, h), c + Vector2(-h * 0.5, -h), Color("#e8e0d0"), 1.5)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h * 0.5, -h), c + Vector2(h, -h * 0.5), c + Vector2(-h * 0.5, 0)]), Color("#ffd27a"))
		"fire":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -h * 1.1), c + Vector2(h * 0.7, h * 0.3), c + Vector2(0, h), c + Vector2(-h * 0.7, h * 0.3)]), Color("#ff8a3a"))
			ci.draw_circle(c + Vector2(0, h * 0.35), h * 0.35, Color("#ffe08a"))
		_:
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -h), c + Vector2(h, h * 0.2), c + Vector2(h * 0.35, h * 0.2), c + Vector2(h * 0.35, h), c + Vector2(-h * 0.35, h), c + Vector2(-h * 0.35, h * 0.2), c + Vector2(-h, h * 0.2)]), Color("#7fe08a"))


func load_state(v: Callable) -> void:
	mates = Array(v.call("mates", []))
	mlv = int(v.call("mlv", 1))
	mgw = int(v.call("mgw", 0))
	mga = int(v.call("mga", 0))
	order = str(v.call("morder", "follow"))
	if not ORDERS.has(order):
		order = "follow"
	hold_at = Vector2.INF
	town = int(v.call("town", 1))
	pq = Dictionary(v.call("pq", {}))
	if not pq.is_empty():
		pq["won"] = false
	clear_live()
