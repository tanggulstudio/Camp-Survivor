## Puppet — one moving character on the Stage: a painted picture cut into body, weapon arm and other arm
## (assets/rig/*.png), laid on a small mesh whose corners know how much they follow each joint (data/rigs.bin, made by
## tools/art/bake.py). shaders/puppet.gdshader does the moving on the graphics card, so a crowd costs next to nothing here.
## The owner sets the fields and calls push(); feet stand on `pos`, which is also what the Stage sorts by.
class_name Puppet
extends RefCounted


class Rig:
	var key := ""
	var mesh: ArrayMesh
	var fix := {}            # what the shader needs to know about this picture: joints, unit, kind
	var tex: Texture2D
	var h := 100.0           # px above the feet, in the picture's own units
	var hw := 50.0           # half width
	var body := 100.0        # height of the solid part (halos and such left out)
	var unit := 17.0
	var kind := 0
	var rest0 := 0.0         # where the weapon arm / other arm point when nothing happens
	var rest1 := 0.0
	var len0 := 0.0
	var len1 := 0.0
	var has0 := false
	var has1 := false
	var sh0 := Vector2.ZERO
	var neck := Vector2(0, -60)


static var _buf := PackedByteArray()
static var _at := {}         # key -> byte offset in rigs.bin
static var _rigs := {}
static var _shader: Shader

var rig: Rig
var root: RID                # sorted by its y
var ci: RID                  # the picture, a child of root
var sh: RID                  # its cast shadow on the ground layer
var mat: RID                 # its own settings, shared by picture and shadow (per-instance uniforms run out at 64 – 256
                             # figures on phones and in browsers)
var used := -1               # the last frame its owner asked for it
var shown := false

var pos := Vector2.ZERO
var size := 0.3              # px on the ground per picture px
var lift := Vector2.ZERO     # offset from pos (jumps, lunges)
var rot := 0.0
var sx := 1.0
var sy := 1.0
var phase := 0.0
var walk := 0.0
var face := 1.0
var lean := 0.0
var arm := 0.0
var off := 0.0
var head := 0.0
var twist := 0.0
var flash := 0.0
var gone := 0.0
var wind := 0.0
var seed := 0.0
var tint := Color.WHITE
var rim := Color(0, 0, 0, 0)
var glow := Color(0, 0, 0, 0)   # its own edge light (elites, awakened): wins over the fire's
var rim_dir := Vector2(0, -1)
var shade := 0.3             # strength of the cast shadow (0 none)
var shade_v := Vector2(0.5, -0.35)   # where the top of the shadow lies, per px of height


static func _index() -> void:
	if not _at.is_empty():
		return
	_buf = FileAccess.get_file_as_bytes("res://data/rigs.bin")
	if _buf.size() < 6:
		_at[""] = 0
		return
	var n := _buf.decode_u16(4)
	var o := 6
	for k in n:
		var l := _buf[o]
		var key := _buf.slice(o + 1, o + 1 + l).get_string_from_ascii()
		_at[key] = o + 1 + l
		o += 1 + l
		var nv := _buf.decode_u16(o)
		var ni := _buf.decode_u16(o + 2)
		var nf := _buf[o + 4]
		o += 5 + nf * 4 + nv * 16 + ni * 2


## The rig of a picture ("cls/warrior_1", "en/goblin", "mate/war_2"), or null.
static func rig_of(key: String) -> Rig:
	if _rigs.has(key):
		return _rigs[key]
	_index()
	var r: Rig = null
	var path := "res://assets/rig/" + key.replace("/", "_") + ".png"
	if _at.has(key) and ResourceLoader.exists(path):
		r = _build(key, load(path))
	_rigs[key] = r
	return r


static func _build(key: String, tex: Texture2D) -> Rig:
	var o: int = _at[key]
	var nv := _buf.decode_u16(o)
	var ni := _buf.decode_u16(o + 2)
	var nf := _buf[o + 4]
	var f := _buf.slice(o + 5, o + 5 + nf * 4).to_float32_array()
	o += 5 + nf * 4
	var vs := PackedVector2Array()
	var uv := PackedVector2Array()
	vs.resize(nv)
	uv.resize(nv)
	for i in nv:
		vs[i] = Vector2(_buf.decode_s16(o + i * 4) / 32.0, _buf.decode_s16(o + i * 4 + 2) / 32.0)
		uv[i] = Vector2(_buf.decode_u16(o + nv * 4 + i * 4) / 65535.0, _buf.decode_u16(o + nv * 4 + i * 4 + 2) / 65535.0)
	# (float corners: the byte formats reach a 2D shader as plain zeros in the Compatibility renderer)
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	c0.resize(nv * 4)
	c1.resize(nv * 4)
	for i in nv * 4:
		c0[i] = _buf[o + nv * 8 + i] / 255.0
		c1[i] = _buf[o + nv * 12 + i] / 255.0
	var ix := PackedInt32Array()
	ix.resize(ni)
	for i in ni:
		ix[i] = _buf.decode_u16(o + nv * 16 + i * 2)
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = vs
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_CUSTOM0] = c0
	a[Mesh.ARRAY_CUSTOM1] = c1
	a[Mesh.ARRAY_INDEX] = ix
	var r := Rig.new()
	r.key = key
	r.tex = tex
	r.mesh = ArrayMesh.new()
	r.mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a, [], {},
		(Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT))
	r.h = f[0]
	r.hw = f[1]
	r.sh0 = Vector2(f[2], f[3])
	r.neck = Vector2(f[6], f[7])
	r.rest0 = f[10]
	r.rest1 = f[11]
	r.len0 = f[12]
	r.len1 = f[13]
	r.kind = int(f[14])
	r.has0 = f[16] > 0.5
	r.has1 = f[17] > 0.5
	r.body = f[18]
	r.unit = f[19]
	if _shader == null:
		_shader = load("res://shaders/puppet.gdshader")
	r.fix = {"sh0": Vector2(f[2], f[3]), "sh1": Vector2(f[4], f[5]), "neck": Vector2(f[6], f[7]), "hip": Vector2(f[8], f[9]),
		"unit": f[19], "kind": f[14], "cloth": f[20]}
	return r


