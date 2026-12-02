## WorldMap — the 400×400 Defense map (web: setWorld(400, seed) in ui.js, geometry in data.js / world.js).
## Five region rings, the rock rim past R5, the town square with its wall and four gates, the four roads,
## the shop spots (solid, opened in stage 5) and the campfire cell, and the four forest lords' clearings with a path
## to the nearest road (defense.js genMap). Trees, rocks and ponds come later; the clearings are kept free of them.
## Monsters follow a path field like the web (engine.js computeFlow): only road and town cells lead to the fire.
class_name WorldMap
extends Node2D

const T := 32                      # tile size in px (data.js)
const N := 400                     # map side in tiles (Defense always uses 400)
const CX := N >> 1
const CY := N >> 1
const R := [56.0, 85.0, 115.0, 147.0, 181.0]   # R1..R5 for n>=400
const TOWN_R := 7

enum Tile { FOREST, SWAMP, CANYON, VOLCANO, FROST, ROCK, ROAD, TOWN, WALL, CLEAR }
## Placeholder ground colours, one per tile above (no art yet).
const TILE_COL := [
	Color("#2f4a2c"), Color("#2c4640"), Color("#47405a"), Color("#4a2e26"), Color("#5a6a78"),
	Color("#1a1d1c"), Color("#6b5636"), Color("#5c5a44"), Color("#7a6a58"), Color("#4a5e36"),
]
## Shops around the fire (world.js NPCS: dx, dy). Their cells block movement and paths.
const NPCS := [["shop", -4, -4], ["smith", 4, -4], ["gem", -4, 4], ["inn", 4, 4], ["tower", -2, -5], ["altar", 2, -5]]
const TORCHES := [[-2, -6], [2, -6], [-2, 6], [2, 6], [-6, -2], [-6, 2], [6, -2], [6, 2]]
## Spawn distance along a road in tiles (engine.js: round(20 × RS), RS = R1 / 26).
const SPAWN_OUT := 43
## The Challenge Tower arena (world.js AR): corner tile and side.
const AR := Vector2i(6, 6)
const AR_N := 17

var seed_v := 1
var solid := PackedByteArray()    # 1 = blocks the player (web: solidCellP)
var region := PackedByteArray()   # 0..4 like regionOfCell()
var rock := PackedByteArray()     # res 5: blocks everyone
var road := PackedByteArray()
var town := PackedByteArray()
var twall := PackedByteArray()    # fixed town wall (data.js twall): blocks the hero, paths go round to the gates
var npc := PackedByteArray()
var bsolid := PackedByteArray()   # a solid player building stands here (engine.js cellCost: 400 steps)
var clear := PackedByteArray()    # lord clearings and their paths: never filled with trees or rocks
var dist := PackedFloat32Array()  # path distance to the fire (INF = no path)
var road_d := PackedFloat32Array() # steps from the nearest path cell (for monsters off the road)
var layer: TileMapLayer
var _hd := PackedFloat32Array()
var _hi := PackedInt32Array()


func generate(s: int) -> void:
	seed_v = s
	# packed arrays are values in GDScript, so size each one by name
	solid.resize(N * N); solid.fill(0)
	region.resize(N * N); region.fill(0)
	rock.resize(N * N); rock.fill(0)
	road.resize(N * N); road.fill(0)
	town.resize(N * N); town.fill(0)
	twall.resize(N * N); twall.fill(0)
	npc.resize(N * N); npc.fill(0)
	bsolid.resize(N * N); bsolid.fill(0)
	clear.resize(N * N); clear.fill(0)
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
			if town_cell(x, y):
				town[i] = 1
				t = Tile.TOWN
				if maxi(absi(x - CX), absi(y - CY)) == TOWN_R and absi(x - CX) > 1 and absi(y - CY) > 1:
					twall[i] = 1
					solid[i] = 1
					t = Tile.WALL
			elif road_cell(x, y):
				road[i] = 1
				t = Tile.ROAD
			elif d >= R[4]:
				t = Tile.ROCK
				solid[i] = 1
				rock[i] = 1
			layer.set_cell(Vector2i(x, y), 0, Vector2i(t, 0))
	solid[CY * N + CX] = 1        # the campfire cell itself (web: i===CI)
	for n in NPCS:
		var i: int = (CY + n[2]) * N + CX + n[1]
		npc[i] = 1
		solid[i] = 1
	for clock in [11, 1, 5, 7]:
		_carve_lord(lord_cell(clock))
	_carve_arena()
	compute_flow()


## The Challenge Tower arena (world.js carveArena): a 17×17 square at tiles (6, 6) inside the rock rim,
## walled round its edge, with four pillars 4 tiles in from each corner. Reached only by entering the tower.
func _carve_arena() -> void:
	var a0 := AR
	var n := AR_N
	for y in range(a0.y, a0.y + n):
		for x in range(a0.x, a0.x + n):
			var i := idx(x, y)
			var inner := x > a0.x and x < a0.x + n - 1 and y > a0.y and y < a0.y + n - 1
			var pillar := (x - a0.x == 4 or x - a0.x == n - 5) and (y - a0.y == 4 or y - a0.y == n - 5)
			var open := inner and not pillar
			rock[i] = 0 if open else 1
			solid[i] = 0 if open else 1
			layer.set_cell(Vector2i(x, y), 0, Vector2i(Tile.TOWN if open else Tile.WALL, 0))


## Fixed lords sit 24 tiles out at a clock position (defense.js fbCell: round(24 × RS / 2.15)).
static func lord_cell(clock: int) -> Vector2i:
	var a := clock / 12.0 * TAU
	var D := roundi(24.0 * (R[0] / 26.0) / 2.15)
	return Vector2i(roundi(CX + sin(a) * D), roundi(CY - cos(a) * D))


