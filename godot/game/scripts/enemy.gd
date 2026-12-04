## Enemy — a night raider, following update.js updEnemy (non-wild monsters) and engine.js makeEnemy.
## Stats come from data/enemies.json. Kinds with their own moves: bat (flies straight), burrower (digs to the fire),
## archer (shoots from 4.5 tiles). Everyone else follows the path field to the campfire, hits the hero when
## touching, hits the fire when next to it, and chases the hero inside its aggro range (+4 tiles while angry).
## Wild monsters (forest lords, summoning totems) keep to their home instead (combat.js wildAI).
## Gold thieves and totems take only 10 % from anything but the hero's own hits (nights.js PHIT).
class_name Enemy
extends Node2D

signal died(e: Enemy)

var game: Node                 # main.gd: player, core, world, enemy arrows
var t := "goblin"
var st := {}                   # enemies.json row
var hp := 1.0
var max_hp := 1.0
var m := 1.0                   # damage multiplier (web e.m)
var spd := 50.0
var r := 10.0                  # body radius from the table (hit tests use this, not the drawn size)
var sz := 1.0                  # drawn size (elites 1.35, awakened 1.12)
var cd := 0.0
var hurt_t := 0.0
var face := 0.0
var angry := 0.0
var poison := 0.0
var slow := 0.0
var stun := 0.0
var bleed_t := 0.0             # throwing-star bleed (net.js arrowHit 'star')
var bleed_d := 0.0             # bleed damage per second
var dead := false
var elite := false
var traits: Array[String] = [] # elite traits (EnemyTraits): shield, blast, fast, split, leech, curse
var shield := 0.0              # "shield": what is left of it
var shield_max := 0.0
var shield_t := 0.0            # seconds since the shield last took a hit
var shield_back := false       # it came back once already
var beh := ""                  # the region move (EnemyTraits): pool, charge, breath, freeze, blink
var beh_t := 2.0               # seconds to the next move
var beh_cd := 3.0              # seconds to the next curse
var cast_t := 0.0              # aiming / breathing: stands still
var dash_t := 0.0              # charging
var dash_hit := false
var night_boss := false
var awak := false
var dig := true                # burrower still underground
var wild := false              # stays near home (hx, hy), never raids the fire
var home := Vector2.ZERO
var _wp := Vector2.INF         # wander point
var _wt := 0.0
var thief := false             # night task: runs for the fire and steals gold
var totem := false             # night task: summons goblins until broken
var small := false             # split goblin (Splitting Night)
var fb := ""                   # forest lord id (boar / wolf / toad / crystal)
var arena := false             # Challenge Tower monster: chases across the whole arena
var gatekeeper := false        # the tower's chief on every fifth floor
var fb_lv := 1
var fb_t := 0.0                # seconds to the next slam
var slam := {}                 # {p, t} while a slam is coming down
var sum_t := 0.0
var nid := 0                   # multiplayer: the monster's id on the host
var last_by := 0               # host: the friend who hit it last (0 = the host's side)
var puppet := false            # a friend's copy that only follows the host (net.gd)
var tp := Vector2.INF          # puppet: where the host has it
var sum_n := 0
var bounty := false            # days.js: today's wanted monster
var hunt := false              # trials.js: a hunting-ground monster
var trial := false             # trials.js: the "future self" duel
var duel := ""                 # events.gd: a duel opponent's name tag (drawn like the future self, in steel)
var tcls := ""
var ttier := 1
var mcd := -1.0                # days.js: next hit on a companion next to it
var _stop_ms := 0
var _pose := {}                # the last drawn picture, for the melt when it dies
var strike := Strike.new()     # wind-up → swing → follow-through; the blow (_pend) lands after the wind-up
var _pend := Callable()
var _kb := Vector2.ZERO        # drawn push-back from the last hit (decays)
var kdir := Vector2.RIGHT      # direction of the last hit (the killing blow throws the body this way)
# sprite motion (sprites.js): last drawn spot, step phase, moving 0–1, facing and the eased flip
var _spx := Vector2.INF
var _sph := 0.0
var _smv := 0.0
var _sdir := 1.0
var _sflip := INF


