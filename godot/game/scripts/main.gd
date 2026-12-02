## Main — the Defense run: map, campfire, hero, raiders, rounds, economy and HUD.
## Keys: N call night · = / + night 2× · F2 language (ko → en → zh) · F1 five test goblins · R restart after a loss.
## Pad: left stick / D-pad left-right move, D-pad up calls the night (web ui.js button 12).
## Command line (after --):
##   --shot=<png> [--frames=N]  scripted walk, screenshot, quit
##   --touch / --fold / --ui-scale=<f>  touch tests (see touch_ui.gd)
##   --rounds=N --shotdir=<dir>  autopilot: plays N rounds at 3× (calls each night early, walks to the nearest foe),
##                               saves screenshots along the way and prints a line per phase
##   --core-hp=N  start the campfire at N HP (to see the game-over screen)
##   --lang=ko|en|zh
extends Node2D

const START_GOLD := 75          # classes.js applyClass (tuning.json start_gold)
const START_STONES := 2

@onready var world: WorldMap = $World
@onready var core: Campfire = $Campfire
@onready var player: Player = $Player
@onready var enemies: Node2D = $Enemies
@onready var shots: Shots = $Shots
@onready var fx: Fx = $Fx
@onready var cam: Camera2D = $Camera
@onready var hud: Hud = $HUD

var director: RoundDirector
var touch_ui: TouchUI
var gold := START_GOLD
var estone := START_STONES
var soul := 0
var kills := 0
var fast := false
var _cam_pos := Vector2.INF
var _over_t := -1.0

# test harness
var _shot := ""
var _frames := 0
var _frame := 0
var _touch_test := false
var _fold_test := false
var _ui_scale := 0.0
var _rounds := 0
var _shotdir := ""
var _auto_t := 0.0
var _shots_taken := {}
var _core_hp := 0.0


func _ready() -> void:
	_parse_args()
	world.generate(randi() % 1000000000)
	core.game = self
	core.position = world.center_px()
	core.destroyed.connect(_on_core_out)
	player.game = self
	player.world = world
	player.position = Vector2((WorldMap.CX + 0.5) * WorldMap.T, (WorldMap.CY + 2.5) * WorldMap.T)
	shots.game = self
	director = RoundDirector.new()
	director.game = self
	add_child(director)
	director.phase_changed.connect(_on_phase)
	hud.game = self
	touch_ui = TouchUI.new()
	hud.add_child(touch_ui)
	# skill slots arrive in stage 3; for now a press is only logged
	touch_ui.skill_pressed.connect(func(slot): print("[touch] skill button ", TouchUI.KEYS[slot]))
	get_viewport().size_changed.connect(_fit_zoom)
	_fit_zoom()
	director.begin()
	if _core_hp > 0.0:
		core.hp = _core_hp
	if _shot != "":
		_spawn_test(6)


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot = a.trim_prefix("--shot=")
		elif a.begins_with("--frames="):
			_frames = int(a.trim_prefix("--frames="))
		elif a == "--fold":
			_fold_test = true
		elif a == "--touch":
			_touch_test = true
		elif a.begins_with("--ui-scale="):
			_ui_scale = float(a.trim_prefix("--ui-scale="))
		elif a.begins_with("--rounds="):
			_rounds = int(a.trim_prefix("--rounds="))
		elif a.begins_with("--shotdir="):
			_shotdir = a.trim_prefix("--shotdir=")
		elif a.begins_with("--core-hp="):
			_core_hp = float(a.trim_prefix("--core-hp="))
		elif a.begins_with("--lang="):
			Data.set_lang(a.trim_prefix("--lang="))
	if _shot != "" and _frames <= 0:
		_frames = 150


## Work in logical pixels like the web build's CSS pixels: on a phone with pixel ratio 3 the whole
## window is drawn ×3, then the camera zoom comes from the logical size (data.js resize).
## Runs again on every size change, so folding / unfolding a phone re-fits the view.
func _fit_zoom() -> void:
	var f := _ui_scale if _ui_scale > 0.0 else clampf(DisplayServer.screen_get_scale(), 1.0, 4.0)
	var root := get_tree().root
	if not is_equal_approx(root.content_scale_factor, f):
		root.content_scale_factor = f
	var z := Rules.view_zoom(get_viewport().get_visible_rect().size)
	cam.zoom = Vector2(z, z)


