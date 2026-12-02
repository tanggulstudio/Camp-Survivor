## Main — stage 1 skeleton: map, campfire, hero, camera and a minimal HUD.
## Test keys: F1 spawns five goblins near the hero, F2 switches language (ko → en → zh).
## Command line (after --): --shot=<png> [--frames=N] runs a short scripted walk, saves a screenshot and quits.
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


func _ready() -> void:
	world.generate(randi() % 1000000000)
	core.position = world.center_px()
	player.position = Vector2((WorldMap.CX + 0.5) * WorldMap.T, (WorldMap.CY + 2.5) * WorldMap.T)
	player.world = world
	player.enemies = enemies
	get_viewport().size_changed.connect(_fit_zoom)
	Data.lang_changed.connect(func(_l): _hud())
	_fit_zoom()
	_parse_args()
	if _shot != "":
		_spawn_test(6)


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot = a.trim_prefix("--shot=")
		elif a.begins_with("--frames="):
			_frames = int(a.trim_prefix("--frames="))
		elif a.begins_with("--lang="):
			Data.set_lang(a.trim_prefix("--lang="))
	if _shot != "" and _frames <= 0:
		_frames = 150


func _fit_zoom() -> void:
	var z := Rules.view_zoom(get_viewport_rect().size)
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
	hud_hint.text = Data.L3(
		"WASD·방향키·패드로 이동 · 가까운 적을 자동으로 공격해요 · F1 시험용 고블린 · F2 언어",
		"Move with WASD, arrow keys or a pad · Attacks the nearest foe on its own · F1 test goblins · F2 language",
		"用WASD、方向键或手柄移动 · 自动攻击最近的敌人 · F1 测试哥布林 · F2 语言")


## Screenshot run: walk right then up with the real input actions, then save and quit.
func _scripted(_dt: float) -> void:
	_frame += 1
	if _frame == 1:
		print("[shot] start player=", player.position)
		Input.action_press("move_right")
	elif _frame == _frames / 3:
		Input.action_release("move_right")
		Input.action_press("move_up")
	elif _frame == _frames * 2 / 3:
		Input.action_release("move_up")
	elif _frame >= _frames:
		var path := _shot
		_shot = ""
		print("[shot] end player=%s kills=%d gold=%d core=%d enemies_left=%d errors=%d" % [
			player.position, kills, gold, core.hp, enemies.get_child_count(), Data.errors.size()])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
		print("[shot] saved ", path)
		get_tree().quit()
