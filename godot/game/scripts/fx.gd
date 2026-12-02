## Fx — floating numbers and words over the world (engine.js float: rises 24 px/s),
## plus the web's short-lived shapes (fx.js): rings, lightning lines, thrusts and slashes.
class_name Fx
extends Node2D

const LIFE := 0.9
var _items: Array[Dictionary] = []
var _shapes: Array[Dictionary] = []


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


func _add(d: Dictionary) -> void:
	if _shapes.size() > 160:
		_shapes.pop_front()
	d["t"] = 0.0
	_shapes.append(d)


func clear() -> void:
	_items.clear()
	_shapes.clear()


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
	queue_redraw()


func _draw() -> void:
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
			"slash":
				var a0: float = f["a"] - 1.0 + k * 0.6
				draw_arc(f["p"], f["r"], a0, a0 + 1.4, 12, Color(1, 1, 0.85, 0.9 * (1.0 - k)), 4.0)
	var font := ThemeDB.fallback_font
	for f in _items:
		var a := 1.0 - maxf(0.0, (f["t"] - LIFE * 0.6) / (LIFE * 0.4))
		var s: String = f["s"]
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var p: Vector2 = f["p"] - Vector2(w / 2.0, 0)
		draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0, 0, 0, 0.6 * a))
		draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(f["c"], a))
