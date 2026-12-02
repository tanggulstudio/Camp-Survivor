## Tower — the Challenge Tower, following world.js (enterTower, towerFloorSpawn, towerClear, towerNext,
## leaveTower, TOKEN_SHOP) with the Defense rules from defense.js and classes.js:
## open from round 1, by day only, one tower ticket per entry (from raid bosses, lords, the upgrade pick);
## time outside stands still while you climb (solo). Clearing a floor pays tower tokens, gold, materials as gold,
## upgrade stones (1 + floor / 3), a boss soul on each new tenth floor, and sometimes gear.
## Falling inside only throws you out at half HP. Checkpoints every 5 floors (start at 1, 6, 11 …).
## The arena is the 17×17 walled square at tiles (6, 6) of the map, with four pillars.
class_name Tower
extends Node

const AR := WorldMap.AR
const AR_N := WorldMap.AR_N
const POOL := [[1, ["goblin", "wolf", "boar"]], [3, ["archer"]], [6, ["toad", "boar"]], [10, ["shard"]], [15, ["imp", "magma"]], [22, ["mimic"]]]
## TOKEN_SHOP: permanent upgrades for tower tokens. Defense has no turrets or production, so (polish.js) those two
## become Ally Drills (summons and guards +6 % damage) and Focus Training (cooldowns −2 %, up to 10).
## Wall Reinforcement adds 0.08 to the wall-HP multiplier for walls built afterwards.
const TOKEN_SHOP := [
	{"id": "tally", "base": 4, "step": 3, "max": 15},
	{"id": "wall", "base": 3, "step": 2, "max": 15},
	{"id": "core", "base": 4, "step": 3, "max": 15},
	{"id": "atk", "base": 3, "step": 2, "max": 20},
	{"id": "hp", "base": 3, "step": 2, "max": 20},
	{"id": "tcdr", "base": 4, "step": 3, "max": 10},
]

var game: Node
var flr := 0                # floor number, 0 = outside
var state := ""               # fight | clear
var best := 0
var tbuy := {}                # token shop levels
var soul_floors := {}         # tenth floors that already paid a soul
var _ret := Vector2.ZERO
var _clear_t := -1.0
var summary := ""


static func token_name(id: String) -> Array:
	match id:
		"tally": return [Data.L3("동료 훈련", "Ally Drills", "同伴训练"), Data.L3("소환수·경비병 피해 +6%", "Summons and guards +6% damage", "召唤物与守卫伤害+6%")]
		"wall": return [Data.L3("벽 보강", "Wall Reinforcement", "城墙加固"), Data.L3("새로 짓는 벽 체력 +8%", "New walls +8% HP", "新建城墙生命+8%")]
		"core": return [Data.L3("화톳불 강화", "Stronger Campfire", "篝火强化"), Data.L3("화톳불 최대 체력 +120", "Campfire max HP +120", "篝火最大生命+120")]
		"atk": return [Data.L3("전사의 수련", "Warrior's Training", "战士修炼"), Data.L3("내 공격력 +3", "ATK +3", "攻击+3")]
		"hp": return [Data.L3("강인한 몸", "Tough Body", "强韧体魄"), Data.L3("내 최대 체력 +20", "Max HP +20", "最大生命+20")]
		_: return [Data.L3("집중 수련", "Focus Training", "专注修炼"), Data.L3("재사용 대기 -2%", "Cooldowns −2%", "冷却-2%")]


func active() -> bool:
	return flr > 0


func center() -> Vector2:
	return Vector2((AR.x + AR_N / 2.0) * WorldMap.T, (AR.y + AR_N / 2.0) * WorldMap.T)


func starts() -> Array:
	var s := [1]
	var f := 6
	while f <= best + 1:
		s.append(f)
		f += 5
	return s.slice(maxi(0, s.size() - 4))


