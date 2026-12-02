## WorldMap — the 400×400 Defense map (web: setWorld(400, seed) in ui.js, geometry in data.js / world.js).
## Stage 1 keeps the shape only: five region rings, the rock rim past R5, the town square and the four roads,
## with the campfire cell blocked. Trees, rocks, ponds and lord clearings come with later stages.
class_name WorldMap
extends Node2D

const T := 32                      # tile size in px (data.js)
const N := 400                     # map side in tiles (Defense always uses 400)
const CX := N >> 1
const CY := N >> 1
const R := [56.0, 85.0, 115.0, 147.0, 181.0]   # R1..R5 for n>=400
const TOWN_R := 7

enum Tile { FOREST, SWAMP, CANYON, VOLCANO, FROST, ROCK, ROAD, TOWN }
## Placeholder ground colours, one per tile above (no art yet).
const TILE_COL := [
	Color("#2f4a2c"), Color("#2c4640"), Color("#47405a"), Color("#4a2e26"), Color("#5a6a78"),
	Color("#1a1d1c"), Color("#6b5636"), Color("#5c5a44"),
]

var seed_v := 1
var solid := PackedByteArray()    # 1 = blocks the player (web: solidCellP)
var region := PackedByteArray()   # 0..4 like regionOfCell()
var layer: TileMapLayer


func generate(s: int) -> void:
	seed_v = s
	solid.resize(N * N)
	region.resize(N * N)
	layer = TileMapLayer.new()
	layer.name = "Ground"
	layer.tile_set = _make_tileset()
	add_child(layer)
	for y in N:
		for x in N:
			var i := y * N + x
			var d := rr(x, y)
			var rg := 0 if d < R[0] else 1 if d < R[1] else 2 if d < R[2] else 3 if d < R[3] else 4
			region[i] = rg
			var t: int = rg
			if d >= R[4]:
				t = Tile.ROCK
				solid[i] = 1
			elif town_cell(x, y):
				t = Tile.TOWN
			elif road_cell(x, y):
				t = Tile.ROAD
			layer.set_cell(Vector2i(x, y), 0, Vector2i(t, 0))
	solid[CY * N + CX] = 1        # the campfire cell itself (web: i===CI)


func town_cell(x: int, y: int) -> bool:
	return maxi(absi(x - CX), absi(y - CY)) <= TOWN_R


func road_cell(x: int, y: int) -> bool:
	var ax := absi(x - CX)
	var ay := absi(y - CY)
	return rr(x, y) < R[0] - 1.5 and ((ax <= 1 and ay > TOWN_R) or (ay <= 1 and ax > TOWN_R))


## Distance from the centre in tiles, warped so region edges wobble (web: rr / wf, WV=2).
func rr(x: float, y: float) -> float:
	return Vector2(x - CX, y - CY).length() * wf(x, y)


func wf(x: float, y: float) -> float:
	var dx := x - CX
	var dy := y - CY
	var d := sqrt(dx * dx + dy * dy)
	if d < 9.0:
		return 1.0
	var a := atan2(dy, dx)
	var k := minf(1.0, (d - 9.0) / 28.0)
	var ph := float(seed_v % 997) / 97.0
	return 1.0 + k * (0.12 * sin(3.0 * a + ph) + 0.07 * sin(5.0 * a + ph * 1.7)
		+ 0.05 * sin(2.0 * a - ph * 0.6) + 0.16 * (vnoise(x / 14.0, y / 14.0) - 0.5))


## Value noise, bit-for-bit with the web vnoise() so the same seed gives the same map.
func vnoise(x: float, y: float) -> float:
	var xi := floori(x)
	var yi := floori(y)
	var xf := x - xi
	var yf := y - yi
	var u := xf * xf * (3.0 - 2.0 * xf)
	var v := yf * yf * (3.0 - 2.0 * yf)
	return (_h(xi, yi) * (1.0 - u) + _h(xi + 1, yi) * u) * (1.0 - v) \
		+ (_h(xi, yi + 1) * (1.0 - u) + _h(xi + 1, yi + 1) * u) * v


func _h(a: int, b: int) -> float:
	# JS: (a*374761393 + b*668265263 + seed*2246822519) | 0, done in doubles first
	var f := float(a) * 374761393.0 + float(b) * 668265263.0 + float(seed_v) * 2246822519.0
	var n := int(f) & 0xFFFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
	return float((n ^ (n >> 16)) & 0xFFFFFFFF) / 4294967295.0


func is_solid_cell(cx: int, cy: int) -> bool:
	if cx < 0 or cy < 0 or cx >= N or cy >= N:
		return true
	return solid[cy * N + cx] == 1


## Circle of radius r at (x, y) touches a solid cell (web: hitsP).
func hits(x: float, y: float, r: float) -> bool:
	for cy in range(floori((y - r) / T), floori((y + r) / T) + 1):
		for cx in range(floori((x - r) / T), floori((x + r) / T) + 1):
			if is_solid_cell(cx, cy):
				return true
	return false


func center_px() -> Vector2:
	return Vector2((CX + 0.5) * T, (CY + 0.5) * T)


func _make_tileset() -> TileSet:
	var img := Image.create(T * TILE_COL.size(), T, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for k in TILE_COL.size():
		var c: Color = TILE_COL[k]
		for py in T:
			for px in T:
				# a little speckle so movement is visible on flat ground
				var j := rng.randf_range(-0.035, 0.035)
				img.set_pixel(k * T + px, py, Color(c.r + j, c.g + j, c.b + j))
		if k != Tile.ROCK:
			for p in 3:
				var gx := rng.randi_range(3, T - 4)
				var gy := rng.randi_range(3, T - 4)
				img.set_pixel(k * T + gx, gy, c.lightened(0.18))
				img.set_pixel(k * T + gx, gy - 1, c.lightened(0.12))
	var src := TileSetAtlasSource.new()
	src.texture = ImageTexture.create_from_image(img)
	src.texture_region_size = Vector2i(T, T)
	for k in TILE_COL.size():
		src.create_tile(Vector2i(k, 0))
	var ts := TileSet.new()
	ts.tile_size = Vector2i(T, T)
	ts.add_source(src, 0)
	return ts
