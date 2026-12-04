## Fx — floating numbers and words over the world (engine.js float: rises 24 px/s),
## plus the web's short-lived shapes (fx.js): rings, lightning lines, thrusts and slashes, and its particles:
## burst (engine.js: sparks flying out at 30–120 px/s, 0.4–0.8 s, slowing ×0.9 a frame) and smoke
## (combat.js: soft puffs drifting up, 0.5–0.9 s). Drawn unshaded, so they glow through the night.
class_name Fx
extends Node2D

const LIFE := 0.9
var _items: Array[Dictionary] = []
var _shapes: Array[Dictionary] = []
var _parts: Array[Dictionary] = []


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m


## Phones keep fewer particles (220 instead of 400); off-screen ones are not drawn.
var cap := 220 if Controls.is_mobile() else 400


func burst(at: Vector2, col: Color, n: int) -> void:
	for k in n:
		if _parts.size() > cap:
			_parts.pop_front()
		var a := randf() * TAU
		var v := 30.0 + randf() * 90.0
		_parts.append({"k": "p", "p": at, "v": Vector2.from_angle(a) * v, "c": col, "t": 0.0, "life": 0.4 + randf() * 0.4})


func smoke(at: Vector2, n: int, col := Color(0.78, 0.75, 0.67)) -> void:
	for k in n:
		if _parts.size() > 400:
			_parts.pop_front()
		var a := randf() * TAU
		if _parts.size() > cap:
			_parts.pop_front()
		var v := 10.0 + randf() * 30.0
		_parts.append({"k": "s", "p": at + Vector2.from_angle(a) * 6.0, "v": Vector2.from_angle(a) * v + Vector2(0, -12),
			"c": col, "t": 0.0, "life": 0.5 + randf() * 0.4, "r": 5.0 + randf() * 5.0})


func float_text(pos: Vector2, text: String, col: Color) -> void:
	if _items.size() > 120:
		_items.pop_front()
	_items.append({"p": pos, "s": text, "c": col, "t": 0.0})


## warn rings stay as a filled circle for their whole life (skill areas), others pop outward and fade.
func ring(at: Vector2, r: float, col: Color, life: float, warn := false) -> void:
	_add({"k": "ring", "p": at, "r": r, "c": col, "life": life, "warn": warn})


func line(pts: PackedVector2Array, life: float, big := false) -> void:
	_add({"k": "l", "pts": pts, "life": life, "big": big})


func thrust(at: Vector2, a: float, len: float, life: float) -> void:
	_add({"k": "thrust", "p": at, "a": a, "len": len, "life": life})


func slash(at: Vector2, a: float, r: float, life: float) -> void:
	_add({"k": "slash", "p": at, "a": a, "r": r, "life": life})


## sprites.js SKILL_FX: a skill's element picture (assets/fx) pops over the drawn effect: it grows quickly and
## fades (≈0.5 s). The pictures are flat ground discs, so they never rotate. At most 24 at once.
func spr(at: Vector2, name: String, big: bool) -> void:
	var n := 0
	for f in _shapes:
		if f["k"] == "spr":
			n += 1
	if n >= 24:
		return
	var t := SpriteArt.tex("fx/" + name)
	if t == null:
		return
	_add({"k": "spr", "p": at, "tex": t, "sz": 140.0 if big else 84.0, "life": 0.6 if big else 0.45})


# ---------- attack effects (strike.gd): pictures from assets/fx/attack, shapes when one is missing ----------

## The way each picture points (radians, 0 = right), so it can be turned to face where it flies.
const ATK_DIR := {"arrow": -0.68, "dagger": 0.62, "shadow_dagger": 0.72, "ice_shard": 0.6, "fireball": 0.75}


static func atk_tex(name: String) -> Texture2D:
	return SpriteArt.tex("fx/attack/" + name)


func _count(k: String) -> int:
	var n := 0
	for f in _shapes:
		if f["k"] == k:
			n += 1
	return n


