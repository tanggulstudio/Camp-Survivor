## Minimap — the top-right map of the 40 tiles around the hero (art.js drawMini, ui.js mapColor / mapMarkers,
## polish.js markers, rounds.js planMini). The ground is painted once from the world map; on top: the fire,
## monsters (forest monsters paler, the chief big and red), tonight's sides (triangles, gold on boss rounds),
## the forest lords, totems and thieves (held at the edge when off the map), orbs, the hero's arrow and,
## with 8 or fewer raiders left at night, pulsing dots for each of them (also held at the edge).
class_name Minimap
extends Control

const V := 40                   # tiles across
## the chapter's land, darker than the ground itself so the markers stand out
const LAND := {"forest": Color8(58, 92, 48), "swamp": Color8(62, 68, 46), "canyon": Color8(126, 76, 50), "volcano": Color8(66, 48, 46),
	"frost": Color8(128, 148, 172), "abyss": Color8(50, 40, 64)}

var game: Node
var _tex: ImageTexture
var big := false        # tapped open: a big square in the middle of the screen; another tap closes it
var _rid := ""
var _idx := -1          # its place among the HUD's children while small


func _gui_input(ev: InputEvent) -> void:
	var tap: bool = (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) 		or (ev is InputEventScreenTouch and ev.pressed)
	if tap:
		set_big(not big)
		accept_event()


func set_big(on: bool) -> void:
	if on == big:
		return
	big = on
	var par := get_parent()
	if on:
		_idx = get_index()
		par.move_child(self, par.get_child_count() - 1)
	elif _idx >= 0:
		par.move_child(self, mini(_idx, par.get_child_count() - 1))
	if game:
		game.sfx.play("open" if on else "close")


func build() -> void:
	var w: WorldMap = game.world
	_rid = game.region.id if game.region else ""
	var land: Color = LAND.get("abyss" if _rid == "abyss" else Region.base_of(_rid), LAND["forest"])
	if Region.is_dark(_rid) and _rid != "abyss":
		land = land.darkened(0.25)
	var N := WorldMap.N
	var img := Image.create(N, N, false, Image.FORMAT_RGB8)
	for i in N * N:
		var c: Color
		if w.npc[i]:
			c = Color8(255, 224, 138)
		elif w.twall[i]:
			c = Color8(96, 96, 108)
		elif w.rock[i]:
			c = Color8(140, 170, 185) if w.region[i] == 4 else Color8(90, 90, 90)
		elif w.town[i]:
			c = Color8(122, 112, 96)
		elif w.road[i]:
			c = Color8(130, 106, 74)
		elif w.clear[i]:
			c = land.lerp(Color8(130, 106, 74), 0.45)
		else:
			c = land
		img.set_pixel(i % N, i / N, c)
	_tex = ImageTexture.create_from_image(img)
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST


func _process(_dt: float) -> void:
	if big:
		if not visible or game == null or game.menu_open():
			set_big(false)
		else:
			var sc := get_viewport().get_visible_rect().size
			var side := minf(sc.x, sc.y) * 0.82
			size = Vector2(side, side)
			position = (sc - size) / 2.0
	if visible:
		queue_redraw()


