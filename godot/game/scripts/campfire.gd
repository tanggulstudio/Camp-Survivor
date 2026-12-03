## Campfire — the core the hero defends, drawn from the web's campfire picture (sprites.js drawCoreArt).
## Day: heals 2 HP/s (update.js). Night: shoots a fire bolt at the nearest monster within 5.5 tiles every 0.9 s
## (nights.js coreTick). Dawn: +8 max HP and heals 30 % of max (defense.js dawn). At 0 HP the run ends.
class_name Campfire
extends Node2D

signal destroyed

const SHOOT_R := 5.5
var game: Node
var hp := Rules.CORE_HP
var max_hp := Rules.CORE_HP
var core_lv := 1
var hit_flash := 0.0
var _t := 0.0
var _shoot_t := 0.0


func hurt(d: float) -> void:
	if hp <= 0.0:
		return
	hp -= d
	hit_flash = 0.25
	if game:
		game.sfx.play("alarm")
	if game:
		game.fx.float_text(position + Vector2(0, -24), "-" + str(roundi(d)), Color("#ffb27a"))
	if hp <= 0.0:
		hp = 0.0
		if game and game.nights.try_phoenix():
			return
		destroyed.emit()


## How many bolts per volley (nights.js: 1 + ⌊(coreLv−1)/2⌋ + ⌊bless/3⌋).
func volley() -> int:
	return 1 + (core_lv - 1) / 2


func step(dt: float, phase: String, day: int) -> void:
	_t += dt
	hit_flash = maxf(0.0, hit_flash - dt)
	if phase == "day":
		hp = minf(max_hp, hp + 2.0 * dt)
	elif phase == "night":
		_shoot_t -= dt
		if _shoot_t <= 0.0:
			_shoot(day)
	queue_redraw()


func _shoot(day: int) -> void:
	var near: Array = []
	for e in game.enemies.get_children():
		# the web never sets e.burrow on night burrowers, so digging ones are fair targets too
		if e is Enemy and not e.dead and not e.wild and e.position.distance_to(position) < SHOOT_R * WorldMap.T:
			near.append(e)
	if near.is_empty():
		_shoot_t = 0.3
		return
	_shoot_t = 0.9
	near.sort_custom(func(a, b): return a.position.distance_to(position) < b.position.distance_to(position))
	var shot := near.slice(0, volley())
	for e in shot:
		game.shots.fire_bolt(position + Vector2(0, -18), e, Rules.core_dmg(day, core_lv))
	# Golden Ember: every bolt the campfire shoots pays gold
	if game.nights.aug_n("goldfire") > 0:
		var g: int = shot.size() * Meta.q("goldfire")
		game.gold += g
		game.fx.float_text(position + Vector2(0, -44), "+%dG" % g, Color("#ffd23a"))


func dawn_grow() -> void:
	max_hp += 8.0
	hp = minf(max_hp, hp + max_hp * 0.3)


## A flame tongue (art.js artFlame): two quadratic curves from the base corners up to the tip.
func _flame(cx: float, by: float, w: float, h: float, col: Color) -> void:
	var pts := PackedVector2Array()
	var n := 8
	for k in n + 1:
		var u := float(k) / n
		pts.append(_q(Vector2(cx - w, by), Vector2(cx - w * 0.85, by - h * 0.6), Vector2(cx, by - h), u))
	for k in range(1, n + 1):
		var u := float(k) / n
		pts.append(_q(Vector2(cx, by - h), Vector2(cx + w * 0.85, by - h * 0.6), Vector2(cx + w, by), u))
	draw_colored_polygon(pts, col)


static func _q(a: Vector2, c: Vector2, b: Vector2, u: float) -> Vector2:
	return a.lerp(c, u).lerp(c.lerp(b, u), u)


func _draw() -> void:
	# sprites.js drawCoreArt: warm glow, the campfire picture breathing a little, three flame layers on top
	# days.js / sprites.js: the campfire picture grows with the camp level (img/core/1–5)
	var lv: int = game.days.town if game != null and game.days != null else 1
	var im := SpriteArt.tex("core/%d" % lv)
	var cw: float = [62.0, 58.0, 74.0, 72.0, 74.0, 80.0][lv] if lv <= 5 else 62.0
	if im == null:
		im = SpriteArt.tex("b/core")
		cw = 62.0
	if im != null:
		var f := 1.0 + sin(Time.get_ticks_msec() / 90.0) * 0.08
		for k in 6:
			var rr := 46.0 * (1.0 - k / 6.0)
			draw_circle(Vector2(0, -4), rr, Color(1.0, 0.62 + 0.05 * k, 0.25 + 0.03 * k, 0.32 * f / 6.0))
		var w := cw
		var h := w * im.get_height() / im.get_width()
		draw_set_transform(Vector2(0, 14), 0.0, Vector2(1, 0.97 + 0.03 * f))
		draw_texture_rect(im, Rect2(-w / 2.0, -h, w, h), false)
		draw_set_transform(Vector2.ZERO)
		if lv >= 5:
			return
		var fh := 10.0 + 8.0 * f
		var fl := hit_flash * 2.0
		_flame(0, -1, 6.5, fh, Color("#ff8a2a").lerp(Color.WHITE, fl))
		_flame(0, -1, 4.4, fh * 0.75, Color("#ffc24a").lerp(Color.WHITE, fl))
		_flame(0, -1, 2.4, fh * 0.5, Color("#fff2b0"))
		return
	for k in 4:
		draw_circle(Vector2.ZERO, 70.0 - k * 14.0, Color(1.0, 0.55, 0.2, 0.05 + k * 0.03))
	for k in 8:
		var a := k * TAU / 8.0
		draw_circle(Vector2(cos(a), sin(a)) * 13.0, 4.5, Color("#7d7a70"))
	draw_line(Vector2(-10, 6), Vector2(10, -2), Color("#7a4d2a"), 5.0)
	draw_line(Vector2(-10, -2), Vector2(10, 6), Color("#8a5a32"), 5.0)
	var f := 1.0 + 0.12 * sin(_t * 11.0) + 0.06 * sin(_t * 23.0)
	f *= 0.6 + 0.4 * clampf(hp / max_hp, 0.0, 1.0)
	var c1 := Color("#ff7a2a").lerp(Color.WHITE, hit_flash * 2.0)
	draw_colored_polygon(PackedVector2Array([Vector2(-9, 2), Vector2(0, -24 * f), Vector2(9, 2)]), c1)
	draw_colored_polygon(PackedVector2Array([Vector2(-5, 2), Vector2(0, -14 * f), Vector2(5, 2)]), Color("#ffd27a"))
