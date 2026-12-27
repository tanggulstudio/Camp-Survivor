## TitleBackdrop — the moving picture behind the title: a clearing at night with the campfire burning, heroes standing
## in its light and monsters coming out of the trees. The figures are the game's own puppets (puppet.gd): they breathe,
## their cloaks move, now and then one swings a weapon; the fire lights their edges and throws their shadows outward.
## fire_at (0..1 of the screen) is set by TitleScreen so the fire stays clear of the logo and the buttons.
class_name TitleBackdrop
extends Control

## [picture, x, y from the fire at 720 px height, body height, attack style]
const HEROES := [["cls/warrior_2", -168, 26, 142, "melee"], ["cls/archer_1", 172, 20, 136, "bow"], ["cls/frostmage_2", 268, 74, 142, "magic"],
	["cls/priest_1", -282, 72, 140, "magic"], ["cls/berserker_2", -112, 108, 150, "melee"], ["mate/heal_1", 118, 112, 118, ""]]
const FOES := [["en/golem", -470, -44, 200, "slam"], ["en/goblin", -385, 0, 100, "melee"], ["en/wolf", 372, -14, 104, "melee"], ["en/chief", 462, -58, 178, "melee"],
	["en/goblin", 520, 34, 104, "melee"], ["en/imp", 604, 74, 112, "magic"], ["en/bat", 372, -128, 76, ""], ["en/bat", -352, -150, 66, ""], ["en/lord_wolf", 690, -30, 190, "melee"]]

var fire_at := Vector2(0.5, 0.66)
var t := 0.0
var _embers: Array = []          # [pos, vel, life, max life, size]
var _stars: Array = []           # [pos (0..1), phase, size]
var _figs: Array = []            # [puppet, row, foe, strike, next swing]
var _gnd: ColorRect
var _gmat: ShaderMaterial
var _back: Node2D                # sky, moon, far trees
var _shade: Node2D               # cast shadows
var _cast: Node2D                # the figures, sorted
var _front: Node2D               # fire, glow, embers, near leaves
var _tree: Texture2D
var _fire_tex: Texture2D
var _woods: Array = []           # far trees: [x 0..1, layer, size, flip]
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true
	_rng.seed = 7
	_tree = load("res://assets/region/forest/tree.png")
	_fire_tex = load("res://assets/core/3.png")
	for i in 110:
		_stars.append([Vector2(_rng.randf(), _rng.randf() * 0.55), _rng.randf() * TAU, _rng.randf_range(0.6, 1.8)])
	for l in 3:
		var n: int = [16, 13, 11][l]
		for i in n:
			_woods.append([(i + _rng.randf_range(-0.35, 0.35)) / (n - 1.0), l, _rng.randf_range(0.8, 1.25), _rng.randf() < 0.5])
	_back = _node(_draw_back)
	_gnd = ColorRect.new()
	_gnd.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gmat = ShaderMaterial.new()
	_gmat.shader = load("res://shaders/title_ground.gdshader")
	_gmat.set_shader_parameter("grass", load("res://assets/ground/forest.png"))
	_gmat.set_shader_parameter("dirt", load("res://assets/ground/dirt.png"))
	_gmat.set_shader_parameter("noise", load("res://assets/ground/noise.png"))
	_gnd.material = _gmat
	add_child(_gnd)
	_shade = _node(Callable())
	_cast = _node(Callable())
	_cast.y_sort_enabled = true
	_front = _node(_draw_front)
	for L in [HEROES, FOES]:
		for r in L:
			var rg := Puppet.rig_of(r[0])
			if rg == null:
				continue
			var p := Puppet.new(rg, _cast.get_canvas_item(), _shade.get_canvas_item())
			p.seed = _rng.randf()
			_figs.append([p, r, L == FOES, Strike.new(), _rng.randf_range(1.5, 9.0)])


func _node(f: Callable) -> Node2D:
	var n := Node2D.new()
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if f.is_valid():
		n.draw.connect(f)
	add_child(n)
	return n


