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


var under: Node2D              # on the ground, below the figures: rings, magic circles, cracks, skill discs
var glow: Node2D               # added light over everything: slashes, sparks, flares, tails


func _ready() -> void:
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	material = m
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	under = _layer(_draw_under, false)
	glow = _layer(_draw_glow, true)
	add_child(glow)


## main.gd, once the stage stands: the ground effects move under the figures.
func ground_on(n: Node2D) -> void:
	n.add_child(under)


func _layer(f: Callable, add: bool) -> Node2D:
	var n := Node2D.new()
	var m := CanvasItemMaterial.new()
	m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD if add else CanvasItemMaterial.BLEND_MODE_MIX
	n.material = m
	n.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	n.draw.connect(f)
	return n


static func light(n: String) -> Texture2D:
	return SpriteArt.tex("fx/light/" + n)


## A square light picture centred on p.
static func lit(c: CanvasItem, n: String, p: Vector2, r: float, col: Color, a := 0.0, sq := 1.0) -> void:
	var t := light(n)
	if t == null:
		return
	c.draw_set_transform(p, a, Vector2(1.0, sq))
	c.draw_texture_rect(t, Rect2(-r, -r, r * 2.0, r * 2.0), false, col)
	c.draw_set_transform(Vector2.ZERO)


## A tapering streak whose bright head is at p, pointing along a.
static func streak(c: CanvasItem, p: Vector2, a: float, len: float, w: float, col: Color) -> void:
	var t := light("streak")
	if t == null:
		return
	c.draw_set_transform(p, a, Vector2.ONE)
	c.draw_texture_rect(t, Rect2(-len, -w / 2.0, len, w), false, col)
	c.draw_set_transform(Vector2.ZERO)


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


## A small puff under a running foot.
func puff(at: Vector2) -> void:
	if _parts.size() > cap:
		return
	for k in 2:
		_parts.append({"k": "s", "p": at + Vector2(randf_range(-3, 3), randf_range(-1, 1)), "v": Vector2(randf_range(-14, 14), randf_range(-16, -5)),
			"c": Color(0.74, 0.67, 0.54, 0.8), "t": 0.0, "life": randf_range(0.28, 0.45), "r": randf_range(1.8, 3.4)})


## Where a blow lands: a flash, a star and sparks flying on along the blow.
func hit(at: Vector2, dir: Vector2, col: Color, big := false) -> void:
	if _count("hit") > 26:
		return
	_add({"k": "hit", "p": at, "a": randf() * TAU, "c": col, "sz": 34.0 if big else 21.0, "life": 0.16 if big else 0.12})
	for k in (7 if big else 3):
		if _parts.size() > cap:
			return
		var a := dir.angle() + randf_range(-0.8, 0.8)
		_parts.append({"k": "p", "p": at, "v": Vector2.from_angle(a) * randf_range(130.0, 300.0 if big else 230.0), "c": col, "t": 0.0, "life": randf_range(0.16, 0.34)})


## crit: big gold figures that shoot up. Everything else drifts off a little to one side so numbers do not pile up.
func float_text(pos: Vector2, text: String, col: Color, crit := false) -> void:
	if _items.size() > 120:
		_items.pop_front()
	var num := text.trim_prefix("-").is_valid_int()
	_items.append({"p": pos, "s": text, "c": col, "t": 0.0, "crit": crit, "num": num, "vx": randf_range(-16.0, 16.0) if num else 0.0})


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
		# numbers leap up and hang; words rise slowly
		f["p"].y -= (24.0 if not f["num"] else 90.0 * maxf(0.0, 1.0 - f["t"] / 0.28) + 6.0) * dt
		f["p"].x += float(f["vx"]) * dt * maxf(0.0, 1.0 - f["t"] / 0.5)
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
	under.queue_redraw()
	glow.queue_redraw()


func _view() -> Rect2:
	var g := get_parent()
	return g.view_rect.grow(40.0) if g != null and "view_rect" in g and g.view_rect.size != Vector2.ZERO else Rect2(-1e9, -1e9, 2e9, 2e9)


