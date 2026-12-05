## Player — movement, auto-attack, damage, death and levels, following update.js (player block),
## combat.js (playerAttack) and net.js (hurtPlayer, gainXp).
## The class (class_sys.gd) sets the weapon line, the stat multipliers and the picture: drawing follows
## classes.js clsSpriteDraw (forms and tier auras from drawPlayer); without a picture it falls back to shapes.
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

var cd := 0.0
var atk_t := 0.0              # swing animation timer
var strike := Strike.new()     # wind-up → swing → follow-through (strike.gd); the blow lands after the wind-up
var _st_tg: Enemy = null
var _st_wc := ""
var _period := 0.5             # the last time between attacks, so the motion fits fast attack speeds
var _swings := 0               # melee: every third is a big overhead smash
var _st_face := 0.0            # where the attack aims (walking does not turn the hero away from it)
var _aim_t := 0.0              # while > 0 the hero faces _st_face
var face := PI / 2.0
var moving := false
var dead := 0.0               # seconds until respawn
var wake := 0.0               # fade-in after respawn (art.js)
var target: Enemy
var cls := "warrior"          # class id (classes.json); stage 3 sets it from the pick screen
var tier := 1                 # promotion tier 1–3 → which picture
var dir := 1                  # 1 faces right, -1 faces left
var hurt_t := 0.0             # white flash after a hit
var hide_t := 0.0             # assassin "shroud": monsters don't go for this hero while > 0 (class_sys on_kill)
var chill := 0.0              # frozen by a snowfield yeti or a curse: 40 % slower while > 0
var wind_day := -1            # Ember Altar "Second Wind": the round it was used
var _now := 0.0               # ms clock for the walk bob, like the web's performance.now()
var mo := Motion.new()        # turning, steps, lean, breath, dust and afterimages (motion.gd)
var vel := Vector2.ZERO       # smoothed walking velocity: starts and stops ease in and out
var _dead_t := 0.0            # seconds since falling (the body melts away first)


func _ready() -> void:
	# the pictures are ~210 px tall drawn at 68 px: smooth filtering with mipmaps keeps them clean
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


## Monsters leave this hero alone: down, or hidden by the assassin's shroud.
func unseen() -> bool:
	return dead > 0.0 or hide_t > 0.0


func step(dt: float, phase: String) -> void:
	hide_t = maxf(0.0, hide_t - dt)
	modulate.a = 0.45 if hide_t > 0.0 else 1.0
	if dead > 0.0:
		dead -= dt
		_dead_t += dt
		if dead <= 0.0:
			_respawn()
	else:
		_dead_t = 0.0
		_move(dt)
		_auto_attack(dt)
		var rg: float = game.gear.sum("regen")
		if rg > 0.0:
			hp = minf(pmax(), hp + rg * dt)
		# Giant's Blood: 1 % of max HP a second per copy (more with codex levels)
		var gb: int = game.nights.aug_n("giant")
		if gb > 0 and hp < pmax():
			hp = minf(pmax(), hp + pmax() * 0.01 * Meta.m("giant") * gb * dt)
		if phase == "day":
			hp = minf(pmax(), hp + 2.0 * dt)
	wake = maxf(0.0, wake - dt)
	hurt_t = maxf(0.0, hurt_t - dt)
	chill = maxf(0.0, chill - dt)
	_now += dt * 1000.0
	# face left or right: by the walking direction, or by the aim when it is clearly sideways
	_aim_t = maxf(0.0, _aim_t - dt)
	if _aim_t > 0.0:
		# attacking: look at the target, even while walking away from it
		if absf(cos(_st_face)) > 0.05:
			dir = -1 if cos(_st_face) < 0.0 else 1
	elif moving or absf(cos(face)) > 0.2:
		dir = -1 if cos(face) < 0.0 else 1
	mo.step(position, dt, float(-dir), pspd(), game.fx if game and dead <= 0.0 else null)
	queue_redraw()


