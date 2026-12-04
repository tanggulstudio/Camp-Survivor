## TitleBackdrop — the moving picture behind the title: a night clearing, a campfire burning in the middle,
## companions sitting in its light and monsters waiting at the edge of the dark (silhouettes of the game's own
## sprites, rim-lit by the fire), and embers drifting up. Everything is drawn in _draw; nothing here takes input.
## fire_at (0..1 of the screen) is set by TitleScreen so the fire stays clear of the logo and the buttons.
class_name TitleBackdrop
extends Control

const ALLIES := ["res://assets/cls/warrior_1.png", "res://assets/cls/archer_1.png", "res://assets/mate/heal_1.png",
	"res://assets/cls/frostmage_1.png", "res://assets/mate/war_1.png", "res://assets/cls/priest_1.png"]
const FOES := ["res://assets/en/goblin.png", "res://assets/en/wolf.png", "res://assets/en/golem.png",
	"res://assets/en/boar.png", "res://assets/en/imp.png", "res://assets/en/snowwolf.png", "res://assets/en/toad.png"]
const FIRE := "res://assets/b/core.png"

var fire_at := Vector2(0.5, 0.66)
var t := 0.0
var _ally: Array[Texture2D] = []
var _foe: Array[Texture2D] = []
var _fire_tex: Texture2D
var _embers: Array = []          # [pos, vel, life, max life, size]
var _stars: Array = []           # [pos (0..1), phase, size]
var _trees: PackedVector2Array   # treeline outline, 0..1 of the width / height
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rng.seed = 7
	for p in ALLIES:
		var tx := _tex(p)
		if tx:
			_ally.append(tx)
	for p in FOES:
		var tx := _tex(p)
		if tx:
			_foe.append(tx)
	_fire_tex = _tex(FIRE)
	for i in 90:
		_stars.append([Vector2(_rng.randf(), _rng.randf() * 0.5), _rng.randf() * TAU, _rng.randf_range(0.6, 1.8)])
	var pts := PackedVector2Array()
	var x := 0.0
	while x <= 1.02:
		pts.append(Vector2(x, 0.44 + _rng.randf_range(-0.05, 0.03)))
		x += _rng.randf_range(0.012, 0.03)
	_trees = pts


func _tex(p: String) -> Texture2D:
	return load(p) as Texture2D if ResourceLoader.exists(p) else null


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	t += dt
	var s := size
	var f := _fire()
	# a few new embers each second from the flames, drifting up and sideways in a soft wind
	var want := 34
	if _embers.size() < want and _rng.randf() < dt * 30.0:
		var life := _rng.randf_range(1.6, 3.4)
		_embers.append([f + Vector2(_rng.randf_range(-22, 22), _rng.randf_range(-30, -6)) * _k(),
			Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-70, -38)) * _k(), life, life, _rng.randf_range(1.2, 2.8)])
	for e in _embers:
		e[2] -= dt
		e[1].x += sin(t * 2.0 + e[0].y * 0.02) * 22.0 * dt + 6.0 * dt
		e[0] += e[1] * dt
	_embers = _embers.filter(func(e): return e[2] > 0.0 and e[0].y > -10.0 and e[0].x > -20.0 and e[0].x < s.x + 20.0)
	queue_redraw()


## How big everything is: 1 at 720 px tall.
func _k() -> float:
	return clampf(minf(size.y / 720.0, size.x / 1000.0), 0.45, 2.0)


func _fire() -> Vector2:
	return Vector2(size.x * fire_at.x, size.y * fire_at.y)


