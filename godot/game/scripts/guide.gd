## Guide — the first five minutes, on the first run only: five steps, one short line each, with a bouncing arrow.
##   1 move · 2 buy one thing at the general store · 3 call the night · 4 use a skill · 5 hire a companion (inn).
## A step is done when the thing happens; "Skip" ends it at any time. Done or skipped, Meta.guide remembers it;
## Settings → "Show the guide again" starts it over. Hidden while a menu or a story scene is open.
## Not in bot runs, tests that pick a class from the command line, or play with friends (main.gd decides).
class_name Guide
extends Control

const INK := Color("#fff6dc")
const GOLD := Color("#ffd27a")
const BOX := Color(0.101, 0.075, 0.056, 0.9)

var game: Node
var step := -1            # -1 off, 0..4 the steps
var _t := 0.0
var _start := Vector2.ZERO
var _n0 := 0              # a count at the start of the step (bought, skills, companions)
var _skip := Button.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_skip.focus_mode = Control.FOCUS_NONE
	_skip.add_theme_font_size_override("font_size", 13)
	_skip.pressed.connect(finish)
	add_child(_skip)
	visible = false


func begin() -> void:
	step = 0
	_enter()
	visible = true


func finish() -> void:
	step = -1
	visible = false
	Meta.guide = true
	Meta.save_meta()


func _enter() -> void:
	_t = 0.0
	match step:
		0: _start = game.player.position
		1: _n0 = _bought()
		3: _n0 = int(game.cls.stt.get("skill", 0))
		4: _n0 = game.days.mates.size()


func _bought() -> int:
	var n := 0
	for k in game.shops.buys:
		n += int(game.shops.buys[k])
	return n


func _done() -> bool:
	match step:
		0: return game.player.position.distance_to(_start) > 2.5 * WorldMap.T
		1: return _bought() > _n0
		2: return game.director.phase == "night"
		3: return int(game.cls.stt.get("skill", 0)) > _n0
		4: return game.days.mates.size() > _n0
	return false


func _line() -> String:
	var touch: bool = Controls.touch_mode
	match step:
		0: return Data.L3("왼쪽을 누르고 끌어서 움직여 봐요", "Hold the left side and drag to move", "按住左侧拖动来移动") if touch \
			else Data.L3("WASD나 방향키로 움직여 봐요", "Move with WASD or the arrow keys", "用WASD或方向键移动")
		1: return Data.L3("상점에서 물건 하나를 사 봐요", "Buy one thing at the shop", "在商店买一件东西")
		2: return Data.L3("준비됐으면 밤을 불러요", "Ready? Call the night", "准备好了就呼唤夜晚")
		3: return Data.L3("스킬을 써 봐요", "Use a skill", "使用技能") if touch else Data.L3("R 키로 스킬을 써 봐요", "Press R to use a skill", "按R使用技能")
		4: return Data.L3("여관에서 동료를 고용해요", "Hire a companion at the inn", "在旅馆雇佣同伴")
	return ""


## Where the arrow points, in screen pixels (null: no arrow, the line sits in the middle).
func _target():
	var ct: Transform2D = get_viewport().get_canvas_transform()
	match step:
		0:
			return null
		1, 4:
			var id := "shop" if step == 1 else "inn"
			for k in game.shops.NPCS.size():
				if game.shops.NPCS[k][0] == id:
					return ct * (game.shops.npc_pos(k) + Vector2(0, -0.9 * WorldMap.T))
		2:
			var b: Button = game.hud.night_btn
			if b.visible:
				return b.get_global_rect().get_center() + Vector2(-b.size.x / 2.0, 0)
		3:
			if Controls.touch_mode:
				return game.touch_ui.button_center(0) + Vector2(0, -TouchUI.BTN / 2.0)
			var sb: Control = game.hud.skillbar
			if sb.visible:
				return sb.position + Vector2(60, 0)
	return null


func _process(dt: float) -> void:
	if step < 0:
		return
	var hide: bool = game.menu_open() or game.director.phase == "over"
	_skip.visible = not hide
	if hide:
		queue_redraw()
		return
	_t += dt
	if _done():
		game.sfx.play("level")
		step += 1
		if step >= 5:
			game.hud.toast(Data.L3("안내 끝! 불을 지켜요", "That's it! Keep the fire burning", "引导结束！守住篝火"), 2.0)
			finish()
			return
		_enter()
	var s := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = s
	_skip.text = Data.L3("안내 건너뛰기", "Skip guide", "跳过引导") + "  %d/5" % (step + 1)
	_skip.size = Vector2.ZERO
	_skip.position = Vector2((s.x - _skip.get_combined_minimum_size().x) / 2.0, 8.0)
	queue_redraw()


func _draw() -> void:
	if step < 0 or game.menu_open() or game.director.phase == "over":
		return
	var s := size
	var font := get_theme_default_font()
	var txt := _line()
	var fs := 17
	var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var tg = _target()
	var bob := sin(_t * 6.0) * 6.0
	var at: Vector2
	if tg == null:
		at = Vector2(s.x / 2.0, s.y * 0.3)
	else:
		var p: Vector2 = tg
		var m := 40.0
		var inside := Rect2(Vector2(m, m + 30.0), s - Vector2(m * 2.0, m * 2.0 + 30.0))
		var dir := Vector2.DOWN
		var tip := p
		if not inside.has_point(p):
			# off screen: the arrow sits on the edge, pointing the way
			var c := s / 2.0
			dir = (p - c).normalized()
			tip = c + dir * 4000.0
			tip = Vector2(clampf(tip.x, inside.position.x, inside.end.x), clampf(tip.y, inside.position.y, inside.end.y))
			var k := 1.0
			for ax in 2:
				var d := (p - c)[ax]
				if absf(d) > 0.001:
					var lim: float = (inside.end[ax] if d > 0 else inside.position[ax]) - c[ax]
					k = minf(k, lim / d)
			tip = c + (p - c) * k
		tip -= dir * (8.0 + absf(bob))
		var side := dir.orthogonal()
		var pts := PackedVector2Array([tip, tip - dir * 22.0 + side * 13.0, tip - dir * 22.0 - side * 13.0])
		draw_colored_polygon(pts, GOLD)
		draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[0]]), Color(0, 0, 0, 0.6), 2.0, true)
		at = tip - dir * 52.0
	# the one-line bubble
	var r := Rect2(at.x - tw / 2.0 - 12.0, at.y - 16.0, tw + 24.0, 32.0)
	r.position.x = clampf(r.position.x, 8.0, s.x - r.size.x - 8.0)
	r.position.y = clampf(r.position.y, 44.0, s.y - r.size.y - 8.0)
	draw_rect(r, BOX)
	draw_rect(r, GOLD, false, 1.5)
	draw_string(font, r.position + Vector2(12.0, 22.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, INK)
