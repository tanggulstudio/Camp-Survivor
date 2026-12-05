## Test3D — a separate 3D test scene (the game itself is not changed): a warrior and five goblins on the forest
## ground, trees and rocks as standing 2D pictures, toon shading with outlines, an orthographic camera looking down
## at about 55 degrees like the 2D game. Opened with --3d-test, or godot-web/?3dtest on the web.
## WASD or arrows (or the left stick) move; the warrior attacks the nearest goblin by itself; Esc goes back.
## Test flags: --3d-auto (the warrior walks by itself), --shot=<png> (save a capture and quit), --frames=N,
## --bench (vsync off; prints the average fps).
class_name Test3D
extends Node3D

const SCENE := "res://scenes/test3d/test3d.tscn"
const GROUND := preload("res://assets/region/forest/ground.png")
const TREE := preload("res://assets/region/forest/tree.png")
const ROCK := preload("res://assets/region/forest/rock.png")
const SLASH := preload("res://assets/fx/attack/slash_white.png")
const MAP := 15.0             # half size of the ground, metres
const PITCH := 55.0
const SPEED := 4.2
const ATK_RANGE := 1.7
const GOBLINS := 5

static var left := false      # Esc went back to the game; don't open the test again

var cam: Camera3D
var hero: Unit3D
var hero_hp := 100.0
var goblins: Array[Dictionary] = []
var hud: Label
var _auto := false
var _shot := ""
var _frames := 240
var _bench := false
var _n := 0
var _fps_sum := 0.0
var _fps_n := 0
var _kills := 0
var _cool := 0.0
var _target: Dictionary = {}
var _struck := false


## True when the 3D test was asked for: --3d-test on the command line, or ?3dtest in the web address.
static func wanted() -> bool:
	if left:
		return false
	for a in OS.get_cmdline_user_args() + OS.get_cmdline_args():
		if a == "--3d-test":
			return true
	if OS.has_feature("web"):
		return bool(JavaScriptBridge.eval("location.search.indexOf('3dtest')>=0", true))
	return false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--3d-auto":
			_auto = true
		elif a.begins_with("--shot="):
			_shot = a.trim_prefix("--shot=")
		elif a.begins_with("--frames="):
			_frames = int(a.trim_prefix("--frames="))
		elif a == "--bench":
			_bench = true
	if _bench:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
	_world()
	_ground()
	_props()
	hero = Unit3D.new()
	add_child(hero)
	hero.setup("warrior", 1.8, Color("#4f6fa8"))
	for i in GOBLINS:
		_spawn_goblin(i)
	_hud()
	cam.position = _cam_at(hero.position)


func _world() -> void:
	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("#0e1912")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("#8a9aa8")
	e.ambient_light_energy = 0.32
	e.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.environment = e
	add_child(env)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-58, -35, 0)
	sun.light_energy = 0.95
	sun.light_color = Color("#fff3df")
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	add_child(sun)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = 9.5
	cam.near = 5.0
	cam.far = 90.0
	cam.rotation_degrees = Vector3(-PITCH, 0, 0)
	add_child(cam)
	cam.make_current()


func _cam_at(p: Vector3) -> Vector3:
	var back := Vector3(0, sin(deg_to_rad(PITCH)), cos(deg_to_rad(PITCH))) * 40.0
	return p + Vector3(0, 0.8, 0) + back


func _ground() -> void:
	var m := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(MAP * 2.0 + 40.0, MAP * 2.0 + 40.0)
	m.mesh = pm
	var t := ShaderMaterial.new()
	t.shader = Unit3D.TOON
	t.set_shader_parameter("tex", GROUND)
	t.set_shader_parameter("use_tex", true)
	t.set_shader_parameter("uv_scale", Vector2(17.5, 17.5))   # one 256 px tile per 4 m, about as big as in the 2D game
	t.set_shader_parameter("shade", Color(0.62, 0.66, 0.78))
	t.set_shader_parameter("rim", 0.0)
	t.set_shader_parameter("albedo", Color(0.9, 0.9, 0.86))
	m.material_override = t
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


## Trees and rocks: the 2D pictures standing up and turned to the camera.
func _props() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var placed: Array[Vector3] = []
	var tries := 0
	while placed.size() < 34 and tries < 600:
		tries += 1
		var p := Vector3(rng.randf_range(-MAP, MAP), 0, rng.randf_range(-MAP, MAP))
		if p.length() < 4.0:
			continue
		var ok := true
		for q in placed:
			if q.distance_to(p) < 2.6:
				ok = false
				break
		if not ok:
			continue
		placed.append(p)
		var is_tree := rng.randf() < 0.62
		var s := Sprite3D.new()
		s.texture = TREE if is_tree else ROCK
		s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		s.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		s.shaded = false
		s.centered = false
		s.pixel_size = (0.021 if is_tree else 0.012) * rng.randf_range(0.85, 1.15)
		s.offset = Vector2(-s.texture.get_width() / 2.0, -4.0)
		s.flip_h = rng.randf() < 0.5
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		s.position = p
		add_child(s)


