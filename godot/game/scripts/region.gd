## Region — every 10 rounds the land changes (a chapter): 1 Forest · 2 Swamp · 3 Canyon · 4 Volcano · 5 Snowfield,
## then Mixed lands and the Abyss by turns (51–60 mixed, 61–70 abyss, 71–80 mixed, 81–100 abyss; past 100 they keep
## taking turns). A region changes:
##   - the world's colour (a tint multiplied into the day/night CanvasModulate, eased over 2 s) and the night's colour,
##   - the weather, drawn in screen space over the world (swamp fog, volcano ash, snow; mixed lands take the weather
##     of their first region; the abyss has slow violet motes),
##   - which monsters come: 35 % of a night's foes (from round 2) are swapped for one of the region's own.
## When it changes a short banner shows its name ("2장 · 늪"). Ground, tree and rock pictures stay the same for now:
## new art per region is listed in ART_TODO.md.
class_name Region
extends Node2D

const IDS := ["forest", "swamp", "canyon", "volcano", "frost", "mix", "abyss"]
const NAME := {
	"forest": ["숲", "Forest", "森林"], "swamp": ["늪", "Swamp", "沼泽"], "canyon": ["협곡", "Canyon", "峡谷"],
	"volcano": ["화산", "Volcano", "火山"], "frost": ["설원", "Snowfield", "雪原"], "mix": ["뒤섞인 땅", "Mixed Lands", "交错之地"],
	"abyss": ["심연", "The Abyss", "深渊"],
}
## world tint by day, night colour (in place of the night blue)
const TINT := {
	"forest": Color(1, 1, 1), "swamp": Color(0.8, 0.93, 0.84), "canyon": Color(1.0, 0.88, 0.74),
	"volcano": Color(1.0, 0.74, 0.62), "frost": Color(0.86, 0.94, 1.0), "abyss": Color(0.7, 0.6, 0.9),
}
const NIGHT := {
	"forest": Color(0.08, 0.16, 0.37), "swamp": Color(0.06, 0.17, 0.15), "canyon": Color(0.14, 0.11, 0.26),
	"volcano": Color(0.3, 0.09, 0.07), "frost": Color(0.13, 0.2, 0.42), "abyss": Color(0.13, 0.05, 0.22),
}
## the region's own monsters: [type, first round it may show]
const FOES := {
	"forest": [["wolf", 2], ["boar", 3], ["leafkin", 4], ["bee", 6]],
	"swamp": [["toad", 2], ["sporebat", 2], ["bat", 2]],
	"canyon": [["shard", 2], ["scorp", 2], ["burrower", 2]],
	"volcano": [["magma", 2], ["imp", 2], ["cinder", 2]],
	"frost": [["yeti", 2], ["snowwolf", 2], ["wisp", 2]],
	"abyss": [["bat", 2], ["wisp", 2], ["imp", 2], ["shard", 2], ["cinder", 2]],
}
const WEATHER := {"swamp": "fog", "volcano": "ash", "frost": "snow", "abyss": "motes"}
const SWAP := 0.35

var game: Node
var id := ""               # the region now ("" before the first round)
var ch := -1               # its chapter, 0 = rounds 1–10
var _tint := Color.WHITE   # eased toward tint_of(id)
var _night := Color(0.08, 0.16, 0.37)
var _ban := 0.0            # banner time left
var _parts: Array = []     # weather bits, screen space: [pos, speed, size, phase]
var _w := ""


static func chapter(day: int) -> int:
	return maxi(0, (day - 1) / 10)


static func id_of(day: int) -> String:
	var c := chapter(day)
	if c < 5:
		return IDS[c]
	if c == 5 or c == 7 or (c >= 10 and c % 2 == 1):
		return "mix"
	return "abyss"


## The two regions a mixed chapter blends (a different pair each time).
static func pair(c: int) -> Array:
	var a := c % 5
	return [IDS[a], IDS[(a + 2) % 5]]


func _parts_of(rid: String, c: int) -> Array:
	return pair(c) if rid == "mix" else [rid]


func tint() -> Color:
	return _tint


func night_col() -> Color:
	return _night


func weather() -> String:
	if id == "mix":
		for r in pair(ch):
			if WEATHER.has(r):
				return WEATHER[r]
		return ""
	return WEATHER.get(id, "")


func _target_tint() -> Color:
	var rs := _parts_of(id, ch)
	var t := Color(0, 0, 0)
	for r in rs:
		t += TINT[r]
	return Color(t.r / rs.size(), t.g / rs.size(), t.b / rs.size())