func _exit_tree() -> void:
	for g in _figs:
		(g[0] as Puppet).free_items()
	_figs.clear()


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	t += dt
	var s := size
	var f := _fire()
	var k := _k()
	# a few new embers each second from the flames, drifting up and sideways in a soft wind
	if _embers.size() < 46 and _rng.randf() < dt * 34.0:
		var life := _rng.randf_range(1.6, 3.8)
		_embers.append([f + Vector2(_rng.randf_range(-26, 26), _rng.randf_range(-60, -30)) * k,
			Vector2(_rng.randf_range(-14, 14), _rng.randf_range(-78, -40)) * k, life, life, _rng.randf_range(1.0, 2.6)])
	for e in _embers:
		e[2] -= dt
		e[1].x += sin(t * 2.0 + e[0].y * 0.02) * 22.0 * dt + 6.0 * dt
		e[0] += e[1] * dt
	_embers = _embers.filter(func(e): return e[2] > 0.0 and e[0].y > -10.0 and e[0].x > -20.0 and e[0].x < s.x + 20.0)
	var flick := _flick()
	var gy := f.y - 128.0 * k
	_gnd.position = Vector2(0, gy)
	_gnd.size = Vector2(s.x, s.y - gy)
	_gmat.set_shader_parameter("px", _gnd.size)
	_gmat.set_shader_parameter("fire", f - Vector2(0, gy))
	_gmat.set_shader_parameter("k", k)
	_gmat.set_shader_parameter("flick", flick)
	var narrow := s.x < s.y
	for g in _figs:
		var p: Puppet = g[0]
		var r: Array = g[1]
		var foe: bool = g[2]
		var st: Strike = g[3]
		var at := Vector2(r[1], r[2])
		if narrow:
			at.x *= 0.62
		p.pos = f + at * k
		p.size = float(r[3]) * k / p.rig.body
		var side := -1.0 if at.x > 0.0 else 1.0        # everyone looks at the fire
		p.face = side
		var fly: bool = p.rig.kind == 1
		st.step(dt)
		g[4] -= dt
		if g[4] <= 0.0 and r[4] != "":
			g[4] = _rng.randf_range(4.0, 11.0)
			st.start(r[4], 2.0)
			st.sc = 1.5
		var pz := st.pose()
		var l := st.limbs(p.rig, 0.1)
		var tt := t + p.seed * 9.0
		p.lift = Vector2(float(pz["f"]) * 2.0 * k * side, 0)
		p.arm = float(l[0]) + sin(tt * 1.6) * 0.03
		p.off = float(l[1]) - sin(tt * 1.6 + 0.8) * 0.03
		p.head = float(l[2])
		p.twist = float(l[3]) + sin(tt * 0.7) * 0.08
		p.lean = float(pz["rot"]) * 0.8 + (0.06 + 0.03 * sin(tt * 0.9) if foe else 0.0)
		p.wind = -0.25 + 0.2 * sin(tt * 0.8)
		if fly:
			p.arm = sin(tt * 11.0) * 0.9 - 0.1
			p.lift = Vector2(sin(tt * 0.9) * 20.0, sin(tt * 2.1) * 8.0) * k
		var v := p.pos - f
		var dist := v.length() / k
		var lit := clampf(1.25 - dist / 460.0, 0.0, 1.0) * flick
		var night := Color(0.20, 0.25, 0.42)
		p.tint = night.lerp(Color(1.12, 0.92, 0.74), lit)
		p.tint.a = 1.0
		var dir := (f + Vector2(0, -50) * k - p.pos + Vector2(0, float(r[3]) * 0.5 * k)).normalized()
		p.rim_dir = Vector2(dir.x, dir.y * 0.5 - 0.1).normalized()
		p.rim = Color(1.0, 0.56, 0.22, 0.5 + 1.5 * lit) if not foe else Color(1.0, 0.42, 0.16, 0.9 + lit)
		var u := v / maxf(1.0, v.length())
		p.shade_v = Vector2(u.x * 1.5, 0.25 + absf(u.y) * 0.5)
		p.shade = 0.0 if fly else 0.55 * clampf(1.3 - dist / 700.0, 0.0, 1.0)
		p.push()
	_back.queue_redraw()
	_front.queue_redraw()


## How big everything is: 1 at 720 px tall.
func _k() -> float:
	return clampf(minf(size.y / 720.0, size.x / 900.0), 0.45, 2.4)


func _fire() -> Vector2:
	return Vector2(size.x * fire_at.x, size.y * fire_at.y)


func _flick() -> float:
	return 0.93 + 0.06 * sin(t * 9.0) + 0.04 * sin(t * 23.0 + 1.3)


## A soft round light.
func _glow(n: Node2D, at: Vector2, r: float, col: Color) -> void:
	if _soft == null:
		_soft = Stage._soft(128, 0.0, 1.0)
	n.draw_texture_rect(_soft, Rect2(at - Vector2(r, r), Vector2(r, r) * 2.0), false, col)


var _soft: Texture2D


