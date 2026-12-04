## Nights — what makes each night different, following defense/js/nights.js and polish.js:
## 1) a pick-1-of-3 upgrade every morning (two in the first morning of a new chapter, every 10 rounds),
## 2) a rule for most nights from round 3 (not boss rounds), told in the morning and shown on the HUD,
## 3) jobs only the hero can do: gold thieves (round 4+), summoning totems (even rounds 6+) and power orbs.
## Thieves and totems take 10 % from allies, the fire and zones (see Enemy.hit and Main.phit).
class_name Nights
extends Node2D

const RULES := ["swift", "armored", "swarm", "split", "regen", "elite", "bats"]

var game: Node
var aug := {}                 # upgrade id -> times taken
var irate := 0.0              # extra interest rate (Compound Interest)
var extra_aug := 0            # chapter mornings: one more pick
var rr_used := 0              # Ember Altar "Reroll": rerolls used this run (Meta.mlv("reroll") per run)
var mods_enemy := 1.0         # Devil's Deal: +10 % monsters each
var wall_hp := 1.0            # S.mods.wallHp: new walls × this (Reinforced Walls card ×1.4, Wall Reinforcement token +0.08)
var spike := 1.0              # S.mods.spike: spike damage × this (Venom Spikes ×1.6)
var guards := 0               # permanent guards (Reinforcement)
var aff := ""                 # tonight's rule
var stack: Array[String] = []   # endless mode: rules that stay every night, one more each 10 rounds past 100 (max 4)
var orbs: Array[Dictionary] = []
var orb_t := 6.0
var offer: Array = []         # the three upgrades on screen
var phx := false              # Phoenix Ember used this run
var tower_m := 1.0            # Ember Altar "Sharpshooter Towers": class turrets × this (S.mods.towerDmg)


static func lord_name(id: String) -> String:
	for b in Data.get_table("lords"):
		if b["id"] == id:
			return b["n"]
	return id


# ---------- 1. round upgrades ----------

## days.js: the building cards (wall, spike, cheap) are gone with building.
const NO_BUILD := ["wall", "spike", "cheap"]


func augs() -> Array:
	return Data.get_table("augments").filter(func(a): return not NO_BUILD.has(a["id"]))


func aug_n(id: String) -> int:
	return aug.get(id, 0)


## nights.js augV: what the upgrades add to a passive (Glass Blade: +30 % attack, −15 % max HP).
## Each card counts at its codex level (Meta: +15 % per level, or more of what it gives).
func aug_v(k: String) -> float:
	var v := 0.0
	for a in augs():
		if a.get("pk", "") == k and aug.has(a["id"]):
			v += Meta.amt(a) * aug[a["id"]]
	if k == "atk":
		v += 0.3 * Meta.m("glass") * aug_n("glass")
	if k == "hp":
		v -= 0.15 * aug_n("glass")
	return v


## nights.js augDue: the pick of 3 comes only on the morning after a boss round (rounds 5, 10, 15 …).
func aug_due() -> bool:
	return (game.director.day - 1) % Meta.AUG_EVERY == 0


## Every other morning: "N round(s) to the next upgrade pick".
func aug_wait_toast() -> void:
	var n: int = Meta.AUG_EVERY - (game.director.day - 1) % Meta.AUG_EVERY
	game.get_tree().create_timer(1.6, false, false, true).timeout.connect(func():
		game.hud.note(Data.L3("강화 선택까지 %d라운드 (보스를 잡으면 골라요)" % n, "%d round(s) to the next upgrade pick (after the boss)" % n, "距离下次强化还有%d回合（击败首领后）" % n)))