## A round clearing (x² + y² ≤ 18) and a 3-wide path along its row to the centre column (defense.js genMap).
func _carve_lord(b: Vector2i) -> void:
	var clr := func(x: int, y: int) -> void:
		if x < 1 or y < 1 or x >= N - 1 or y >= N - 1:
			return
		var i := idx(x, y)
		clear[i] = 1
		if not road[i] and not town[i] and not rock[i]:
			layer.set_cell(Vector2i(x, y), 0, Vector2i(Tile.CLEAR, 0))
	for y in range(-4, 5):
		for x in range(-4, 5):
			if x * x + y * y <= 18:
				clr.call(b.x + x, b.y + y)
	for x in range(mini(CX, b.x), maxi(CX, b.x) + 1):
		for w in range(-1, 2):
			clr.call(x, b.y + w)


func ci() -> int:
	return CY * N + CX


func idx(x: int, y: int) -> int:
	return y * N + x


func cell_of(p: Vector2) -> int:
	var cx := floori(p.x / T)
	var cy := floori(p.y / T)
	if cx < 0 or cy < 0 or cx >= N or cy >= N:
		return -1
	return cy * N + cx


func cell_center(i: int) -> Vector2:
	return Vector2((i % N + 0.5) * T, (i / N + 0.5) * T)


## Monsters only stop at rock and water (update.js blockedHard).
func blocked_hard(p: Vector2) -> bool:
	var c := cell_of(p)
	return c < 0 or rock[c] == 1


## Dijkstra from the fire over road and town cells, skipping the town wall and shops (engine.js computeFlow):
## leaving a cell costs 1, or 400 when a solid player building stands on it, so monsters go round walls when
## there is a way and break through when there is not. Then a second pass for how far each cell is from that network.
func compute_flow() -> void:
	dist.resize(N * N)
	dist.fill(INF)
	_hd.clear()
	_hi.clear()
	dist[ci()] = 0.0
	_hpush(0.0, ci())
	while _hd.size() > 0:
		var d: float = _hd[0]
		var i: int = _hi[0]
		_hpop()
		if d > dist[i]:
			continue
		var x := i % N
		var nd := d + (400.0 if bsolid[i] and i != ci() else 1.0)
		for n in [i - 1 if x > 0 else -1, i + 1 if x < N - 1 else -1, i - N, i + N]:
			if n < 0 or n >= N * N:
				continue
			if rock[n] or not (road[n] or town[n]) or npc[n] or twall[n]:
				continue
			if nd < dist[n]:
				dist[n] = nd
				_hpush(nd, n)
	var q := PackedInt32Array()
	q.resize(N * N)
	var h := 0
	var tl := 0
	road_d.resize(N * N)
	road_d.fill(1e9)
	h = 0
	tl = 0
	for i in N * N:
		if dist[i] < INF:
			road_d[i] = 0.0
			q[tl] = i; tl += 1
	while h < tl:
		var i := q[h]; h += 1
		var x := i % N
		for n in [i - 1 if x > 0 else -1, i + 1 if x < N - 1 else -1, i - N, i + N]:
			if n < 0 or n >= N * N or rock[n] or twall[n] or road_d[n] <= road_d[i] + 1.0:
				continue
			road_d[n] = road_d[i] + 1.0
			q[tl] = n; tl += 1


## Binary min-heap on two arrays (engine.js hpush / hpop).
func _hpush(d: float, i: int) -> void:
	_hd.append(d)
	_hi.append(i)
	var k := _hd.size() - 1
	while k > 0:
		var pk := (k - 1) >> 1
		if _hd[pk] <= d:
			break
		_hd[k] = _hd[pk]
		_hi[k] = _hi[pk]
		k = pk
	_hd[k] = d
	_hi[k] = i


func _hpop() -> void:
	var ld: float = _hd[_hd.size() - 1]
	var li: int = _hi[_hi.size() - 1]
	_hd.resize(_hd.size() - 1)
	_hi.resize(_hi.size() - 1)
	var n := _hd.size()
	if n == 0:
		return
	var k := 0
	while true:
		var c := k * 2 + 1
		if c >= n:
			break
		if c + 1 < n and _hd[c + 1] < _hd[c]:
			c += 1
		if _hd[c] >= ld:
			break
		_hd[k] = _hd[c]
		_hi[k] = _hi[c]
		k = c
	_hd[k] = ld
	_hi[k] = li


## A road cell 43–46 tiles out on side sd (engine.js spawnEnemy); after 50 misses any side will do.
func spawn_cell(sd: int) -> int:
	for tries in 80:
		var s := sd if tries < 50 else randi() % 4
		var d: Vector2i = Rules.SIDE_D[s]
		var t2 := SPAWN_OUT + randi() % 4
		var o := randi() % 3 - 1
		var x := CX + d.x * t2 + (o if d.x == 0 else 0)
		var y := CY + d.y * t2 + (o if d.y == 0 else 0)
		var i := idx(x, y)
		if road[i] and not rock[i] and dist[i] < INF:
			return i
	return free_cell_near(idx(CX, CY - 39))


## Where tonight's wave appears on side sd (rounds.js sidePos: 20 × RS − 1.5 tiles out).
func side_pos(sd: int) -> Vector2:
	var d: Vector2i = Rules.SIDE_D[sd]
	var t2 := SPAWN_OUT - 1.5
	return Vector2((CX + d.x * t2 + 0.5) * T, (CY + d.y * t2 + 0.5) * T)


func free_cell_near(i0: int) -> int:
	var x0 := i0 % N
	var y0 := i0 / N
	for r in range(1, 8):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if not is_solid_cell(x0 + dx, y0 + dy):
					return idx(x0 + dx, y0 + dy)
	return i0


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