## A sweeping slash in front of the attacker: a bright half-moon that opens and fades (look: slash_white /
## slash_red / slash_blue). big: the berserker's, larger.
func arc(at: Vector2, a: float, r: float, look: String, life := 0.18) -> void:
	if _count("arc") > 24:
		return
	_add({"k": "arc", "p": at, "a": a, "r": r, "look": look, "life": life})


## A sword wave: the slash picture flies forward len px along a, big (sz = width), fading at the end.
func wave(at: Vector2, a: float, len: float, look: String, sz: float, life := 0.45) -> void:
	_add({"k": "wave", "p": at, "a": a, "len": len, "look": look, "sz": sz, "life": life})


## A picture that pops on a spot, grows a little and fades (spark, crit_burst, ground_crack, claw, notes …).
func pop(at: Vector2, look: String, sz: float, life: float, a := 0.0) -> void:
	if _count("pop") > 40:
		return
	_add({"k": "pop", "p": at, "look": look, "sz": sz, "a": a, "life": life})


## A ring of light at the caster's feet while a spell is raised.
func mcircle(on: Node2D, col: Color, life: float) -> void:
	_add({"k": "mc", "to": on, "c": col, "life": life})


## Something thrown for show (a coin from the gold collector's hand): flies in an arc, spinning.
func toss(from: Vector2, to: Vector2, look: String, life := 0.16) -> void:
	_add({"k": "toss", "p": from, "to": to, "look": look, "life": life})


## What is left after a thrown blade hits: it sticks in (dagger) or bounces off and drops (coin, axe).
func after_throw(at: Vector2, a: float, look: String) -> void:
	if _count("stuck") > 20:
		return
	var stick := look in ["dagger", "shadow_dagger"]
	var v := Vector2.from_angle(a + PI + randf_range(-0.8, 0.8)) * 70.0 + Vector2(0, -90) if not stick else Vector2.ZERO
	_add({"k": "stuck", "p": at, "a": a, "look": look, "v": v, "stick": stick, "life": 0.45})


## The killing blow: the body is thrown away along the hit, spinning, and fades (0.4 s).
func fly(at: Vector2, pose: Dictionary, dir: Vector2) -> void:
	if _count("fly") > 30:
		return
	_add({"k": "fly", "p": at, "pose": pose, "v": dir * 260.0 + Vector2(0, -120), "spin": randf_range(4.0, 7.0) * (1.0 if dir.x >= 0.0 else -1.0), "life": 0.4})


## Draws one look (picture or stand-in) centred on p, size sz, turned to a.
func _look(look: String, p: Vector2, sz: float, a: float, col: Color) -> void:
	var t := atk_tex(look)
	if t != null:
		var w := sz
		var h := sz * t.get_height() / t.get_width()
		draw_set_transform(p, a - float(ATK_DIR.get(look, 0.0)), Vector2.ONE)
		draw_texture_rect(t, Rect2(-w / 2.0, -h / 2.0, w, h), false, col)
		draw_set_transform(Vector2.ZERO)
		return
	match look:
		"coin":
			draw_circle(p, sz * 0.22, Color(Color("#ffd23a"), col.a))
			draw_circle(p + Vector2(-1, -1), sz * 0.1, Color(Color("#fff2b0"), col.a))
		"dagger", "shadow_dagger":
			var d := Vector2.from_angle(a)
			draw_line(p - d * sz * 0.4, p + d * sz * 0.4, Color(Color("#e8ecf8") if look == "dagger" else Color("#b07aff"), col.a), 2.5)
		"axe":
			draw_arc(p, sz * 0.3, a, a + 2.4, 8, Color(Color("#c8c8d0"), col.a), 4.0)
		_:
			draw_circle(p, sz * 0.25, Color(col, col.a * 0.8))


## A dead monster's picture melts down and fades (0.35 s).
func melt(at: Vector2, pose: Dictionary) -> void:
	var n := 0
	for f in _shapes:
		if f["k"] == "melt":
			n += 1
	if n > 30:
		return
	_add({"k": "melt", "p": at, "pose": pose, "life": 0.35})


