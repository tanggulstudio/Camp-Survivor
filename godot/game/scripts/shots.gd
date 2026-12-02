## Shots — projectiles drawn in one node (update.js arrows / earrows).
## Enemy arrows fly at a point (300 px/s) and hurt the hero only if they are still within 18 px of it.
## Campfire bolts home in on a monster (430 px/s), hit it and set it burning for 3 s (net.js arrowHit 'pfire').
class_name Shots
extends Node2D

var game: Node
var _earrows: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []


func enemy_arrow(from: Vector2, to: Vector2, kind: String, dmg: float) -> void:
	_earrows.append({"p": from, "to": to, "k": kind, "dmg": dmg})


func fire_bolt(from: Vector2, e: Enemy, dmg: float) -> void:
	_bolts.append({"p": from, "e": e, "dmg": dmg})


func clear() -> void:
	_earrows.clear()
	_bolts.clear()


func step(dt: float) -> void:
	var keep: Array[Dictionary] = []
	for a in _bolts:
		var e: Enemy = a["e"]
		if not is_instance_valid(e) or e.dead:
			continue
		var dv: Vector2 = e.position - a["p"]
		var d := dv.length()
		if d < 10.0:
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
			else:
				game.core.hurt(a["dmg"])
			continue
		a["p"] += dv / d * 300.0 * dt
		keep2.append(a)
	_earrows = keep2
	queue_redraw()


func _draw() -> void:
	for a in _bolts:
		var e: Enemy = a["e"]
		var dir: Vector2 = (e.position - a["p"]).normalized() if is_instance_valid(e) else Vector2.RIGHT
		draw_line(a["p"] - dir * 10.0, a["p"], Color(1.0, 0.6, 0.2, 0.6), 4.0)
		draw_circle(a["p"], 3.5, Color("#ffd27a"))
	for a in _earrows:
		var dir: Vector2 = (a["to"] - a["p"]).normalized()
		draw_line(a["p"] - dir * 9.0, a["p"], Color("#d8c8a0"), 2.0)