func _process(dt: float) -> void:
	dt = minf(dt, Rules.MAX_DT)
	if _rounds > 0:
		_autopilot(dt)
	if director.phase != "over":
		director.tick(dt)
		core.step(dt, director.phase, director.day)
		player.step(dt, director.phase)
		shots.step(dt)
		for e in enemies.get_children():
			if e is Enemy and not e.dead:
				e.step(dt)
		_separate()
	fx.step(dt)
	_follow(dt)
	if _over_t > 0.0:
		_over_t -= dt
		if _over_t <= 0.0:
			_show_over()
	if _shot != "":
		_scripted()


## Monsters push each other apart by their table radii (update.js).
func _separate() -> void:
	var es: Array = []
	for e in enemies.get_children():
		if e is Enemy and not e.dead:
			es.append(e)
	for a in es.size():
		var e1: Enemy = es[a]
		for b in range(a + 1, es.size()):
			var e2: Enemy = es[b]
			var r := e1.r + e2.r
			var dv := e2.position - e1.position
			var d := dv.length()
			if d > 0.0 and d < r:
				var push := (r - d) / 2.0
				e1.position -= dv / d * push
				e2.position += dv / d * push


## Camera eases toward the hero, snapping when far away (art.js: k = 1 - e^(-9dt), snap past 10 tiles).
func _follow(dt: float) -> void:
	var tgt := player.position
	if _cam_pos == Vector2.INF or _cam_pos.distance_to(tgt) > WorldMap.T * 10:
		_cam_pos = tgt
	else:
		_cam_pos += (tgt - _cam_pos) * (1.0 - exp(-dt * 9.0))
	cam.position = _cam_pos


func _unhandled_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_N:
				director.start_night()
			KEY_EQUAL, KEY_PLUS, KEY_KP_ADD:
				toggle_fast()
			KEY_R:
				if director.phase == "over":
					restart()
			KEY_F1:
				_spawn_test(5)
			KEY_F2:
				var i := Data.LANGS.find(Data.lang)
				Data.set_lang(Data.LANGS[(i + 1) % Data.LANGS.size()])
	elif ev is InputEventJoypadButton and ev.pressed:
		if ev.button_index == JOY_BUTTON_DPAD_UP:
			director.start_night()


# ---------- economy ----------

func add_gold(n: int, at: Vector2) -> void:
	if n <= 0:
		return
	gold += n
	fx.float_text(at, "+%dG" % n, Color("#ffd23a"))


## Fog nights give +30 % XP (net.js gainXp).
func xp_mul() -> float:
	return 1.3 if director.phase == "night" and director.night_ev == "fog" else 1.0


# ---------- monsters ----------

func spawn_enemy(t: String, side: int) -> Enemy:
	var e := Enemy.new()
	e.setup(t, director.day, self)
	e.position = world.cell_center(world.spawn_cell(side))
	if Rules.SPAWN_HP.has(t):
		e.set_max(e.hp * Rules.SPAWN_HP[t])
	e.died.connect(_on_enemy_died)
	enemies.add_child(e)
	return e


func alive_raiders() -> int:
	var n := 0
	for e in enemies.get_children():
		if e is Enemy and not e.dead:
			n += 1
	return n


