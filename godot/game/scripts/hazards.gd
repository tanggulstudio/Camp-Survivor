## Hazards — things monsters leave on the ground or warn about before they land (EnemyTraits):
##   pool   poison puddle (swamp toads): hurts the hero standing in it every 0.5 s, fades out
##   mark   a curse circle (elite "ranged curse") or a death blast (elite "explodes"): a warning ring that fills,
##          then hits the hero (and the campfire for a blast) inside it; a curse also chills (slows) the hero
##   cone   fire breath (volcano magma): a warning cone that fills, then burns the hero inside it
##   line   a charge's aim (canyon scorpions): only drawn, the scorpion does the hitting
## Drawn under the monsters. With "colour-blind shapes" on (Settings), warnings get a stripe pattern too.
class_name Hazards
extends Node2D

var game: Node
var list: Array = []     # {k, p, r, t, life, dmg, ...}


## With friends: the host sends every new one (Net.hazard) and they are drawn on the friends' screens for the
## same time; the host decides who is hit, friends included (their own game takes the damage and the chill).
func _add(h: Dictionary) -> void:
	list.append(h)
	if game and game.net.active():
		game.net.hazard(h)


func add_pool(at: Vector2, r: float, dps: float, life := 5.0) -> void:
	_add({"k": "pool", "p": at, "r": r, "t": 0.0, "life": life, "dmg": dps, "tick": 0.0, "ticks": {}})


func add_mark(at: Vector2, r: float, delay: float, dmg: float, kind: String) -> void:
	_add({"k": "mark", "p": at, "r": r, "t": 0.0, "life": delay, "dmg": dmg, "kind": kind})


func add_cone(at: Vector2, ang: float, reach: float, half: float, delay: float, dmg: float) -> void:
	_add({"k": "cone", "p": at, "a": ang, "r": reach, "half": half, "t": 0.0, "life": delay, "dmg": dmg})


func add_line(at: Vector2, to: Vector2, life: float) -> void:
	_add({"k": "line", "p": at, "to": to, "t": 0.0, "life": life})


## A friend's game: one the host sent ([k, x, y, r, life, a, half, to.x, to.y, kind]); drawn only.
func show_remote(a: Array) -> void:
	list.append({"k": str(a[0]), "p": Vector2(a[1], a[2]), "r": float(a[3]), "life": float(a[4]), "a": float(a[5]),
		"half": float(a[6]), "to": Vector2(a[7], a[8]), "kind": str(a[9]), "t": 0.0, "dmg": 0.0, "remote": true})


func clear() -> void:
	list.clear()
	queue_redraw()


func step(dt: float) -> void:
	if list.is_empty():
		return
	var keep := []
	for h in list:
		h["t"] += dt
		if h.get("remote", false):
			# a friend's copy: only the warning (the host does the hitting); a blast / breath still flashes
			if h["t"] >= h["life"]:
				if h["k"] == "mark":
					_land_fx(h)
				elif h["k"] == "cone":
					_cone_fx(h)
				continue
			keep.append(h)
			continue
		match h["k"]:
			"pool":
				var tk: Dictionary = h["ticks"]
				for p in game.net.heroes():
					var key: int = p.get_instance_id()
					tk[key] = float(tk.get(key, 0.0)) - dt
					if tk[key] <= 0.0 and p.dead <= 0.0 and p.position.distance_to(h["p"]) < h["r"]:
						tk[key] = 0.5
						p.hurt(h["dmg"] * 0.5)
			"mark":
				if h["t"] >= h["life"]:
					_land_mark(h)
					continue
			"cone":
				if h["t"] >= h["life"]:
					_land_cone(h)
					continue
		if h["t"] < h["life"]:
			keep.append(h)
	list = keep
	queue_redraw()


func _land_mark(h: Dictionary) -> void:
	var blast: bool = h["kind"] == "blast"
	for p in game.net.heroes():
		if p.dead <= 0.0 and p.position.distance_to(h["p"]) < h["r"]:
			p.hurt(h["dmg"])
			if not blast:
				chill(p, 1.5)
	if blast:
		var c: Campfire = game.core
		if c.position.distance_to(h["p"]) < h["r"] + WorldMap.T * 0.5:
			c.hurt(h["dmg"] * 0.5)
	_land_fx(h)