## parent: the sorted layer; ground: the layer for cast shadows (none when invalid).
func _init(r: Rig, parent: RID, ground := RID()) -> void:
	rig = r
	mat = RenderingServer.material_create()
	RenderingServer.material_set_shader(mat, _shader.get_rid())
	for k in r.fix:
		RenderingServer.material_set_param(mat, k, r.fix[k])
	root = RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(root, parent)
	ci = _item(root)
	if ground.is_valid():
		sh = _item(ground)
		RenderingServer.canvas_item_set_light_mask(sh, 0)
	RenderingServer.canvas_item_set_visible(root, false)
	if sh.is_valid():
		RenderingServer.canvas_item_set_visible(sh, false)


func _item(parent: RID) -> RID:
	var c := RenderingServer.canvas_item_create()
	RenderingServer.canvas_item_set_parent(c, parent)
	RenderingServer.canvas_item_set_default_texture_filter(c, RenderingServer.CANVAS_ITEM_TEXTURE_FILTER_LINEAR_WITH_MIPMAPS)
	RenderingServer.canvas_item_set_material(c, mat)
	RenderingServer.canvas_item_add_mesh(c, rig.mesh.get_rid(), Transform2D(), Color.WHITE, rig.tex.get_rid())
	# the parts can swing far outside the picture: keep it from being culled at the screen's edge
	RenderingServer.canvas_item_set_custom_rect(c, true, Rect2(-rig.h * 1.3, -rig.h * 1.7, rig.h * 2.6, rig.h * 2.1))
	return c


func free_items() -> void:
	for x in [ci, sh, root, mat]:
		if x.is_valid():
			RenderingServer.free_rid(x)
	ci = RID()
	sh = RID()
	root = RID()
	mat = RID()


func hide() -> void:
	if shown:
		shown = false
		RenderingServer.canvas_item_set_visible(root, false)
		if sh.is_valid():
			RenderingServer.canvas_item_set_visible(sh, false)


## Everything back to standing still (a pooled puppet gets a new owner).
func reset() -> void:
	lift = Vector2.ZERO
	rot = 0.0
	sx = 1.0
	sy = 1.0
	phase = 0.0
	walk = 0.0
	lean = 0.0
	arm = 0.0
	off = 0.0
	head = 0.0
	twist = 0.0
	flash = 0.0
	gone = 0.0
	wind = 0.0
	tint = Color.WHITE
	rim = Color(0, 0, 0, 0)
	glow = Color(0, 0, 0, 0)
	shade = 0.3


var _rim := Color(0, 0, 0, 0)
var _dir := Vector2(0, -1)


## Sends the fields to the renderer.
func push() -> void:
	var rs := RenderingServer
	if not shown:
		shown = true
		rs.canvas_item_set_visible(root, true)
		if sh.is_valid():
			rs.canvas_item_set_visible(sh, true)
	rs.canvas_item_set_transform(root, Transform2D(0.0, pos))
	rs.canvas_item_set_transform(ci, Transform2D(rot, Vector2(size * sx, size * sy), 0.0, lift))
	rs.material_set_param(mat, "a", Vector4(phase, walk, face, lean))
	rs.material_set_param(mat, "b", Vector4(arm, off, head, twist))
	rs.material_set_param(mat, "c", Vector4(flash, gone, wind, seed))
	if rim != _rim:
		_rim = rim
		rs.material_set_param(mat, "rim", Vector4(rim.r, rim.g, rim.b, rim.a))
	if rim_dir != _dir:
		_dir = rim_dir
		rs.material_set_param(mat, "d", rim_dir)
	rs.canvas_item_set_self_modulate(ci, tint)
	if sh.is_valid():
		var on := shade > 0.01 and gone < 0.6
		rs.canvas_item_set_visible(sh, on)
		if on:
			# lay the picture down on the ground: x stays, height runs along shade_v
			var up := -lift.y
			rs.canvas_item_set_transform(sh, Transform2D(Vector2(size * sx, 0), -shade_v * size * sy, pos + Vector2(lift.x, 0) + shade_v * up))
			# black tells the shader to draw a shadow
			rs.canvas_item_set_self_modulate(sh, Color(0, 0, 0, shade * tint.a))
