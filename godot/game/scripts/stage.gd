## Stage — everything that stands on the ground, sorted by where its feet are: hero, friends, companions, summons,
## monsters, trees, rocks, buildings and the fire. Whoever stands lower on the screen is drawn in front.
## Owners ask for a picture with put() / prop() from their own _draw and keep drawing only what floats above it
## (bars, names). Under it lies `ground`: soft contact shadows, rings of light and the shadows cast by the sun or,
## at night, away from the campfire. light() also gives every figure an edge of light on the side facing the flames.
class_name Stage
extends Node2D

const FIRE_R := 7.5 * 32.0      # how far the campfire throws shadows

var game: Node
var ground: Node2D              # under the figures, over the land
var casting := true             # cast shadows (off with low effects)
var sun := Vector2(-0.6, -0.34) # where the top of a shadow lies by day, per px of height
var sun_a := 0.26
var dark := 0.0                 # 0 day … 1 full night
var fire := Vector2.ZERO
var fire_on := true

var _g := {}                    # group -> {id: Puppet}
var _p := {}                    # group -> {id: Prop}
var _corpses: Array = []        # [Puppet, seconds, kind, velocity, spin, base lift]
var _blob: Texture2D
var _ringt: Texture2D
var _quad: ArrayMesh
var _pmats := {}                # [sway, plant] -> ShaderMaterial
var _beat := {}                 # group -> frame count of the current pass


class Prop:
	var root: RID
	var ci: RID
	var sh: RID
	var blob: RID
	var tex: Texture2D
	var pos := Vector2.ZERO
	var box := Vector2.ONE
	var flip := 1.0
	var fade := 1.0
	var used := 0
	var tall := false


func _ready() -> void:
	y_sort_enabled = true
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_blob = _soft(96, 0.0, 1.0)
	_ringt = _soft(128, 0.72, 0.93)
	_quad = ArrayMesh.new()
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	# four rows, so a tree bends instead of shearing
	var vs := PackedVector2Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for k in 6:
		var y := k / 5.0
		vs.append_array([Vector2(-0.5, -y), Vector2(0.5, -y)])
		uv.append_array([Vector2(0, 1.0 - y), Vector2(1, 1.0 - y)])
		if k < 5:
			ix.append_array([k * 2, k * 2 + 1, k * 2 + 3, k * 2, k * 2 + 3, k * 2 + 2])
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_INDEX] = ix
	_quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)


## A soft disc (r0 = 0) or ring, white with alpha.
static func _soft(n: int, r0: float, r1: float) -> Texture2D:
	var im := Image.create(n, n, true, Image.FORMAT_LA8)
	for y in n:
		for x in n:
			var d := Vector2(x + 0.5 - n / 2.0, y + 0.5 - n / 2.0).length() / (n / 2.0)
			var v := 0.0
			if r0 <= 0.0:
				v = clampf(1.0 - d, 0.0, 1.0)
				v = v * v * (3.0 - 2.0 * v)
			else:
				var m := (r0 + r1) / 2.0
				v = clampf(1.0 - absf(d - m) / ((r1 - r0) / 2.0), 0.0, 1.0)
				v = v * v + 0.18 * clampf(1.0 - d / m, 0.0, 1.0) * float(d < m)
			im.set_pixel(x, y, Color(1, 1, 1, v))
	im.generate_mipmaps()
	return ImageTexture.create_from_image(im)


# ---------- figures ----------

## The puppet of one owner; made (or swapped, when the picture changed) on demand. null without a rig.
func put(group: String, id: Variant, key: String) -> Puppet:
	if not _g.has(group):
		_g[group] = {}
	var d: Dictionary = _g[group]
	var p: Puppet = d.get(id)
	if p != null and p.rig.key == key:
		p.used = _beat.get(group, 0)
		return p
	var r := Puppet.rig_of(key)
	if r == null:
		return null
	if p != null:
		_free_pup(p)
	p = Puppet.new(r, get_canvas_item(), ground.get_canvas_item())
	p.seed = fmod(float(hash(id) % 1000) * 0.137, 1.0)
	p.set_meta("blob", _flat(_blob))
	d[id] = p
	p.used = _beat.get(group, 0)
	return p


## begin() … put() … end(): figures of the group not asked for in between disappear.
func begin(group: String) -> void:
	_beat[group] = int(_beat.get(group, 0)) + 1


func end(group: String) -> void:
	var b: int = _beat.get(group, 0)
	for t in [_g, _p]:
		var d: Dictionary = t.get(group, {})
		for id in d.keys():
			if d[id].used != b:
				if t == _g:
					_free_pup(d[id])
				else:
					_free_prop(d[id])
				d.erase(id)