func _draw_back() -> void:
	var s := size
	var k := _k()
	var f := _fire()
	var gy := f.y - 128.0 * k
	var top := Color(0.020, 0.035, 0.085)
	var mid := Color(0.070, 0.120, 0.200)
	_back.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, gy + 4.0), Vector2(0, gy + 4.0)]), PackedColorArray([top, top, mid, mid]))
	for st in _stars:
		var a: float = 0.35 + 0.35 * sin(t * 1.3 + st[1])
		_back.draw_circle(Vector2(st[0].x * s.x, st[0].y * s.y), st[2] * k * 0.7, Color(0.9, 0.95, 1.0, a))
	var mp := Vector2(s.x * 0.86, s.y * 0.17)
	_glow(_back, mp, 190.0 * k, Color(0.55, 0.70, 1.0, 0.30))
	_back.draw_circle(mp, 30.0 * k, Color(0.95, 0.96, 0.88))
	for c in [[-9, -6, 6], [8, 5, 8], [2, -14, 4], [-6, 12, 4]]:
		_back.draw_circle(mp + Vector2(c[0], c[1]) * k, c[2] * k, Color(0.84, 0.86, 0.80))
	# three rows of the forest, darker and bigger toward us, swaying a little
	if _tree:
		var cols := [Color(0.20, 0.34, 0.50), Color(0.13, 0.23, 0.36), Color(0.075, 0.14, 0.22)]
		for w in _woods:
			var l: int = w[1]
			var h: float = [150.0, 210.0, 300.0][l] * float(w[2]) * k
			var wd := h * _tree.get_width() / _tree.get_height()
			var x: float = w[0] * s.x
			# leave the middle open so the fire stands against the sky
			var near: float = absf(x - f.x) / (s.x * 0.5)
			h *= 0.72 + 0.4 * near
			var y: float = gy + [10.0, 22.0, 40.0][l] * k
			var sway := sin(t * 0.8 + x * 0.01 + l) * 0.012
			_back.draw_set_transform(Vector2(x, y), sway, Vector2(-1.0 if w[3] else 1.0, 1.0))
			_back.draw_texture_rect(_tree, Rect2(-wd / 2.0, -h, wd, h), false, cols[l])
		_back.draw_set_transform(Vector2.ZERO)


func _draw_front() -> void:
	var s := size
	var k := _k()
	var f := _fire()
	var flick := _flick()
	if _fire_tex:
		var w := 196.0 * k
		var h := w * _fire_tex.get_height() / _fire_tex.get_width()
		_front.draw_texture_rect(_fire_tex, Rect2(f + Vector2(-w / 2.0, -h * 0.80), Vector2(w, h)), false, Color(1.08, 1.0, 0.95))
	_glow(_front, f + Vector2(0, -52 * k), 330.0 * k * flick, Color(1.0, 0.55, 0.20, 0.34))
	_glow(_front, f + Vector2(0, -60 * k), 110.0 * k * flick, Color(1.0, 0.80, 0.42, 0.40))
	# mist lies along the edge of the trees
	for i in 5:
		var mx := fposmod(s.x * (i * 0.23) + t * (9.0 + i * 3.0) * k, s.x + 700.0 * k) - 350.0 * k
		_front.draw_set_transform(Vector2(mx, f.y - 118.0 * k), 0.0, Vector2(1.0, 0.20))
		_glow(_front, Vector2.ZERO, 330.0 * k, Color(0.45, 0.58, 0.78, 0.20))
	_front.draw_set_transform(Vector2.ZERO)
	for e in _embers:
		var a: float = clampf(e[2] / e[3], 0.0, 1.0)
		var c := Color(1.0, 0.55 + 0.35 * a, 0.2, a)
		_front.draw_circle(e[0], e[4] * k * 2.6, Color(1.0, 0.5, 0.15, a * 0.16))
		_front.draw_circle(e[0], e[4] * k, c)
	# darker edges
	var v := Color(0, 0, 0, 0.0)
	var vd := Color(0.0, 0.0, 0.02, 0.62)
	_front.draw_polygon(PackedVector2Array([Vector2(0, s.y * 0.74), Vector2(s.x, s.y * 0.74), s, Vector2(0, s.y)]), PackedColorArray([v, v, vd, vd]))
	_front.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x, 0), Vector2(s.x, s.y * 0.3), Vector2(0, s.y * 0.3)]), PackedColorArray([Color(0, 0, 0.02, 0.45), Color(0, 0, 0.02, 0.45), v, v]))
	_front.draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(s.x * 0.36, 0), Vector2(s.x * 0.36, s.y), Vector2(0, s.y)]), PackedColorArray([Color(0, 0, 0.02, 0.55), v, v, Color(0, 0, 0.02, 0.55)]))