## On the ground, below the figures.
func _draw_under() -> void:
	var u := under
	for f in _shapes:
		var k: float = f["t"] / f["life"]
		match f["k"]:
			"ring":
				var c: Color = f["c"]
				if f["warn"]:
					var bl := 0.75 + 0.25 * sin(f["t"] * 9.0)
					u.draw_circle(f["p"], f["r"], Color(c, 0.12))
					Fx.lit(u, "ring", f["p"], f["r"] * 1.06, Color(c, 0.85 * bl))
				else:
					var e := 1.0 - pow(1.0 - k, 3.0)
					var rr: float = f["r"] * (0.35 + 0.70 * e)
					Fx.lit(u, "soft", f["p"], rr * 1.15, Color(c, 0.40 * (1.0 - k)))
					Fx.lit(u, "ring", f["p"], rr, Color(c.lightened(0.25), 1.0 - k * k))
			"spr":
				var t: Texture2D = f["tex"]
				var e := 1.0 - pow(1.0 - minf(1.0, k / 0.35), 3.0)
				var al := k / 0.12 if k < 0.12 else maxf(0.0, 1.0 - (k - 0.35) / 0.65)
				var w: float = f["sz"] * (0.5 + 0.65 * e)
				var h := w * t.get_height() / t.get_width()
				u.draw_texture_rect(t, Rect2(f["p"] - Vector2(w, h) / 2.0, Vector2(w, h)), false, Color(1, 1, 1, al))
			"pop":
				if f["look"] == "ground_crack":
					var t := atk_tex("ground_crack")
					if t != null:
						var e := 1.0 - pow(1.0 - minf(1.0, k / 0.25), 3.0)
						var w: float = f["sz"] * (0.7 + 0.5 * e)
						var h := w * t.get_height() / t.get_width()
						u.draw_texture_rect(t, Rect2((f["p"] as Vector2) - Vector2(w / 2.0, h * 0.72), Vector2(w, h)), false, Color(1, 1, 1, 1.0 - maxf(0.0, (k - 0.5) / 0.5)))
			"mc":
				var to: Node2D = f["to"]
				if is_instance_valid(to):
					var c: Color = f["c"]
					var al := sin(minf(1.0, k) * PI)
					var p := to.position + Vector2(0, 13)
					var tm: float = f["t"]
					var rr := 27.0 * (0.7 + 0.3 * minf(1.0, k * 3.0))
					Fx.lit(u, "soft", p, rr * 1.7, Color(c, 0.40 * al), 0.0, 0.42)
					Fx.lit(u, "ring", p, rr, Color(c.lightened(0.3), al), 0.0, 0.42)
					u.draw_set_transform(p, 0.0, Vector2(1.0, 0.42))
					u.draw_arc(Vector2.ZERO, rr * 0.68, 0, TAU, 32, Color(c, 0.8 * al), 1.4, true)
					# a turning star of two triangles
					for q in 2:
						var tri := PackedVector2Array()
						for i in 4:
							tri.append(Vector2.from_angle(tm * 3.0 + q * PI / 3.0 + i * TAU / 3.0) * rr * 0.90)
						u.draw_polyline(tri, Color(c.lightened(0.2), 0.85 * al), 1.5, true)
					u.draw_set_transform(Vector2.ZERO)
			"pillar":
				var to: Node2D = f["to"]
				if is_instance_valid(to):
					Fx.lit(u, "ring", to.position + Vector2(0, 12), 20.0 + 46.0 * k, Color(1.0, 0.86, 0.5, 1.0 - k), 0.0, 0.42)


