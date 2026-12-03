## Events — a random happening on 30 % of days (from round 2, one at a time, gone at nightfall). An arrow at the
## screen edge points to it and one short note says what it is.
## - merchant: a wandering merchant 9–13 tiles out sells 3 rare things (a set piece, a Boss Soul, a stone pack);
##   now and then (30 %) a relic instead of the last one. F / tap next to him opens his stall (Shops "wander").
## - meteor: 6 meteors fall around the camp (warning circles first, they hurt if you stand under one) and leave
##   glowing rocks: walk over one for 2–3 Upgrade Stones.
## - duel: a wandering swordsman waits in the forest. Beat him 1:1 for gold, stones and a 25 % relic chance.
## - chests: 3 suspicious chests: 2 hold treasure, 1 is a mimic that wakes up.
class_name Events
extends Node2D

const P := 0.3
const KINDS := ["merchant", "meteor", "duel", "chests"]
const MERCHANT := preload("res://assets/npc/merchant.png")
const ROCK := preload("res://assets/fx/meteor_rock.png")

var game: Node
var ev := {}            # {k, ...} today's event, {} when none
var offers: Array = []  # merchant stall rows {k, n, d, g, off}
var seen := 0           # events so far (tests)


func L(a: String, b: String, c: String) -> String:
	return Data.L3(a, b, c)


func new_day(force := "") -> void:
	clear()
	var d: int = game.director.day
	if force == "" and (d < 2 or randf() >= P or game.net.is_client()):
		return
	var k: String = force if force != "" else KINDS.pick_random()
	seen += 1
	var dy: Days = game.days
	match k:
		"merchant":
			var at := dy.spot(9, 13)
			ev = {"k": k, "pos": at, "home": at, "to": at, "wait": 1.0, "ph": 0.0, "mv": false, "face": 1.0}
			_stock()
			_say(L("떠돌이 상인이 왔어요! 희귀한 물건을 팔아요", "A wandering merchant is here with rare goods!", "流浪商人来了！出售稀有物品"))
		"meteor":
			var rocks := []
			for i in 6:
				rocks.append({"pos": dy.spot(4, 11), "t": 2.0 + i * 0.7, "fell": false, "got": false})
			ev = {"k": k, "rocks": rocks}
			_say(L("유성우가 내려요! 떨어진 자리에서 강화석을 주워요", "A meteor shower! Pick up stones where they land", "流星雨！去落点捡强化石"))
		"duel":
			var e: Enemy = game.make_wild("goblin", dy.spot(9, 13))
			e.duel = L("떠돌이 검객", "Wandering Swordsman", "流浪剑客")
			e.tcls = "warrior"
			e.ttier = clampi(1 + d / 15, 1, 3)
			e.elite = true
			e.sz = 1.5
			e.set_max(roundf(game.player.attack_power() * 22.0))
			e.m = game.player.pmax() * 0.06 / float(e.st.get("dmg", 5))
			e.spd *= 1.2
			ev = {"k": k, "e": e}
			_say(L("떠돌이 검객이 결투를 청해요! 이기면 보상", "A wandering swordsman wants a duel! Win for a reward", "流浪剑客请求决斗！获胜有奖励"))
		"chests":
			var at := dy.spot(8, 12)
			var cs := []
			var mimic := randi() % 3
			for i in 3:
				cs.append({"pos": at + Vector2((i - 1) * 1.6 * WorldMap.T, 0), "mimic": i == mimic, "open": false})
			ev = {"k": k, "chests": cs}
			_say(L("수상한 상자 3개 발견! 하나는 미믹이에요", "3 suspicious chests! One is a mimic", "发现3个可疑的箱子！其中一个是宝箱怪"))


func _say(t: String) -> void:
	game.hud.note(t)
	game.sfx.play("level")


func _price(b: float) -> int:
	return roundi(b * (1.0 + game.director.day * 0.05) / 10.0) * 10


func _stock() -> void:
	offers = []
	var items: Dictionary = Data.get_table("items")
	var pool := []
	for id in items:
		if items[id].get("rare", "") == "set" and not game.gear.owns(id):
			pool.append(id)
	if not pool.is_empty():
		var id: String = pool.pick_random()
		offers.append({"k": "gear:" + id, "n": items[id].get("n", id), "d": L("세트 장비", "Set gear", "套装装备"), "g": _price(260)})
	offers.append({"k": "soul", "n": L("보스의 혼", "Boss Soul", "首领之魂"), "d": L("전직·축복 재료 1개", "1 promotion / blessing material", "转职·祝福材料1个"), "g": _price(320)})
	offers.append({"k": "stones", "n": L("강화석 꾸러미", "Stone pack", "强化石包"), "d": L("강화석 12개", "12 Upgrade Stones", "强化石12个"), "g": _price(220)})
	if randf() < 0.3 and game.relics.own.size() < Relics.MAX:
		var free: Array = Relics.R.keys().filter(func(x): return not game.relics.has(x))
		var rid: String = free.pick_random()
		offers[offers.size() - 1] = {"k": "relic:" + rid, "n": L("유물: ", "Relic: ", "遗物：") + Relics.name_of(rid), "d": Relics.desc_of(rid), "g": _price(700)}