## pMax: (base + weapon HP + gear HP) × class passives / forms.
func pmax() -> float:
	var v := roundf(max_hp + game.cls.weapon_hp() + game.gear.sum("hp"))
	# engine.js pMax: Ember Altar "Hardy Body" +8 % a level, challenge rule Glass Cannon ×0.6
	return roundf(v * game.cls.max_mul() * (1.0 + 0.08 * Meta.mlv("body")) * (0.6 if Meta.has_mut("glass") else 1.0))


## pSpd and pDef with the class wrappers.
func pspd() -> float:
	return spd * (1.0 + game.gear.sum("spd")) * game.cls.spd_mul() * (1.0 + 0.03 * Meta.mlv("speed")) * (0.6 if chill > 0.0 else 1.0)


func pdef() -> float:
	return game.gear.sum("def") + game.cls.def_add()


func _move(dt: float) -> void:
	var m := Controls.move_vector()
	var want := m * pspd() if m.length() > Controls.DEADZONE else Vector2.ZERO
	# speed up and slow down over about a tenth of a second instead of jumping
	vel = vel.lerp(want, 1.0 - exp(-(16.0 if want != Vector2.ZERO else 20.0) * dt))
	moving = vel.length() > 8.0
	if not moving:
		vel = Vector2.ZERO if want == Vector2.ZERO else vel
		return
	if want != Vector2.ZERO:
		face = m.angle()
	var nx := position.x + vel.x * dt
	var ny := position.y + vel.y * dt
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
	if strike.step(dt):
		_land_strike()
	var wc: String = game.cls.weapon_cls()
	if target and td < Rules.attack_range_tiles(wc) * WorldMap.T and cd <= 0.0 and not (strike.active() and not strike.fired):
		_begin_strike(target, wc)


## The attack's style for my class (a shifter in a beast form claws).
func atk_style() -> String:
	var cs: ClassSys = game.cls
	if cs.in_form():
		return "claw"
	return Strike.style_of(cs.cls)


## Wind-up: turn to the target and lean back (a spell's circle lights up at the feet); nothing is hit yet.
func _begin_strike(e: Enemy, wc: String) -> void:
	face = (e.position - position).angle()
	_st_face = face
	_st_tg = e
	_st_wc = wc
	# turn to the target at once (no slow turn in the middle of a blow)
	if absf(cos(face)) > 0.05:
		dir = -1 if cos(face) < 0.0 else 1
		mo.want = float(-dir)
		mo.flip = float(-dir)
	cd = 99.0
	strike.start(atk_style(), _period)
	_aim_t = Strike.FULL * strike.sc + 0.25
	if strike.style == "magic":
		game.fx.mcircle(self, Strike.col_of(game.cls.cls), strike.windup() + Strike.S * strike.sc)


## The swing: the blow lands now (the old instant attack), with its trail, and the cooldown counts from the start.
func _land_strike() -> void:
	var e := _st_tg
	if e == null or not is_instance_valid(e) or e.dead:
		e = target
	if e == null or not is_instance_valid(e) or e.dead:
		cd = 0.05
		return
	_st_face = (e.position - position).angle()
	_aim_t = Strike.FULL * strike.sc + 0.25
	game.phit = true
	_attack(e, _st_wc)
	game.cls.after_attack(e, _st_wc)
	game.phit = false
	_period = maxf(0.1, cd)
	cd = maxf(0.0, cd - strike.windup())
	_swing_fx(e)


## combat feel by style: slash arcs (and a smash every third melee blow), claw marks, notes, a spark at the hand.
func _swing_fx(e: Enemy) -> void:
	var cs: ClassSys = game.cls
	var hand := position + Vector2(0, -10) + Vector2.from_angle(face) * 12.0
	match strike.style:
		"melee":
			_swings += 1
			var bers := cs.cls == "berserker"
			game.fx.arc(position + Vector2(0, -8), face, 40.0 if bers else 30.0, "slash_red" if bers else "slash_white", 0.2 if bers else 0.17)
			if _swings % 3 == 0:
				game.fx.pop(e.position + Vector2(0, 6), "ground_crack", 60.0 if bers else 48.0, 0.45)
				game.fx.smoke(e.position, 4)
				game.shake(4 if bers else 3)
				game.sfx.play("thud", e.position)
		"claw":
			game.fx.pop(e.position + Vector2(0, -10), "claw", 44.0, 0.3, face + 0.6)
		"note":
			game.fx.pop(position + Vector2(0, -22), "notes", 34.0, 0.45)
			game.fx.ring(position, 46.0, Strike.col_of(cs.cls), 0.35)
		"magic":
			game.fx.pop(hand, "spark", 22.0, 0.16)
		"throw":
			if cs.cls == "goldking":
				# the gold collector's blows are coins thrown from the hand
				game.fx.toss(hand, e.position + Vector2(0, -8), "coin", 0.12)
				game.fx.after_throw(e.position + Vector2(0, -8), face, "coin")



