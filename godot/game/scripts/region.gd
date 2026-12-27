## Region — every 10 rounds the land changes (a chapter):
##   1 Forest · 2 Swamp · 3 Canyon · 4 Volcano · 5 Snowfield, then the same lands again, dark and strong:
##   6 Dark Forest · 7 Poison Swamp · 8 Burning Canyon · 9 Frozen Snowfield · 10 The Abyss.
##   Past round 100 (endless) the five dark lands keep coming round in that order.
## A region changes:
##   - the ground, trees and rocks: assets/region/<folder>/ground.png · tree.png · rock.png (FOLDER maps the
##     region to its folder; frost uses "snow"). The ground picture is made seamless in code (its edges are
##     cross-faded with a half-shifted copy) and tiled under the roads and the town; trees and rocks are scattered
##     on open ground away from roads, the town and the lords' clearings (looks only, they block nothing).
##     The ground picture is laid at 1:1 (256 px = 8 tiles).
##     Dark lands use the same pictures, darker and deeper in colour. The Abyss has its own (assets/region/abyss/);
##     without them it would use the canyon's, turned violet.
##     A missing picture: the old flat ground, no trees or rocks.
##   - the world's colour (a tint multiplied into the day/night CanvasModulate, eased over 2 s) and the night's colour,
##   - the weather, drawn in screen space over the world (fog, ash, snow, violet motes),
##   - which monsters come: 35 % of a night's foes (from round 2) are swapped for one of the region's own,
##   - dark lands make more elites: each plain foe of the night may be an elite (15 %, the Abyss 20 %).
## When it changes a short banner shows its name ("2장 · 늪").
class_name Region
extends Node2D

## chapter 0..4, then the dark lands for chapters 5..9 (and again and again past 100)
const BASE := ["forest", "swamp", "canyon", "volcano", "frost"]
const DARK := ["dforest", "dswamp", "dcanyon", "dfrost", "abyss"]
const NAME := {
	"forest": ["숲", "Forest", "森林"], "swamp": ["늪", "Swamp", "沼泽"], "canyon": ["협곡", "Canyon", "峡谷"],
	"volcano": ["화산", "Volcano", "火山"], "frost": ["설원", "Snowfield", "雪原"],
	"dforest": ["어둠의 숲", "Dark Forest", "幽暗森林"], "dswamp": ["독의 늪", "Poison Swamp", "剧毒沼泽"],
	"dcanyon": ["불타는 협곡", "Burning Canyon", "燃烧峡谷"], "dfrost": ["얼어붙은 설원", "Frozen Snowfield", "冰封雪原"],
	"abyss": ["심연", "The Abyss", "深渊"],
}
## the land whose pictures and monsters a region uses
const OF := {"dforest": "forest", "dswamp": "swamp", "dcanyon": "canyon", "dfrost": "frost", "abyss": "canyon"}
## picture folders under assets/region/
const FOLDER := {"forest": "forest", "swamp": "swamp", "canyon": "canyon", "volcano": "volcano", "frost": "snow"}
## world tint by day (mild: the pictures carry the colour), night colour (in place of the night blue)
const TINT := {
	"forest": Color(1, 1, 1), "swamp": Color(0.9, 0.97, 0.9), "canyon": Color(1.0, 0.95, 0.88),
	"volcano": Color(1.0, 0.86, 0.8), "frost": Color(0.95, 0.98, 1.0),
	"dforest": Color(0.66, 0.7, 0.62), "dswamp": Color(0.62, 0.74, 0.56), "dcanyon": Color(0.86, 0.6, 0.5),
	"dfrost": Color(0.64, 0.72, 0.88), "abyss": Color(0.86, 0.8, 0.96),   # the Abyss has its own (dark) pictures
}
const NIGHT := {
	"forest": Color(0.08, 0.16, 0.37), "swamp": Color(0.06, 0.17, 0.15), "canyon": Color(0.14, 0.11, 0.26),
	"volcano": Color(0.3, 0.09, 0.07), "frost": Color(0.13, 0.2, 0.42),
	"dforest": Color(0.03, 0.07, 0.16), "dswamp": Color(0.03, 0.12, 0.06), "dcanyon": Color(0.24, 0.06, 0.03),
	"dfrost": Color(0.04, 0.09, 0.28), "abyss": Color(0.1, 0.03, 0.18),
}
## the region's own monsters: [type, first round it may show]
const FOES := {
	"forest": [["wolf", 2], ["boar", 3], ["leafkin", 4], ["bee", 6]],
	"swamp": [["toad", 2], ["sporebat", 2], ["bat", 2]],
	"canyon": [["shard", 2], ["scorp", 2], ["burrower", 2]],
	"volcano": [["magma", 2], ["imp", 2], ["cinder", 2]],
	"frost": [["yeti", 2], ["snowwolf", 2], ["wisp", 2]],
	"dforest": [["wolf", 2], ["boar", 2], ["leafkin", 2], ["sporebat", 2]],
	"dswamp": [["toad", 2], ["sporebat", 2], ["bat", 2]],
	"dcanyon": [["scorp", 2], ["magma", 2], ["cinder", 2], ["imp", 2]],
	"dfrost": [["yeti", 2], ["snowwolf", 2], ["wisp", 2]],
	"abyss": [["bat", 2], ["wisp", 2], ["imp", 2], ["shard", 2], ["cinder", 2]],
}
const WEATHER := {"swamp": "fog", "volcano": "ash", "frost": "snow", "dforest": "gloom", "dswamp": "poison",
	"dcanyon": "ash", "dfrost": "blizzard", "abyss": "motes"}