## engine.js makeEnemy + the Defense HP growth.
func setup(type: String, day: int, g: Node) -> void:
	game = g
	t = type
	st = Data.enemy(type)
	var d: Dictionary = Meta.dif()
	max_hp = float(st.get("hp", 30)) * Rules.enemy_hp_mul(day, d["hp"])
	hp = max_hp
	m = Rules.enemy_dmg_mul(day, d["dmg"])
	spd = float(st.get("spd", 50)) * randf_range(0.9, 1.1)
	r = float(st.get("r", 10))
	cd = randf()


func set_max(v: float) -> void:
	max_hp = v
	hp = v


## Damage from the hero, allies or the fire (net.js hitEnemyRaw), raised by the bestiary rank (+5 % each).
func hit(d: float) -> void:
	if dead:
		return
	if puppet:
		# net.js hitEnemy on a client: our bestiary bonus, then the host applies it
		d *= game.codex_mul(t)
		game.net.send_hit(self, d)
		hurt_t = 0.12
		game.sfx.play("hit", position)
		if game.dmg_nums:
			game.fx.float_text(position + Vector2(0, -14), str(roundi(d)), Color("#ffe6b8"))
		return
	var rh: int = game.net.remote_hitter if game.net else 0
	if rh != 0:
		last_by = rh
	else:
		d *= game.codex_mul(t)
		if game.phit:
			last_by = 0
	if (thief or totem) and not game.phit and rh == 0:
		d *= 0.1
	if shield > 0.0:
		d = EnemyTraits.soak(self, d)
		if d <= 0.0:
			hurt_t = 0.06
			if game.dmg_nums:
				game.fx.float_text(position + Vector2(0, -14), "0", Color("#9fd0ff"))
			return
	if rh == 0:
		game.stats.add(game.dmg_src, minf(d, maxf(0.0, hp)))
	hp -= d
	hurt_t = 0.12
	game.sfx.play("hit", position)
	# pushed a little along the blow, a few sparks where it landed
	var src: Vector2 = game.player.position
	if position.distance_to(src) > 6.0 * WorldMap.T:
		src = game.core.position
	kdir = (position - src).normalized() if position != src else Vector2.RIGHT
	var heavy := night_boss or awak or fb != "" or gatekeeper
	_kb = (_kb + kdir * (2.0 if heavy else 6.0)).limit_length(10.0)
	if game.on_screen(position):
		game.fx.pop(position + Vector2(0, -12) - kdir * 4.0, "spark", 16.0, 0.14, randf() * TAU)
	# the hero's own blows on a boss or lord stop the action for 2 frames (at most 4 times a second)
	if game.phit and (night_boss or awak or fb != "") and Time.get_ticks_msec() - _stop_ms > 250:
		_stop_ms = Time.get_ticks_msec()
		game.hit_stop(33)
	if game.dmg_nums:
		game.fx.float_text(position + Vector2(0, -14), str(roundi(d)), Color("#ffe6b8"))
	if hp <= 0.0:
		_die()


## Damage over time (poison) without a number popping up (update.js hitEnemyDot).
func hit_dot(d: float) -> void:
	if dead or puppet:
		return
	if shield > 0.0:
		d = EnemyTraits.soak(self, d)
	game.stats.add(game.dmg_src if game.dmg_src != "" else "dot", minf(d, maxf(0.0, hp)))
	hp -= d
	if hp <= 0.0:
		_die()


func _die() -> void:
	dead = true
	if game.net == null or game.net.remote_hitter == 0:
		game.stats.kill(game.dmg_src)
	if not puppet and not traits.is_empty():
		EnemyTraits.on_death(self)
	died.emit(self)