## combat.js playerAttack, by the class weapon's kind.
func _attack(e: Enemy, wc: String) -> void:
	face = (e.position - position).angle()
	var T := WorldMap.T
	var from := position + Vector2(0, -6)
	# combat.js: bows, stars and boomerangs shoot, staves and books cast, the rest swing; hammers shake
	game.sfx.play("shoot" if wc in ["bow", "star", "boom"] else "magic" if wc in ["staff", "book"] else "swing")
	if wc == "hammer":
		game.shake(4)
	match wc:
		"bow":
			game.shots.shoot(from, e, attack_power(), "parrow")
			cd = 0.6
			atk_t = 0.12
		"book":
			game.shots.shoot(position + Vector2(0, -8), e, attack_power() * 0.7, "pbolt", {"look": Strike.look_of(game.cls.cls)})
			cd = 0.8
			atk_t = 0.15
		"staff":
			game.shots.shoot(position + Vector2(0, -8), e, attack_power(), "pbolt", {"look": Strike.look_of(game.cls.cls)})
			cd = 0.85
			atk_t = 0.15
		"star":
			game.shots.shoot(from, e, attack_power(), "star", {"sp": 560.0, "look": Strike.look_of(game.cls.cls)})
			cd = 0.45
			atk_t = 0.1
		"boom":
			game.shots.shoot(from, e, attack_power(), "boom", {"left": 3, "sp": 380.0, "look": Strike.look_of(game.cls.cls)})
			cd = 1.1
			atk_t = 0.15
		"lance":
			var d := attack_power()
			var dir := Vector2.from_angle(face)
			var len := 2.6 * T
			for o in game.live_enemies():
				var dv: Vector2 = o.position - position
				var al := dv.dot(dir)
				if al > 0.0 and al < len + o.r and absf(dv.cross(dir)) < 0.6 * T + o.r:
					o.hit(d)
					game.player_hit(o, d)
			game.fx.thrust(position, face, len, 0.18)
			cd = 0.6
			atk_t = 0.18
		"hammer":
			var d := attack_power() * 1.2
			var c := e.position
			var R := 1.3 * T
			for o in game.live_enemies():
				var dd: float = o.position.distance_to(c)
				if dd < R + o.r:
					o.hit(d)
					game.player_hit(o, d)
					o.stun = maxf(o.stun, 0.8)
					if dd > 1.0:
						o.position += (o.position - c) / dd * 16.0
			game.fx.ring(c, R, Color("#e8d8b0"), 0.3)
			cd = 1.0
			atk_t = 0.22
		_:
			var d := attack_power()
			e.hit(d)
			game.player_hit(e, d)
			cd = 0.42
			atk_t = 0.18
	e.angry = 5.0


## pAtk: (base + class weapon) × class multipliers (tier, passives, greed / fury, buffs, forms, skill power).
func attack_power() -> float:
	# engine.js pAtk: Glass Cannon ×1.5, Ember Altar "Keen Edge" +6 % a level
	return (dmg + game.cls.weapon_atk() + game.gear.sum("atk")) * game.cls.atk_mul() * (1.5 if Meta.has_mut("glass") else 1.0) * (1.0 + 0.06 * Meta.mlv("blade"))