func _target_night() -> Color:
	var rs := _parts_of(id, ch)
	var t := Color(0, 0, 0)
	for r in rs:
		t += NIGHT[r]
	return Color(t.r / rs.size(), t.g / rs.size(), t.b / rs.size())


## One foe for tonight: the usual roll, sometimes swapped for one of the region's own.
func roll(day: int, howl: bool) -> String:
	var t := Rules.roll_foe(day, howl)
	if day < 2 or randf() >= SWAP:
		return t
	var pool: Array = []
	for r in _parts_of(id_of(day), chapter(day)):
		for f in FOES[r]:
			if day >= int(f[1]):
				pool.append(f[0])
	return t if pool.is_empty() else pool[randi() % pool.size()]


func display_name(rid := "") -> String:
	var r := id if rid == "" else rid
	return Data.L3(NAME[r][0], NAME[r][1], NAME[r][2])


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
			_tint = _target_tint()
			_night = _target_night()
		_w = ""
	var k := 1.0 - exp(-dt * 1.5)
	_tint = _tint.lerp(_target_tint(), k)
	_night = _night.lerp(_target_night(), k)
	_ban = maxf(0.0, _ban - dt)
	_step_weather(dt)
	queue_redraw()


func _step_weather(dt: float) -> void:
	var w := weather()
	if game.tower.active():
		w = ""
	var s := get_viewport().get_visible_rect().size
	if w != _w:
		_w = w
		_parts.clear()
		var n: int = {"fog": 9, "ash": 70, "snow": 90, "motes": 40}.get(w, 0)
		if not game.gfx_on:
			n = n / 2
		for i in n:
			_parts.append([Vector2(randf() * s.x, randf() * s.y), randf_range(0.6, 1.4), randf_range(0.6, 1.4), randf() * TAU])
	for p in _parts:
		var v := Vector2.ZERO
		match _w:
			"fog": v = Vector2(12.0, 2.0)
			"ash": v = Vector2(-14.0 + sin(p[3]) * 10.0, 34.0)
			"snow": v = Vector2(sin(p[3]) * 18.0, 52.0)
			"motes": v = Vector2(sin(p[3]) * 8.0, -12.0)
		p[3] += dt * 1.3
		var q: Vector2 = p[0] + v * float(p[1]) * dt
		var m := 160.0 if _w == "fog" else 8.0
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
			"fog":
				for j in 3:
					draw_circle(at + Vector2(j * 70.0 - 70.0, sin(p[3] + j) * 14.0), 120.0 * z, Color(0.75, 0.9, 0.8, 0.045 * dim))
			"ash":
				var glow := sin(p[3] * 3.0) > 0.85
				draw_circle(at, 1.6 * z, Color(1.0, 0.55, 0.2, 0.8) if glow else Color(0.35, 0.32, 0.3, 0.7 * dim))
			"snow":
				draw_circle(at, 1.8 * z, Color(1, 1, 1, 0.85 * dim))
			"motes":
				draw_circle(at, 2.2 * z, Color(0.72, 0.5, 1.0, 0.45 + 0.25 * sin(p[3] * 2.0)))
	# the region banner: "2장 · 늪", in and out over 2.8 s
	if _ban > 0.0 and id != "" and game.director.phase != "over":
		var u := 2.8 - _ban
		var a := minf(1.0, u / 0.4) * minf(1.0, _ban / 0.6)
		var font := ThemeDB.fallback_font
		var top := Data.L3("%d장" % (ch + 1), "Chapter %d" % (ch + 1), "第%d章" % (ch + 1))
		var nm := display_name()
		if id == "mix":
			var pr := pair(ch)
			nm += " · " + display_name(pr[0]) + "+" + display_name(pr[1])
		var y := s.y * 0.3
		var w := font.get_string_size(nm, HORIZONTAL_ALIGNMENT_CENTER, -1, 34).x
		draw_rect(Rect2(0, y - 46.0, s.x, 74.0), Color(0, 0, 0, 0.38 * a))
		var tw := font.get_string_size(top, HORIZONTAL_ALIGNMENT_CENTER, -1, 15).x
		draw_string(font, Vector2((s.x - tw) / 2.0, y - 26.0), top, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color(1, 0.85, 0.55, a))
		draw_string_outline(font, Vector2((s.x - w) / 2.0, y + 12.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, 6, Color(0, 0, 0, 0.7 * a))
		draw_string(font, Vector2((s.x - w) / 2.0, y + 12.0), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 34, Color(1, 0.97, 0.88, a))