const ELITE := {"dforest": 0.15, "dswamp": 0.15, "dcanyon": 0.15, "dfrost": 0.15, "abyss": 0.2}
const SWAP := 0.35

var game: Node
var id := ""               # the region now ("" before the first round)
var ch := -1               # its chapter, 0 = rounds 1–10
var land: Land             # the pictures on the ground (in the world, under everything else)
var _tint := Color.WHITE   # eased toward TINT[id]
var _night := Color(0.08, 0.16, 0.37)
var _ban := 0.0            # banner time left
var _parts: Array = []     # weather bits, screen space: [pos, speed, size, phase]
var _w := ""
static var _art := {}      # region id -> {ground, tree, rock} textures (null when missing)


static func chapter(day: int) -> int:
	return maxi(0, (day - 1) / 10)


static func id_of(day: int) -> String:
	var c := chapter(day)
	return BASE[c] if c < 5 else DARK[(c - 5) % 5]


## the land a region stands on (its pictures and monsters): a dark land's light twin
static func base_of(rid: String) -> String:
	return OF.get(rid, rid)


static func is_dark(rid: String) -> bool:
	return DARK.has(rid)


func tint() -> Color:
	return _tint


func night_col() -> Color:
	return _night


func weather() -> String:
	return WEATHER.get(id, "")


## Elite chance for each plain foe tonight (dark lands only).
func elite_chance() -> float:
	return ELITE.get(id_of(game.director.day), 0.0)


## One foe for tonight: the usual roll, sometimes swapped for one of the region's own.
func roll(day: int, howl: bool) -> String:
	var t := Rules.roll_foe(day, howl)
	if day < 2 or randf() >= SWAP:
		return t
	var pool: Array = []
	for f in FOES[id_of(day)]:
		if day >= int(f[1]):
			pool.append(f[0])
	return t if pool.is_empty() else pool[randi() % pool.size()]


func display_name(rid := "") -> String:
	var r := id if rid == "" else rid
	return Data.L3(NAME[r][0], NAME[r][1], NAME[r][2])


# ---------- pictures ----------