func step(dt: float) -> void:
	# net.js: with friends, monsters go for the nearest hero
	var p: Player = game.net.target_for(position)
	var core: Campfire = game.core
	var w: WorldMap = game.world
	cd -= dt
	hurt_t = maxf(0.0, hurt_t - dt)
	_kb = _kb.move_toward(Vector2.ZERO, 70.0 * dt)
	if strike.step(dt) and _pend.is_valid():
		var f := _pend
		_pend = Callable()
		if stun <= 0.0:
			f.call()
	if poison > 0.0:
		poison -= dt
		hit_dot(6.0 * dt)
		if dead:
			return
	if bleed_t > 0.0:
		bleed_t -= dt
		hit_dot(bleed_d * dt)
		if dead:
			return
		if bleed_t <= 0.0:
			bleed_d = 0.0
	if stun > 0.0:
		stun -= dt
		queue_redraw()
		return
	if slow > 0.0:
		slow -= dt

	var slow_f := 0.6 if slow > 0.0 else 1.0
	# days.js: a warrior companion holds what it hits (¼ speed)
	if game.days.is_held(self):
		slow_f *= 0.25
	var bs: Build = game.build
	if not bs.bld.is_empty():
		bs.spike_tick(self, dt)
		if dead:
			return
	# update.js: raiders within 3.6 tiles of a scarecrow go for it
	if not wild and not bs.bld.is_empty():
		var si := bs.scarecrow_near(position)
		if si >= 0:
			var sc := w.cell_center(si)
			face = (sc - position).angle()
			if position.distance_to(sc) < r + WorldMap.T * 0.6:
				if cd <= 0.0:
					_blow(func(): bs.damage(si, float(st.get("bdmg", 5)) * m))
					cd = float(st.get("cd", 1))
			else:
				_move_to(sc, spd * slow_f, dt)
			return
	if wild:
		_wild_ai(dt, slow_f)
		return
	if traits.has("fast"):
		cd -= dt * 0.25
	if (beh != "" or not traits.is_empty()) and EnemyTraits.step(self, dt):
		queue_redraw()
		return
	if angry > 0.0:
		angry -= dt
	var dmg := float(st.get("dmg", 5))
	var bdmg := float(st.get("bdmg", 5))
	var ecd := float(st.get("cd", 1))
	var dp := 1e9 if p.dead > 0.0 else position.distance_to(p.position)
	var kp := core.position

	if t == "bat":
		var tp := dp < 5.0 * WorldMap.T
		var tg := p.position if tp else kp
		var d := position.distance_to(tg)
		face = (tg - position).angle()
		if d < (r + 14.0 if tp else WorldMap.T * 0.9):
			if cd <= 0.0:
				_blow(func():
					if tp:
						_hurt_p(p, dmg * m)
					else:
						core.hurt(bdmg * m))
				cd = ecd
		else:
			position += (tg - position) / d * spd * slow_f * dt
		return

	if t == "burrower":
		# no player buildings yet, so the target is always the fire (engine.js burrowTarget)
		var d := position.distance_to(kp)
		face = (kp - position).angle()
		if dig:
			if d < WorldMap.T * 0.95:
				dig = false
			else:
				position += (kp - position) / d * spd * slow_f * dt
			return
		if cd <= 0.0:
			_blow(func(): core.hurt(bdmg * m * 0.6))
			cd = ecd
		return

	if t == "archer":
		var rng := 4.5 * WorldMap.T
		var tg := Vector2.INF
		var kind := ""
		if dp < rng:
			tg = p.position
			kind = "p"
		elif position.distance_to(kp) < rng:
			tg = kp
			kind = "core"
		else:
			var bi := bs.solid_near(position, rng)
			if bi >= 0:
				tg = w.cell_center(bi)
				kind = "b%d" % bi
		if kind != "":
			face = (tg - position).angle()
			if cd <= 0.0:
				_blow(func(): game.shots.enemy_arrow(position, tg, kind, (bdmg if kind.begins_with("b") else dmg) * m))
				cd = ecd
			return

	if dp < r + 16.0:
		if cd <= 0.0:
			_blow(func(): _hurt_p(p, dmg * m))
			cd = ecd
			face = (p.position - position).angle()
		return
	if position.distance_to(kp) < WorldMap.T * 0.5 + r + 8.0:
		if cd <= 0.0:
			_blow(func():
				core.hurt(dmg * m * 1.2)
				EnemyTraits.on_blow(self, dmg * m * 1.2, null))
			cd = ecd
		face = (kp - position).angle()
		return

	var tgt := Vector2.INF
	var block := -1
	var aggro := float(st.get("aggro", 0))
	if dp < (aggro + (4.0 if angry > 0.0 else 0.0)) * WorldMap.T:
		var a := (p.position - position).angle()
		var li := w.cell_of(position + Vector2.from_angle(a) * (r + 8.0))
		if li >= 0 and bs.is_solid(li):
			block = li
		elif li >= 0 and not w.rock[li] and li != w.ci():
			tgt = p.position
	if tgt == Vector2.INF and block < 0:
		tgt = _flow_target(w, kp)
		if _block >= 0:
			block = _block
	# update.js: a solid building in the way gets hit instead
	if block >= 0:
		face = (w.cell_center(block) - position).angle()
		if cd <= 0.0:
			_blow(func(): bs.damage(block, bdmg * m))
			cd = ecd
		return

	var dv := tgt - position
	var d := dv.length()
	if d > 1.0:
		var sp := spd * slow_f * dt
		var u := dv / d
		face = u.angle()
		var nx := position.x + u.x * minf(sp, d)
		var ny := position.y + u.y * minf(sp, d)
		if not w.blocked_hard(Vector2(nx, position.y)):
			position.x = nx
		if not w.blocked_hard(Vector2(position.x, ny)):
			position.y = ny