## net.js hurtPlayer. Defense has no wood or stone to lose, so falling only costs time.
func hurt(d: float) -> void:
	if dead > 0.0:
		return
	# assassin: a chance to dodge the blow entirely
	var dg: float = game.cls.pv("dodge")
	if dg > 0.0 and randf() * 100.0 < dg:
		game.fx.float_text(position + Vector2(0, -18), Data.L3("회피", "Dodge", "闪避"), Color("#c8d0ff"))
		return
	hurt_t = 0.14
	d *= game.cls.hurt_mul() * game.days.hurt_mul()
	d *= 100.0 / (100.0 + pdef() * 8.0) * (1.0 - game.gear.sum("dr"))
	hp -= d
	game.relics.on_hurt(d)
	# net.js hurtPlayer: the hurt sound, and a shake for big hits
	game.sfx.play("hurt")
	if d > 15.0:
		game.shake(minf(9.0, d / 5.0))
	game.fx.float_text(position + Vector2(0, -18), "-" + str(roundi(d)), Color("#ff9a8a"))
	# net.js hurtPlayer: Ember Altar "Second Wind" — once a round, a fatal blow leaves 30 % HP
	if hp <= 0.0 and Meta.mlv("wind") > 0 and wind_day != game.director.day:
		wind_day = game.director.day
		hp = roundf(pmax() * 0.3)
		game.fx.burst(position, Color("#ffb04a"), 22)
		game.fx.ring(position, WorldMap.T * 1.4, Color("#ffd27a"), 0.5)
		game.sfx.play("upgrade")
		game.toast(Data.L3("두 번째 숨! 불씨의 힘으로 버텨 냈어요 (오늘은 더 못 써요)", "Second Wind! The embers kept you standing (used up for today)", "第二口气！余烬之力让你撑住了（今天不能再用）"), 2.8)
		return
	if hp <= 0.0 and not game.tower.active() and game.relics.save_me():
		return
	if hp <= 0.0 and game.tower.active():
		# net.js: falling in the tower only throws you out, at half HP
		hp = roundf(pmax() * 0.5)
		game.tower.leave(Data.L3("으윽… %d층에서 탑 밖으로 밀려났다 · 최고 기록 %d층" % [game.tower.flr, game.tower.best],
			"Ugh... thrown out of the tower on floor %d · best %d" % [game.tower.flr, game.tower.best],
			"呜……在第%d层被赶出了塔 · 最高纪录 %d层" % [game.tower.flr, game.tower.best]))
		return
	if hp <= 0.0:
		hp = 0.0
		dead = Rules.RESPAWN
		game.sfx.play("death")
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
		game.sfx.play("level")
		game.fx.burst(position + Vector2(0, -6), Color("#ffd27a"), 18)
		game.shake(3)
		game.fx.pillar(self)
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
		if c.x < 0 or c.y < 0 or c.x >= WorldMap.N or c.y >= WorldMap.N or world.rock[i] or world.twall[i] or (world.bsolid[i] and world.solid[i]):
			return false
	return true


## Class name over the head (the web shows the player name; solo play has none, so the class tier name).
func display_name() -> String:
	var c: Dictionary = Data.get_table("classes").get(cls, {})
	var n: Array = c.get("n", [])
	return n[tier - 1] if n.size() >= tier else ""