func _spawn_goblin(i: int) -> void:
	var u := Unit3D.new()
	add_child(u)
	u.setup("goblin", 1.25, Color("#6b7a3a"))
	var a := TAU * (float(i) / GOBLINS) + randf_range(-0.3, 0.3)
	u.position = hero.position + Vector3(cos(a), 0, sin(a)) * randf_range(8.0, 11.0)
	u.position.x = clampf(u.position.x, -MAP, MAP)
	u.position.z = clampf(u.position.z, -MAP, MAP)
	goblins.append({"u": u, "hp": 36.0, "cool": randf_range(0.5, 1.5), "dead": 0.0, "struck": false})


func _hud() -> void:
	var cl := CanvasLayer.new()
	add_child(cl)
	hud = Label.new()
	hud.position = Vector2(14, 10)
	hud.add_theme_font_size_override("font_size", 18)
	hud.add_theme_color_override("font_outline_color", Color.BLACK)
	hud.add_theme_constant_override("outline_size", 6)
	cl.add_child(hud)


func _process(dt: float) -> void:
	dt = minf(dt, 0.05)
	_n += 1
	if _n > 30:
		_fps_sum += Engine.get_frames_per_second()
		_fps_n += 1
	_move_hero(dt)
	_hero_attack(dt)
	_goblins(dt)
	hero_hp = minf(100.0, hero_hp + 4.0 * dt)
	cam.position = cam.position.lerp(_cam_at(hero.position), minf(1.0, dt * 6.0))
	var src := "glb" if hero.from_glb else Data.L3("임시 모형(glb 없음)", "stand-in (no glb)", "临时模型（无 glb）")
	hud.text = "3D test · %d fps · %s\nHP %d · %s %d\n%s" % [Engine.get_frames_per_second(), src, hero_hp, Data.L3("처치", "Kills", "击杀"), _kills,
		Data.L3("WASD 이동 · 자동 공격 · Esc 나가기", "WASD move · auto attack · Esc back", "WASD 移动 · 自动攻击 · Esc 返回")]
	if _shot != "" and _n == _frames:
		_save_shot()


func _input_dir() -> Vector3:
	var v := Vector2.ZERO
	if _auto:
		var t := _n / 60.0
		v = Vector2(cos(t * 0.5), sin(t * 0.5)) if fmod(t, 6.0) < 3.5 else Vector2.ZERO
	else:
		v = Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
		if Input.is_physical_key_pressed(KEY_A): v.x -= 1
		if Input.is_physical_key_pressed(KEY_D): v.x += 1
		if Input.is_physical_key_pressed(KEY_W): v.y -= 1
		if Input.is_physical_key_pressed(KEY_S): v.y += 1
		var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_LEFT_X), Input.get_joy_axis(0, JOY_AXIS_LEFT_Y))
		if stick.length() > 0.2:
			v += stick
	v = v.limit_length(1.0)
	return Vector3(v.x, 0, v.y)


func _move_hero(dt: float) -> void:
	var d := _input_dir()
	var attacking := hero.action == "attack" and hero.busy()
	if d.length() > 0.05:
		var sp := SPEED * (0.35 if attacking else 1.0)
		hero.position += d * sp * dt
		hero.position.x = clampf(hero.position.x, -MAP, MAP)
		hero.position.z = clampf(hero.position.z, -MAP, MAP)
		if not attacking:
			_face(hero, d, dt)
		if not hero.busy():
			hero.play("run")
	elif not hero.busy():
		hero.play("idle")


## Turn smoothly toward a direction (the models face +Z).
func _face(u: Unit3D, d: Vector3, dt: float, rate := 12.0) -> void:
	var want := atan2(d.x, d.z)
	u.rotation.y = lerp_angle(u.rotation.y, want, minf(1.0, dt * rate))


func _hero_attack(dt: float) -> void:
	_cool -= dt
	if hero.action == "attack" and hero.busy():
		if not _target.is_empty() and _target.dead <= 0.0:
			_face(hero, _target.u.position - hero.position, dt, 18.0)
		# the blow lands at 45 % of the swing
		if not _struck and hero.act_t >= hero.act_len * 0.45:
			_struck = true
			_land_hero_blow()
		return
	if _cool > 0.0 or (hero.busy() and hero.action != "attack"):
		return
	var best: Dictionary = {}
	var bd := ATK_RANGE
	for g in goblins:
		var dd: float = g.u.position.distance_to(hero.position)
		if g.dead <= 0.0 and dd < bd:
			bd = dd
			best = g
	if best.is_empty():
		return
	_target = best
	_struck = false
	_cool = 0.75
	hero.play("attack", 1.15)


