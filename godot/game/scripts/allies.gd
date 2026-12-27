## Allies — summons and companions fighting beside the hero, following net.js updAllies and
## classes.js drawAlly. dk: gob · gobking · merc · wolf · shade, or "" for a spirit wolf.
## kind "golem" stomps everything within 1.5 tiles (stun 0.5 s); kind "fairy" circles the hero, heals 2.5 %/s and
## shoots stars. Others run at the nearest foe within 6 tiles (and within 12 of the hero) and bite, else trail the hero.
## Familiars (fam) and permanent companions (perm) never expire.
class_name Allies
extends Node2D

var game: Node
var list: Array[Dictionary] = []


func add(dk: String, n: int, life: float, extra := {}) -> void:
	var p: Vector2 = game.player.position
	for k in n:
		var a := {"p": p + Vector2(randf() - 0.5, randf() - 0.5) * 60.0, "life": life, "cd": 0.0, "face": 0.0, "dk": dk, "kind": ""}
		a.merge(extra, true)
		list.append(a)


## Keep exactly n allies of a flag (perm / fam) around.
func keep(flag: String, dk: String, n: int) -> void:
	var have := list.filter(func(a): return a.get(flag, false))
	var p: Vector2 = game.player.position
	for k in range(have.size(), n):
		list.append({"p": p + Vector2(randf() - 0.5, randf() - 0.5) * 40.0, "life": INF, "cd": 0.0, "face": 0.0, "dk": dk, "kind": "", flag: true})
	if have.size() > n:
		# lambdas copy captured locals, so count down in a plain loop
		var rm := have.size() - n
		var out: Array[Dictionary] = []
		for a in list:
			if a.get(flag, false) and rm > 0:
				rm -= 1
				continue
			out.append(a)
		list = out



func drop_perm() -> void:
	list.assign(list.filter(func(a): return not a.get("perm", false)))


func clear() -> void:
	list.clear()


func step(dt: float) -> void:
	var p: Player = game.player
	var T := WorldMap.T
	var sm: float = 1.0 + game.cls.summ()
	var now := Time.get_ticks_msec()
	for k in list.size():
		var a := list[k]
		a["life"] -= dt
		a["cd"] -= dt
		if a.get("stk") is Strike:
			(a["stk"] as Strike).step(dt)
		if a["kind"] == "fairy":
			var ang := now / 600.0 + k * 3.1
			var tp := p.position + Vector2(cos(ang) * 28.0, -14.0 + sin(ang) * 14.0)
			a["p"] += (tp - a["p"]) * minf(1.0, dt * 6.0)
			if p.dead <= 0.0:
				p.hp = minf(p.pmax(), p.hp + p.pmax() * 0.025 * dt)
			if a["cd"] <= 0.0:
				for e in game.live_enemies():
					if e.position.distance_to(a["p"]) < 5.0 * T:
						a["cd"] = 0.9
						game.shots.shoot(a["p"], e, p.attack_power() * 0.6 * sm, "star", {"sp": 520.0})
						break
			continue
		if a["kind"] == "golem" and a["cd"] <= 0.0:
			var es: Array = game.live_enemies().filter(func(e): return e.position.distance_to(a["p"]) < 1.5 * T + e.r)
			if not es.is_empty():
				a["cd"] = 1.2
				_hit_pose(a, "slam", es[0].position)
				for e in es:
					e.hit(p.attack_power() * 1.2 * sm)
					e.stun = maxf(e.stun, 0.5)
				game.fx.ring(a["p"], 1.5 * T, Color("#c8a070"), 0.3)
				continue
		var tg: Enemy = null
		var td := 6.0 * T
		for e in game.live_enemies():
			var d: float = e.position.distance_to(a["p"])
			if d < td and e.position.distance_to(p.position) < 12.0 * T:
				td = d
				tg = e
		var tp: Vector2
		var sp := 150.0
		if tg:
			if td < tg.r + 14.0:
				if a["cd"] <= 0.0 and a["kind"] != "golem":
					a["cd"] = 0.85 if a.get("fam", false) else 0.7
					var mul := 0.35 if a.get("fam", false) else 0.55
					tg.hit(p.attack_power() * mul * sm)
					_hit_pose(a, "melee", tg.position)
				continue
			tp = tg.position
			sp = 170.0
		else:
			var ang := p.face + PI + (k - (list.size() - 1) / 2.0) * 0.6
			tp = p.position + Vector2.from_angle(ang) * 36.0
			if tp.distance_to(a["p"]) < 6.0:
				continue
		var dv: Vector2 = tp - a["p"]
		var d := dv.length()
		if d > 1.0:
			var stp := minf(sp * dt * (3.0 if d > 8.0 * T else 1.0), d)
			a["p"] += dv / d * stp
			a["face"] = dv.angle()
	list.assign(list.filter(func(a): return a["life"] > 0.0))
	queue_redraw()