## net.js killEnemy + the Defense drop rules (materials become gold) + classes.js stones and souls.
func _on_enemy_died(e: Enemy) -> void:
	var day := director.day
	add_gold(Rules.kill_gold(Data.kill_gold(e.t), day), e.position + Vector2(10, -26))
	kills += 1
	player.gain_xp(float(e.st.get("xp", 1)) * xp_mul())
	var drops: Array = []
	match e.t:
		"shard":
			if randf() < 0.15: drops.append("e")
			if randf() < 0.3: drops.append("c")
		"bat":
			if randf() < 0.06: drops.append("c")
		"toad":
			if randf() < 0.15: drops.append("o")
		"imp":
			if randf() < 0.08: drops.append("b")
		"yeti", "wisp":
			if randf() < 0.1: drops.append("m")
	if (e.t == "imp" or e.t == "magma") and randf() < 0.06:
		drops.append("d")
	if e.t == "magma" and randf() < 0.12:
		drops.append("b")
	var g := 0
	for k in drops:
		g += Rules.drop_gold(k)
	if e.elite and not e.night_boss and not e.awak and randf() < 0.6:
		g += 8 + day / 3
	if e.awak:
		director.awak_k += 1
		g += 3 * Rules.drop_gold("d") + 3 * Rules.drop_gold("m")
		var nm := Names.enemy(e.t)
		toast(Data.L3("각성한 %s을(를) 쓰러뜨렸어요! (%d번째)" % [nm, director.awak_k],
			"You defeated the awakened %s! (#%d)" % [nm, director.awak_k],
			"击败了觉醒的%s！（第%d次）" % [nm, director.awak_k]), 4.2)
	add_gold(g, e.position + Vector2(0, -40))
	# classes.js: bosses give souls and upgrade stones, others sometimes a stone
	if e.awak:
		soul += 2
		estone += 5
		fx.float_text(e.position + Vector2(0, -44), "+2 " + Data.L3("보스의 혼", "Boss Soul", "首领之魂"), Color("#c9a6ff"))
	elif e.night_boss:
		soul += 1
		estone += 3
		fx.float_text(e.position + Vector2(0, -44), "+1 " + Data.L3("보스의 혼", "Boss Soul", "首领之魂"), Color("#c9a6ff"))
	elif randf() < (0.6 if e.elite else 0.03):
		estone += 1
		fx.float_text(e.position + Vector2(0, -34), "+1 " + Data.L3("강화석", "Upgrade Stone", "强化石"), Color("#9fe8ff"))
	e.queue_free()


## Test goblins in a ring a few tiles from the hero.
func _spawn_test(n: int) -> void:
	for k in n:
		var e := Enemy.new()
		e.setup("goblin", director.day, self)
		e.position = player.position + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 7.0) * WorldMap.T
		e.died.connect(_on_enemy_died)
		enemies.add_child(e)


# ---------- flow ----------

func toggle_fast() -> void:
	fast = not fast
	toast(Data.L3("밤 2배속", "Night speed 2×", "夜晚2倍速") if fast else Data.L3("보통 속도", "Normal speed", "正常速度"), 1.2)
	_apply_speed()


## Web nights.js: 2× runs the night twice per frame; here the engine clock runs twice as fast at night.
func _apply_speed() -> void:
	var base := 3.0 if _rounds > 0 else 1.0
	Engine.time_scale = base * (2.0 if fast and director.phase == "night" else 1.0)


func _on_phase(ph: String) -> void:
	_apply_speed()
	if _rounds > 0:
		print("[round] day=%d phase=%s gold=%d stones=%d kills=%d core=%d/%d lvl=%d plan=%s" % [director.day, ph, gold, estone,
			kills, core.hp, core.max_hp, player.lvl, director.plan_line() if ph == "day" else str(director.spawn_q.size())])


func _on_core_out() -> void:
	director.game_over()
	toast(Data.L3("화톳불이 꺼졌다", "The bonfire went out", "篝火熄灭了"), 2.3)
	_over_t = 2.3


func _show_over() -> void:
	hud.show_over(Data.L3("화톳불이 꺼졌다\n라운드 %d까지 버텼어요 · 처치 %d · 레벨 %d",
		"The bonfire went out\nYou held until round %d · %d kills · level %d",
		"篝火熄灭了\n坚持到第%d回合 · 击杀 %d · 等级 %d") % [director.day, kills, player.lvl])


func restart() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func toast(msg: String, secs: float = 3.0) -> void:
	hud.toast(msg, secs)


func toast_later(msg: String, delay: float, secs: float = 3.0) -> void:
	get_tree().create_timer(delay).timeout.connect(func(): toast(msg, secs))