## Three different upgrades from those not at their cap (and Wandering Soul only from round 8).
func open_aug() -> void:
	if game.director.phase != "day" or game.cls.cls == "":
		return
	# only cards unlocked in the codex (commons always are)
	# Today's Challenge: every card, the same offers for everyone
	var rg: RandomNumberGenerator = Daily.rng("aug%d_%d_%d" % [game.director.day, rr_used, extra_aug]) if Daily.active() else null
	var pool: Array = augs().filter(func(a): return (Meta.ok(a) or rg != null) and (not a.has("max") or aug_n(a["id"]) < int(a["max"])) and (not a.has("min") or game.director.day >= int(a["min"])))
	# dmp.js: a friend's picks leave out the upgrades that change the shared world
	if game.net.is_client():
		pool = pool.filter(func(a): return not Net.WORLD_AUG.has(a["id"]))
	offer = []
	while offer.size() < 3 and not pool.is_empty():
		var t := 0.0
		for a in pool:
			t += Meta.OFFER_W.get(a.get("r", "c"), 1.0)
		var x := (rg.randf() if rg != null else randf()) * t
		var i := 0
		while i < pool.size() - 1:
			x -= Meta.OFFER_W.get(pool[i].get("r", "c"), 1.0)
			if x <= 0.0:
				break
			i += 1
		offer.append(pool.pop_at(i))
	var r: int = game.director.day - 1
	game.hud.open_aug(offer, Data.L3("라운드 %d 돌파! 강화를 하나 고르세요" % r, "Round %d cleared! Pick an upgrade" % r, "第%d回合通过！选择一个强化" % r))


func rr_left() -> int:
	return maxi(0, Meta.mlv("reroll") - rr_used)


## Ember Altar "Reroll": three new cards in place of these.
func reroll_aug() -> void:
	if offer.is_empty() or rr_left() <= 0:
		return
	rr_used += 1
	offer = []
	game.sfx.play("ui")
	open_aug()
	game.save_hero()


func pick_aug(id: String) -> void:
	var a := {}
	for o in offer:
		if o["id"] == id:
			a = o
	if a.is_empty():
		return
	offer = []
	grant(id)
	game.hud.close_aug()
	game.fx.ring(game.player.position, 40.0, Color("#ffd27a"), 0.5)
	game.toast(a["n"] + " · " + Meta.desc(a), 2.6)
	var p: Player = game.player
	p.hp = minf(p.hp, p.pmax())
	# polish.js: a new chapter's morning gives one more pick
	game.save_hero()
	if extra_aug > 0:
		extra_aug -= 1
		game.get_tree().create_timer(0.5, false, false, true).timeout.connect(open_aug)


## One copy of a card, as if picked (also starting augments). World cards scale with the codex level.
func grant(id: String) -> void:
	aug[id] = aug_n(id) + 1
	match id:
		"wall":
			wall_hp *= 1.0 + 0.4 * Meta.m("wall")
			game.build.repair_all()
		"spike": spike *= 1.0 + 0.6 * Meta.m("spike")
		"guard": guards += Meta.q("guard")
		"irate": irate += 0.02 * Meta.m("irate")
		"stones": game.estone += roundi(5 * Meta.m("stones"))
		"soul": game.soul += Meta.q("soul")
		"core":
			game.core.max_hp = roundf(game.core.max_hp * (1.0 + 0.2 * Meta.m("core")))
			game.core.hp = game.core.max_hp
		"ticket": game.tickets += Meta.q("ticket")
		"deal":
			game.gold += roundi((150 + game.director.day * 5) * Meta.m("deal"))
			mods_enemy *= 1.1


## gacha.js applyStartAugs: the starting augments chosen in the codex, as if picked at the start
## (a friend joining someone's camp leaves out the cards that change the shared world).
func start_augs() -> Array:
	var got := []
	for id in Meta.sa.slice(0, Meta.slots()):
		var a := Meta.card(id)
		if not Meta.start_ok(a) or (a.has("max") and aug_n(id) >= int(a["max"])):
			continue
		if game.net.is_client() and Net.WORLD_AUG.has(id):
			continue
		grant(id)
		got.append(Hud.clean(a["n"]))
	if not got.is_empty():
		game.player.hp = game.player.pmax()
		game.toast_later(Data.L3("시작 증강: ", "Starting augments: ", "初始增强：") + ", ".join(got), 2.4, 4.6)
	return got


## Phoenix Ember: once per run the campfire comes back at 50 % (more with codex levels) instead of going out.
func try_phoenix() -> bool:
	if phx or aug_n("phoenix") <= 0 or game.net.is_client():
		return false
	phx = true
	var pct := minf(0.8, 0.5 * Meta.m("phoenix"))
	game.core.hp = roundf(game.core.max_hp * pct)
	game.fx.burst(game.core.position, Color("#ffb040"), 44)
	game.fx.burst(game.core.position, Color("#fff0a0"), 26)
	game.fx.ring(game.core.position, 120.0, Color("#ffd27a"), 0.8)
	game.shake(8)
	game.sfx.play("achieve")
	game.fx.float_text(game.core.position + Vector2(0, -46), "%d%%" % roundi(pct * 100), Color("#ffd27a"))
	game.toast(Data.L3("불사조의 불씨! 화톳불이 다시 타올랐어요", "Phoenix Ember! The campfire blazes back", "不死鸟余烬！篝火重新燃起"), 3.6)
	return true