## Added light over the figures.
func _draw_glow() -> void:
	var g := glow
	var vr := _view()
	for f in _parts:
		if f["k"] != "p" or not vr.has_point(f["p"]):
			continue
		var a: float = 1.0 - f["t"] / f["life"]
		var v: Vector2 = f["v"]
		var c: Color = f["c"]
		var sp := v.length()
		if sp > 26.0:
			Fx.streak(g, f["p"], v.angle(), 5.0 + sp * 0.075, 4.2, Color(c.lightened(0.35), a))
		Fx.lit(g, "soft", f["p"], 2.0 + 3.0 * a, Color(c, a))
	for f in _shapes:
		var k: float = f["t"] / f["life"]
		match f["k"]:
			"l":
				# lightning: a wide soft body, a hot core, a flare at both ends
				var w := 11.0 if f["big"] else 7.0
				var pts: PackedVector2Array = f["pts"]
				g.draw_polyline(pts, Color(0.35, 0.50, 1.0, 0.35 * (1.0 - k)), w, true)
				g.draw_polyline(pts, Color(0.65, 0.80, 1.0, 0.75 * (1.0 - k)), w * 0.45, true)
				g.draw_polyline(pts, Color(1, 1, 1, 1.0 - k), w * 0.18, true)
				if pts.size() > 1:
					Fx.lit(g, "flare", pts[pts.size() - 1], 24.0 * (1.0 - k * 0.5), Color(0.75, 0.85, 1.0, 1.0 - k))
			"thrust":
				var a: float = f["a"]
				var e := 1.0 - pow(1.0 - minf(1.0, k / 0.4), 3.0)
				var tip: Vector2 = (f["p"] as Vector2) + Vector2.from_angle(a) * f["len"] * e
				Fx.streak(g, tip, a, f["len"] * e, 20.0 * (1.0 - k * 0.7), Color(1.0, 0.93, 0.75, 1.0 - k))
				Fx.lit(g, "flare", tip, 16.0 * (1.0 - k), Color(1.0, 0.95, 0.8, 1.0 - k), a)
			"slash", "arc":
				# the blade's half-moon sweeps over from behind and down; mirrored when facing left
				var a: float = f["a"]
				var left := cos(a) < 0.0
				var e := 1.0 - pow(1.0 - minf(1.0, k / 0.55), 3.0)
				var al := 1.0 - maxf(0.0, (k - 0.35) / 0.65)
				var look: String = f.get("look", "slash_white")
				var c := Color(1.0, 0.33, 0.20) if look == "slash_red" else Color(0.40, 0.75, 1.0) if look == "slash_blue" else Color(1.0, 0.86, 0.60)
				var sw := lerpf(-2.1, 0.35, e)
				var rr: float = f["r"] * (1.18 + 0.12 * e)
				var t := Fx.light("arc")
				if t == null:
					continue
				for q in 2:
					var r2 := rr * (1.0 if q == 0 else 0.93)
					g.draw_set_transform(f["p"], (a - PI - sw) if left else (a + sw), Vector2(-1.0 if left else 1.0, 0.86))
					g.draw_texture_rect(t, Rect2(-r2, -r2, r2 * 2.0, r2 * 2.0), false, Color(c, al * 0.95) if q == 0 else Color(1, 1, 1, al * 0.80))
				g.draw_set_transform(Vector2.ZERO)
			"wave":
				var a: float = f["a"]
				var e := 1.0 - pow(1.0 - k, 2.0)
				var al := 1.0 - maxf(0.0, (k - 0.6) / 0.4)
				var at: Vector2 = (f["p"] as Vector2) + Vector2.from_angle(a) * f["len"] * e
				var look: String = f["look"]
				var c := Color(1.0, 0.33, 0.20) if look == "slash_red" else Color(0.40, 0.75, 1.0) if look == "slash_blue" else Color(1.0, 0.86, 0.60)
				var t := Fx.light("arc")
				if t != null:
					for q in 3:
						var rr: float = f["sz"] * (0.62 - q * 0.05)
						g.draw_set_transform(at - Vector2.from_angle(a) * (rr * 0.55 + q * 7.0), a + 0.26, Vector2.ONE)
						g.draw_texture_rect(t, Rect2(-rr, -rr, rr * 2.0, rr * 2.0), false, Color(1, 1, 1, al) if q == 0 else Color(c, al * (0.9 - q * 0.25)))
					g.draw_set_transform(Vector2.ZERO)
			"hit":
				var c: Color = f["c"]
				var sz: float = f["sz"]
				Fx.lit(g, "soft", f["p"], sz * (0.9 + 0.5 * k), Color(c, 0.75 * (1.0 - k)))
				Fx.lit(g, "flare", f["p"], sz * (0.7 + 0.6 * k), Color(1.0, 0.97, 0.88, 1.0 - k * k), f["a"])
			"pop":
				if f["look"] in ["spark", "crit_burst"]:
					var c := Color(1.0, 0.55, 0.22) if f["look"] == "crit_burst" else Color(1.0, 0.92, 0.7)
					Fx.lit(g, "soft", f["p"], f["sz"] * 1.0, Color(c, 0.6 * (1.0 - k)))
					Fx.lit(g, "flare", f["p"], f["sz"] * (0.8 + 0.5 * k), Color(1.0, 0.95, 0.8, 1.0 - k), f["a"])
			"spr":
				Fx.lit(g, "soft", f["p"], f["sz"] * 0.62, Color(1.0, 0.95, 0.85, 0.35 * (1.0 - k)))
			"pillar":
				var to: Node2D = f["to"]
				var t := Fx.light("beam")
				if is_instance_valid(to) and t != null:
					var pw := 58.0 * (1.0 - k * 0.55)
					g.draw_texture_rect(t, Rect2(to.position + Vector2(-pw / 2.0, -176), Vector2(pw, 192)), false, Color(1.0, 0.84, 0.48, 1.0 - k))
			"mc":
				var to: Node2D = f["to"]
				if is_instance_valid(to):
					# the light gathers at the raised hand
					var al := sin(minf(1.0, k) * PI)
					Fx.lit(g, "soft", to.position + Vector2(0, -34), 24.0 * al, Color(f["c"], 0.8 * al))


