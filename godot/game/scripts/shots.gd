## Shots — projectiles drawn in one node (update.js arrows / earrows).
## Enemy arrows fly at a point (300 px/s) and hurt the hero only if they are still within 18 px of it.
## Campfire bolts home in on a monster (430 px/s), hit it and set it burning for 3 s (net.js arrowHit 'pfire').
## Hero, ally and turret projectiles home in too (430 px/s unless they carry their own speed) and land as in
## net.js arrowHit: parrow / arrow hit one foe, pbolt bursts 1.3 tiles, star bleeds, boom bounces,
## blast explodes 1.7 tiles. Thrown fire bombs (fireball) arc to a point and burst 1.8 tiles (combat.js fireBlast).
class_name Shots
extends Node2D

var game: Node
var _earrows: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _pa: Array[Dictionary] = []        # hero / ally / turret projectiles
var _bombs: Array[Dictionary] = []


func enemy_arrow(from: Vector2, to: Vector2, kind: String, dmg: float) -> void:
	_earrows.append({"p": from, "to": to, "k": kind, "dmg": dmg})


func fire_bolt(from: Vector2, e: Enemy, dmg: float) -> void:
	_bolts.append({"p": from, "e": e, "dmg": dmg, "src": "fire"})


## kind: parrow · arrow · pbolt · star · boom · blast. extra: {sp, left} for star / boom.
func shoot(from: Vector2, e: Enemy, dmg: float, kind: String, extra := {}) -> void:
	if e == null:
		return
	var a := {"p": from, "e": e, "dmg": dmg, "kind": kind, "hit": [], "src": game.dmg_src}
	a.merge(extra)
	_pa.append(a)


## Hand-thrown bomb (combat.js throwBomb / bombBlast): lands in 0.55 s, 1.9 tiles, ATK × 2.5 + 25.
func throw_bomb(from: Vector2, to: Vector2) -> void:
	_bombs.append({"s": from, "to": to, "t": 0.0, "dur": 0.55, "bomb": true, "src": "bomb"})


func fire_bomb(from: Vector2, to: Vector2) -> void:
	_bombs.append({"s": from, "to": to, "t": 0.0, "dur": maxf(0.18, from.distance_to(to) / 620.0), "src": game.dmg_src})


func clear() -> void:
	_earrows.clear()
	_bolts.clear()
	_pa.clear()
	_bombs.clear()


