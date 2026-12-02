## Player — movement and auto-attack, following update.js (player block) and combat.js (playerAttack).
## Stage 1 has no class yet, so the hero swings the web build's fallback weapon (sword).
class_name Player
extends Node2D

var world: WorldMap
var enemies: Node

var hp := Rules.P_HP
var max_hp := Rules.P_HP
var dmg := Rules.P_DMG
var spd := Rules.P_SPD
var weapon_cls := "sword"     # set from the class weapon line in stage 3
var cd := 0.0
var atk_t := 0.0              # swing animation timer
var face := PI / 2.0
var moving := false
var target: Enemy


func _process(dt: float) -> void:
	dt = minf(dt, Rules.MAX_DT)
	_move(dt)
	_auto_attack(dt)
	queue_redraw()


func _move(dt: float) -> void:
	var m := Controls.move_vector()
	moving = m.length() > Controls.DEADZONE
	if not moving:
		return
	face = m.angle()
	var nx := position.x + m.x * spd * dt
	var ny := position.y + m.y * spd * dt
	# slide along walls: try each axis on its own, like the web build
	if not world.hits(nx, position.y, Rules.P_RADIUS):
		position.x = nx
	if not world.hits(position.x, ny, Rules.P_RADIUS):
		position.y = ny


## Nearest enemy by edge distance; needs line of sight unless it is over 9 tiles away.
func _auto_attack(dt: float) -> void:
	cd -= dt
	atk_t = maxf(0.0, atk_t - dt)
	target = null
	var td := INF
	for e in enemies.get_children():
		if not e is Enemy or e.dead:
			continue
		var d: float = position.distance_to(e.position) - e.r
		if d < td and (d > Rules.LOS_FREE_TILES * WorldMap.T or _los_clear(position, e.position)):
			td = d
			target = e
	if target and td < Rules.attack_range_tiles(weapon_cls) * WorldMap.T and cd <= 0.0:
		_attack(target)


func _attack(e: Enemy) -> void:
	face = (e.position - position).angle()
	# sword (the web fallback): hit the target, 0.42 s cooldown, 0.18 s swing
	e.hit(attack_power())
	cd = Rules.attack_cooldown(weapon_cls)
	atk_t = 0.18


## pAtk() without gear, buffs or class bonuses (those arrive with stages 3 and 5).
func attack_power() -> float:
	return dmg


## web losClear: step every third of a tile, ignoring the start and end cells.
func _los_clear(a: Vector2, b: Vector2) -> bool:
	var n := ceili(a.distance_to(b) / (WorldMap.T / 3.0))
	var c0 := Vector2i(a / WorldMap.T)
	var c1 := Vector2i(b / WorldMap.T)
	for k in range(1, n):
		var p := a.lerp(b, float(k) / n)
		var c := Vector2i(floori(p.x / WorldMap.T), floori(p.y / WorldMap.T))
		if c == c0 or c == c1:
			continue
		if world.is_solid_cell(c.x, c.y) and c != Vector2i(WorldMap.CX, WorldMap.CY):
			return false
	return true


func _draw() -> void:
	draw_circle(Vector2(0, 3), 11, Color(0, 0, 0, 0.3))
	draw_circle(Vector2.ZERO, 11, Color("#3a6ad8"))
	draw_circle(Vector2(0, -4), 6, Color("#f0d0a8"))
	# facing marker
	draw_line(Vector2.ZERO, Vector2.from_angle(face) * 16, Color("#f0eedf"), 2.0)
	# sword swing (web fx 'slash', r 22, life .16)
	if atk_t > 0.0:
		var k := 1.0 - atk_t / 0.18
		var a0 := face - 1.0 + k * 0.6
		draw_arc(Vector2.ZERO, 22, a0, a0 + 1.4, 12, Color(1, 1, 0.85, 0.9 * (1.0 - k)), 4.0)
	if target:
		draw_line(Vector2.ZERO, target.position - position, Color(1, 0.6, 0.3, 0.15), 1.0)
