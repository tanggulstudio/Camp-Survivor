## Enemy — stats from data/enemies.json. Stage 1: walks straight at the campfire and hits it.
## Round waves, lanes and path finding (NavigationServer2D) come in stage 2.
class_name Enemy
extends Node2D

signal died(e: Enemy)

var t := "goblin"
var hp := 1.0
var max_hp := 1.0
var dmg_mul := 1.0
var spd := 50.0
var r := 10.0
var cd := 0.0
var hurt_t := 0.0
var dead := false
var stats := {}
var target: Campfire


func setup(type: String, day: int, core: Campfire) -> void:
	t = type
	stats = Data.enemy(type)
	var d: Dictionary = Rules.DIFF["normal"]
	var m := Rules.enemy_hp_mul(day, d["hp"])
	max_hp = float(stats.get("hp", 30)) * m
	hp = max_hp
	dmg_mul = Rules.enemy_dmg_mul(day, d["dmg"])
	spd = float(stats.get("spd", 50)) * randf_range(0.9, 1.1)    # web: spd*(.9+rand*.2)
	r = float(stats.get("r", 10))
	cd = randf()
	target = core


func hit(d: float) -> void:
	if dead:
		return
	hp -= d
	hurt_t = 0.12
	if hp <= 0.0:
		dead = true
		died.emit(self)


func _process(dt: float) -> void:
	dt = minf(dt, Rules.MAX_DT)
	hurt_t = maxf(0.0, hurt_t - dt)
	if dead or target == null:
		return
	var to := target.position - position
	var reach := r + 18.0
	if to.length() > reach:
		position += to.normalized() * spd * dt
	else:
		cd -= dt
		if cd <= 0.0:
			cd = float(stats.get("cd", 1))
			target.hurt(float(stats.get("bdmg", 5)) * dmg_mul)
	queue_redraw()


func _draw() -> void:
	var body := Color("#5f8a3a") if t == "goblin" else Color("#8a7a6a")
	if hurt_t > 0.0:
		body = Color.WHITE
	draw_circle(Vector2(0, 2), r, Color(0, 0, 0, 0.3))
	draw_circle(Vector2.ZERO, r, body)
	draw_circle(Vector2(-3, -2), 1.8, Color("#ffe08a"))
	draw_circle(Vector2(3, -2), 1.8, Color("#ffe08a"))
	if hp < max_hp:
		var w := r * 2.2
		draw_rect(Rect2(-w / 2, -r - 8, w, 3), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-w / 2, -r - 8, w * maxf(0.0, hp / max_hp), 3), Color("#e0573f"))