func _draw() -> void:
	var s := size
	var k := _k()
	var f := _fire()
	var flick := 0.88 + 0.08 * sin(t * 9.0) + 0.05 * sin(t * 23.0 + 1.3)
	# sky: deep blue-green at the top, warmer near the ground
	var top := Color(0.02, 0.03, 0.06)
	var mid := Color(0.05, 0.08, 0.09)
	var low := Color(0.09, 0.07, 0.05)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, s.y * 0.5), Vector2(0, s.y * 0.5)]),
		PackedColorArray([top, top, mid, mid]))
	draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.5), Vector2(s.x, s.y * 0.5), s, Vector2(0, s.y)]),
		PackedColorArray([mid, mid, low, low]))
	for st in _stars:
		var a: float = 0.35 + 0.35 * sin(t * 1.3 + st[1])
		draw_circle(Vector2(st[0].x * s.x, st[0].y * s.y), st[2] * k * 0.7, Color(0.9, 0.95, 1.0, a))
	# the moon
	var mp := Vector2(s.x * 0.84, s.y * 0.13)
	draw_circle(mp, 46.0 * k, Color(0.85, 0.9, 1.0, 0.05))
	draw_circle(mp, 22.0 * k, Color(0.92, 0.94, 0.86, 0.85))
	draw_circle(mp + Vector2(7, -4) * k, 19.0 * k, Color(top, 0.9))
	# treeline far away, then the ground
	var tl := PackedVector2Array()
	tl.append(Vector2(0, s.y))
	for p in _trees:
		var y := p.y * s.y + (f.y - s.y * 0.66) * 0.4
		tl.append(Vector2(p.x * s.x, y))
	tl.append(Vector2(s.x, s.y))
	draw_colored_polygon(tl, Color(0.025, 0.04, 0.035))
	var gy := f.y - 60.0 * k
	draw_rect(Rect2(0, gy, s.x, s.y - gy), Color(0.04, 0.05, 0.04))
	# the fire's light on the ground: soft rings
	for i in 9:
		var r := (70.0 + i * 52.0) * k * flick
		draw_set_transform(f + Vector2(0, 8 * k), 0.0, Vector2(1.0, 0.42))
		draw_circle(Vector2.ZERO, r, Color(1.0, 0.55, 0.2, 0.05))
		draw_set_transform(Vector2.ZERO)
	# who sits around the fire: companions on both sides, a little in front of the fire
	var spots := [Vector2(-170, 6), Vector2(150, 10), Vector2(-260, 30), Vector2(250, 34), Vector2(-90, 46), Vector2(95, 50)]
	var draw_list := []
	for i in mini(spots.size(), _ally.size()):
		draw_list.append([_ally[i], f + spots[i] * k, 92.0, false, i])
	# monsters at the edge of the light, bigger the closer they are, swaying and creeping a little
	var fspots := [Vector2(-460, -40), Vector2(430, -46), Vector2(-560, 4), Vector2(560, -2), Vector2(-370, -70), Vector2(340, -76), Vector2(0, -110)]
	for i in mini(fspots.size(), _foe.size()):
		var off := Vector2(sin(t * 0.5 + i) * 8.0, 0)
		draw_list.append([_foe[i], f + fspots[i] * k + off * k, 78.0 if i < 4 else 58.0, true, i])
	draw_list.sort_custom(func(a, b): return a[1].y < b[1].y)
	for d in draw_list:
		_silhouette(d[0], d[1], d[2] * k, d[3], d[4], f)
	# the campfire picture, then the flames over it
	if _fire_tex:
		var fs := _fire_tex.get_size() * (0.75 * k)
		draw_texture_rect(_fire_tex, Rect2(f - Vector2(fs.x / 2.0, fs.y * 0.62), fs), false, Color(0.75, 0.62, 0.55))
	_flames(f + Vector2(0, -10 * k), k, flick)
	# a warm glow around the flames
	for i in 6:
		draw_circle(f + Vector2(0, -30 * k), (30.0 + i * 26.0) * k * flick, Color(1.0, 0.6, 0.25, 0.045))
	for e in _embers:
		var a: float = clampf(e[2] / e[3], 0.0, 1.0)
		var c := Color(1.0, 0.55 + 0.35 * a, 0.2, a)
		draw_circle(e[0], e[4] * k, c)
		draw_circle(e[0], e[4] * k * 2.4, Color(1.0, 0.5, 0.15, a * 0.15))
	# darker corners
	var v := Color(0, 0, 0, 0.0)
	var vd := Color(0, 0, 0, 0.55)
	draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.7), Vector2(s.x, s.y * 0.7), s, Vector2(0, s.y)]), PackedColorArray([v, v, vd, vd]))


