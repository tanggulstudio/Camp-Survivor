## Main — stage 1 skeleton: map, campfire, hero, camera and a minimal HUD.
## Test keys: F1 spawns five goblins near the hero, F2 switches language (ko → en → zh).
## Command line (after --): --shot=<png> [--frames=N] runs a short scripted walk, saves a screenshot and quits.
##   --touch: the scripted walk uses a fake finger (joystick) plus a second finger on skill button R.
##   --fold: halfway through, the window turns from wide to tall (a foldable phone folding).
##   --ui-scale=<f>: pretend the screen has this pixel ratio (phones are 2–3).
extends Node2D

const START_GOLD := 75          # classes.js applyClass (tuning.json start_gold)

@onready var world: WorldMap = $World
@onready var core: Campfire = $Campfire
@onready var player: Player = $Player
@onready var enemies: Node2D = $Enemies
@onready var cam: Camera2D = $Camera
@onready var hud_left: Label = $HUD/Left
@onready var hud_right: Label = $HUD/Right
@onready var hud_hint: Label = $HUD/Hint

var day := 1
var gold := START_GOLD
var kills := 0
var _cam_pos := Vector2.INF
var _shot := ""
var _frames := 0
var _frame := 0
var _touch_test := false
var _fold_test := false
var _ui_scale := 0.0
var touch_ui: TouchUI


func _ready() -> void:
	world.generate(randi() % 1000000000)
	core.position = world.center_px()
	player.position = Vector2((WorldMap.CX + 0.5) * WorldMap.T, (WorldMap.CY + 2.5) * WorldMap.T)
	player.world = world
	player.enemies = enemies
	_parse_args()
	touch_ui = TouchUI.new()
	$HUD.add_child(touch_ui)
	# skill slots arrive in stage 3; for now a press is only logged
	touch_ui.skill_pressed.connect(func(slot): print("[touch] skill button ", TouchUI.KEYS[slot]))
	get_viewport().size_changed.connect(_fit_zoom)
	Data.lang_changed.connect(func(_l): _hud())
	_fit_zoom()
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
	_follow(dt)
	_hud()
	if _shot != "":
		_scripted(dt)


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
			KEY_F1:
				_spawn_test(5)
			KEY_F2:
				var i := Data.LANGS.find(Data.lang)
				Data.set_lang(Data.LANGS[(i + 1) % Data.LANGS.size()])


## Test goblins in a ring a few tiles from the hero (real waves arrive in stage 2).
func _spawn_test(n: int) -> void:
	for k in n:
		var a := randf() * TAU
		var e := Enemy.new()
		e.setup("goblin", day, core)
		e.position = player.position + Vector2.from_angle(a) * randf_range(4.0, 7.0) * WorldMap.T
		e.died.connect(_on_enemy_died)
		enemies.add_child(e)


func _on_enemy_died(e: Enemy) -> void:
	var g := Rules.kill_gold(Data.kill_gold(e.t), day)
	gold += g
	kills += 1
	e.queue_free()


func _hud() -> void:
	hud_left.text = "%s\n%s %d / %d\n%s %d / %d" % [
		Data.L3("라운드 %d / %d" % [day, 100], "Round %d / %d" % [day, 100], "第%d回合 / %d" % [day, 100]),
		Data.L3("체력", "HP", "生命"), ceili(player.hp), int(player.max_hp),
		Data.L3("화톳불", "Campfire", "篝火"), ceili(core.hp), int(core.max_hp)]
	hud_right.text = "%s %d\n%s %d" % [Data.L3("금화", "Gold", "金币"), gold, Data.L3("처치", "Kills", "击杀"), kills]
	if Controls.touch_mode:
		hud_hint.text = Data.L3(
			"화면을 누르고 끌어서 이동 · 가까운 적을 자동으로 공격해요",
			"Press and drag anywhere to move · Attacks the nearest foe on its own",
			"按住屏幕拖动来移动 · 自动攻击最近的敌人")
		return
	hud_hint.text = Data.L3(
		"WASD·방향키·패드로 이동 · 가까운 적을 자동으로 공격해요 · F1 시험용 고블린 · F2 언어",
		"Move with WASD, arrow keys or a pad · Attacks the nearest foe on its own · F1 test goblins · F2 language",
		"用WASD、方向键或手柄移动 · 自动攻击最近的敌人 · F1 测试哥布林 · F2 语言")


## Screenshot run: walk right then up with the real input actions, then save and quit.
func _scripted(_dt: float) -> void:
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