func _draw() -> void:
	if game == null or game.director == null:
		return
	if _tex == null or (game.region and game.region.id != _rid):
		build()
	var px := size.x
	var p: Player = game.player
	var T := float(WorldMap.T)
	var N := WorldMap.N
	var sx := clampf(p.position.x / T - V / 2.0, 0.0, N - V)
	var sy := clampf(p.position.y / T - V / 2.0, 0.0, N - V)
	var k := px / V
	var s := px / 120.0 * 0.9
	draw_rect(Rect2(Vector2.ZERO, size).grow(3.0), Color(0, 0, 0, 0.35))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0b120e"))
	draw_texture_rect_region(_tex, Rect2(Vector2.ZERO, size), Rect2(sx, sy, V, V))
	var P := func(at: Vector2) -> Vector2: return Vector2((at.x / T - sx) * k, (at.y / T - sy) * k)
	var inside := func(q: Vector2) -> bool: return q.x >= 0.0 and q.y >= 0.0 and q.x <= px and q.y <= px
	var hold := func(q: Vector2, m: float) -> Vector2: return Vector2(clampf(q.x, m, px - m), clampf(q.y, m, px - m))
	draw_circle(P.call(game.core.position), 3.2 * s, Color("#ffa047"))
	for e in game.live_enemies():
		if e.t == "burrower" and e.dig:
			continue
		var q: Vector2 = P.call(e.position)
		if e.fb != "" or e.totem or e.thief:
			var out: bool = not inside.call(q)
			q = hold.call(q, 7.0 * s)
			var a := 0.7 if out else 1.0
			var col := Color("#ffd27a") if e.fb != "" else Color("#c8a0ff") if e.totem else Color("#ffd23a")
			var r := (2.5 if out else 3.6) * s
			if e.fb != "":
				draw_colored_polygon(PackedVector2Array([q + Vector2(0, -r * 1.4), q + Vector2(r * 1.4, 0), q + Vector2(0, r * 1.4), q + Vector2(-r * 1.4, 0)]), Color(col, a))
				draw_polyline(PackedVector2Array([q + Vector2(0, -r * 1.4), q + Vector2(r * 1.4, 0), q + Vector2(0, r * 1.4), q + Vector2(-r * 1.4, 0), q + Vector2(0, -r * 1.4)]), Color(0, 0, 0, a), 1.0)
			elif e.totem:
				draw_rect(Rect2(q - Vector2(r, r), Vector2(r, r) * 2.0), Color(col, a))
			else:
				draw_circle(q, r, Color(col, a))
				draw_arc(q, r, 0.0, TAU, 12, Color(0, 0, 0, a), 1.0)
			continue
		if not inside.call(q):
			continue
		var big: bool = e.t == "chief"
		var ec := Color("#ff2a2a") if big else Color("#e08a6a") if e.wild else Color("#ff5a4a")
		if game.cb_on:
			# colour-blind mode: monsters are small crosses (orbs stay round, the hero a triangle)
			var rr := (3.5 if big else 2.2) * s
			draw_line(q - Vector2(rr, rr), q + Vector2(rr, rr), ec, 1.5 * s)
			draw_line(q - Vector2(rr, -rr), q + Vector2(rr, -rr), ec, 1.5 * s)
		else:
			draw_circle(q, (3.5 if big else 1.6) * s, ec)
	for o in game.nights.orbs:
		var q: Vector2 = P.call(o["p"])
		if inside.call(q):
			draw_circle(q, 3.2 * s, Color(Data.get_table("orbs")[o["k"]]["col"]))
	var d: RoundDirector = game.director
	for sm in d.side_summary():
		var q: Vector2 = hold.call(P.call(game.world.side_pos(sm["sd"])), 5.0 * s)
		var tri := PackedVector2Array([q + Vector2(0, -5) * s, q + Vector2(4.5, 4) * s, q + Vector2(-4.5, 4) * s])
		draw_colored_polygon(tri, Color("#ffcf5a") if sm["boss"] else Color("#ff5a46"))
		tri.append(tri[0])
		draw_polyline(tri, Color("#2a1410"), 1.0)
	var pa: Vector2 = P.call(p.position)
	var f := p.face
	var arrow := PackedVector2Array([Vector2(5, 0), Vector2(-3.5, -3.5), Vector2(-2, 0), Vector2(-3.5, 3.5)])
	var pts := PackedVector2Array()
	for v in arrow:
		pts.append(pa + (v * s).rotated(f))
	draw_colored_polygon(pts, Color.WHITE)
	pts.append(pts[0])
	draw_polyline(pts, Color.BLACK, 1.2 * s)
	if d.phase == "night":
		var rem: Array = game.live_enemies().filter(func(e): return not e.wild and not (e.t == "burrower" and e.dig))
		if not rem.is_empty() and rem.size() <= 8:
			var pu := 0.6 + 0.4 * sin(Time.get_ticks_msec() / 200.0)
			for e in rem:
				var q: Vector2 = P.call(e.position)
				var out: bool = not inside.call(q)
				q = hold.call(q, 4.0)
				draw_circle(q, 2.5 if out else 3.5, Color(1.0, 0.27, 0.24, pu))
				draw_arc(q, 2.5 if out else 3.5, 0.0, TAU, 12, Color.WHITE, 1.0)
	draw_style_box(_frame(), Rect2(Vector2.ZERO, size).grow(3.0))


static var _fr: StyleBoxFlat

static func _frame() -> StyleBoxFlat:
	if _fr == null:
		_fr = StyleBoxFlat.new()
		_fr.draw_center = false
		_fr.border_color = UiKit.BRASS
		_fr.set_border_width_all(4)
		_fr.set_corner_radius_all(6)
		_fr.shadow_color = Color(0, 0, 0, 0.0)
	return _fr