## A sprite as a dark shape with a warm rim on the side facing the fire; monsters get two glowing eyes.
func _silhouette(tx: Texture2D, feet: Vector2, h: float, foe: bool, i: int, f: Vector2) -> void:
	var sz := tx.get_size()
	var sc := h / sz.y
	var w := sz.x * sc
	var bob := sin(t * (1.6 if foe else 1.1) + i * 1.7) * (2.0 if foe else 1.2)
	var flip := feet.x > f.x     # face the fire
	var r := Rect2(feet + Vector2(-w / 2.0, -h + bob), Vector2(w, h))
	var near := clampf(1.0 - feet.distance_to(f) / (size.x * 0.5), 0.0, 1.0)
	# shadow on the ground
	draw_set_transform(feet, 0.0, Vector2(1.0, 0.3))
	draw_circle(Vector2.ZERO, w * 0.4, Color(0, 0, 0, 0.35))
	draw_set_transform(Vector2.ZERO)
	var side := -1.0 if flip else 1.0
	var rim := Color(1.0, 0.55, 0.2, 0.25 + 0.45 * near)
	var tr := Rect2(r.position + Vector2(side * 2.0, 0), r.size)
	if flip:
		tr = Rect2(tr.position + Vector2(tr.size.x, 0), Vector2(-tr.size.x, tr.size.y))
	draw_texture_rect(tx, tr, false, rim)
	var body := Color(0.04, 0.035, 0.03, 1.0) if foe else Color(0.07, 0.055, 0.045, 1.0)
	var br := r
	if flip:
		br = Rect2(r.position + Vector2(r.size.x, 0), Vector2(-r.size.x, r.size.y))
	draw_texture_rect(tx, br, false, body)
	if foe:
		var blink := fmod(t + i * 0.7, 4.5) < 0.12
		if not blink:
			var ey := r.position.y + h * 0.32
			var ex := feet.x + (w * 0.12 if not flip else -w * 0.12)
			for dx in [-w * 0.07, w * 0.07]:
				draw_circle(Vector2(ex + dx, ey), 2.2 * _k(), Color(1.0, 0.25, 0.15, 0.9))
				draw_circle(Vector2(ex + dx, ey), 5.0 * _k(), Color(1.0, 0.2, 0.1, 0.18))


## Three layers of flickering flame tongues.
func _flames(base: Vector2, k: float, flick: float) -> void:
	var layers := [[Color(0.95, 0.3, 0.08, 0.9), 1.0], [Color(1.0, 0.6, 0.15, 0.95), 0.72], [Color(1.0, 0.9, 0.55, 0.95), 0.42]]
	for L in layers:
		var c: Color = L[0]
		var sc: float = L[1]
		for j in 5:
			var ph := t * (6.0 + j) + j * 1.9
			var hgt := (70.0 + 22.0 * sin(ph) + 10.0 * sin(ph * 2.3)) * sc * k * flick
			var wid := (18.0 + 4.0 * sin(ph * 1.7)) * sc * k
			var x := (j - 2) * 11.0 * sc * k + sin(ph * 0.8) * 3.0 * k
			var p := base + Vector2(x, 0)
			var tip := p + Vector2(sin(ph * 1.3) * 9.0 * k, -hgt)
			draw_colored_polygon(PackedVector2Array([p + Vector2(-wid, 0), p + Vector2(-wid * 0.6, -hgt * 0.4), tip,
				p + Vector2(wid * 0.6, -hgt * 0.4), p + Vector2(wid, 0), p + Vector2(0, wid * 0.35)]), c)