func _land_hero_blow() -> void:
	var fwd := Vector3(sin(hero.rotation.y), 0, cos(hero.rotation.y))
	_slash(hero.position + fwd * 0.9 + Vector3(0, 0.9, 0))
	for g in goblins:
		if g.dead > 0.0:
			continue
		var to: Vector3 = g.u.position - hero.position
		if to.length() < ATK_RANGE + 0.3 and fwd.dot(to.normalized()) > 0.2:
			var dmg := randf_range(10.0, 15.0)
			g.hp -= dmg
			_number(g.u.position + Vector3(0, 1.5, 0), dmg, Color("#fff1c8"))
			g.u.flash()
			g.u.position += to.normalized() * 0.35
			if g.hp <= 0.0:
				g.dead = 0.001
				_kills += 1
				g.u.play("die")
			else:
				g.u.play("hit")


func _goblins(dt: float) -> void:
	for g in goblins.duplicate():
		var u: Unit3D = g.u
		if g.dead > 0.0:
			g.dead += dt
			if g.dead > 2.2:
				u.position.y -= dt * 0.8
			if g.dead > 3.2:
				goblins.erase(g)
				u.queue_free()
				_spawn_goblin(randi() % GOBLINS)
			continue
		g.cool -= dt
		var to: Vector3 = hero.position - u.position
		to.y = 0
		var dist := to.length()
		if u.action == "attack" and u.busy():
			_face(u, to, dt, 10.0)
			if not g.struck and u.act_t >= u.act_len * 0.5:
				g.struck = true
				if dist < 1.5:
					var dmg := randf_range(3.0, 5.0)
					hero_hp = maxf(1.0, hero_hp - dmg)
					hero.flash()
					_number(hero.position + Vector3(0, 2.1, 0), dmg, Color("#ff7a6a"))
					if not hero.busy():
						hero.play("hit")
			continue
		if u.busy():
			continue
		if dist > 1.15:
			var d := to / dist
			# keep apart from the other goblins
			for o in goblins:
				if o != g and o.dead <= 0.0:
					var away: Vector3 = u.position - o.u.position
					away.y = 0
					var l := away.length()
					if l < 1.0 and l > 0.001:
						d += away / l * (1.0 - l) * 1.5
			d = d.normalized()
			u.position += d * 2.6 * dt
			_face(u, d, dt)
			u.play("run")
		else:
			_face(u, to, dt)
			if g.cool <= 0.0:
				g.cool = randf_range(1.2, 1.8)
				g.struck = false
				u.play("attack", 0.9)
			else:
				u.play("idle")


## The white slash picture, turned to the camera, growing and fading.
func _slash(at: Vector3) -> void:
	var s := Sprite3D.new()
	s.texture = SLASH
	s.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	s.shaded = false
	s.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	s.pixel_size = 0.011
	s.flip_h = randf() < 0.5
	s.no_depth_test = true
	s.render_priority = 10
	s.position = at
	s.scale = Vector3.ONE * 0.6
	add_child(s)
	var tw := s.create_tween()
	tw.set_parallel(true)
	tw.tween_property(s, "scale", Vector3.ONE * 1.3, 0.22).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(s, "modulate:a", 0.0, 0.22).set_delay(0.16)
	tw.chain().tween_callback(s.queue_free)


func _number(at: Vector3, v: float, c: Color) -> void:
	var l := Label3D.new()
	l.text = str(roundi(v))
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.no_depth_test = true
	l.font_size = 44
	l.outline_size = 10
	l.modulate = c
	l.pixel_size = 0.01
	l.position = at
	add_child(l)
	var tw := l.create_tween()
	tw.set_parallel(true)
	tw.tween_property(l, "position:y", at.y + 0.8, 0.6)
	tw.tween_property(l, "modulate:a", 0.0, 0.6).set_delay(0.2)
	tw.chain().tween_callback(l.queue_free)


func _unhandled_input(ev: InputEvent) -> void:
	if (ev is InputEventKey and ev.pressed and ev.keycode == KEY_ESCAPE) or (ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_B):
		left = true
		get_tree().change_scene_to_file("res://scenes/main.tscn")


func _save_shot() -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(_shot)
	var avg := _fps_sum / maxf(1.0, _fps_n)
	print("[3dtest] shot=%s frames=%d avg_fps=%.1f kills=%d hero=%s renderer=%s" % [_shot, _n, avg, _kills,
		"glb" if hero.from_glb else "stand-in", RenderingServer.get_current_rendering_method()])
	get_tree().quit()
