## Player — movement, auto-attack, damage, death and levels, following update.js (player block),
## combat.js (playerAttack) and net.js (hurtPlayer, gainXp).
## Until stage 3 gives a class, the hero swings the web build's fallback weapon (sword) and wears the
## warrior tier-1 picture. Drawing follows classes.js clsSpriteDraw; without a picture it falls back to shapes.
class_name Player
extends Node2D

var game: Node
var world: WorldMap

var hp := Rules.P_HP
var max_hp := Rules.P_HP      # p.max (grows +12 per level)
var dmg := Rules.P_DMG        # p.dmg (grows +2 per level)
var spd := Rules.P_SPD
var lvl := 1
var xp := 0.0
var weapon_cls := "sword"     # set from the class weapon line in stage 3
var cd := 0.0
var atk_t := 0.0              # swing animation timer
var face := PI / 2.0
var moving := false
var dead := 0.0               # seconds until respawn
var wake := 0.0               # fade-in after respawn (art.js)
var target: Enemy
var cls := "warrior"          # class id (classes.json); stage 3 sets it from the pick screen
var tier := 1                 # promotion tier 1–3 → which picture
var dir := 1                  # 1 faces right, -1 faces left
var hurt_t := 0.0             # white flash after a hit
var _now := 0.0               # ms clock for the walk bob, like the web's performance.now()


func _ready() -> void:
	# the pictures are ~210 px tall drawn at 68 px: smooth filtering with mipmaps keeps them clean
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func step(dt: float, phase: String) -> void:
	if dead > 0.0:
		dead -= dt
		if dead <= 0.0:
			_respawn()
	else:
		_move(dt)
		_auto_attack(dt)
		if phase == "day":
			hp = minf(pmax(), hp + 2.0 * dt)
	wake = maxf(0.0, wake - dt)
	hurt_t = maxf(0.0, hurt_t - dt)
	_now += dt * 1000.0
	# face left or right: by the walking direction, or by the aim when it is clearly sideways
	if moving or absf(cos(face)) > 0.2:
		dir = -1 if cos(face) < 0.0 else 1
	queue_redraw()


func pmax() -> float:
	return max_hp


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
	for e in game.enemies.get_children():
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
	var d := attack_power()
	e.hit(d)
	e.angry = 5.0
	cd = Rules.attack_cooldown(weapon_cls)
	atk_t = 0.18


## pAtk() without gear, buffs or class bonuses (those arrive with stages 3 and 5).
func attack_power() -> float:
	return dmg


## net.js hurtPlayer. Defense has no wood or stone to lose, so falling only costs time.
func hurt(d: float) -> void:
	if dead > 0.0:
		return
	hp -= d
	hurt_t = 0.15
	game.fx.float_text(position + Vector2(0, -18), "-" + str(roundi(d)), Color("#ff9a8a"))
	if hp <= 0.0:
		hp = 0.0
		dead = Rules.RESPAWN
		game.toast(Data.L3("으윽… 쓰러지고 말았어", "Ugh... you went down", "呜……你倒下了"), 3.2)


## Back next to the fire with 60 % HP (update.js).
func _respawn() -> void:
	dead = 0.0
	wake = 1.6
	hp = roundf(pmax() * 0.6)
	position = world.cell_center(world.free_cell_near(world.ci()))


## net.js gainXp: each level +12 max HP, +2 attack, full heal.
func gain_xp(n: float) -> void:
	xp += n
	while xp >= Rules.xp_need(lvl):
		xp -= Rules.xp_need(lvl)
		lvl += 1
		max_hp += 12.0
		dmg += 2.0
		hp = pmax()
		game.fx.float_text(position + Vector2(0, -34), Data.L3("레벨 업! Lv ", "LEVEL UP! Lv ", "升级！Lv ") + str(lvl), Color("#ffd27a"))
		game.toast(Data.L3("레벨 %d — 체력과 공격력이 올랐다", "Level %d — HP and attack went up", "等级 %d — 生命和攻击提升了") % lvl, 2.6)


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
		var i := world.idx(c.x, c.y)
		if c.x < 0 or c.y < 0 or c.x >= WorldMap.N or c.y >= WorldMap.N or world.rock[i] or world.twall[i]:
			return false
	return true


## Class name over the head (the web shows the player name; solo play has none, so the class tier name).
func display_name() -> String:
	var c: Dictionary = Data.get_table("classes").get(cls, {})
	var n: Array = c.get("n", [])
	return n[tier - 1] if n.size() >= tier else ""


func _draw() -> void:
	var tex := ClassArt.tex(cls, tier)
	if tex == null:
		_draw_shapes()
		return
	# classes.js clsSpriteDraw: feet at the hero's position + 13, bob while walking, lean in on attack
	var mv := moving and dead <= 0.0
	var w := tex.get_width() * ClassArt.SCALE
	var h := tex.get_height() * ClassArt.SCALE
	var bob := absf(sin(_now / 90.0)) * 2.2 if mv else sin(_now / 600.0) * 0.6
	var atk := minf(1.0, atk_t * 4.0) if atk_t > 0.0 else 0.0
	draw_set_transform(Vector2(0, 12), 0.0, Vector2(1, 4.0 / 12.0))
	draw_circle(Vector2.ZERO, 12, Color(0, 0, 0, 0.3))
	draw_set_transform(Vector2(dir * atk * 3.0, 13.0 - bob), dir * atk * 0.12,
		Vector2(-dir, 1.0 + (sin(_now / 90.0) * 0.02 if mv else 0.0)))
	var col := Color(1, 1, 1, 1.0 - wake / 1.6 * 0.7)
	if dead > 0.0:
		col.a = 0.35
	elif hurt_t > 0.0:
		col = Color(1.8, 1.8, 1.8, col.a)     # brightness(1.8)
	draw_texture_rect(tex, Rect2(-w / 2.0, -h, w, h), false, col)
	draw_set_transform(Vector2.ZERO)
	if dead <= 0.0:
		var nm := display_name()
		if nm != "":
			var f := ThemeDB.fallback_font
			var y := 13.0 - minf(h, 64.0) - 4.0
			var tw := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			draw_string(f, Vector2(-tw / 2.0 + 1.0, y + 1.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0, 0.6))
			draw_string(f, Vector2(-tw / 2.0, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#ffe6a8"))


## Stage 1 placeholder shapes, used when the class picture cannot be read.
func _draw_shapes() -> void:
	if dead > 0.0:
		return
	var a := 1.0 - wake / 1.6 * 0.7
	var body := Color("#3a6ad8").lerp(Color.WHITE, 0.6) if hurt_t > 0.0 else Color("#3a6ad8")
	draw_circle(Vector2(0, 3), 11, Color(0, 0, 0, 0.3 * a))
	draw_circle(Vector2.ZERO, 11, Color(body, a))
	draw_circle(Vector2(0, -4), 6, Color(Color("#f0d0a8"), a))
	draw_line(Vector2.ZERO, Vector2.from_angle(face) * 16, Color(Color("#f0eedf"), a), 2.0)
	if atk_t > 0.0:
		var k := 1.0 - atk_t / 0.18
		var a0 := face - 1.0 + k * 0.6
		draw_arc(Vector2.ZERO, 22, a0, a0 + 1.4, 12, Color(1, 1, 0.85, 0.9 * (1.0 - k)), 4.0)