## combat.js wildAI (melee kinds): chase the hero inside the aggro range while it stays within 11 tiles of
## home, else wander within 3 tiles of home at 45 % speed, picking a new spot every 2–5 s.
func _wild_ai(dt: float, slow_f: float) -> void:
	var p: Player = game.net.target_for(position)
	var T := WorldMap.T
	var dp := 1e9 if p.dead > 0.0 else position.distance_to(p.position)
	var ag := 40.0 if arena else float(st.get("aggro", 0))
	var ls := 99.0 if arena else 1.0
	# imps and wisps keep their distance and shoot
	if (t == "imp" or t == "wisp" or t == "cinder") and dp < ag * T and p.position.distance_to(home) < 12.0 * T * ls:
		face = (p.position - position).angle()
		if dp < 3.5 * T:
			_move_to(position - (p.position - position), spd * slow_f, dt)
		elif dp > 5.0 * T:
			_move_to(p.position, spd * slow_f, dt)
		face = (p.position - position).angle()
		if cd <= 0.0:
			cd = float(st.get("cd", 1))
			_blow(func(): game.shots.enemy_arrow(position, p.position, "p", float(st.get("dmg", 5)) * m))
		return
	if arena and t == "archer" and dp < 6.0 * T and dp > 2.5 * T:
		face = (p.position - position).angle()
		if cd <= 0.0:
			cd = float(st.get("cd", 1)) * 1.2
			_blow(func(): game.shots.enemy_arrow(position, p.position, "p", float(st.get("dmg", 5)) * m))
		return
	if dp < ag * T and p.position.distance_to(home) < 11.0 * T * ls:
		face = (p.position - position).angle()
		if dp < r * sz + 16.0:
			if cd <= 0.0:
				_blow(func(): _hurt_p(p, float(st.get("dmg", 5)) * m))
				cd = float(st.get("cd", 1))
			return
		_move_to(p.position, spd * slow_f, dt)
		return
	_wt -= dt
	if _wt <= 0.0 or _wp == Vector2.INF:
		_wt = 2.0 + randf() * 3.0
		_wp = home + Vector2.from_angle(randf() * TAU) * randf() * 3.0 * T
	_move_to(_wp, spd * 0.45 * slow_f, dt)


## Starts the attack motion; the blow itself (f) lands at the end of the wind-up (unless stunned or dead by then).
func _blow(f: Callable) -> void:
	var stl := "bow" if t in ["archer", "imp", "wisp", "cinder"] else "melee"
	strike.start(stl, float(st.get("cd", 1)))
	_pend = f


## A melee blow misses a hero who stepped out of reach during the wind-up.
func _hurt_p(p: Player, d: float) -> void:
	if p.dead <= 0.0 and p.position.distance_to(position) < r * sz + 40.0:
		p.hurt(d)
		EnemyTraits.on_blow(self, d, p)


## combat.js moveE: step toward a point, sliding along anything solid.
func _move_to(tg: Vector2, sp: float, dt: float) -> void:
	var w: WorldMap = game.world
	var dv := tg - position
	var d := dv.length()
	if d < 1.0 or sp <= 0.0:
		return
	var stp := minf(sp * dt, d)
	var nx := position.x + dv.x / d * stp
	var ny := position.y + dv.y / d * stp
	if not w.blocked_hard(Vector2(nx, position.y)):
		position.x = nx
	if not w.blocked_hard(Vector2(position.x, ny)):
		position.y = ny
	face = dv.angle()


