## NightLights — night darkness and the lights that cut it (art.js lighting), with Light2D:
## a CanvasModulate darkens the world (night 0.76, ramping in over the last 14 s of the day, eased like the web:
## k = 1 − e^(−dt·4), or 2.2 for big jumps) toward the web's night blue rgb(12,20,46); PointLight2D lights
## open it up again where the web cut holes: the campfire 5.6 tiles, the hero 3.2 (and every other player in a
## shared camp, art.js drawOthers lights them the same), campfires 4.2,
## torches 3.3, other solid buildings 1.25 (weak), all flickering (1 + sin(t/120)·0.04 + sin(t/73)·0.03), and
## warm on top like the web's additive glow. Dusk turns the world orange over the last 30 s of the day and dawn
## pink for the first 7 s (the web's soft-light tint). Fires and torches throw embers (CPUParticles2D). Past
## 0.4 darkness monsters' eyes glow red (orange for lords). This node draws unshaded, so eyes stay bright.
class_name NightLights
extends Node2D

const NIGHT := 0.76
const BLUE := Color(0.08, 0.16, 0.37)   # CanvasModulate at full dark, ≈ the web's overlay of rgb(12,20,46)
const WARM := Color(1.0, 0.59, 0.24)    # the web's warm glow rgb(255,150,60)

var game: Node
var dark := 0.0
var on := true                 # false: no darkness at all (tests can switch it off)
var _mod: CanvasModulate
var _tex: GradientTexture2D
var _dot: GradientTexture2D
var _core: PointLight2D
var _hero: PointLight2D
var _others: Array[PointLight2D] = []   # one per other player (multiplayer)
var others_lit_max := 0                # most other-player lights on at once (tests)
var _bl := {}                  # cell -> [PointLight2D, CPUParticles2D or null]
var _core_fx: CPUParticles2D


func _ready() -> void:
	material = CanvasItemMaterial.new()
	(material as CanvasItemMaterial).light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_mod = CanvasModulate.new()
	add_child(_mod)
	# the web's hole: full at the centre, 70 % at 55 %, nothing at the edge
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(0.55, Color(1, 1, 1, 0.7))
	_tex = GradientTexture2D.new()
	_tex.gradient = g
	_tex.fill = GradientTexture2D.FILL_RADIAL
	_tex.fill_from = Vector2(0.5, 0.5)
	_tex.fill_to = Vector2(1.0, 0.5)
	_tex.width = 256
	_tex.height = 256
	var g2 := Gradient.new()
	g2.set_color(0, Color(1, 1, 1, 1))
	g2.set_color(1, Color(1, 1, 1, 0))
	_dot = GradientTexture2D.new()
	_dot.gradient = g2
	_dot.fill = GradientTexture2D.FILL_RADIAL
	_dot.fill_from = Vector2(0.5, 0.5)
	_dot.fill_to = Vector2(1.0, 0.5)
	_dot.width = 16
	_dot.height = 16
	_core = _light()
	_hero = _light()
	_core_fx = _embers(1.6)


func _light() -> PointLight2D:
	var l := PointLight2D.new()
	l.texture = _tex
	l.blend_mode = Light2D.BLEND_MODE_ADD
	l.visible = false
	add_child(l)
	return l


## Embers rising off a fire: little warm dots that drift up and fade.
func _embers(size: float) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.texture = _dot
	p.amount = int(10 * size)
	p.lifetime = 1.1
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_SPHERE
	p.emission_sphere_radius = 5.0 * size
	p.direction = Vector2(0, -1)
	p.spread = 25.0
	p.gravity = Vector2(0, -22)
	p.initial_velocity_min = 14.0
	p.initial_velocity_max = 34.0 * size
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.55
	var ramp := Gradient.new()
	ramp.set_color(0, Color(1.0, 0.85, 0.45, 1.0))
	ramp.set_color(1, Color(1.0, 0.35, 0.1, 0.0))
	p.color_ramp = ramp
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	add_child(p)
	return p


func target() -> float:
	var d: RoundDirector = game.director
	if not on or game.tower.active() and d.phase != "night":
		return 0.0
	if d.phase == "night":
		return NIGHT
	if d.phase == "day":
		var s := d.day_len() - 14.0
		if d.t > s:
			return minf(NIGHT, (d.t - s) / 14.0 * NIGHT)
	return 0.0