func _draw() -> void:
	var cs: ClassSys = game.cls if game else null
	if cs and cs.cls != "" and dead <= 0.0:
		# promoted heroes stand on a ring of their class colour (classes.js drawPlayer)
		if tier >= 2:
			var a := 0.25 + 0.12 * sin(_now / 300.0)
			draw_set_transform(Vector2(0, 11), 0.0, Vector2(16 + tier * 2, 6 + tier))
			draw_arc(Vector2.ZERO, 1.0, 0, TAU, 32, Color(cs.col(), a), (3.0 if tier >= 3 else 2.0) / 7.0)
			draw_set_transform(Vector2.ZERO)
		if cs.in_form():
			_draw_form(cs.form["k"])
			return
	var tex := ClassArt.tex(cls, tier)
	if tex == null:
		_draw_shapes()
		_draw_buffs(cs)
		return
	# classes.js clsSpriteDraw: feet at the hero's position + 13, bob while walking, lean in on attack
	var mv := moving and dead <= 0.0
	var w := tex.get_width() * ClassArt.SCALE
	var h := tex.get_height() * ClassArt.SCALE
	var atk := minf(1.0, atk_t * 4.0) if atk_t > 0.0 else 0.0
	if dead <= 0.0 and cs and cs.cls != "":
		# Ember Altar aura colour at the feet (classes.js clsSpriteDraw)
		var ac := Meta.aura_col(cs.col())
		var pu := 0.75 + 0.25 * sin(_now / 380.0)
		draw_set_transform(Vector2(0, 12), 0.0, Vector2(1, 8.0 / 22.0))
		for k in 3:
			draw_circle(Vector2.ZERO, 22.0 - k * 6.0, Color(ac, (0.18 + 0.12 * k) * pu))
		draw_arc(Vector2.ZERO, 17, 0, TAU, 32, Color(ac, 0.55 * pu), 1.5)
		draw_set_transform(Vector2.ZERO)
	var _mv_unused := mv
	# the shadow follows the body and shrinks while it is up in the air
	draw_set_transform(Vector2(mo.off.x, 12), 0.0, Vector2(mo.shadow, 4.0 / 12.0 * mo.shadow))
	draw_circle(Vector2.ZERO, 12, Color(0, 0, 0, 0.3))
	# afterimages while dashing
	for g in mo.trail:
		draw_set_transform(g["p"] - position + Vector2(0, 13), mo.rot, Vector2(mo.sx, mo.sy))
		draw_texture_rect(tex, Rect2(-w / 2.0, -h, w, h), false, Color(0.8, 0.9, 1.3, g["a"] * 0.5))
	# motion.gd: turn, step bounce, sway, lean, breath; an attack lunges forward, a hit rocks back
	var hk := clampf(hurt_t / 0.2, 0.0, 1.0)
	# strike.gd: lean back, lunge and turn toward the target, spring back
	var pz := strike.pose()
	var fw := Vector2.from_angle(_st_face) * float(pz["f"])
	var lx := fw.x - dir * hk * 3.0
	var rr := mo.rot + dir * float(pz["rot"]) - dir * hk * 0.18
	var sy := mo.sy * float(pz["sy"])
	var _atk_unused := atk
	var col := Color(1, 1, 1, 1.0 - wake / 1.6 * 0.7)
	if dead > 0.0:
		# falling: the body melts down and fades in half a second, then a faint ghost waits for the respawn
		var k := minf(1.0, _dead_t / 0.5)
		col = Color(1.0 + k, 1.0 + k * 0.6, 1.0, 1.0 - k * 0.8)
		sy *= 1.0 - k * 0.6
	elif hurt_t > 0.0:
		col = Color(1.8, 1.8, 1.8, col.a)     # brightness(1.8)
	draw_set_transform(Vector2(lx, 13.0 + fw.y * 0.5 - float(pz["up"])) + mo.off, rr, Vector2(mo.sx * float(pz["sx"]), sy))
	draw_texture_rect(tex, Rect2(-w / 2.0, -h, w, h), false, col)
	draw_set_transform(Vector2.ZERO)
	# no name over my own hero (friends see it on their screens); only a worn title, small, in the name tag colour
	if dead <= 0.0 and Meta.title != "" and game != null and not game.net.is_client():
		var f := ThemeDB.fallback_font
		var y := 13.0 - minf(h, 64.0) - 4.0
		var tt := "「" + Achievements.name_of(Meta.title) + "」"
		var ttw := f.get_string_size(tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
		draw_string(f, Vector2(-ttw / 2.0 + 1.0, y + 1.0), tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0, 0, 0, 0.6))
		draw_string(f, Vector2(-ttw / 2.0, y), tt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Meta.tag_col())
	_draw_buffs(cs)


func _draw_buffs(cs: ClassSys) -> void:
	if cs == null or dead > 0.0:
		return
	if cs.buf("rage") or cs.buf("rag"):
		draw_circle(Vector2(0, -6), 18, Color(1.0, 0.23, 0.16, 0.3))
	if cs.buf("guard"):
		draw_arc(Vector2(0, -6), 17, 0, TAU, 32, Color(0.62, 0.85, 1.0, 0.35), 2.0)