func _hit_pose(a: Dictionary, st: String, at: Vector2) -> void:
	a["face"] = (at - (a["p"] as Vector2)).angle()
	var k := Strike.new()
	k.start(st, 0.6)
	k.el = Strike.W * k.sc * 0.5      # the bite is already landing: come in half-way through the wind-up
	a["stk"] = k


## What each summon looks like: [picture, height, colour]
const LOOK := {
	"gob": ["en/goblin", 34.0, Color(0.92, 1.08, 0.85)], "gobking": ["en/chief", 60.0, Color(1.1, 1.05, 0.8)],
	"merc": ["mate/war_1", 46.0, Color.WHITE], "wolf": ["en/wolf", 36.0, Color(1.05, 1.02, 0.95)],
	"shade": ["cls/shadow_2", 50.0, Color(0.62, 0.48, 0.95, 0.82)], "golem": ["en/golem", 62.0, Color(1.1, 1.0, 0.85)],
	"spirit": ["en/snowwolf", 38.0, Color(0.55, 1.25, 1.2, 0.85)], "fam": ["en/snowwolf", 38.0, Color(1.0, 0.72, 1.4, 0.88)],
	"fairy": ["en/wisp", 22.0, Color(1.5, 1.05, 1.35, 0.92)],
}
var _ids := 0


func _look(a: Dictionary) -> String:
	if a["kind"] == "fairy":
		return "fairy"
	var dk: String = a["dk"]
	if a["kind"] == "golem" and dk != "gobking":
		return "golem"
	if LOOK.has(dk):
		return dk
	return "fam" if a.get("fam", false) else "spirit"


func _draw() -> void:
	var st: Stage = game.stage
	var dt := get_process_delta_time()
	st.begin("allies")
	for a in list:
		if not a.has("id"):
			_ids += 1
			a["id"] = _ids
			a["mo"] = Motion.new()
		var k := _look(a)
		var lk: Array = LOOK[k]
		var p := st.put("allies", a["id"], lk[0])
		if p == null:
			continue
		var mo: Motion = a["mo"]
		var stk = a.get("stk")
		mo.step(a["p"], dt, -1.0 if cos(a["face"]) < 0.0 else 1.0, 150.0)
		p.pos = (a["p"] as Vector2) + Vector2(0, 10)
		p.size = float(lk[1]) / p.rig.h
		mo.apply(p, stk as Strike, a["face"])
		if k == "fairy":
			p.walk = 0.0
			p.lift.y -= 6.0 + sin(mo.t * 3.0) * 2.0
		elif k == "shade":
			p.walk = 0.0
			p.lift.y -= 3.0 + sin(mo.t * 2.4) * 1.5
		# summons with little time left fade away
		var al := clampf(float(a["life"]) / 0.8, 0.0, 1.0) if float(a["life"]) < 1e6 else 1.0
		p.tint = Color(lk[2], (lk[2] as Color).a * al)
		p.gone = (1.0 - al) * 0.8
		if k in ["spirit", "fam", "shade", "fairy"]:
			p.glow = Color(0.5, 1.0, 1.0, 0.9) if k == "spirit" else Color(0.85, 0.6, 1.0, 0.9)
		st.pose(p)
	st.end("allies")
