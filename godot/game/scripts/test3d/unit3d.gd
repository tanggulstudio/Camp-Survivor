## Unit3D — one figure in the 3D test: the glb model (assets/3d_test/<name>.glb) with its own animations, or, while
## that file is missing, a stand-in made of simple shapes that plays the same five actions by code.
## Actions: idle, run, attack, hit, die. Every mesh gets the toon material and an outline.
class_name Unit3D
extends Node3D

const TOON := preload("res://shaders/toon.gdshader")
const OUTLINE := preload("res://shaders/outline.gdshader")
const ACTIONS := {
	"idle": ["idle", "stand", "wait"],
	"run": ["run", "sprint", "walk", "move"],
	"attack": ["attack", "slash", "swing", "hit_a", "strike"],
	"hit": ["hit", "hurt", "damage", "impact", "react"],
	"die": ["die", "death", "dead", "fall", "down"],
}

var kind := "warrior"
var height := 1.8
var from_glb := false
var model: Node3D
var anim: AnimationPlayer
var clip := {}               # action -> animation name in the glb
var action := "idle"
var act_t := 0.0             # seconds since the action started
var act_len := 0.5           # how long a one-shot action lasts
var mats: Array[ShaderMaterial] = []
var _flash := 0.0
# stand-in parts
var _body: Node3D
var _arm: Node3D
var _legs: Array[Node3D] = []


func setup(k: String, h: float, tint: Color) -> void:
	kind = k
	height = h
	var path := "res://assets/3d_test/%s.glb" % k
	if ResourceLoader.exists(path):
		var ps := load(path) as PackedScene
		if ps:
			model = ps.instantiate() as Node3D
	if model:
		from_glb = true
		add_child(model)
		_fit_height()
		anim = _find_anim(model)
		_map_clips()
		_toonify(model)
	else:
		model = Node3D.new()
		add_child(model)
		_build_stand_in(tint)
	play("idle")


## Scale the glb so it stands `height` metres tall with its feet on the ground.
func _fit_height() -> void:
	var box := AABB()
	var first := true
	for m in _meshes(model):
		var b: AABB = (model.global_transform.affine_inverse() * m.global_transform) * m.get_aabb()
		box = b if first else box.merge(b)
		first = false
	if first or box.size.y <= 0.001:
		return
	var s := height / box.size.y
	model.scale = Vector3.ONE * s
	model.position.y = -box.position.y * s


func _meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(_meshes(c))
	return out


func _find_anim(n: Node) -> AnimationPlayer:
	if n is AnimationPlayer:
		return n
	for c in n.get_children():
		var a := _find_anim(c)
		if a:
			return a
	return null


## Match the glb's animation names to the five actions ("Armature|Run_Fast" counts as run).
func _map_clips() -> void:
	if anim == null:
		return
	var names := anim.get_animation_list()
	for act in ACTIONS:
		for key in ACTIONS[act]:
			for nm in names:
				if not clip.has(act) and String(nm).to_lower().contains(key):
					clip[act] = nm
	for act in ["idle", "run"]:
		if clip.has(act):
			anim.get_animation(clip[act]).loop_mode = Animation.LOOP_LINEAR
	for act in ["attack", "hit", "die"]:
		if clip.has(act):
			anim.get_animation(clip[act]).loop_mode = Animation.LOOP_NONE
	print("[3dtest] %s.glb animations %s -> %s" % [kind, names, clip])


## Every surface gets the toon shader (keeping its colour and texture) and an outline pass.
func _toonify(n: Node) -> void:
	var w := 0.022 / maxf(model.scale.x, 0.0001)
	for m in _meshes(n):
		if m.mesh == null:
			continue
		for i in m.mesh.get_surface_count():
			var src := m.get_active_material(i)
			var t := _toon(Color.WHITE, w)
			if src is BaseMaterial3D:
				var bm := src as BaseMaterial3D
				t.set_shader_parameter("albedo", bm.albedo_color)
				if bm.albedo_texture:
					t.set_shader_parameter("tex", bm.albedo_texture)
					t.set_shader_parameter("use_tex", true)
			m.set_surface_override_material(i, t)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _toon(c: Color, outline_w: float) -> ShaderMaterial:
	var t := ShaderMaterial.new()
	t.shader = TOON
	t.set_shader_parameter("albedo", c)
	var o := ShaderMaterial.new()
	o.shader = OUTLINE
	o.set_shader_parameter("width", outline_w)
	t.next_pass = o
	mats.append(t)
	return t


func _part(mesh: Mesh, c: Color, parent: Node3D, pos: Vector3) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.mesh = mesh
	m.material_override = _toon(c, 0.03)
	m.position = pos
	parent.add_child(m)
	return m