## {tree, rock} for a region; dark lands tint them (Stage props), the Abyss has its own.
static func art(rid: String) -> Dictionary:
	if _art.has(rid):
		return _art[rid]
	var folder: String = "abyss" if rid == "abyss" else FOLDER.get(base_of(rid), "")
	var out := {}
	for k in ["tree", "rock"]:
		var path := "res://assets/region/%s/%s.png" % [folder, k]
		out[k] = load(path) if folder != "" and ResourceLoader.exists(path) else null
	out["flora"] = []
	for k in 4:
		var path := "res://assets/region/%s/f%d.png" % [folder, k + 1]
		if ResourceLoader.exists(path):
			out["flora"].append(load(path))
	_art[rid] = out
	return out


# ---------- each frame ----------

func _process(dt: float) -> void:
	var day: int = game.director.day
	var nid := id_of(day)
	var nch := chapter(day)
	if nid != id or nch != ch:
		var first := id == ""
		id = nid
		ch = nch
		_ban = 2.8
		if first:
			_tint = TINT[id]
			_night = NIGHT[id]
		_w = ""
		if land:
			land.set_region(id)
	var k := 1.0 - exp(-dt * 1.5)
	_tint = _tint.lerp(TINT[id], k)
	_night = _night.lerp(NIGHT[id], k)
	_ban = maxf(0.0, _ban - dt)
	_step_weather(dt)
	queue_redraw()


const COUNT := {"fog": 9, "gloom": 9, "poison": 10, "ash": 70, "snow": 90, "blizzard": 160, "motes": 40}


func _step_weather(dt: float) -> void:
	var w := weather()
	if game.tower.active():
		w = ""
	var s := get_viewport().get_visible_rect().size
	if w != _w:
		_w = w
		_parts.clear()
		var n: int = COUNT.get(w, 0)
		if not game.gfx_on:
			n = n / 2
		for i in n:
			_parts.append([Vector2(randf() * s.x, randf() * s.y), randf_range(0.6, 1.4), randf_range(0.6, 1.4), randf() * TAU])
	for p in _parts:
		var v := Vector2.ZERO
		match _w:
			"fog", "gloom", "poison": v = Vector2(12.0, 2.0)
			"ash": v = Vector2(-14.0 + sin(p[3]) * 10.0, 34.0)
			"snow": v = Vector2(sin(p[3]) * 18.0, 52.0)
			"blizzard": v = Vector2(-90.0 + sin(p[3]) * 20.0, 110.0)
			"motes": v = Vector2(sin(p[3]) * 8.0, -12.0)
		p[3] += dt * 1.3
		var q: Vector2 = p[0] + v * float(p[1]) * dt
		var m := 160.0 if _w in ["fog", "gloom", "poison"] else 8.0
		q.x = fposmod(q.x + m, s.x + 2.0 * m) - m
		q.y = fposmod(q.y + m, s.y + 2.0 * m) - m
		p[0] = q


