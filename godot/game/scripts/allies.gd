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
					a["face"] = (tg.position - a["p"]).angle()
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


func _draw() -> void:
	var now := Time.get_ticks_msec()
	for a in list:
		var at: Vector2 = a["p"] + Vector2(0, sin(now / 150.0 + a["p"].x) * 0.8)
		var f := -1.0 if cos(a["face"]) < 0.0 else 1.0
		if a["kind"] == "fairy":
			draw_circle(at, 5.0, Color("#ffe8f8"))
			draw_circle(at + Vector2(-5, -2), 3.0, Color(1, 1, 1, 0.5))
			draw_circle(at + Vector2(5, -2), 3.0, Color(1, 1, 1, 0.5))
			continue
		var dk: String = a["dk"]
		if a["kind"] == "golem" and dk != "gobking":
			_e(at, Vector2(0, 12), 12, 4, Color(0, 0, 0, 0.3), f)
			_e(at, Vector2(0, 0), 12, 13, Color("#8a7a60"), f)
			_e(at, Vector2(0, -12), 8, 7, Color("#a89070"), f)
			_e(at, Vector2(3, -13), 1.5, 1.5, Color("#ffd27a"), f)
			continue
		_e(at, Vector2(0, 9), 7, 2.5, Color(0, 0, 0, 0.3), f)
		match dk:
			"gob", "gobking":
				var s := 1.9 if dk == "gobking" else 1.0
				_e(at, Vector2(0, 2) * s, 5 * s, 6 * s, Color("#5a8a3a"), f)
				_e(at, Vector2(0, -6) * s, 5.5 * s, 5 * s, Color("#7aaa4a"), f)
				_e(at, Vector2(-2, -6) * s, 1 * s, 1.2 * s, Color("#ffff33"), f)
				_e(at, Vector2(2, -6) * s, 1 * s, 1.2 * s, Color("#ffff33"), f)
				if dk == "gobking":
					draw_colored_polygon(PackedVector2Array([at + Vector2(-5, -10) * s, at + Vector2(-5, -15) * s, at + Vector2(-2, -12) * s,
						at + Vector2(0, -16) * s, at + Vector2(2, -12) * s, at + Vector2(5, -15) * s, at + Vector2(5, -10) * s]), Color("#ffd23a"))
			"merc":
				_e(at, Vector2(0, 2), 5, 6, Color("#5a6a7a"), f)
				_e(at, Vector2(0, -6), 4.5, 4.5, Color("#f0c8a0"), f)
				_e(at, Vector2(0, -8.5), 5, 3, Color("#8a9aa8"), f)
				draw_line(at + Vector2(4.8 * f, -6), at + Vector2(4.8 * f, 6), Color("#c8ccd4"), 1.6)
			"wolf":
				_e(at, Vector2(-1, 1), 8, 4.5, Color("#8a8a92"), f)
				_e(at, Vector2(7, -3), 4, 3.5, Color("#9a9aa4"), f)
				_e(at, Vector2(8, -4), 0.8, 0.8, Color("#ffd23a"), f)
			"shade":
				var al := 0.6 + 0.2 * sin(now / 200.0)
				_e(at, Vector2.ZERO, 6, 9, Color(Color("#2a1a3a"), al), f)
				_e(at, Vector2(0, -9), 4.5, 4.5, Color(Color("#3a2a5a"), al), f)
				_e(at, Vector2(-1.6, -9), 1, 1, Color("#c8a0ff"), f)
				_e(at, Vector2(1.6, -9), 1, 1, Color("#c8a0ff"), f)
			_:
				# spirit wolf / familiar
				var c := Color("#c9a6ff") if a.get("fam", false) else Color("#7fe8e0")
				_e(at, Vector2(-1, 1), 8, 4.5, Color(c, 0.85), f)
				_e(at, Vector2(7, -3), 4, 3.5, Color(c, 0.95), f)
				_e(at, Vector2(8, -4), 0.8, 0.8, Color("#1a4a4a"), f)


func _e(at: Vector2, o: Vector2, rx: float, ry: float, c: Color, f: float) -> void:
	draw_set_transform(at + Vector2(o.x * f, o.y), 0.0, Vector2(rx, ry))
	draw_circle(Vector2.ZERO, 1.0, c)
	draw_set_transform(Vector2.ZERO)