## polish.js pv wrapper: Ally Drills add to "summ", Focus Training to "cdr".
func pv_add(k: String) -> float:
	if k == "summ":
		return 0.06 * tbuy.get("tally", 0)
	if k == "cdr":
		return 0.02 * tbuy.get("tcdr", 0)
	return 0.0


func token_cost(o: Dictionary) -> int:
	return int(o["base"]) + int(o["step"]) * tbuy.get(o["id"], 0)


func buy_token(i: int) -> void:
	var o: Dictionary = TOKEN_SHOP[i]
	var c := token_cost(o)
	if tbuy.get(o["id"], 0) >= int(o["max"]) or game.tokens < c:
		return
	game.tokens -= c
	tbuy[o["id"]] = tbuy.get(o["id"], 0) + 1
	var p: Player = game.player
	match o["id"]:
		"core":
			game.core.max_hp += 120
			game.core.hp += 120
		"wall": game.nights.wall_hp += 0.08
		"atk": p.dmg += 3
		"hp":
			p.max_hp += 20
			p.hp += 20


## enterTower + the Defense ticket rule.
func enter(f: int) -> void:
	if game.net.active():
		# the tower stops time outside, which can't happen while others play on
		game.toast(Data.L3("함께하기 중에는 도전의 탑에 들어갈 수 없어요", "The Challenge Tower is closed in multiplayer", "联机时无法进入挑战之塔"), 2.2)
		return
	if game.director.phase != "day":
		game.toast(Data.L3("밤에는 탑 문이 닫혀 있어. 낮에 다시 오자", "The tower is closed at night. Come back by day", "夜里塔门关闭。白天再来吧"), 1.8)
		return
	if game.tickets < 1:
		game.toast(Data.L3("탑 입장권이 없어요. 습격 보스나 숲의 고정 보스를 잡으면 얻어요",
			"No tower ticket. Defeat raid bosses or forest lords to earn one", "没有入场券。击败来袭首领或森林固定首领即可获得"), 3.2)
		return
	game.tickets -= 1
	game.hud.close_shop()
	_clear_arena()
	var p: Player = game.player
	_ret = p.position
	flr = f
	state = "fight"
	p.position = center() + Vector2(0, 3 * WorldMap.T)
	_spawn()
	_banner()
	game.toast(Data.L3("입장권 1장을 썼어요 (남은 %d장)" % game.tickets, "Used 1 ticket (%d left)" % game.tickets, "使用了1张入场券（剩余 %d张）" % game.tickets), 2.4)


func _banner() -> void:
	game.toast(Data.L3("도전의 탑 %d층" % flr, "Challenge Tower floor %d" % flr, "挑战之塔 第%d层" % flr)
		+ (Data.L3(" · 수문장이 기다린다!", " · The gatekeeper awaits!", " · 守门人在等待！") if flr % 5 == 0 else ""), 2.2)


## towerFloorSpawn: 4 + 0.7·f monsters (max 16) from the floor's pool, HP × (1 + 0.24 f), damage × (1 + 0.08 f);
## every 5th floor a gatekeeper chief (×1.6, ×2.4 on tenth floors) with half the crowd; from floor 8 maybe an elite.
func _spawn() -> void:
	var f := flr
	var pool: Array = []
	for pr in POOL:
		if f >= pr[0]:
			pool.append_array(pr[1])
	var n := mini(16, 4 + int(f * 0.7))
	var hp_m := 1.0 + f * 0.24
	var dm_m := 1.0 + f * 0.08
	var c := center()
	var w: WorldMap = game.world
	var spots: Array[int] = []
	for y in range(AR.y + 1, AR.y + AR_N - 1):
		for x in range(AR.x + 1, AR.x + AR_N - 1):
			var i := w.idx(x, y)
			if not w.rock[i] and w.cell_center(i).distance_to(c) > 4 * WorldMap.T:
				spots.append(i)
	var add := func(t: String, mul: float) -> Enemy:
		var e: Enemy = game.make_wild(t, w.cell_center(spots[randi() % spots.size()]))
		e.arena = true
		e.home = c
		e.set_max(float(e.st.get("hp", 30)) * hp_m * (mul if mul > 0.0 else 1.0))
		e.m = dm_m * (1.4 if mul > 0.0 else 1.0)
		if mul > 0.0:
			e.elite = true
			e.sz = 1.35
		return e
	if f % 5 == 0:
		var b: Enemy = add.call("chief", 2.4 if f % 10 == 0 else 1.6)
		b.night_boss = false
		b.gatekeeper = true
		for k in n / 2:
			add.call(pool[randi() % pool.size()], 0.0)
	else:
		for k in n:
			add.call(pool[randi() % pool.size()], 0.0)
	if f >= 8 and f % 5 != 0 and randf() < 0.5:
		add.call(pool[randi() % pool.size()], 1.8)