## Echo: a skill that just went on cooldown may come straight back.
func echo_chance() -> float:
	return minf(0.9, 0.25 * Meta.m("echo") * aug_n("echo"))


# ---------- 2. tonight's rule ----------

func aff_name() -> String:
	return Data.get_table("nightRules")[aff]["n"] if aff != "" else ""


func aff_desc() -> String:
	return Data.get_table("nightRules")[aff]["d"] if aff != "" else ""


## setupDay: roll tonight's rule (round 3+, not boss rounds) and the chapter's extra upgrade.
func on_setup_day(d: int) -> void:
	aff = ""
	fill_stack(d)
	if d >= 3 and d % 5 != 0:
		aff = RULES[(Daily.rng("rule%d" % d).randi() if Daily.active() else randi()) % RULES.size()]
		_later(1.5, func():
			if aff != "" and game.director.phase == "day":
				game.toast(Data.L3("오늘 밤: ", "Tonight: ", "今晚：") + aff_name() + " — " + aff_desc(), 4.6))
	if d > 1 and d % 10 == 1 and d <= 91:
		extra_aug += 1
		_later(2.2, func():
			game.toast(Data.L3("새 장이 시작됐어요! 이번 아침엔 강화를 하나 더 골라요. 적이 한층 강해져요",
				"A new chapter begins! Pick one extra upgrade this morning. Enemies grow tougher",
				"新的一章开始了！这个早晨多选一个强化。敌人变得更强"), 4.6))


## Every rule in force tonight: the night's own and the endless stack.
func rules_on() -> Array[String]:
	var out: Array[String] = []
	if aff != "":
		out.append(aff)
	for r in stack:
		if not out.has(r):
			out.append(r)
	return out


func has_rule(r: String) -> bool:
	return aff == r or stack.has(r)


## Names of the endless stack, for the HUD ("" when empty).
func stack_names() -> String:
	var a: Array = []
	for r in stack:
		a.append(Data.get_table("nightRules")[r]["n"])
	return " · ".join(a)


## Endless mode: the stack a round should have (one rule per 10 rounds past 100, at most 4), topped up by new
## rules (not one already in it). Called every morning, so an old save catches up too.
func fill_stack(d: int) -> void:
	var want := 0 if d <= Rules.DWIN else mini(4, (d - Rules.DWIN - 1) / 10 + 1)
	var added := false
	while stack.size() < want:
		var pool: Array = RULES.filter(func(r): return not stack.has(r))
		if pool.is_empty():
			break
		stack.append(pool.pick_random())
		added = true
	if added:
		_later(3.0, func():
			game.toast(Data.L3("무한 모드: 밤 규칙이 하나 더 쌓였어요 — ", "Endless: one more night rule stacks — ", "无尽模式：又叠加了一条夜晚规则 — ")
				+ stack_names(), 5.0))


## startNight: the rules reshape the queue (after the boss, awakened boss and night event were added).
func on_start_night(q: Array[Dictionary]) -> Array[Dictionary]:
	for rule in rules_on():
		q = _apply_rule(rule, q)
	# dark lands (rounds 51+): more elites
	var ec: float = game.region.elite_chance() if game.region else 0.0
	if ec > 0.0:
		for s in q:
			if not s.get("boss", false) and not s.get("awak", false) and randf() < ec:
				s["el"] = true
	q.sort_custom(func(a, b): return a["at"] < b["at"])
	if not stack.is_empty():
		_later(2.4, func():
			if game.director.phase == "night":
				game.toast(Data.L3("쌓인 밤 규칙: ", "Stacked rules: ", "叠加规则：") + stack_names(), 3.2))
	return _after_rules(q)