## classes.js dDrawForm: wolf, bear, dragon and the primal beast, drawn from ellipses.
func _draw_form(k: String) -> void:
	var b := sin(_now / 90.0) * 1.5 if moving else 0.0
	var f := -1.0 if cos(face) < 0.0 else 1.0
	var s := 1.3 if k == "primal" else 1.0
	var E := func(x: float, y: float, rx: float, ry: float, c: Color) -> void:
		draw_set_transform(Vector2(x * f, y) * s, 0.0, Vector2(rx, ry) * s)
		draw_circle(Vector2.ZERO, 1.0, c)
		draw_set_transform(Vector2.ZERO)
	E.call(0, 12 / s, 13 if k == "wolf" else 17, 4.5, Color(0, 0, 0, 0.3))
	match k:
		"bear":
			E.call(0, b, 15, 12, Color("#6a4a2a"))
			E.call(10, -9 + b, 8, 7, Color("#7a5a34"))
			E.call(6, -15 + b, 3, 3, Color("#6a4a2a"))
			E.call(13, -15 + b, 3, 3, Color("#6a4a2a"))
			E.call(16, -8 + b, 3, 2.4, Color("#3a2a1a"))
			E.call(12, -10 + b, 1.1, 1.1, Color("#111111"))
			for x in [-9, -3, 4, 10]:
				E.call(x, 10, 3, 3.5, Color("#5a3a20"))
		"wolf":
			E.call(-2, b, 13, 7, Color("#8a8a92"))
			E.call(11, -7 + b, 6, 5, Color("#9a9aa4"))
			draw_colored_polygon(PackedVector2Array([Vector2(8 * f, -11 + b), Vector2(10 * f, -17 + b), Vector2(13 * f, -11 + b)]), Color("#9a9aa4"))
			E.call(16, -6 + b, 3, 2, Color("#5a5a62"))
			E.call(12, -8 + b, 1, 1, Color("#ffd23a"))
			draw_line(Vector2(-14 * f, -2 + b), Vector2(-18 * f, -14), Color("#8a8a92"), 3.0)
			for x in [-9, -4, 4, 9]:
				E.call(x, 8, 2, 4, Color("#7a7a82"))
		"primal":
			E.call(-2, -1 + b, 14, 9, Color("#a8783a"))
			E.call(-4, -6 + b, 9, 8, Color("#c89a4a"))
			E.call(11, -8 + b, 7, 6, Color("#b8884a"))
			E.call(17, -7 + b, 3, 2.2, Color("#4a2a10"))
			E.call(13, -9 + b, 1.1, 1.1, Color("#ff4a2a"))
			for x in [-9, -4, 4, 9]:
				E.call(x, 8, 2.4, 4, Color("#8a5a2a"))
		"dragon":
			var w := sin(_now / 120.0) * 0.5
			for sd in [-1.0, 1.0]:
				var r: float = sd * 0.2 + w * sd * 0.4
				draw_colored_polygon(PackedVector2Array([Vector2(0, -6).rotated(r) * Vector2(f, 1), Vector2(-18, -24).rotated(r) * Vector2(f, 1),
					Vector2(-6, -8).rotated(r) * Vector2(f, 1)]), Color("#8a2a2a"))
			E.call(0, b, 13, 9, Color("#c0392b"))
			E.call(12, -10 + b, 7, 5.5, Color("#d04a3a"))
			E.call(18, -9 + b, 3, 2, Color("#7a1a1a"))
			E.call(13, -12 + b, 1.2, 1.2, Color("#ffd23a"))
			draw_line(Vector2(-12 * f, 2 + b), Vector2(-24 * f, -2), Color("#c0392b"), 4.0)
	var fr := hp / maxf(1.0, pmax())
	draw_rect(Rect2(-14, -30, 28, 3), Color(0, 0, 0, 0.5))
	draw_rect(Rect2(-14, -30, 28 * fr, 3), Color("#8ae07a"))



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