func _clear_arena() -> void:
	for e in game.live_enemies():
		if e.arena:
			e.dead = true
			e.queue_free()


func tick(dt: float) -> void:
	if not active():
		return
	if state == "fight":
		var left := 0
		for e in game.live_enemies():
			if e.arena:
				left += 1
		if left == 0:
			_clear()
	elif _clear_t > 0.0:
		_clear_t -= dt
		if _clear_t <= 0.0 and state == "clear":
			game.hud.open_floor(self)


func left() -> int:
	var n := 0
	for e in game.live_enemies():
		if e.arena:
			n += 1
	return n


## towerClear + the Defense wrapper.
func _clear() -> void:
	var f := flr
	state = "clear"
	game.sfx.play("achieve")
	best = maxi(best, f)
	var tok := 1 + f / 5 + (2 if f % 5 == 0 else 0)
	var g := roundi(20 + f * 7)
	game.tokens += tok
	game.gold += g
	var mats: Array = ["u", "i"] if f < 5 else ["a", "o"] if f < 10 else ["o", "e"] if f < 20 else ["e", "d"] if f < 30 else ["d", "b"]
	var mg := 0
	for k in 2 + f / 4:
		mg += Rules.drop_gold(mats[k % 2], 1 + f / 10)
	game.gold += mg
	var gear: Gear = game.gear
	var before := gear.picks.size()
	gear.tower_drop(f, center())
	var got: Array[String] = []
	while gear.picks.size() > before:
		var k: Dictionary = gear.picks.pop_back()
		gear.inv.append(k["id"])
		var it := Gear.item(k["id"])
		got.append("[" + Gear.slot_name(it.get("slot", "")) + "] " + it.get("n", ""))
	var es := 1 + f / 3
	game.estone += es
	summary = Data.L3("탑 증표 +%d · 금화 +%d" % [tok, g + mg], "Tower tokens +%d · Gold +%d" % [tok, g + mg], "塔之证 +%d · 金币 +%d" % [tok, g + mg])
	summary += " · " + Data.L3("강화석", "Upgrade Stone", "强化石") + " +%d" % es
	if f % 10 == 0 and not soul_floors.has(f):
		soul_floors[f] = true
		game.soul += 1
		summary += " · " + Data.L3("보스의 혼", "Boss Soul", "首领之魂") + " +1"
	if not got.is_empty():
		summary += Data.L3(" · 가방에 넣었어요: ", " · Into the bag: ", " · 放入背包：") + ", ".join(got)
	_clear_t = 1.4


## towerNext: +25 % HP and the next floor.
func next_floor() -> void:
	game.hud.close_floor()
	if not active():
		return
	var p: Player = game.player
	p.hp = minf(p.pmax(), p.hp + p.pmax() * 0.25)
	flr += 1
	state = "fight"
	_spawn()
	_banner()


func leave(msg := "") -> void:
	game.hud.close_floor()
	if not active():
		return
	_clear_arena()
	flr = 0
	state = ""
	game.player.position = _ret
	game.toast(msg if msg != "" else Data.L3("탑에서 나왔다 · 최고 기록 %d층" % best, "Left the tower · best floor %d" % best, "离开了塔 · 最高纪录 %d层" % best), 2.6)