func _draw() -> void:
	var s := get_viewport().get_visible_rect().size
	var dark: float = game.lights.dark if game.lights else 0.0
	var dim := 1.0 - dark * 0.55
	for p in _parts:
		var at: Vector2 = p[0]
		var z: float = p[2]
		match _w:
			"fog", "gloom", "poison":
				var fc := Color(0.75, 0.9, 0.8) if _w == "fog" else Color(0.2, 0.22, 0.26) if _w == "gloom" else Color(0.55, 0.85, 0.3)
				var fa := 0.045 if _w == "fog" else 0.07 if _w == "gloom" else 0.05
				for j in 3:
					draw_circle(at + Vector2(j * 70.0 - 70.0, sin(p[3] + j) * 14.0), 120.0 * z, Color(fc, fa * dim))
			"ash":
				var glow := sin(p[3] * 3.0) > (0.6 if id == "dcanyon" else 0.85)
				draw_circle(at, 1.6 * z, Color(1.0, 0.55, 0.2, 0.8) if glow else Color(0.35, 0.32, 0.3, 0.7 * dim))
			"snow", "blizzard":
				draw_circle(at, 1.8 * z, Color(1, 1, 1, 0.85 * dim))
			"motes":
				draw_circle(at, 2.2 * z, Color(0.72, 0.5, 1.0, 0.45 + 0.25 * sin(p[3] * 2.0)))
	# the region banner: "2장 · 늪", in and out over 2.8 s
	if _ban > 0.0 and id != "" and game.director.phase != "over":
		var u := 2.8 - _ban
		var a := minf(1.0, u / 0.4) * minf(1.0, _ban / 0.6)
		var font := UiKit.head()
		var top := Data.L3("%d장" % (ch + 1), "Chapter %d" % (ch + 1), "第%d章" % (ch + 1))
		var nm := display_name()
		var y := s.y * 0.3
		var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_CENTER, -1, 34).x
		var hw := maxf(220.0, w * 1.6)
		for q in [[-1.0, 0.0], [1.0, 0.0]]:
			var x0: float = s.x / 2.0
			var x1: float = s.x / 2.0 + float(q[0]) * hw
			var dk := Color(0.03, 0.02, 0.01, 0.66 * a)
			var cl := Color(0.03, 0.02, 0.01, 0.0)
			draw_polygon(PackedVector2Array([Vector2(x0, y - 48.0), Vector2(x1, y - 48.0), Vector2(x1, y + 28.0), Vector2(x0, y + 28.0)]), PackedColorArray([dk, cl, cl, dk]))
			var gd := Color(1.0, 0.78, 0.42, 0.8 * a)
			for yy in [y - 48.0, y + 27.0]:
				draw_polygon(PackedVector2Array([Vector2(x0, yy), Vector2(x1, yy), Vector2(x1, yy + 1.5), Vector2(x0, yy + 1.5)]), PackedColorArray([gd, Color(gd, 0.0), Color(gd, 0.0), gd]))
		var tw := font.get_string_size(top, HORIZONTAL_ALIGNMENT_CENTER, -1, 15).x
		var tc := Color(1, 0.55, 0.45, a) if is_dark(id) else Color(1, 0.85, 0.55, a)
		draw_string(font, Vector2((s.x - tw) / 2.0, y - 26.0), top, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, tc)
		draw_string_outline(font, Vector2((s.x - w) / 2.0, y + 12.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 6, Color(0, 0, 0, 0.7 * a))
		draw_string(font, Vector2((s.x - w) / 2.0, y + 12.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 0.97, 0.88, a))


## The land: one shaded quad (shaders/ground.gdshader) that blends the region's ground, the roads, the town's cobbles and
## the lords' clearings along ragged edges, and the trees and rocks, which stand on the Stage. Trees and rocks are only
## kept for the cells round the view, renewed when the view moves 4 cells or the region changes.
class Land extends Node2D:
	const PAD := 6
	const DIRT := {"forest": Color(0.92, 0.94, 0.88), "swamp": Color(0.62, 0.68, 0.60), "canyon": Color(1.22, 1.0, 0.86),
		"volcano": Color(0.62, 0.55, 0.56), "frost": Color(1.02, 1.18, 1.42), "abyss": Color(0.62, 0.56, 0.84)}
	const COBBLE := {"forest": Color(1, 1, 0.97), "swamp": Color(0.80, 0.90, 0.82), "canyon": Color(1.14, 1.0, 0.88),
		"volcano": Color(0.78, 0.70, 0.70), "frost": Color(1.0, 1.10, 1.24), "abyss": Color(0.78, 0.70, 1.0)}
	var world: WorldMap
	var game: Node
	var rid := ""
	var _box := Rect2i()
	var _mat: ShaderMaterial
	var _fade := 1.0

	func _ready() -> void:
		_mat = ShaderMaterial.new()
		_mat.shader = load("res://shaders/ground.gdshader")
		material = _mat
		for k in ["dirt", "cobble", "noise"]:
			_mat.set_shader_parameter(k, load("res://assets/ground/%s.png" % k))
		world.layer.visible = false      # the flat tiles stay only as data

	## One texel a tile: what lies there.
	func _bake_mask() -> void:
		var n := WorldMap.N
		var b := PackedByteArray()
		b.resize(n * n * 4)
		b.fill(0)
		for y in n:
			for x in n:
				var i := y * n + x
				if world.town[i] or world.layer.get_cell_atlas_coords(Vector2i(x, y)).x in [WorldMap.Tile.TOWN, WorldMap.Tile.WALL]:
					b[i * 4 + 1] = 255
				elif world.road[i]:
					b[i * 4] = 255
				elif world.clear[i]:
					b[i * 4 + 2] = 255
				elif world.rock[i]:
					b[i * 4 + 3] = 255
		_mat.set_shader_parameter("mask", ImageTexture.create_from_image(Image.create_from_data(n, n, false, Image.FORMAT_RGBA8, b)))

	func set_region(r: String) -> void:
		var first := rid == ""
		if first:
			_bake_mask()
		else:
			_mat.set_shader_parameter("land2", _mat.get_shader_parameter("land"))
			_mat.set_shader_parameter("land2_tint", _mat.get_shader_parameter("land_tint"))
		rid = r
		var b := "abyss" if r == "abyss" else Region.base_of(r)
		var dk := Region.is_dark(r) and r != "abyss"
		var k := 0.72 if dk else 1.0
		_mat.set_shader_parameter("land", load("res://assets/ground/%s.png" % b))
		_mat.set_shader_parameter("land_tint", Vector3(k, k, k))
		var d: Color = DIRT[b]
		var c: Color = COBBLE[b]
		_mat.set_shader_parameter("dirt_tint", Vector3(d.r, d.g, d.b) * (0.8 if dk else 1.0))
		_mat.set_shader_parameter("cobble_tint", Vector3(c.r, c.g, c.b) * (0.86 if dk else 1.0))
		_mat.set_shader_parameter("glow", 1.0 if b == "volcano" else 2.0 if b == "abyss" else 0.0)
		_mat.set_shader_parameter("wet", 1.0 if b == "swamp" else 0.0)
		_fade = 1.0 if first else 0.0
		_box = Rect2i()

	func _process(dt: float) -> void:
		if rid == "":
			return
		if _fade < 1.0:
			_fade = minf(1.0, _fade + dt / 2.5)
		_mat.set_shader_parameter("fade", _fade)
		var nc: Color = game.lights.shade if game.lights else Color.WHITE
		_mat.set_shader_parameter("night", Vector3(nc.r, nc.g, nc.b))
		_mat.set_shader_parameter("clouds", (1.0 - clampf(game.lights.dark / 0.76, 0.0, 1.0)) * (0.0 if game.tower.active() else 1.0))
		var vr: Rect2 = game.view_rect
		var T := WorldMap.T
		var c0 := Vector2i(floori(vr.position.x / T), floori(vr.position.y / T))
		var c1 := Vector2i(ceili(vr.end.x / T), ceili(vr.end.y / T))
		if _box.has_area() and _box.grow(-2).has_point(c0) and _box.grow(-2).has_point(c1):
			return
		_box = Rect2i(c0 - Vector2i(PAD, PAD), c1 - c0 + Vector2i(PAD * 2, PAD * 2))
		queue_redraw()
		_plant()

	func _draw() -> void:
		if rid == "" or not _box.has_area():
			return
		var T := WorldMap.T
		draw_rect(Rect2(_box.position * T, _box.size * T), Color.WHITE)

	## open ground: the five land tiles (the lords' clearings and their paths keep their own tile)
	func _open(x: int, y: int) -> bool:
		if x < 0 or y < 0 or x >= WorldMap.N or y >= WorldMap.N:
			return false
		return world.layer.get_cell_atlas_coords(Vector2i(x, y)).x <= WorldMap.Tile.FROST

	## Trees and rocks round the view, and the town's wall.
	func _plant() -> void:
		var a := Region.art(rid)
		var T := WorldMap.T
		var x0 := maxi(0, _box.position.x)
		var y0 := maxi(0, _box.position.y)
		var x1 := mini(WorldMap.N, _box.end.x)
		var y1 := mini(WorldMap.N, _box.end.y)
		var tr: Texture2D = a.get("tree")
		var rk: Texture2D = a.get("rock")
		# trees and rocks stand on the stage, sorted with the figures
		var st: Stage = game.stage
		st.begin("land")
		for y in range(y0, y1):
			for x in range(x0, x1):
				var h := world._h(x * 7 + 3, y * 13 + 5)
				if h >= 0.06 or not _free(x, y):
					continue
				var tex := tr if h < 0.035 else rk
				if tex == null:
					continue
				var big := tex == tr
				var hgt := (3.1 if big else 1.15) * T * (0.82 + 0.36 * world._h(y, x))
				var wd := hgt * tex.get_width() / tex.get_height()
				var foot := Vector2((x + 0.5) * T + (world._h(x, y * 3) - 0.5) * T * 0.8, (y + 0.85) * T + (world._h(y * 5, x) - 0.5) * T * 0.5)
				st.prop("land", y * WorldMap.N + x, tex, foot, wd, hgt, SWAY.get(Region.base_of(rid), 0.0) if big else 0.0, -1.0 if world._h(x + 11, y) < 0.5 else 1.0)
		st.end("land")
		# small plants between them, thicker in some places than in others
		var fl: Array = a.get("flora", [])
		st.flora_begin(_fl_rid != rid)
		_fl_rid = rid
		var few: bool = not game.gfx_on
		for y in range(y0, y1):
			for x in range(x0, x1):
				var h := world._h(x * 11 + 1, y * 17 + 9)
				var th := 0.05 + 0.26 * maxf(0.0, world.vnoise(x / 5.0, y / 5.0) - 0.35)
				if h > (th * 0.4 if few else th) or not _open(x, y) or fl.is_empty():
					continue
				if not _open(x - 1, y) or not _open(x + 1, y) or not _open(x, y + 1) or not _open(x, y - 1):
					continue
				var q := world._h(x * 5 + 2, y * 3 + 7)
				var k := 0 if q < 0.42 else 3 if q < 0.80 else 1 if q < 0.93 else 2
				var t: Texture2D = fl[k]
				var sc := 0.29 * (0.75 + 0.5 * world._h(y * 3, x * 7))
				st.flora(y * WorldMap.N + x, t, Vector2((x + world._h(x, y + 40)) * T, (y + world._h(y, x + 40)) * T), t.get_width() * sc, t.get_height() * sc, -1.0 if q * 100.0 - floorf(q * 100.0) < 0.5 else 1.0,
					k == 2 or STIFF.get(Region.base_of(rid) if rid != "abyss" else "abyss", []).has(k))
		st.flora_end()

	var _fl_rid := ""
	## which of a land's four small things are stones or crystals (they do not bend)
	const STIFF := {"canyon": [1, 2], "volcano": [0, 2], "frost": [1, 3], "abyss": [0, 2]}

	const SWAY := {"forest": 1.0, "swamp": 0.8, "canyon": 0.35, "volcano": 0.15, "frost": 0.6}

	## room for a tree or rock: open ground with no road, town or wall within 2 cells, not a clearing, not by the fire
	func _free(x: int, y: int) -> bool:
		if Vector2(x - WorldMap.CX, y - WorldMap.CY).length() < WorldMap.TOWN_R + 4:
			return false
		for dy in range(-2, 3):
			for dx in range(-2, 3):
				if not _open(x + dx, y + dy):
					return false
		return true