func _apply_rule(rule: String, q: Array[Dictionary]) -> Array[Dictionary]:
	match rule:
		"armored":
			var out: Array[Dictionary] = []
			for i in q.size():
				if q[i].get("boss", false) or q[i].get("awak", false) or i % 4 != 3:
					out.append(q[i])
			q = out
		"swarm":
			var plain: Array[Dictionary] = []
			for s in q:
				if not s.get("boss", false) and not s.get("awak", false):
					plain.append(s)
			for i in plain.size():
				if i % 5 < 3:
					q.append({"t": plain[i]["t"], "at": plain[i]["at"] + 0.4, "side": plain[i]["side"]})
		"elite":
			for s in q:
				if not s.get("boss", false) and not s.get("awak", false) and randf() < 0.25:
					s["el"] = true
		"bats":
			var n := roundi(q.size() * 0.5)
			var win: float = q[q.size() - 1]["at"] if not q.is_empty() else 20.0
			for k in n:
				q.append({"t": "bat", "at": randf() * win, "side": randi() % 4})
	return q


func _after_rules(q: Array[Dictionary]) -> Array[Dictionary]:
	if aff != "":
		var a := aff
		_later(0.9, func():
			if game.director.phase == "night":
				game.toast(Data.get_table("nightRules")[a]["n"] + " — " + Data.get_table("nightRules")[a]["d"], 3.2))
	_night_tasks()
	return q


## makeEnemy at night (not wild): Swift +35 % speed, Armored +60 % HP, Swarm −40 % HP.
func on_make(e: Enemy) -> void:
	if e.wild or game.director.phase != "night":
		return
	for rule in rules_on():
		match rule:
			"swift": e.spd *= 1.35
			"armored": e.set_max(e.max_hp * 1.6)
			"swarm": e.set_max(e.max_hp * 0.6)


## killEnemy: Splitting Night makes two small goblins; a caught thief pays out.
## world: Splitting Night goblins (host); reward: the thief's bounty (the killer).
func on_kill(e: Enemy, world := true, reward := true) -> void:
	if e.wild:
		return
	if world and has_rule("split") and game.director.phase == "night" and not e.small and not e.night_boss and not e.awak and not e.thief:
		for k in 2:
			var s: Enemy = game.make_enemy("goblin", e.position + Vector2(8.0 if k else -8.0, 0))
			s.small = true
			s.sz = 0.7
			s.set_max(s.max_hp * 0.35)
	if e.thief and reward:
		var g: int = 25 + game.director.day * 3
		game.gold += g
		game.estone += 1
		game.fx.float_text(e.position + Vector2(0, -30), Data.L3("도둑 처치! +", "Thief caught! +", "抓住小偷！+") + "%dG" % g, Color("#ffd23a"))


# ---------- 3. jobs only the hero can do ----------

func _night_tasks() -> void:
	var r: int = game.director.day
	orb_t = 6.0
	orbs.clear()
	if r >= 4 and r % 5 != 0:
		for k in 1 + r / 15:
			_later(6.0 + k * 9.0, _thief)
	if r >= 6 and r % 2 == 0 and r % 5 != 0:
		var w: WorldMap = game.world
		for k in (2 if r >= 30 else 1):
			var a := randf() * TAU
			var D := 9.0 + randf() * 3.0
			var c := w.free_cell_near(w.idx(roundi(WorldMap.CX + cos(a) * D), roundi(WorldMap.CY + sin(a) * D)))
			var e: Enemy = game.make_wild("shard", w.cell_center(c))
			e.totem = true
			e.spd = 0.0
			e.sz = 1.4
			e.set_max(80.0 * (1.0 + r * 0.3))
			e.sum_t = 4.0
		_later(2.5, func():
			if game.director.phase == "night":
				game.toast(Data.L3("🗿 숲에 소환 토템이 솟았어요! 부수기 전까지 고블린을 계속 불러요",
					"🗿 A summoning totem rose in the forest! It keeps calling goblins until destroyed",
					"🗿 森林里出现了召唤图腾！不摧毁就会不断召唤哥布林"), 3.8))


func _thief() -> void:
	if game.director.phase != "night":
		return
	var sides: Array[int] = game.director.sides
	var e: Enemy = game.spawn_enemy("goblin", sides[randi() % sides.size()])
	e.thief = true
	e.spd *= 1.7
	e.sz = 1.1
	game.toast(Data.L3("💰 금화 도둑이 나타났어요! 동료 공격은 거의 안 통해요. 직접 잡으세요",
		"💰 A gold thief appeared! Allies barely hurt it. Catch it yourself",
		"💰 金币小偷出现了！同伴几乎打不动，亲自抓住它"), 3.4)