func drop(group: String, id: Variant) -> void:
	var d: Dictionary = _g.get(group, {})
	if d.has(id):
		_free_pup(d[id])
		d.erase(id)


func hide_one(group: String, id: Variant) -> void:
	var d: Dictionary = _g.get(group, {})
	if d.has(id):
		_hide(d[id])


func _hide(p: Puppet) -> void:
	p.hide()
	RenderingServer.canvas_item_set_visible(p.get_meta("blob"), false)
	if p.has_meta("ring"):
		RenderingServer.canvas_item_set_visible(p.get_meta("ring"), false)


func _free_pup(p: Puppet) -> void:
	RenderingServer.free_rid(p.get_meta("blob"))
	if p.has_meta("ring"):
		RenderingServer.free_rid(p.get_meta("ring"))
	p.free_items()


func _flat(t: Texture2D) -> RID:
	var c := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(c, ground.get_canvas_item())
	RenderingServer.canvas_item_set_default_texture_filter(c, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	RenderingServer.canvas_item_add_texture_rect(c, Rect2(-1, -1, 2, 2), t.get_rid())
	return c


## Sends a puppet out: contact shadow, cast shadow, edge light, then its joints.
func pose(p: Puppet, foot_w := -1.0, ring := Color(0, 0, 0, 0), ring_r := 0.0) -> void:
	var rs := RenderingServer
	light(p)
	p.push()
	var up := maxf(0.0, -p.lift.y)
	var w := (foot_w if foot_w > 0.0 else p.rig.unit * 2.2 * p.size) * (1.0 - minf(0.45, up / 60.0))
	var b: RID = p.get_meta("blob")
	rs.canvas_item_set_visible(b, true)
	rs.canvas_item_set_transform(b, Transform2D(0.0, Vector2(w, w * 0.36), 0.0, p.pos + Vector2(p.lift.x, 0)))
	rs.canvas_item_set_modulate(b, Color(0.01, 0.02, 0.05, 0.62 * p.tint.a * (1.0 - p.gone) * (1.0 - minf(0.5, up / 50.0))))
	if ring.a > 0.0:
		if not p.has_meta("ring"):
			p.set_meta("ring", _flat(_ringt))
			var m := CanvasItemMaterial.new()
			m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
			m.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
			p.set_meta("ringm", m)
			rs.canvas_item_set_material(p.get_meta("ring"), m.get_rid())
		var r: RID = p.get_meta("ring")
		rs.canvas_item_set_visible(r, true)
		rs.canvas_item_set_transform(r, Transform2D(0.0, Vector2(ring_r, ring_r * 0.4), 0.0, p.pos))
		rs.canvas_item_set_modulate(r, ring)
	elif p.has_meta("ring"):
		rs.canvas_item_set_visible(p.get_meta("ring"), false)


## Sun by day, campfire (or the moon) by night: the cast shadow and the lit edge.
func light(p: Puppet) -> void:
	var v := p.pos - fire
	var dist := v.length()
	var near := clampf(1.0 - dist / FIRE_R, 0.0, 1.0) if fire_on else 0.0
	if dark < 0.45 or near <= 0.0:
		p.shade_v = sun
		p.shade = sun_a * (1.0 - dark) if casting else 0.0
	else:
		var u := v / maxf(1.0, dist)
		p.shade_v = Vector2(u.x * 1.1, u.y * 0.75) * (0.45 + 0.8 * dist / FIRE_R)
		p.shade = 0.5 * dark * minf(1.0, near * 1.8) if casting else 0.0
	var warm := near * near * 0.75 + near * 0.35
	if dark > 0.15 and warm > 0.12:
		var dir := (fire + Vector2(0, -14) - p.pos + Vector2(0, p.rig.body * p.size * 0.4)).normalized()
		p.rim_dir = Vector2(dir.x, dir.y * 0.7 - 0.15).normalized()
		p.rim = Color(1.0, 0.55, 0.2, 1.7 * warm * dark)
	else:
		p.rim_dir = Vector2(-0.55, -0.83)
		p.rim = Color(1, 0.96, 0.86, 0.22).lerp(Color(0.55, 0.72, 1.0, 0.75), dark)
	if p.glow.a > 0.0:
		p.rim = p.glow


# ---------- things that stand still ----------

func prop(group: String, id: Variant, tex: Texture2D, pos: Vector2, w: float, h: float, sway := 0.0, flip := 1.0) -> Prop:
	if not _p.has(group):
		_p[group] = {}
	var d: Dictionary = _p[group]
	var p: Prop = d.get(id)
	var rs := RenderingServer
	if p != null and p.tex != tex:
		_free_prop(p)
		p = null
	if p == null:
		p = Prop.new()
		p.tex = tex
		p.root = rs.canvas_item_create()
		rs.canvas_item_set_parent(p.root, get_canvas_item())
		p.ci = _pitem(p.root, tex, sway)
		p.sh = _pitem(ground.get_canvas_item(), tex, sway)
		rs.canvas_item_set_light_mask(p.sh, 0)
		p.blob = _flat(_blob)
		d[id] = p
	p.used = _beat.get(group, 0)
	p.pos = pos
	p.box = Vector2(w, h)
	p.flip = flip
	p.tall = h > 50.0
	rs.canvas_item_set_transform(p.root, Transform2D(0.0, pos))
	rs.canvas_item_set_transform(p.ci, Transform2D(0.0, Vector2(w * flip, h), 0.0, Vector2.ZERO))
	rs.canvas_item_set_transform(p.blob, Transform2D(0.0, Vector2(w * 0.5, minf(w * 0.17, 13.0)), 0.0, pos + Vector2(0, -2)))
	rs.canvas_item_set_modulate(p.blob, Color(0.01, 0.02, 0.05, 0.6))
	_lit_prop(p)
	return p


func _pmat(sway: float, plant := false) -> ShaderMaterial:
	var k := [sway, plant]
	if not _pmats.has(k):
		var m := ShaderMaterial.new()
		m.shader = load("res://shaders/prop.gdshader")
		m.set_shader_parameter("sway", sway)
		m.set_shader_parameter("plant", 1.0 if plant else 0.0)
		_pmats[k] = m
	return _pmats[k]


func _pitem(parent: RID, tex: Texture2D, sway: float, plant := false) -> RID:
	var c := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(c, parent)
	RenderingServer.canvas_item_set_default_texture_filter(c, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	RenderingServer.canvas_item_set_material(c, _pmat(sway, plant).get_rid())
	RenderingServer.canvas_item_set_custom_rect(c, true, Rect2(-1.0, -1.25, 2.0, 1.45))
	RenderingServer.canvas_item_add_mesh(c, _quad.get_rid(), Transform2D(), Color.WHITE, tex.get_rid())
	return c


func _free_prop(p: Prop) -> void:
	for x in [p.ci, p.sh, p.root, p.blob]:
		RenderingServer.free_rid(x)


func _lit_prop(p: Prop) -> void:
	var rs := RenderingServer
	var v := p.pos - fire
	var dist := v.length()
	var near := clampf(1.0 - dist / FIRE_R, 0.0, 1.0) if fire_on else 0.0
	var sv := sun
	var sa := sun_a * (1.0 - dark)
	if dark >= 0.45 and near > 0.0 and dist > 8.0:
		var u := v / dist
		sv = Vector2(u.x, u.y * 0.75) * (0.4 + 0.6 * dist / FIRE_R)
		sa = 0.42 * dark * minf(1.0, near * 1.8)
	if not casting or dist <= 8.0:
		sa = 0.0
	rs.canvas_item_set_visible(p.sh, sa > 0.01)
	rs.canvas_item_set_transform(p.sh, Transform2D(Vector2(p.box.x * p.flip, 0), -sv * p.box.y, p.pos + Vector2(0, -2)))
	rs.canvas_item_set_self_modulate(p.sh, Color(0, 0, 0, sa))


## Grass, flowers and small stones: one item each, no shadow of their own; they bend in the wind and round the hero.
func flora(id: int, tex: Texture2D, pos: Vector2, w: float, h: float, flip: float, stiff: bool) -> void:
	var p: RID = _flora.get(id, RID())
	var rs := RenderingServer
	if not p.is_valid():
		p = _pitem(get_canvas_item(), tex, 0.0, not stiff)
		_flora[id] = p
		rs.canvas_item_set_transform(p, Transform2D(0.0, Vector2(w * flip, h), 0.0, pos))
	_fl_keep[id] = true


func flora_begin(fresh: bool) -> void:
	_fl_keep.clear()
	if fresh:
		for id in _flora:
			RenderingServer.free_rid(_flora[id])
		_flora.clear()


func flora_end() -> void:
	for id in _flora.keys():
		if not _fl_keep.has(id):
			RenderingServer.free_rid(_flora[id])
			_flora.erase(id)


var _flora := {}                # cell -> canvas item
var _fl_keep := {}


# ---------- the fallen ----------

## The last moment of a monster: small ones are thrown off their feet by the blow, big ones sink; both burn away.
func die(group: String, id: Variant, big: bool, dir: Vector2) -> void:
	var d: Dictionary = _g.get(group, {})
	var p: Puppet = d.get(id)
	if p == null:
		return
	d.erase(id)
	if not p.shown or _corpses.size() > 40:
		_free_pup(p)
		return
	_corpses.append([p, 0.0, big, dir * randf_range(120.0, 190.0), randf_range(1.5, 3.2) * (1.0 if dir.x >= 0.0 else -1.0), p.lift, p.pos])


func _process(dt: float) -> void:
	if game == null:
		return
	dark = clampf(game.lights.dark / 0.76, 0.0, 1.0) if game.lights else 0.0
	fire = game.core.position
	fire_on = not game.tower.active()
	casting = game.gfx_on
	# the sun crosses the sky once a day: shadows swing from one side to the other, long at both ends
	var dl: float = game.director.day_len() if game.director.phase == "day" else 1.0
	var u: float = clampf(game.director.t / maxf(1.0, dl), 0.0, 1.0) if game.director.phase == "day" else 0.15
	sun = Vector2(lerpf(-0.75, 0.75, u), -0.26 - 0.14 * absf(u - 0.5) * 2.0)
	sun_a = 0.30
	# the shadows of trees and buildings: an eighth of them each frame
	_turn = (_turn + 1) % 8
	var q := 0
	for g in _p:
		for id in _p[g]:
			q += 1
			if q % 8 == _turn:
				_lit_prop(_p[g][id])
	for m in _pmats.values():
		m.set_shader_parameter("hero", game.player.position + Vector2(0, 13))
		m.set_shader_parameter("fire", fire)
		m.set_shader_parameter("dark", dark)
		m.set_shader_parameter("lamp", Vector2(dark if fire_on else 0.0, FIRE_R))
	_fade_props(dt)
	for k in range(_corpses.size() - 1, -1, -1):
		var c: Array = _corpses[k]
		c[1] += dt
		var p: Puppet = c[0]
		var t: float = c[1]
		var life := 0.75 if c[2] else 0.42
		if t >= life:
			_free_pup(p)
			_corpses.remove_at(k)
			continue
		var w := t / life
		p.flash = maxf(0.0, 1.0 - t / 0.09)
		p.gone = clampf((w - 0.25) / 0.75, 0.0, 1.0)
		p.walk = 0.0
		if c[2]:
			p.sy = 1.0 - 0.35 * w * w
			p.sx = 1.0 + 0.12 * w
			p.lean = -0.25 * minf(1.0, w * 2.0)
			p.head = 0.35 * minf(1.0, w * 2.0)
		else:
			var v: Vector2 = c[3]
			p.pos = c[6] + Vector2(v.x, v.y * 0.6) * t * (1.0 - 0.4 * w)
			p.lift = (c[5] as Vector2) + Vector2(0, -sin(minf(1.0, w * 1.15) * PI) * 17.0)
			p.rot = float(c[4]) * w * (0.55 + 0.45 * w)
			p.arm = -1.1 * w
			p.off = 1.0 * w
			p.head = -0.4 * w
		pose(p)


var _turn := 0


## Tall things in front of the hero turn see-through so he is never lost behind a tree.
func _fade_props(dt: float) -> void:
	var hp: Vector2 = game.player.position + Vector2(0, 13)
	for g in _p:
		for id in _p[g]:
			var p: Prop = _p[g][id]
			if not p.tall:
				continue
			var hid: bool = p.pos.y > hp.y and p.pos.y - p.box.y * 0.92 < hp.y - 10.0 and absf(p.pos.x - hp.x) < p.box.x * 0.42 + 8.0
			var to := 0.38 if hid else 1.0
			if absf(to - p.fade) > 0.004:
				p.fade = move_toward(p.fade, to, dt * 4.0)
				RenderingServer.canvas_item_set_self_modulate(p.ci, Color(1, 1, 1, p.fade))


func clear_corpses() -> void:
	for c in _corpses:
		_free_pup(c[0])
	_corpses.clear()


func _exit_tree() -> void:
	clear_corpses()
	for g in _g:
		for id in _g[g]:
			_free_pup(_g[g][id])
	for g in _p:
		for id in _p[g]:
			_free_prop(_p[g][id])
	for id in _flora:
		RenderingServer.free_rid(_flora[id])
	_flora.clear()
	_g.clear()
	_p.clear()


## Figures on the stage now (tests).
func count(group := "") -> int:
	var n := 0
	for g in _g:
		if group == "" or g == group:
			n += _g[g].size()
	return n