func step(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for a in _bolts:
		var e = a["e"]
		if not is_instance_valid(e) or e.dead:
			continue
		var dv: Vector2 = e.position - a["p"]
		var d := dv.length()
		if d < 10.0:
			game.dmg_src = a["src"]
			e.hit(a["dmg"])
			if not e.dead:
				e.poison = 3.0
			continue
		a["p"] += dv / d * 430.0 * dt
		keep.append(a)
	_bolts = keep
	var keep2: Array[Dictionary] = []
	for a in _earrows:
		var dv: Vector2 = a["to"] - a["p"]
		var d := dv.length()
		if d < 8.0:
			if a["k"] == "p":
				var p: Player = game.player
				if p.dead <= 0.0 and p.position.distance_to(a["to"]) < 18.0:
					p.hurt(a["dmg"])
				game.net.arrow_at(a["to"], a["dmg"])
			elif String(a["k"]).begins_with("b"):
				game.build.damage(int(String(a["k"]).substr(1)), a["dmg"])
			else:
				game.core.hurt(a["dmg"])
			continue
		a["p"] += dv / d * 300.0 * dt
		keep2.append(a)
	_earrows = keep2
	var keep3: Array[Dictionary] = []
	for a in _pa:
		var e = a["e"]
		if not is_instance_valid(e) or e.dead:
			continue
		var dv: Vector2 = e.position - a["p"]
		var d := dv.length()
		if d < 10.0:
			game.dmg_src = a.get("src", "")
			if _land(a):
				keep3.append(a)
			continue
		a["p"] += dv / d * float(a.get("sp", 430.0)) * dt
		keep3.append(a)
	_pa = keep3
	var keep4: Array[Dictionary] = []
	for b in _bombs:
		b["t"] += dt
		if b["t"] >= b["dur"]:
			game.dmg_src = b.get("src", "")
			if b.get("bomb", false):
				_bomb_blast(b["to"])
			else:
				_fire_blast(b["to"])
		else:
			keep4.append(b)
	_bombs = keep4
	queue_redraw()


## net.js arrowHit. Returns true when a boomerang flies on to its next target.
func _land(a: Dictionary) -> bool:
	# nights.js: the hero's own arrows, bolts, stars and boomerangs count as the hero's hits
	game.phit = a["kind"] in ["parrow", "pbolt", "star", "boom"]
	var r := _land2(a)
	game.phit = false
	return r


func _land2(a: Dictionary) -> bool:
	var e: Enemy = a["e"]
	var dm: float = a["dmg"]
	var T := WorldMap.T
	match a["kind"]:
		"blast":
			var at := e.position
			for o in game.live_enemies():
				if o.position.distance_to(at) < 1.7 * T:
					o.hit(dm)
			game.fx.ring(at, 1.7 * T, Color("#9fe8ff"), 0.35)
		"pbolt":
			var at := e.position
			var R := 1.3 * T
			for o in game.live_enemies():
				if o.position.distance_to(at) < R + o.r:
					o.hit(dm)
					game.player_hit(o, dm)
			game.fx.ring(at, R, Color("#c9a6ff"), 0.3)
		"star":
			var lk: String = a.get("look", "")
			if lk != "":
				# a thrown blade sticks in, a coin bounces off and drops
				game.fx.after_throw(e.position + Vector2(0, -8), (e.position - a["p"]).angle() if e.position != a["p"] else 0.0, lk)
			e.hit(dm)
			game.player_hit(e, dm)
			if not e.dead:
				e.bleed_t = 4.0
				e.bleed_d = minf(e.bleed_d + dm * 0.25, dm * 0.9)
		"boom":
			e.hit(dm)
			game.player_hit(e, dm)
			a["hit"].append(e)
			a["left"] -= 1
			if a["left"] > 0:
				var nx: Enemy = null
				var nd := 3.4 * T
				for o in game.live_enemies():
					if a["hit"].has(o):
						continue
					var d: float = o.position.distance_to(e.position)
					if d < nd:
						nd = d
						nx = o
				if nx:
					a["e"] = nx
					a["dmg"] *= 0.85
					return true
		_:
			e.hit(dm)
			if a["kind"] == "parrow":
				game.player_hit(e, dm)
	return false


func _bomb_blast(at: Vector2) -> void:
	var R := 1.9 * WorldMap.T
	var dm: float = game.player.attack_power() * 2.5 + 25.0
	game.sfx.play("explode", at)
	game.shake(7)
	game.fx.burst(at, Color("#ffa047"), 22)
	game.fx.smoke(at, 6)
	for e in game.live_enemies():
		if e.position.distance_to(at) < R + e.r:
			e.hit(dm)
	game.fx.ring(at, R, Color("#ffb04a"), 0.45)


func _fire_blast(at: Vector2) -> void:
	var R := 1.8 * WorldMap.T
	var dm: float = game.player.attack_power() * 3.0
	game.sfx.play("explode", at)
	game.shake(5)
	game.fx.burst(at, Color("#ff8a3a"), 16)
	for e in game.live_enemies():
		if e.position.distance_to(at) < R + e.r:
			e.hit(dm)
			e.poison = maxf(e.poison, 4.0)
	game.fx.ring(at, R, Color("#ff8a3a"), 0.4)


var _glow: Node2D


func _enter_tree() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if _glow == null:
		_glow = Node2D.new()
		var m := CanvasItemMaterial.new()
		m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
		m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_glow.material = m
		_glow.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		_glow.show_behind_parent = true
		_glow.draw.connect(_draw_glow)
		add_child(_glow)


func _dir(a: Dictionary) -> Vector2:
	var e = a["e"]
	return (e.position - a["p"]).normalized() if is_instance_valid(e) else Vector2.RIGHT


## Tails and halos behind everything that flies.
func _draw_glow() -> void:
	for a in _bolts:
		Fx.streak(_glow, a["p"], _dir(a).angle(), 40.0, 15.0, Color(1.0, 0.55, 0.18))
		Fx.lit(_glow, "soft", a["p"], 17.0, Color(1.0, 0.62, 0.25, 0.9))
	for a in _earrows:
		Fx.streak(_glow, a["p"], ((a["to"] - a["p"]) as Vector2).angle(), 24.0, 5.0, Color(1.0, 0.75, 0.5, 0.5))
	for a in _pa:
		var c := Strike.col_of(game.cls.cls)
		var k: String = a["kind"]
		var soft := k == "parrow"
		Fx.streak(_glow, a["p"], _dir(a).angle(), 40.0 if soft else 34.0, 7.0 if soft else 13.0, Color(c, 0.75))
		if not soft:
			Fx.lit(_glow, "soft", a["p"], 17.0, Color(c, 0.65))
	for b in _bombs:
		var k: float = b["t"] / b["dur"]
		Fx.lit(_glow, "soft", (b["s"] as Vector2).lerp(b["to"], k) + Vector2(0, -sin(k * PI) * 40.0), 15.0, Color(1.0, 0.6, 0.25, 0.8))


func _draw() -> void:
	var now := Time.get_ticks_msec()
	_glow.queue_redraw()
	for a in _bolts:
		var e = a["e"]
		var dir: Vector2 = (e.position - a["p"]).normalized() if is_instance_valid(e) else Vector2.RIGHT
		var ft := Fx.atk_tex("fireball")
		draw_set_transform(a["p"], dir.angle() - float(Fx.ATK_DIR["fireball"]), Vector2.ONE)
		draw_texture_rect(ft, Rect2(-10, -9.4, 20, 18.8), false)
		draw_set_transform(Vector2.ZERO)
	for a in _earrows:
		var dir: Vector2 = (a["to"] - a["p"]).normalized()
		var at := Fx.atk_tex("arrow")
		draw_set_transform(a["p"], dir.angle() - float(Fx.ATK_DIR["arrow"]), Vector2.ONE)
		draw_texture_rect(at, Rect2(-11, -8.6, 22, 17.2), false, Color(1.0, 0.82, 0.66))
		draw_set_transform(Vector2.ZERO)
	for a in _pa:
		var e = a["e"]
		var dir: Vector2 = (e.position - a["p"]).normalized() if is_instance_valid(e) else Vector2.RIGHT
		var p: Vector2 = a["p"]
		var lk: String = a.get("look", "")
		# a picture from assets/fx/attack: thrown things spin, bolts and arrows point where they fly
		if a["kind"] == "parrow" or lk != "":
			var nm := "arrow" if a["kind"] == "parrow" else lk
			var t := Fx.atk_tex(nm)
			if t != null:
				var spin := nm in ["dagger", "shadow_dagger", "coin", "axe"]
				var ang := now / 1000.0 * 22.0 if spin else dir.angle() - float(Fx.ATK_DIR.get(nm, 0.0))
				var sz := 30.0 if nm in ["fireball", "holy_orb", "notes", "arrow"] else 22.0
				var h := sz * t.get_height() / t.get_width()
				draw_set_transform(p, ang, Vector2.ONE)
				draw_texture_rect(t, Rect2(-sz / 2.0, -h / 2.0, sz, h), false)
				draw_set_transform(Vector2.ZERO)
				continue
		match a["kind"]:
			"pbolt":
				draw_circle(p, 5.0, Color("#c9a6ff"))
				draw_circle(p, 2.5, Color.WHITE)
			"star":
				for k in 4:
					draw_line(p, p + Vector2.from_angle(now / 60.0 + k * PI / 2.0) * 5.0, Color("#d8dce8"), 2.0)
			"boom":
				draw_arc(p, 6.0, now / 50.0, now / 50.0 + 2.4, 8, Color("#c89a5a"), 3.0)
			"blast":
				draw_circle(p, 5.0, Color("#3a3a44"))
				draw_circle(p, 2.0, Color("#ffb04a"))
			_:
				draw_line(p - dir * 20.0, p - dir * 6.0, Color(1.0, 0.95, 0.8, 0.25), 4.0)
				draw_line(p - dir * 11.0, p, Color("#f0e6c8"), 2.0)
				draw_line(p - dir * 11.0, p - dir * 8.0, Color("#c8f0a0"), 3.0)
	for b in _bombs:
		var k: float = b["t"] / b["dur"]
		var p: Vector2 = (b["s"] as Vector2).lerp(b["to"], k) + Vector2(0, -sin(k * PI) * 40.0)
		draw_circle(p, 6.5, Color("#1c1a22"))
		draw_circle(p + Vector2(-2, -2), 2.2, Color("#6a6a7a"))
		draw_circle(p + Vector2(3, -6), 2.4, Color("#ffd27a"))