func near_merchant() -> bool:
	return ev.get("k", "") == "merchant" and game.player.position.distance_to(ev["pos"]) < 1.9 * WorldMap.T


func stall() -> Array:
	return offers


func buy(k: String) -> void:
	for o in offers:
		if o["k"] != k or o.get("off", false):
			continue
		if game.gold < int(o["g"]):
			game.sfx.play("err")
			return
		game.gold -= int(o["g"])
		if not offers.any(func(x): return x.get("off", false)):
			game.ach.events += 1
		o["off"] = true
		game.sfx.play("coin")
		var p: Player = game.player
		if k.begins_with("gear:"):
			game.gear.drop(k.trim_prefix("gear:"), p.position)
		elif k.begins_with("relic:"):
			game.relics.drop(p.position, k.trim_prefix("relic:"))
		elif k == "soul":
			game.soul += 1
		elif k == "stones":
			game.estone += 12
		return


## Leaves at nightfall (the swordsman and an unopened mimic too).
func clear() -> void:
	if ev.get("k", "") == "duel" and is_instance_valid(ev["e"]) and not ev["e"].dead:
		ev["e"].queue_free()
	ev = {}
	offers = []
	queue_redraw()


func on_kill(e: Enemy) -> void:
	if ev.get("k", "") == "duel" and ev["e"] == e:
		var g: int = 120 + 25 * game.director.day
		game.add_gold(g, e.position)
		game.estone += 6
		var rl := ""
		if randf() < 0.25:
			rl = game.relics.drop(e.position)
		game.sfx.play("achieve")
		game.ach.duels += 1
		game.ach.events += 1
		game.hud.note(L("결투 승리! ", "Duel won! ", "决斗胜利！") + "+%dG · +6 " % g + L("강화석", "stones", "强化石") + (L(" · 유물!", " · a relic!", " · 遗物！") if rl != "" else ""))
		ev = {}


func tick(dt: float) -> void:
	if ev.is_empty():
		return
	var p: Player = game.player
	var T := WorldMap.T
	match ev["k"]:
		"merchant":
			_stroll(dt)
		"meteor":
			for r in ev["rocks"]:
				if not r["fell"]:
					r["t"] -= dt
					if r["t"] <= 0.0:
						r["fell"] = true
						game.fx.burst(r["pos"], Color("#ffb04a"), 26)
						game.fx.smoke(r["pos"], 6)
						game.shake(3)
						game.sfx.play("explode", r["pos"])
						if p.dead <= 0.0 and p.position.distance_to(r["pos"]) < 1.4 * T:
							p.hurt(p.pmax() * 0.15)
					elif r["t"] < 1.0 and not r.get("warned", false):
						r["warned"] = true
						game.fx.ring(r["pos"], 1.4 * T, Color("#ff8a3a"), 1.0, true)
				elif not r["got"] and p.position.distance_to(r["pos"]) < 1.0 * T:
					r["got"] = true
					var n := 2 + randi() % 2
					game.estone += n
					game.fx.float_text(r["pos"] + Vector2(0, -24), "+%d " % n + L("강화석", "Stone", "强化石"), Color("#9fe8ff"))
					game.sfx.play("coin")
			if ev["rocks"].all(func(r): return r["got"]):
				game.ach.events += 1
				ev = {}
		"chests":
			for c in ev["chests"]:
				if not c["open"] and p.position.distance_to(c["pos"]) < 1.0 * T:
					c["open"] = true
					if c["mimic"]:
						var m: Enemy = game.make_wild("mimic", c["pos"])
						m.set_max(m.max_hp * (1.0 + game.director.day * 0.15))
						m.angry = 10.0
						game.shake(4)
						game.hud.note(L("미믹이었어요!", "A mimic!", "是宝箱怪！"))
					else:
						var g: int = 60 + 15 * game.director.day
						game.add_gold(g, c["pos"])
						game.estone += 3
						game.fx.burst(c["pos"], Color("#ffd27a"), 20)
						game.sfx.play("coin")
			if ev["chests"].all(func(c): return c["open"]):
				game.ach.events += 1
				ev = {}
		"duel":
			if not is_instance_valid(ev["e"]):
				ev = {}
	queue_redraw()