## A stand-in figure (faces +Z like a glTF model): body, head, two legs, an arm with a weapon.
func _build_stand_in(tint: Color) -> void:
	var k := height / 1.8
	_body = Node3D.new()
	model.add_child(_body)
	for sx in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(0.16 * sx * k, 0.62 * k, 0)
		_body.add_child(leg)
		var lm := BoxMesh.new()
		lm.size = Vector3(0.2, 0.6, 0.22) * k
		_part(lm, tint.darkened(0.45), leg, Vector3(0, -0.3 * k, 0))
		_legs.append(leg)
	var torso := CapsuleMesh.new()
	torso.radius = 0.32 * k
	torso.height = 0.9 * k
	_part(torso, tint, _body, Vector3(0, 1.0 * k, 0))
	var head := SphereMesh.new()
	head.radius = (0.3 if kind == "goblin" else 0.24) * k
	head.height = head.radius * 2.0
	var skin := Color("#8fc46a") if kind == "goblin" else Color("#f0c9a0")
	_part(head, skin, _body, Vector3(0, 1.62 * k, 0.02))
	if kind == "goblin":
		for sx in [-1.0, 1.0]:
			var ear := PrismMesh.new()
			ear.size = Vector3(0.12, 0.34, 0.08) * k
			var e := _part(ear, skin, _body, Vector3(0.3 * sx * k, 1.72 * k, 0))
			e.rotation.z = -1.1 * sx
	else:
		var helm := CylinderMesh.new()
		helm.top_radius = 0.2 * k
		helm.bottom_radius = 0.27 * k
		helm.height = 0.18 * k
		_part(helm, Color("#b9c2cc"), _body, Vector3(0, 1.8 * k, 0.02))
	for sx in [-1.0, 1.0]:
		var eye := SphereMesh.new()
		eye.radius = 0.045 * k
		eye.height = 0.09 * k
		var em := _part(eye, Color("#1b1410"), _body, Vector3(0.1 * sx * k, 1.66 * k, 0.22 * k * (1.25 if kind == "goblin" else 1.0)))
		(em.material_override as ShaderMaterial).next_pass = null
	_arm = Node3D.new()
	_arm.position = Vector3(0.4 * k, 1.28 * k, 0)
	_body.add_child(_arm)
	var am := BoxMesh.new()
	am.size = Vector3(0.16, 0.5, 0.16) * k
	_part(am, tint.lightened(0.1), _arm, Vector3(0, -0.22 * k, 0))
	var wm := BoxMesh.new()
	if kind == "goblin":
		wm.size = Vector3(0.12, 0.12, 0.55) * k
		_part(wm, Color("#7a5532"), _arm, Vector3(0, -0.45 * k, 0.22 * k))
	else:
		wm.size = Vector3(0.08, 0.06, 1.1) * k
		_part(wm, Color("#e8eef2"), _arm, Vector3(0, -0.45 * k, 0.5 * k))
	for m in _meshes(model):
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


## Start an action. One-shot actions (attack, hit, die) last `speed`-scaled clip length.
func play(act: String, speed := 1.0) -> void:
	if action == "die" and act != "die":
		return
	var same := act == action
	action = act
	if same and act in ["idle", "run"]:
		return
	act_t = 0.0
	act_len = {"attack": 0.55, "hit": 0.32, "die": 0.7}.get(act, 0.5) / speed
	if anim and clip.has(act):
		var a: Animation = anim.get_animation(clip[act])
		if act in ["attack", "hit", "die"]:
			act_len = a.length / speed
		anim.play(clip[act], 0.12, speed)
		if act in ["attack", "hit", "die"]:
			anim.seek(0.0, true)


func busy() -> bool:
	return action in ["attack", "hit", "die"] and act_t < act_len


func flash() -> void:
	_flash = 1.0


func _process(dt: float) -> void:
	act_t += dt
	if _flash > 0.0:
		_flash = maxf(0.0, _flash - dt * 6.0)
		for m in mats:
			m.set_shader_parameter("flash", _flash * 0.85)
	if not from_glb or not clip.has(action):
		_pose(dt)


## The stand-in's actions, drawn by moving its parts.
func _pose(_dt: float) -> void:
	if _body == null:
		return
	var t := Time.get_ticks_msec() / 1000.0 + get_instance_id() % 7
	var p := clampf(act_t / act_len, 0.0, 1.0)
	var k := height / 1.8
	_body.position = Vector3.ZERO
	_body.rotation = Vector3.ZERO
	_arm.rotation = Vector3(0.2, 0, 0)
	for i in _legs.size():
		_legs[i].rotation.x = 0.0
	match action:
		"idle":
			_body.position.y = sin(t * 2.4) * 0.025 * k
			_arm.rotation.x = 0.25 + sin(t * 2.4) * 0.06
		"run":
			var s := sin(t * 13.0)
			_legs[0].rotation.x = s * 0.75
			_legs[1].rotation.x = -s * 0.75
			_body.position.y = absf(s) * 0.07 * k
			_body.rotation.x = 0.16
			_arm.rotation.x = 0.5 - s * 0.5
		"attack":
			# wind up (0-35 %), swing down (35-55 %), recover
			var a := 0.0
			if p < 0.35:
				a = lerpf(0.2, -2.4, ease(p / 0.35, 0.5))
			elif p < 0.55:
				a = lerpf(-2.4, 1.3, ease((p - 0.35) / 0.2, 2.0))
			else:
				a = lerpf(1.3, 0.2, (p - 0.55) / 0.45)
			_arm.rotation.x = a
			_body.rotation.y = lerpf(0.35, -0.35, clampf((p - 0.3) / 0.3, 0.0, 1.0))
			_body.rotation.x = 0.12 if p > 0.35 else -0.05
		"hit":
			_body.rotation.x = -0.45 * sin(p * PI)
			_body.position.z = -0.12 * sin(p * PI) * k
		"die":
			var f := ease(p, 2.2)
			_body.rotation.x = -PI * 0.5 * f
			_body.position.y = 0.18 * k * f
			_body.position.z = -0.4 * k * f
			_arm.rotation.x = -1.4 * f