## Next cell toward the fire along the path field (a solid building costs 400); off the network, head for the
## nearest path cell. When the best next cell holds a solid building, _block names it and the monster hits it.
var _block := -1


func _flow_target(w: WorldMap, kp: Vector2) -> Vector2:
	_block = -1
	var cx := floori(position.x / WorldMap.T)
	var cy := floori(position.y / WorldMap.T)
	var best := -1
	var bd := INF
	for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var x: int = cx + o.x
		var y: int = cy + o.y
		if x < 0 or y < 0 or x >= WorldMap.N or y >= WorldMap.N:
			continue
		var n := w.idx(x, y)
		if w.rock[n]:
			continue
		var v := w.dist[n] + (0.0 if n == w.ci() else (400.0 if w.bsolid[n] else 1.0))
		if v < bd:
			bd = v
			best = n
	if best >= 0:
		if w.bsolid[best]:
			_block = best
		return w.cell_center(best)
	var here := w.idx(cx, cy) if cx >= 0 and cy >= 0 and cx < WorldMap.N and cy < WorldMap.N else -1
	if here >= 0 and w.dist[here] < INF:
		return w.cell_center(here)
	var rb := -1
	var rv := 1e9
	for o in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var x: int = cx + o.x
		var y: int = cy + o.y
		if x < 0 or y < 0 or x >= WorldMap.N or y >= WorldMap.N:
			continue
		var n := w.idx(x, y)
		if w.rock[n]:
			continue
		if w.road_d[n] < rv:
			rv = w.road_d[n]
			rb = n
	return w.cell_center(rb) if rb >= 0 else kp


func _process(_dt: float) -> void:
	# only redraw what is on screen (plus a margin): off-screen monsters keep their last picture for free
	if game == null or game.on_screen(position, 120.0):
		queue_redraw()


const COL := {
	"goblin": "#5f8a3a", "wolf": "#8a8a90", "boar": "#7a4d2a", "archer": "#4f7a3a", "burrower": "#6b4a2c",
	"toad": "#4a8a5a", "shard": "#9ad8e8", "imp": "#c0473a", "magma": "#d8602a", "yeti": "#e8f0f4",
	"wisp": "#b8a0ff", "bat": "#4a3a5a", "chief": "#3f6a2a", "hydra": "#3a7a5a", "golem": "#8a7a66",
	"flame": "#ff7a2a", "frost": "#bfeeff", "abyss": "#3a1a4a",
}


func _draw() -> void:
	var rad := r * sz
	if t == "burrower" and dig:
		draw_circle(Vector2(0, 2), rad * 0.9, Color(0.42, 0.29, 0.17, 0.8))   # mound of dirt
		return
	if (trial or duel != "") and _draw_trial():
		return
	var key := SpriteArt.enemy_key(self)
	var im: Texture2D = SpriteArt.tex(key) if key != "" else null
	if im != null:
		_draw_sprite(im)
		return
	var body := Color(COL.get(t, "#8a7a6a"))
	if hurt_t > 0.0:
		body = Color.WHITE
	draw_circle(Vector2(0, 3), rad, Color(0, 0, 0, 0.3))
	if elite or night_boss or awak:
		draw_circle(Vector2.ZERO, rad + 3.0, Color("#ffd27a") if not awak else Color("#ff6a5a"))
	draw_circle(Vector2.ZERO, rad, body)
	var e := Vector2.from_angle(face) * rad * 0.35
	draw_circle(e + Vector2(-3, -2), 1.8, Color("#ffe08a"))
	draw_circle(e + Vector2(3, -2), 1.8, Color("#ffe08a"))
	if poison > 0.0:
		draw_arc(Vector2.ZERO, rad + 1.5, 0.0, TAU, 16, Color(1.0, 0.55, 0.2, 0.7), 1.5)
	if thief or totem or fb != "" or gatekeeper:
		_draw_tag(rad)
		return
	if elite or beh != "":
		_draw_traits(-rad - 14.0)
	if hp < max_hp:
		var w := maxf(22.0, rad * 2.2)
		draw_rect(Rect2(-w / 2, -rad - 8, w, 3), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-w / 2, -rad - 8, w * maxf(0.0, hp / max_hp), 3), Color("#e0573f"))