## Slows a hero; a friend's hero is slowed in their own game.
func chill(p: Player, secs: float) -> void:
	if p is GhostBody:
		game.net.send_chill((p as GhostBody).peer, secs)
	else:
		p.chill = maxf(p.chill, secs)


func _land_fx(h: Dictionary) -> void:
	if h["kind"] == "blast":
		game.fx.burst(h["p"], Color("#ffa047"), 18)
		game.fx.ring(h["p"], h["r"], Color("#ffb04a"), 0.35)
		game.sfx.play("explode", h["p"])
		game.shake(4)
	else:
		game.fx.burst(h["p"], Color("#b07aff"), 12)
		game.fx.ring(h["p"], h["r"], Color("#c9a6ff"), 0.3)


func _land_cone(h: Dictionary) -> void:
	for p in game.net.heroes():
		if p.dead <= 0.0:
			var dv: Vector2 = p.position - h["p"]
			if dv.length() < h["r"] and absf(angle_difference(h["a"], dv.angle())) < h["half"]:
				p.hurt(h["dmg"])
	_cone_fx(h)


func _cone_fx(h: Dictionary) -> void:
	for k in 6:
		var a: float = h["a"] + randf_range(-h["half"], h["half"])
		game.fx.burst(h["p"] + Vector2.from_angle(a) * h["r"] * randf_range(0.3, 0.9), Color("#ff7a2a"), 4)


func _draw() -> void:
	var cb: bool = game != null and game.get("cb_on") == true
	for h in list:
		var k: float = clampf(h["t"] / maxf(0.01, h["life"]), 0.0, 1.0)
		match h["k"]:
			"pool":
				var a := 0.45 * minf(1.0, (h["life"] - h["t"]) / 1.0)
				draw_circle(h["p"], h["r"], Color(0.35, 0.75, 0.25, a))
				draw_arc(h["p"], h["r"], 0.0, TAU, 28, Color(0.55, 0.95, 0.35, a + 0.2), 2.0)
				for i in 3:
					var bp: Vector2 = h["p"] + Vector2(sin(h["t"] * 2.0 + i * 2.1), cos(h["t"] * 1.7 + i)) * h["r"] * 0.5
					draw_circle(bp, 2.5, Color(0.7, 1.0, 0.5, a + 0.2))
			"mark":
				var col := Color("#ffa047") if h["kind"] == "blast" else Color("#b07aff")
				draw_circle(h["p"], h["r"], Color(col, 0.12))
				draw_circle(h["p"], h["r"] * k, Color(col, 0.28))
				draw_arc(h["p"], h["r"], 0.0, TAU, 32, Color(col, 0.9), 2.0)
				if cb:
					_stripes(h["p"], h["r"], col)
			"cone":
				var pts := PackedVector2Array([h["p"]])
				for i in 9:
					pts.append(h["p"] + Vector2.from_angle(h["a"] - h["half"] + h["half"] * 2.0 * i / 8.0) * h["r"])
				draw_colored_polygon(pts, Color(1.0, 0.4, 0.1, 0.12 + 0.25 * k))
				pts.append(h["p"])
				draw_polyline(pts, Color(1.0, 0.5, 0.15, 0.9), 2.0)
				if cb:
					_stripes(h["p"] + Vector2.from_angle(h["a"]) * h["r"] * 0.5, h["r"] * 0.4, Color("#ff7a2a"))
			"line":
				var c := Color(1.0, 0.35, 0.25, 0.35 + 0.5 * k)
				draw_line(h["p"], h["to"], c, 6.0)
				draw_circle(h["to"], 6.0, c)


## Diagonal stripes in a circle: the warning reads by its pattern, not only its colour.
func _stripes(at: Vector2, r: float, col: Color) -> void:
	var n := 5
	for i in range(-n, n + 1):
		var o := float(i) / n * r
		var hw := sqrt(maxf(0.0, r * r - o * o))
		var a := at + Vector2(o, 0).rotated(PI / 4.0) + Vector2(0, -hw).rotated(PI / 4.0)
		var b := at + Vector2(o, 0).rotated(PI / 4.0) + Vector2(0, hw).rotated(PI / 4.0)
		draw_line(a, b, Color(col, 0.55), 1.5)