func banner(title: String, sub: String, big: bool) -> void:
	hud.banner(title, sub, big)


func banner_later(title: String, sub: String, big: bool, delay: float) -> void:
	get_tree().create_timer(delay).timeout.connect(func(): banner(title, sub, big))


# ---------- test harness ----------

## Plays like an impatient player: calls each night 2 s into the day, walks to the nearest monster
## near the fire, otherwise back to it. Saves screenshots at a few moments and quits after the asked rounds.
func _autopilot(dt: float) -> void:
	_auto_t += dt
	var d := director
	if d.phase == "day":
		if d.day == 2 and d.t > 1.5:
			_snap("r2_day_preview")
		if d.t > 2.0:
			_snap("r%d_day" % d.day)
			d.start_night()
			_auto_t = 0.0
	elif d.phase == "night":
		if d.night_t > 14.0:
			_snap("r%d_night" % d.day)
	elif d.phase == "over":
		_snap("game_over")
	var tgt := core.position + Vector2(0, 2.5 * WorldMap.T)
	var best := INF
	for e in enemies.get_children():
		# guard the fire: only go after monsters within 8 tiles of it
		if e is Enemy and not e.dead and e.position.distance_to(core.position) < 8.0 * WorldMap.T:
			var dd: float = player.position.distance_to(e.position)
			if dd < best:
				best = dd
				tgt = e.position
	var v := tgt - player.position
	Controls.touch_vec = v.normalized() if v.length() > 20.0 else Vector2.ZERO
	if d.day > _rounds or (d.phase == "over" and _over_t <= 0.0 and _shots_taken.has("game_over")):
		_snap("end")
		print("[round] done day=%d gold=%d kills=%d core=%d errors=%d" % [d.day, gold, kills, core.hp, Data.errors.size()])
		_rounds = 0
		Engine.time_scale = 1.0
		await get_tree().create_timer(0.3).timeout
		get_tree().quit()


func _snap(tag: String) -> void:
	if _shotdir == "" or _shots_taken.has(tag):
		return
	_shots_taken[tag] = true
	await RenderingServer.frame_post_draw
	var path := _shotdir.path_join(tag + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("[shot] ", path)


func _scripted() -> void:
	_frame += 1
	if _touch_test:
		_scripted_touch()
	elif _frame == 1:
		print("[shot] start player=", player.position)
		Input.action_press("move_right")
	elif _frame == _frames / 3:
		Input.action_release("move_right")
		Input.action_press("move_up")
	elif _frame == _frames * 2 / 3:
		Input.action_release("move_up")
	if _frame >= _frames:
		var path := _shot
		_shot = ""
		print("[shot] end player=%s kills=%d gold=%d core=%d enemies_left=%d errors=%d" % [
			player.position, kills, gold, core.hp, enemies.get_child_count(), Data.errors.size()])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
		print("[shot] saved ", path)
		get_tree().quit()


## Finger 0 drags right-up from the left middle of the screen; halfway, finger 1 holds skill button R.
func _scripted_touch() -> void:
	var start := get_viewport().get_visible_rect().size * Vector2(0.25, 0.5)
	if _frame == 1:
		print("[shot] start player=", player.position, " ui_scale=", get_tree().root.content_scale_factor,
			" logical=", get_viewport().get_visible_rect().size)
		_touch(0, start, true)
	elif _frame < _frames:
		var k := minf(1.0, _frame / 20.0)
		_drag(0, start + Vector2(70, -30) * k)
		if _fold_test and _frame == _frames / 3:
			get_window().size = Vector2i(820, 1000)
		if _frame == _frames / 2:
			_touch(1, touch_ui.button_center(0), true)
			print("[shot] joystick=", Controls.touch_vec, " touch_mode=", Controls.touch_mode)


func _touch(id: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = pos * get_tree().root.content_scale_factor   # devices report window pixels
	e.pressed = down
	Input.parse_input_event(e)


func _drag(id: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = id
	e.position = pos * get_tree().root.content_scale_factor   # devices report window pixels
	Input.parse_input_event(e)