func _draw() -> void:
	var vr := _view()
	var sm := Fx.light("smoke")
	for f in _parts:
		if f["k"] == "p" or not vr.has_point(f["p"]):
			continue
		var a: float = 1.0 - f["t"] / f["life"]
		var c: Color = f["c"]
		var rr: float = f["r"] * (2.6 - a * 1.1)
		if sm != null:
			var q := int(absf(f["r"]) * 97.0) % 4
			draw_texture_rect_region(sm, Rect2((f["p"] as Vector2) - Vector2(rr, rr), Vector2(rr, rr) * 2.0), Rect2(q * 128, 0, 128, 128), Color(c, c.a * a * 0.75))
	for f in _shapes:
		var k: float = f["t"] / f["life"]
		match f["k"]:
			"coin":
				var to: Node2D = f["to"]
				if is_instance_valid(to):
					var e := k * k
					var p: Vector2 = (f["p"] as Vector2).lerp(to.position + Vector2(0, -10), e) + Vector2(0, -sin(k * PI) * 18.0)
					var t := SpriteArt.tex("i/coin")
					var sq := absf(cos(f["t"] * 16.0)) * 0.8 + 0.2       # it turns as it flies
					draw_set_transform(p, 0.0, Vector2(sq, 1.0))
					draw_texture_rect(t, Rect2(-6, -6, 12, 12), false)
					draw_set_transform(Vector2.ZERO)
			"pop":
				if f["look"] == "ground_crack" or f["look"] == "spark":
					continue
				var e := 1.0 - pow(1.0 - minf(1.0, k / 0.4), 3.0)
				var al := 1.0 - maxf(0.0, (k - 0.35) / 0.65)
				_look(f["look"], f["p"], f["sz"] * (0.6 + 0.5 * e), f["a"], Color(1, 1, 1, al))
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
	for f in _items:
		var tt: float = f["t"]
		var a := 1.0 - maxf(0.0, (tt - LIFE * 0.6) / (LIFE * 0.4))
		var s: String = f["s"]
		# numbers pop: big for a blink, then settle and fade
		var pop := 1.0 + (0.9 if f["crit"] else 0.55) * maxf(0.0, 1.0 - tt / 0.12)
		var fs := 19 if f["crit"] else 12
		draw_set_transform(f["p"], 0.0, Vector2(pop, pop))
		UiKit.text(self, Vector2.ZERO, s, fs, Color(f["c"], a), 0.5, 5 if f["crit"] else 4, -1.0, true)
	draw_set_transform(Vector2.ZERO)