## trials.js: the duel opponent is your next-tier picture, darkened, with a violet glow and its own bar.
func _draw_trial() -> bool:
	var im := ClassArt.tex(tcls, ttier)
	if im == null:
		return false
	var now := Time.get_ticks_msec()
	var h := 72.0
	var w := h * im.get_width() / im.get_height()
	var pu := 0.5 + 0.5 * sin(now / 260.0)
	_ell(Vector2(0, 12), 30, 10, Color(0.47, 0.24, 0.78, 0.18 + 0.12 * pu))
	if absf(cos(face)) > 0.25:
		_sdir = -1.0 if cos(face) < 0.0 else 1.0
	draw_set_transform(Vector2(0, 12 - sin(now / 500.0)), 0.0, Vector2(-_sdir, 1))
	draw_texture_rect(im, Rect2(-w / 2.0, -h, w, h), false, Color(1.6, 1.6, 1.6) if hurt_t > 0.0 else Color(0.62, 0.66, 0.78, 0.95) if duel != "" else Color(0.36, 0.28, 0.55, 0.92))
	draw_set_transform(Vector2.ZERO)
	var top := 12.0 - h
	draw_rect(Rect2(-21, top - 5, 42, 5), Color(0, 0, 0, 0.55))
	draw_rect(Rect2(-20, top - 4, 40 * maxf(0.0, hp / max_hp), 3), Color("#b070ff"))
	var f := ThemeDB.fallback_font
	var txt := duel if duel != "" else Data.L3("미래의 나", "Future Self", "未来的自己")
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
	draw_string(f, Vector2(-tw / 2 + 1, top - 9), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0, 0.6))
	draw_string(f, Vector2(-tw / 2, top - 10), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#d8b0ff"))
	return true


func _ell(c: Vector2, rx: float, ry: float, col: Color) -> void:
	draw_set_transform(c, 0.0, Vector2(rx, ry))
	draw_circle(Vector2.ZERO, 1.0, col)
	draw_set_transform(Vector2.ZERO)


## sprites.js drawEnemy: the picture sized radius × factor, feet on the ground, a shadow that shrinks in the air,
## a gold glow under lords and bosses, motion by style with the phase taken from the real distance moved
## (so steps match speed, also for a friend's copies), an attack lunge, a hit recoil and a squeezed turn.
func _draw_sprite(im: Texture2D) -> void:
	var now := Time.get_ticks_msec()
	var h: float = r * float(SpriteArt.H.get(t, 4.4)) * float(SpriteArt.BOSS_SCALE.get(t, 1.0)) * sz
	var w := h * im.get_width() / im.get_height()
	if _spx == Vector2.INF:
		_spx = position
	var dv := position - _spx
	var dd := dv.length()
	_spx = position
	var mv := dd > 0.05 and not totem
	_smv += ((1.0 if mv else 0.0) - _smv) * 0.15
	_sph += dd * 0.22
	var c := signf(dv.x) if absf(dv.x) > 0.08 else cos(face)
	if absf(c) > 0.25:
		_sdir = -1.0 if c < 0.0 else 1.0
	var want := _sdir * (-1.0 if SpriteArt.LEFT.has("totem" if totem else ("thief" if thief else t)) else 1.0)
	if _sflip == INF:
		_sflip = want
	_sflip += (want - _sflip) * 0.25
	var stl := SpriteArt.style(self)
	var ph := _sph
	var m := _smv
	var tt := now / 1000.0 + (get_instance_id() % 97) * 0.37
	var lift := 0.0
	var rot := 0.0
	var sx := 1.0
	var sy := 1.0
	var lean := 0.0
	match stl:
		"fly":
			lift = 7.0 + sin(tt * 3.2) * 3.0
			var fl := sin(tt * (40.0 if t == "bee" else 18.0))
			sx = 1.0 + fl * 0.06
			sy = 1.0 - fl * 0.08
			rot = sin(tt * 2.0) * 0.06
		"float":
			lift = 4.0 + sin(tt * 2.4) * 3.0
			rot = sin(tt * 1.7) * 0.05
			sx = 1.0 + sin(tt * 3.0) * 0.03
			sy = 1.0 - sin(tt * 3.0) * 0.03
		"hop":
			var hp2 := fmod(ph * 0.55, 1.0)
			var arc := sin(hp2 * PI)
			lift = m * arc * 9.0
			var land := m * maxf(0.0, 1.0 - hp2 * 6.0) * 0.15
			sx = 1.0 + land - arc * m * 0.05
			sy = 1.0 - land + arc * m * 0.07
			if not mv:
				var br := sin(tt * 2.2) * 0.03
				sx += br
				sy -= br
		"quad":
			var g := sin(ph)
			lift = m * absf(g) * 3.5
			rot = m * g * 0.06
			lean = m * 0.08
			sx = 1.0 + m * absf(cos(ph)) * 0.05
			sy = 1.0 - m * absf(cos(ph)) * 0.04
			if not mv:
				sy += sin(tt * 2.0) * 0.02
		"heavy":
			var g := sin(ph * 0.6)
			lift = m * absf(g) * 2.0
			rot = m * g * 0.05
			var stomp := m * maxf(0.0, 1.0 - absf(g) * 4.0) * 0.06
			sx = 1.0 + stomp
			sy = 1.0 - stomp
			if not mv:
				var br := sin(tt * 1.3) * 0.02
				sy += br
				sx -= br * 0.5
		"static":
			var pu := sin(tt * 2.5) * 0.03
			sx = 1.0 + pu
			sy = 1.0 + pu
		_:
			var g := sin(ph)
			lift = m * absf(g) * 3.0
			rot = m * g * 0.09
			lean = m * 0.05
			var ft := m * maxf(0.0, 1.0 - absf(g) * 3.0) * 0.05
			sx = 1.0 + ft
			sy = 1.0 - ft
			if not mv:
				sy += sin(tt * 2.3) * 0.025
				rot += sin(tt * 1.1) * 0.02
	# attack lunge and hit recoil
	# strike.gd: wind-up, lunge, spring back; plus the push from the last hit
	var pz := strike.pose()
	var hurt := hurt_t > 0.0
	var fw := Vector2.from_angle(face) * float(pz["f"])
	var lx := fw.x + _kb.x
	var ly := fw.y * 0.5 + _kb.y * 0.5 - float(pz["up"])
	rot += float(pz["rot"]) * (1.0 if cos(face) >= 0.0 else -1.0)
	sx *= float(pz["sx"])
	sy *= float(pz["sy"])
	if hurt:
		rot -= 0.12 * signf(_sflip if _sflip != 0.0 else 1.0)
		sx *= 1.06
		sy *= 0.94
	var gy := r * 0.8 * sz
	var ss := 1.0 - minf(0.45, lift / 30.0)
	_ell(Vector2(lx, gy), w * 0.36 * ss, w * 0.12 * ss, Color(0, 0, 0, 0.3 * ss))
	if fb != "" or awak or night_boss:
		var pu2 := 0.5 + 0.5 * sin(now / 300.0)
		_ell(Vector2(0, gy), w * 0.5, w * 0.17, Color(1.0, 200.0 / 255.0, 90.0 / 255.0, 0.12 + 0.1 * pu2))
	var col := Color.WHITE
	if hurt:
		col = Color(4.0, 4.0, 4.0) if hurt_t > 0.07 else Color(2.2, 2.2, 2.2)   # a white flash, then bright
	elif slow > 0.0:
		col = Color(0.7, 0.9, 1.25)         # the web's cold hue shift
	draw_set_transform(Vector2(lx, gy + ly - lift), rot + lean * _sdir, Vector2(_sflip * sx, sy))
	draw_texture_rect(im, Rect2(-w / 2.0, -h, w, h), false, col)
	_pose = {"tex": im, "w": w, "h": h, "gy": gy, "flip": _sflip}
	draw_set_transform(Vector2.ZERO)
	var top := gy - lift - h
	if bleed_t > 0.0:
		draw_circle(Vector2(-6, top - 2 + fmod(now / 120.0, 6.0)), 2.2, Color("#d8404c"))
	if stun > 0.0:
		for k in 3:
			var a := now / 200.0 + k * 2.1
			draw_circle(Vector2(cos(a) * 9.0, top + sin(a) * 3.0), 2.0, Color("#ffe08a"))
	if poison > 0.0:
		draw_circle(Vector2(sin(now / 100.0) * 4.0, top - 5), 2.5, Color(127 / 255.0, 208 / 255.0, 106 / 255.0, 0.75))
	if thief or totem or fb != "" or gatekeeper:
		_draw_tag(-top + 2.0)
		return
	if shield > 0.0:
		_ell(Vector2(0, gy - h * 0.45), w * 0.55, h * 0.6, Color(0.4, 0.7, 1.0, 0.12 + 0.1 * shield / maxf(1.0, shield_max)))
	if elite or beh != "":
		_draw_traits(top - 6.0)
	if hp < max_hp:
		var bw := 52.0 if (SpriteArt.BOSS_SCALE.has(t) or fb != "") else 22.0
		draw_rect(Rect2(-bw / 2 - 1, top - 5, bw + 2, 5), Color(0, 0, 0, 0.55))
		draw_rect(Rect2(-bw / 2, top - 4, bw * maxf(0.0, hp / max_hp), 3), Color("#e0573f"))
		if game.cb_on:
			# colour-blind mode: a foe's bar is notched (a companion's stays plain)
			for k in range(1, 4):
				draw_rect(Rect2(-bw / 2 + bw * k / 4.0, top - 5, 1, 5), Color(0, 0, 0, 0.8))


## Elites: a small "Elite" tag with an icon per trait next to it (shape and colour, EnemyTraits.draw_icon), and a
## blue shield bar under it while the shield lasts. Region movers get a small mark of their move.
func _draw_traits(y: float) -> void:
	var f := ThemeDB.fallback_font
	var txt := Data.L3("정예", "Elite", "精英") if elite else ""
	var fs := 10
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x if txt != "" else 0.0
	var icons := traits.size()
	var iw := 11.0
	var total := tw + (4.0 if txt != "" and icons > 0 else 0.0) + icons * iw
	var x := -total / 2.0
	if txt != "":
		draw_string(f, Vector2(x + 1, y + 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(0, 0, 0, 0.7))
		draw_string(f, Vector2(x, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#ffd27a"))
		x += tw + 4.0
	for tr in traits:
		EnemyTraits.draw_icon(self, tr, Vector2(x + iw / 2.0, y - 4.0), iw)
		x += iw
	if shield > 0.0:
		draw_rect(Rect2(-12, y + 2, 24, 2), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(-12, y + 2, 24 * shield / maxf(1.0, shield_max), 2), Color("#6ab8ff"))


## Name tags over thieves, totems (with a purple HP bar) and forest lords (name, level, red HP bar, slam line)
## (nights.js nightDraw, classes.js fbDrawLabels).
func _draw_tag(rad: float) -> void:
	var f := ThemeDB.fallback_font
	var txt: String
	var col: Color
	var y: float
	var bw: float
	var bc: Color
	if fb != "":
		txt = Nights.lord_name(fb) + " Lv %d" % fb_lv
		col = Color("#ffd27a")
		y = -rad - 22.0
		bw = 48.0
		bc = Color("#ff6a4a")
	elif gatekeeper:
		txt = Data.L3("탑의 수문장", "Tower Gatekeeper", "塔的守门人")
		col = Color("#ffd27a")
		y = -rad - 22.0
		bw = 48.0
		bc = Color("#ff6a4a")
	elif thief:
		txt = Data.L3("도둑", "Thief", "小偷")
		col = Color("#ffd23a")
		y = -rad - 16.0
	else:
		txt = Data.L3("토템", "Totem", "图腾")
		col = Color("#c8a0ff")
		y = -rad - 16.0
		bw = 36.0
		bc = Color("#c8a0ff")
	var sz2 := 12 if fb != "" or gatekeeper else 11
	var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz2).x
	draw_string(f, Vector2(-tw / 2 + 1, y + 1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz2, Color(0, 0, 0, 0.6))
	draw_string(f, Vector2(-tw / 2, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz2, col)
	if bw > 0.0:
		var by := y + (3.0 if totem else 4.0)
		var bh := 3.0 if totem else 4.0
		draw_rect(Rect2(-bw / 2, by, bw, bh), Color(0, 0, 0, 0.5))
		draw_rect(Rect2(-bw / 2, by, bw * maxf(0.0, hp / max_hp), bh), bc)
	if not slam.is_empty():
		draw_line(Vector2.ZERO, slam["p"] - position, Color(1.0, 0.42, 0.29, 0.6), 2.0)