func step(dt: float) -> void:
	var tg := target()
	var k := 1.0 - exp(-dt * (2.2 if absf(tg - dark) > 0.5 else 4.0))
	dark += (tg - dark) * k
	if absf(tg - dark) < 0.002:
		dark = tg
	var T := float(WorldMap.T)
	var now := Time.get_ticks_msec()
	var fl := 1.0 + sin(now / 120.0) * 0.04 + sin(now / 73.0) * 0.03
	# dusk and dawn tint (art.js: orange over the last 30 s of the day, pink for the first 7 s of a new one)
	var tint := Color.WHITE
	var d: RoundDirector = game.director
	if on and d.phase == "day" and not game.tower.active():
		var u := (d.t - (d.day_len() - 30.0)) / 30.0
		if u > 0.0:
			var ta := minf(1.0, u) * 0.32 * (1.0 - maxf(0.0, (u - 0.7) / 0.3) * 0.4)
			tint = Color.WHITE.lerp(Color(1.0, 0.72, 0.5), ta)
		elif d.t < 7.0 and d.day > 1:
			tint = Color.WHITE.lerp(Color(1.0, 0.82, 0.88), (1.0 - d.t / 7.0) * 0.3)
	var rg: Region = game.region
	# the region's day colour (rg.tint) is what a light brings back, not plain white
	var base: Color = tint * (rg.tint() if rg else Color.WHITE)
	var m := Color.WHITE.lerp(rg.night_col() if rg else BLUE, dark) * base
	_mod.color = Color(m, 1.0)
	_mod.visible = m != Color.WHITE
	var lit := dark > 0.01
	# a light's colour: what it takes to bring the darkened world back (s × (1 − modulate)), warmed up
	var hole := func(s: float, warm: float) -> Color:
		return Color((base.r - m.r) * s + WARM.r * warm * dark, (base.g - m.g) * s + WARM.g * warm * dark, (base.b - m.b) * s + WARM.b * warm * dark)
	_put(_core, lit, game.core.position, 5.6 * T * fl, hole.call(1.0, 0.34))
	var p: Player = game.player
	_put(_hero, lit and p.dead <= 0.0, p.position + Vector2(0, -6), 3.2 * T, hole.call(0.9, 0.12))
	# the other players carry the same light as our hero
	var spots: Array = game.net.other_spots() if game.net.active() else []
	while _others.size() < spots.size():
		_others.append(_light())
	for oi in _others.size():
		var on_k: bool = oi < spots.size() and lit and not spots[oi][1]
		_put(_others[oi], on_k, (spots[oi][0] as Vector2) + Vector2(0, -6) if oi < spots.size() else Vector2.ZERO, 3.2 * T, hole.call(0.9, 0.12))
	others_lit_max = maxi(others_lit_max, _others.filter(func(l): return l.visible).size())
	_core_fx.position = game.core.position + Vector2(0, -8)
	_core_fx.emitting = not game.tower.active()
	# building lights follow the build set
	var bs: Build = game.build
	for i in _bl.keys():
		if not bs.bld.has(i) or _bl[i][2] != bs.bld[i]["t"]:
			_bl[i][0].queue_free()
			if _bl[i][1]:
				_bl[i][1].queue_free()
			_bl.erase(i)
	for i in bs.bld:
		var t: String = bs.bld[i]["t"]
		var r := 0.0
		var s := 0.32
		var w := 0.0
		match t:
			"fire":
				r = 4.2 * fl
				s = 1.0
				w = 0.26
			"torch":
				r = 3.3 * fl
				s = 1.0
				w = 0.26
			_:
				if Build.DEF[t][2] and not Build.DEF[t][3]:
					r = 1.25
		if r <= 0.0:
			continue
		if not _bl.has(i):
			_bl[i] = [_light(), _embers(1.0 if t == "fire" else 0.5) if t == "fire" or t == "torch" or t == "healfire" else null, t]
			if _bl[i][1]:
				_bl[i][1].position = game.world.cell_center(i) + Vector2(0, -8 if t == "torch" else -2)
		_put(_bl[i][0], lit, game.world.cell_center(i), r * T, hole.call(s, w))
		if _bl[i][1]:
			_bl[i][1].emitting = not game.tower.active()
	queue_redraw()


func _put(l: PointLight2D, show: bool, at: Vector2, radius: float, col: Color) -> void:
	l.visible = show
	if not show:
		return
	l.position = at
	l.texture_scale = radius * 2.0 / 256.0
	l.color = col
	l.energy = 1.0


## art.js: past 0.4 darkness, two red dots for every monster (lords orange), blinking now and then.
func _draw() -> void:
	if dark <= 0.4:
		return
	var now := Time.get_ticks_msec()
	for e in game.live_enemies():
		if e.dig:
			continue
		var bl := 0.2 if sin(now / 300.0 + e.position.x) > 0.96 else 1.0
		var c := Color("#ffb03a") if e.fb != "" else Color("#ff3a2a")
		var fx: float = cos(e.face) * e.r * 0.35
		var ey: float = e.position.y - e.r * 0.35
		for s2 in [-1.0, 1.0]:
			var at := Vector2(e.position.x + fx + s2 * e.r * 0.22, ey)
			draw_circle(at, maxf(3.0, e.r * 0.2), Color(c, dark * 0.25 * bl))
			draw_circle(at, maxf(1.6, e.r * 0.09), Color(c, dark * 0.9 * bl))


## Lights on now (tests).
func count() -> int:
	var n := 0
	for c in get_children():
		if c is PointLight2D and c.visible:
			n += 1
	return n

