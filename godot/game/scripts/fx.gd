## Fx — floating numbers and words over the world (engine.js float: rises 24 px/s).
class_name Fx
extends Node2D

const LIFE := 0.9
var _items: Array[Dictionary] = []


func float_text(pos: Vector2, text: String, col: Color) -> void:
	if _items.size() > 120:
		_items.pop_front()
	_items.append({"p": pos, "s": text, "c": col, "t": 0.0})


func clear() -> void:
	_items.clear()


func step(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for f in _items:
		f["t"] += dt
		f["p"].y -= 24.0 * dt
		if f["t"] < LIFE:
			keep.append(f)
	_items = keep
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	for f in _items:
		var a := 1.0 - maxf(0.0, (f["t"] - LIFE * 0.6) / (LIFE * 0.4))
		var s: String = f["s"]
		var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var p: Vector2 = f["p"] - Vector2(w / 2.0, 0)
		draw_string_outline(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0, 0, 0, 0.6 * a))
		draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(f["c"], a))