## nights.js nightTick: totems summon, thieves steal at the fire, Regenerating Night heals, orbs come and go.
func tick(dt: float) -> void:
	game.allies.keep("guard", "merc", guards)
	if game.director.phase != "night":
		orbs.clear()
		for e in game.live_enemies():
			if e.totem:
				e.dead = true
				e.queue_free()
		queue_redraw()
		return
	var T := WorldMap.T
	var kp: Vector2 = game.core.position
	for e in game.live_enemies():
		if e.totem:
			e.sum_t -= dt
			if e.sum_t <= 0.0 and e.sum_n < 24:
				e.sum_t = 4.5
				e.sum_n += 1
				game.make_enemy("goblin", e.position + Vector2(0, 10))
				game.fx.ring(e.position, 18.0, Color("#a070e0"), 0.3)
		elif e.thief:
			if e.position.distance_to(kp) < 2.4 * T:
				var g: int = mini(game.gold, roundi(game.gold * 0.08) + 10)
				game.gold -= g
				e.dead = true
				e.queue_free()
				game.toast(Data.L3("💸 도둑이 금화 %dG를 훔쳐 달아났어요!" % g, "💸 The thief ran off with %dG!" % g, "💸 小偷偷走了%dG！" % g), 3.2)
				continue
		if has_rule("regen") and not e.wild and e.hp < e.max_hp:
			e.hp = minf(e.max_hp, e.hp + e.max_hp * 0.03 * dt)
	orb_t -= dt
	if orb_t <= 0.0:
		orb_t = 11.0 + randf() * 5.0
		var w: WorldMap = game.world
		var a := randf() * TAU
		var D := 5.0 + randf() * 5.0
		var c := w.free_cell_near(w.idx(roundi(WorldMap.CX + cos(a) * D), roundi(WorldMap.CY + sin(a) * D)))
		orbs.append({"k": ["power", "heal", "gold"][randi() % 3], "p": w.cell_center(c), "t": 10.0})
	var p: Player = game.player
	for o in orbs:
		o["t"] -= dt
		if p.dead <= 0.0 and p.position.distance_to(o["p"]) < 1.1 * T:
			o["t"] = -1.0
			var O: Dictionary = Data.get_table("orbs")[o["k"]]
			game.fx.ring(o["p"], 26.0, Color(O["col"]), 0.4)
			match o["k"]:
				"power":
					game.cls.bf["orb"] = 8.0
					game.toast(O["ic"] + " " + O["n"] + Data.L3(" · 8초 동안 공격력 +40%", " · +40% ATK for 8s", " · 8秒内攻击+40%"), 2.0)
				"heal":
					p.hp = minf(p.pmax(), p.hp + p.pmax() * 0.4)
					var core: Campfire = game.core
					var h := core.max_hp * 0.05
					core.hp = minf(core.max_hp, core.hp + h)
					game.fx.float_text(core.position + Vector2(0, -30), "+%d" % roundi(h), Color("#a8ff9a"))
				_:
					var g: int = 15 + game.director.day * 2
					game.gold += g
					game.fx.float_text(p.position + Vector2(0, -40), "+%dG" % g, Color("#ffd23a"))
	orbs.assign(orbs.filter(func(o): return o["t"] > 0.0))
	queue_redraw()


## Orbs bob and fade out in their last 2 seconds (nights.js nightDraw).
func _draw() -> void:
	var now := Time.get_ticks_msec()
	for o in orbs:
		var b := sin(now / 200.0) * 3.0
		var c := Color(Data.get_table("orbs")[o["k"]]["col"])
		var al := minf(1.0, o["t"] / 2.0)
		var at: Vector2 = o["p"] + Vector2(0, b)
		draw_circle(at, 14.0, Color(c, al * 0.35))
		draw_circle(at, 7.0, Color(c, al))
		draw_circle(at + Vector2(-2, -2), 2.0, Color(1, 1, 1, al))


## setTimeout: real seconds, also while the game runs at 2×.
func _later(t: float, f: Callable) -> void:
	game.get_tree().create_timer(t, false, false, true).timeout.connect(f)