## The merchant pushes the cart about near the spot (pausing now and then) and stops for a hero who comes near.
func _stroll(dt: float) -> void:
	var at: Vector2 = ev["pos"]
	ev["mv"] = false
	if game.player.position.distance_to(at) < 3.0 * WorldMap.T:
		ev["face"] = signf(game.player.position.x - at.x) if absf(game.player.position.x - at.x) > 4.0 else ev["face"]
		return
	if ev["wait"] > 0.0:
		ev["wait"] -= dt
		return
	var to: Vector2 = ev["to"]
	if at.distance_to(to) < 3.0:
		ev["to"] = ev["home"] + Vector2.from_angle(randf() * TAU) * randf_range(0.5, 1.6) * WorldMap.T
		ev["wait"] = randf_range(1.5, 3.5)
		return
	var step := (to - at).normalized() * 22.0 * dt
	ev["pos"] = at + step
	ev["ph"] += dt * 9.0
	ev["mv"] = true
	if absf(step.x) > 0.01:
		ev["face"] = signf(step.x)


## [pos, colour] for the HUD's edge arrows.
func arrows() -> Array:
	match ev.get("k", ""):
		"merchant":
			return [[ev["pos"], Color("#7affc0")]]
		"meteor":
			for r in ev["rocks"]:
				if r["fell"] and not r["got"]:
					return [[r["pos"], Color("#9fe8ff")]]
		"duel":
			if is_instance_valid(ev["e"]):
				return [[ev["e"].position, Color("#c8d0e0")]]
		"chests":
			for c in ev["chests"]:
				if not c["open"]:
					return [[c["pos"], Color("#ffd27a")]]
	return []


func _draw() -> void:
	if ev.is_empty():
		return
	var now := Time.get_ticks_msec() / 1000.0
	var f := ThemeDB.fallback_font
	match ev["k"]:
		"merchant":
			var at: Vector2 = ev["pos"]
			draw_set_transform(at + Vector2(0, 14), 0.0, Vector2(26, 6))
			draw_circle(Vector2.ZERO, 1.0, Color(0, 0, 0, 0.28))
			draw_set_transform(Vector2.ZERO)
			var im: Texture2D = MERCHANT
			var h := 62.0
			var w := h * im.get_width() / im.get_height()
			# walking: a small bob and the cart rocking on its wheels
			var ph: float = ev["ph"]
			var rock := sin(ph) * 0.045 if ev["mv"] else 0.0
			var bob := -absf(sin(ph)) * 1.6 if ev["mv"] else 0.0
			draw_set_transform(at + Vector2(0, 16 + bob), rock, Vector2(ev["face"], 1.0))
			draw_texture_rect(im, Rect2(-w / 2.0, -h, w, h), false)
			draw_set_transform(Vector2.ZERO)
			_tag(f, at + Vector2(0, -52), L("떠돌이 상인", "Merchant", "流浪商人"), Color("#7affc0"))
		"meteor":
			for r in ev["rocks"]:
				var at: Vector2 = r["pos"]
				var rk: Texture2D = ROCK
				var rh := 26.0
				var rw := rh * rk.get_width() / rk.get_height()
				if not r["fell"] and r["t"] < 1.0:
					# falling from the sky with an orange trail
					var k: float = 1.0 - r["t"]
					var p2: Vector2 = at + Vector2(60, -260) * (1.0 - k)
					draw_line(p2, p2 + Vector2(60, -260).normalized() * 40.0, Color(1.0, 0.7, 0.3, 0.6), 4.0)
					draw_circle(p2, 9.0 + 4.0 * k, Color(1.0, 0.7, 0.3, 0.35))
					draw_texture_rect(rk, Rect2(p2 - Vector2(rw, rh) / 2.0, Vector2(rw, rh)), false, Color(1.4, 1.1, 0.8))
				elif r["fell"] and not r["got"]:
					# lying on the ground, its blue light blinking
					var pu := 0.5 + 0.5 * sin(now * 4.0 + at.x)
					draw_circle(at + Vector2(0, -4), 14.0 + 4.0 * pu, Color(0.45, 0.75, 1.0, 0.12 + 0.18 * pu))
					var glow := 1.0 + 0.6 * pu
					draw_texture_rect(rk, Rect2(at - Vector2(rw / 2.0, rh - 4.0), Vector2(rw, rh)), false, Color(glow * 0.9, glow, glow * 1.15))
		"chests":
			var im := SpriteArt.tex("i/chest")
			for c in ev["chests"]:
				var at: Vector2 = c["pos"]
				if c["open"]:
					continue
				if im != null:
					draw_texture_rect(im, Rect2(at - Vector2(16, 24), Vector2(32, 32)), false, Color(1, 0.9, 0.8))
				else:
					draw_rect(Rect2(at - Vector2(12, 16), Vector2(24, 18)), Color("#8a5a2a"))
				draw_string(f, at + Vector2(-4, -30), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#ffd27a"))


func _tag(f: Font, at: Vector2, t: String, c: Color) -> void:
	var tw := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(f, at + Vector2(-tw / 2 + 1, 1), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0, 0.6))
	draw_string(f, at + Vector2(-tw / 2, 0), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, c)