## Coins that fly from a spot into the hero (0.45 s), then are gone.
func coins(from: Vector2, n: int, to: Node2D) -> void:
	for i in n:
		_add({"k": "coin", "p": from + Vector2(randf_range(-10, 10), randf_range(-10, 6)), "to": to, "life": 0.35 + i * 0.05})


## A column of light on the hero at a level up.
func pillar(on: Node2D) -> void:
	_add({"k": "pillar", "to": on, "life": 0.8})


func _add(d: Dictionary) -> void:
	if _shapes.size() > 160:
		_shapes.pop_front()
	d["t"] = 0.0
	_shapes.append(d)


func clear() -> void:
	_items.clear()
	_shapes.clear()
	_parts.clear()


func step(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for f in _items:
		f["t"] += dt
		f["p"].y -= 24.0 * dt
		if f["t"] < LIFE:
			keep.append(f)
	_items = keep
	var keep2: Array[Dictionary] = []
	for f in _shapes:
		f["t"] += dt
		if f["t"] < f["life"]:
			keep2.append(f)
	_shapes = keep2
	var keep3: Array[Dictionary] = []
	var damp := pow(0.9, dt * 60.0)
	for f in _parts:
		f["t"] += dt
		f["p"] += f["v"] * dt
		f["v"] *= damp
		if f["t"] < f["life"]:
			keep3.append(f)
	_parts = keep3
	queue_redraw()


func _draw() -> void:
	var g := get_parent()
	var vr: Rect2 = g.view_rect.grow(40.0) if g != null and "view_rect" in g and g.view_rect.size != Vector2.ZERO else Rect2(-1e9, -1e9, 2e9, 2e9)
	for f in _parts:
		if not vr.has_point(f["p"]):
			continue
		var a: float = 1.0 - f["t"] / f["life"]
		var c: Color = f["c"]
		if f["k"] == "p":
			draw_circle(f["p"], 4.0 + 3.0 * a, Color(c, a * 0.25))
			draw_circle(f["p"], 1.0 + 2.2 * a, Color(c, a))
		else:
			draw_circle(f["p"], f["r"] * (1.6 - a * 0.6), Color(c, a * 0.45))
	for f in _shapes:
		var k: float = f["t"] / f["life"]
		match f["k"]:
			"ring":
				var c: Color = f["c"]
				if f["warn"]:
					draw_circle(f["p"], f["r"], Color(c, 0.12))
					draw_arc(f["p"], f["r"], 0, TAU, 48, Color(c, 0.7), 2.0)
				else:
					draw_arc(f["p"], f["r"] * (0.6 + 0.4 * k), 0, TAU, 48, Color(c, 0.9 * (1.0 - k)), 4.0)
			"l":
				var w := 4.0 if f["big"] else 2.0
				draw_polyline(f["pts"], Color(0.75, 0.88, 1.0, 1.0 - k), w)
				draw_polyline(f["pts"], Color(1, 1, 1, 1.0 - k), w * 0.4)
			"thrust":
				var p: Vector2 = f["p"]
				draw_line(p, p + Vector2.from_angle(f["a"]) * f["len"], Color(1, 0.96, 0.85, 0.8 * (1.0 - k)), 5.0 * (1.0 - k) + 1.0)
			"melt":
				var po: Dictionary = f["pose"]
				var t: Texture2D = po["tex"]
				var w: float = po["w"] * (1.0 + k * 0.25)
				var h: float = po["h"] * (1.0 - k * 0.7)
				draw_set_transform(f["p"] + Vector2(0, po["gy"]), 0.0, Vector2(po["flip"], 1.0))
				draw_texture_rect(t, Rect2(-w / 2.0, -h, w, h), false, Color(1.6, 1.4, 1.2, (1.0 - k) * 0.85))
				draw_set_transform(Vector2.ZERO)
			"coin":
				var to: Node2D = f["to"]
				if is_instance_valid(to):
					var e := k * k
					var p: Vector2 = (f["p"] as Vector2).lerp(to.position + Vector2(0, -10), e) + Vector2(0, -sin(k * PI) * 18.0)
					draw_circle(p, 3.2, Color("#ffd23a"))
					draw_circle(p + Vector2(-1, -1), 1.3, Color("#fff2b0"))
			"pillar":
				var to: Node2D = f["to"]
				if is_instance_valid(to):
					var a := (1.0 - k) * 0.55
					var pw := 26.0 * (1.0 - k * 0.5)
					draw_rect(Rect2(to.position + Vector2(-pw / 2.0, -150), Vector2(pw, 160)), Color(1.0, 0.86, 0.5, a * 0.5))
					draw_rect(Rect2(to.position + Vector2(-pw / 4.0, -150), Vector2(pw / 2.0, 160)), Color(1.0, 0.96, 0.8, a))
			"spr":
				var t: Texture2D = f["tex"]
				var e := 1.0 - pow(1.0 - minf(1.0, k / 0.35), 3.0)
				var al := k / 0.12 if k < 0.12 else maxf(0.0, 1.0 - (k - 0.35) / 0.65)
				var w: float = f["sz"] * (0.5 + 0.65 * e)
				var h := w * t.get_height() / t.get_width()
				draw_texture_rect(t, Rect2(f["p"] - Vector2(w, h) / 2.0, Vector2(w, h)), false, Color(1, 1, 1, al))
			"slash":
				var a0: float = f["a"] - 1.0 + k * 0.6
				draw_arc(f["p"], f["r"], a0, a0 + 1.4, 12, Color(1, 1, 0.85, 0.9 * (1.0 - k)), 4.0)
			"arc":
				# the slash picture swings through about 70° while it fades; mirrored when facing left
				var a: float = f["a"]
				var left := cos(a) < 0.0
				var t := atk_tex(f["look"])
				var e := 1.0 - pow(1.0 - k, 3.0)
				var al := 1.0 - maxf(0.0, (k - 0.4) / 0.6)
				if t != null:
					var w: float = f["r"] * 2.0 * (0.85 + 0.2 * e)
					var h := w * t.get_height() / t.get_width()
					# the pictures swing from the top down to a bright head at their lower right (= toward a target on the
					# right). Turned to the target; mirrored for a target on the left. The sweep turns top → down.
					var sw := -0.5 + 0.7 * e
					if left:
						draw_set_transform(f["p"] + Vector2.from_angle(a) * f["r"] * 0.8, a - PI - sw, Vector2(-1.0, 1.0))
					else:
						draw_set_transform(f["p"] + Vector2.from_angle(a) * f["r"] * 0.8, a + sw, Vector2.ONE)
					draw_texture_rect(t, Rect2(-w / 2.0, -h / 2.0, w, h), false, Color(1.3, 1.3, 1.3, al))
					draw_set_transform(Vector2.ZERO)
				else:
					var c := Color("#ff5a4a") if f["look"] == "slash_red" else Color("#9fe8ff") if f["look"] == "slash_blue" else Color(1, 1, 0.9)
					var a0: float = a - 1.6
					draw_arc(f["p"], f["r"], a0, a0 + 3.2 * e, 16, Color(c, 0.9 * al), 6.0 * (1.0 - k) + 2.0)
			"wave":
				var a: float = f["a"]
				var left := cos(a) < 0.0
				var t := atk_tex(f["look"])
				var e := 1.0 - pow(1.0 - k, 2.0)
				var al := 1.0 - maxf(0.0, (k - 0.6) / 0.4)
				var at: Vector2 = f["p"] + Vector2.from_angle(a) * f["len"] * e
				if t != null:
					var w: float = f["sz"]
					var h := w * t.get_height() / t.get_width()
					# the bright head leads: turned to the flight, mirrored when it flies left
					if left:
						draw_set_transform(at, a - PI, Vector2(-1.0, 1.0))
					else:
						draw_set_transform(at, a, Vector2.ONE)
					draw_texture_rect(t, Rect2(-w / 2.0, -h / 2.0, w, h), false, Color(1.4, 1.4, 1.4, al))
					draw_set_transform(Vector2.ZERO)
				else:
					draw_arc(at, f["sz"] * 0.4, a - 1.2, a + 1.2, 16, Color(0.6, 0.85, 1.0, al), 6.0)
			"pop":
				var e := 1.0 - pow(1.0 - minf(1.0, k / 0.4), 3.0)
				var al := 1.0 - maxf(0.0, (k - 0.35) / 0.65)
				_look(f["look"], f["p"], f["sz"] * (0.6 + 0.5 * e), f["a"], Color(1, 1, 1, al))
			"mc":
				var to: Node2D = f["to"]
				if is_instance_valid(to):
					var c: Color = f["c"]
					var al := sin(minf(1.0, k) * PI)
					var p := to.position + Vector2(0, 12)
					draw_set_transform(p, 0.0, Vector2(1.0, 0.4))
					draw_circle(Vector2.ZERO, 24.0, Color(c, 0.18 * al))
					draw_arc(Vector2.ZERO, 24.0, 0, TAU, 32, Color(c, 0.9 * al), 2.5)
					draw_arc(Vector2.ZERO, 17.0, 0, TAU, 32, Color(c, 0.6 * al), 1.5)
					for i in 6:
						var ra: float = i * TAU / 6.0 + f["t"] * 4.0
						draw_line(Vector2.from_angle(ra) * 17.0, Vector2.from_angle(ra) * 24.0, Color(c, 0.9 * al), 2.0)
					draw_set_transform(Vector2.ZERO)
			"toss":
				var p: Vector2 = (f["p"] as Vector2).lerp(f["to"], k) + Vector2(0, -sin(k * PI) * 10.0)
				_look(f["look"], p, 22.0, f["t"] * 25.0, Color.WHITE)
			"stuck":
				var p: Vector2 = f["p"]
				var al := 1.0 - maxf(0.0, (k - 0.5) / 0.5)
				if f["stick"]:
					# the blade stays in the target, quivering
					_look(f["look"], p - Vector2.from_angle(f["a"]) * 6.0, 22.0, f["a"] + sin(f["t"] * 60.0) * 0.08 * (1.0 - k), Color(1, 1, 1, al))
				else:
					var tt: float = f["t"]
					var v: Vector2 = f["v"]
					_look(f["look"], p + v * tt + Vector2(0, 300.0 * tt * tt), 20.0, tt * 18.0, Color(1, 1, 1, al))
			"fly":
				var po: Dictionary = f["pose"]
				var t: Texture2D = po["tex"]
				var tt: float = f["t"]
				var p: Vector2 = f["p"] + f["v"] * tt + Vector2(0, 500.0 * tt * tt)
				var w: float = po["w"] * (1.0 - k * 0.3)
				var h: float = po["h"] * (1.0 - k * 0.3)
				draw_set_transform(p + Vector2(0, po["gy"] - h / 2.0), f["spin"] * tt, Vector2(po["flip"], 1.0))
				draw_texture_rect(t, Rect2(-w / 2.0, -h / 2.0, w, h), false, Color(1.8, 1.8, 1.8, 1.0 - k))
				draw_set_transform(Vector2.ZERO)
	var font := ThemeDB.fallback_font
	for f in _items:
		var a := 1.0 - maxf(0.0, (f["t"] - LIFE * 0.6) / (LIFE * 0.4))
		var s: String = f["s"]
		# damage numbers stay small and pop: big for a blink, then settle and fade; words a little bigger
		var pop := 1.0 + 0.6 * maxf(0.0, 1.0 - f["t"] / 0.1)
		var fs := roundi((10 if s.is_valid_int() else 12) * pop)
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var p: Vector2 = f["p"] - Vector2(w / 2.0, 0)
		draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.6 * a))
		draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(f["c"], a))
