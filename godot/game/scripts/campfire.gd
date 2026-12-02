## Campfire — the core the hero defends. Placeholder drawing until there is art.
class_name Campfire
extends Node2D

signal destroyed

var hp := Rules.CORE_HP
var max_hp := Rules.CORE_HP
var _t := 0.0


func _process(dt: float) -> void:
	_t += dt
	queue_redraw()


func hurt(d: float) -> void:
	if hp <= 0.0:
		return
	hp = maxf(0.0, hp - d)
	if hp <= 0.0:
		destroyed.emit()


func _draw() -> void:
	# warm glow on the ground
	for k in 4:
		draw_circle(Vector2.ZERO, 70.0 - k * 14.0, Color(1.0, 0.55, 0.2, 0.05 + k * 0.03))
	# stone ring and logs
	for k in 8:
		var a := k * TAU / 8.0
		draw_circle(Vector2(cos(a), sin(a)) * 13.0, 4.5, Color("#7d7a70"))
	draw_line(Vector2(-10, 6), Vector2(10, -2), Color("#7a4d2a"), 5.0)
	draw_line(Vector2(-10, -2), Vector2(10, 6), Color("#8a5a32"), 5.0)
	# flickering flame
	var f := 1.0 + 0.12 * sin(_t * 11.0) + 0.06 * sin(_t * 23.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-9, 2), Vector2(0, -24 * f), Vector2(9, 2)]), Color("#ff7a2a"))
	draw_colored_polygon(PackedVector2Array([Vector2(-5, 2), Vector2(0, -14 * f), Vector2(5, 2)]), Color("#ffd27a"))
