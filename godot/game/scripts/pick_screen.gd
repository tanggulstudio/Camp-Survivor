## PickScreen — "Choose your class" before round 1 (classes.js openPick / pickClass, #ovPick).
## On the left the chosen class stands on a stone round, alive (puppet.gd): it breathes, attacks and shows its second
## and third promotion in turn, with its name, one line about it, its four skills as medallions and its passives.
## On the right every class as a round portrait: 13 classes, 4 locked hidden ones and Random (8 % hidden class).
## Tap a portrait to look at it, tap it again or press Start to take it. Arrows / a pad move the choice, Enter / A takes it.
class_name PickScreen
extends Control

signal picked(c: String)
signal back

const INK := Color("#f6eedc")
const DIM := Color("#b9ad94")

var _bg: ColorRect
var _grid: GridContainer
var _scroll: ScrollContainer
var _title: Label
var _sub: Label                # one line about the class
var _name: Label
var _pas: Label
var _skd: Label                # the skill under the pointer
var _first: Button
var _codex_btn: Button         # Back
var _start: Button
var _em: Label
var _view: Control             # the round with the hero on it
var _sks: Array[Button] = []
var _tiles := {}               # class id -> Button
var _sel := ""
var _sel_sk := 0
var _shade: Node2D
var _cast: Node2D
var _pup: Puppet
var _pup_key := ""
var _tier := 1
var _t := 0.0
var _st := Strike.new()
var TILE := 78.0               # portrait size, fitted to the room there is
var _swung := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	theme = UiKit.theme()
	_bg = ColorRect.new()
	_bg.color = Color(0.045, 0.035, 0.032, 0.97)
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_bg)
	_view = Control.new()
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_view.texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_view.draw.connect(_draw_view)
	add_child(_view)
	_shade = Node2D.new()
	_cast = Node2D.new()
	_view.add_child(_shade)
	_view.add_child(_cast)
	_title = _lbl("", 26, UiKit.GOLD, true)
	add_child(_title)
	_em = _lbl("", 13, Color("#ff9a4a"))
	add_child(_em)
	_name = _lbl("", 34, INK, true)
	_name.add_theme_constant_override("outline_size", 8)
	_name.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	add_child(_name)
	_sub = _lbl("", 15, INK)
	add_child(_sub)
	_skd = _lbl("", 13, UiKit.GOLD)
	add_child(_skd)
	_pas = _lbl("", 12, DIM)
	add_child(_pas)
	for i in 4:
		var b := Button.new()
		var e := StyleBoxEmpty.new()
		for k in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(k, e)
		b.focus_mode = Control.FOCUS_NONE
		b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.draw.connect(func():
			var ids: Array = Data.get_table("classes").get(_sel, {}).get("sk", [])
			if i >= ids.size():
				return
			var c := b.size / 2.0
			if _sel_sk == i:
				b.draw_circle(c, c.x + 3.0, Color(1.0, 0.82, 0.45, 0.45))
			UiKit.medal(b, c, c.x, UiKit.skill(ids[i])))
		b.mouse_entered.connect(func(): _show_skill(i))
		b.pressed.connect(func(): _show_skill(i))
		add_child(b)
		_sks.append(b)
	# Back: to the difficulty screen (Esc does the same)
	_codex_btn = Button.new()
	_codex_btn.focus_mode = Control.FOCUS_ALL
	_codex_btn.add_theme_font_size_override("font_size", 15)
	UiKit.style_button(_codex_btn, false, 10, 14.0, 6.0)
	_codex_btn.pressed.connect(func(): back.emit())
	add_child(_codex_btn)
	_start = Button.new()
	_start.focus_mode = Control.FOCUS_ALL
	_start.add_theme_font_override("font", UiKit.head())
	_start.add_theme_font_size_override("font_size", 24)
	UiKit.style_button(_start, true, 14, 26.0, 8.0)
	_start.pressed.connect(func(): _pick(_sel))
	add_child(_start)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScroll.attach(_scroll)   # drag the list with a finger
	add_child(_scroll)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 8)
	_scroll.add_child(_grid)
	get_viewport().size_changed.connect(_fit)
	Data.lang_changed.connect(func(_l): build())
	build()


func build() -> void:
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()
	_tiles.clear()
	_title.text = Data.L3("직업 고르기", "Choose your class", "选择职业")
	_start.text = Data.L3("시작!", "Start!", "开始！")
	refresh_embers()
	var classes: Dictionary = Data.get_table("classes")
	_first = null
	for c in ClassSys.BASE_CLS:
		var b := _tile(c, UiKit.face(c, 1), classes[c]["n"][0], Color(classes[c]["col"]))
		if _first == null:
			_first = b
	_tile("random", null, Data.L3("랜덤", "Random", "随机"), UiKit.GOLD)
	for c in ClassSys.HID_CLS:
		var b := _tile("", null, "???", DIM)
		b.disabled = true
		b.focus_mode = Control.FOCUS_NONE
		b.tooltip_text = Data.L3("히든 직업 · 히든 피스로 전직하거나 랜덤으로 만나요", "Hidden class · unlock with a hidden piece or roll it at random", "隐藏职业 · 用隐藏碎片转职或随机获得")
	_select(_sel if _tiles.has(_sel) else ClassSys.BASE_CLS[0])
	_fit()


func refresh_embers() -> void:
	_codex_btn.text = Data.L3("돌아가기", "Back", "返回")
	var dn := ""
	for d in Meta.diffs():
		if d["id"] == Meta.diff:
			dn = d["n"]
	var mt := []
	for m in Meta.muts():
		if Meta.mut.has(m["id"]):
			mt.append(m["n"])
	_em.text = dn + (" · " + ", ".join(mt) if not mt.is_empty() else "")


## A round portrait with its name; the chosen one glows in its class colour.
func _tile(id: String, tex: Texture2D, nm: String, col: Color) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(TILE, TILE + 20.0)
	b.focus_mode = Control.FOCUS_ALL
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var e := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "focus", "disabled"]:
		b.add_theme_stylebox_override(k, e)
	b.draw.connect(func():
		var c := Vector2(b.size.x / 2.0, TILE / 2.0)
		var on := id != "" and id == _sel
		var hot := b.is_hovered() and not b.disabled
		var r := TILE / 2.0 - (4.0 if on else 6.0 if hot else 8.0)
		if on:
			b.draw_circle(c, r + 5.0, Color(col.lightened(0.25), 0.9))
			b.draw_circle(c, r + 2.0, Color(0.05, 0.03, 0.02))
		if tex != null:
			UiKit.medal(b, c, r, tex)
		else:
			UiKit.medal(b, c, r, UiKit.tex("ic/lock") if id == "" else UiKit.tex("ic/star"), 0.0, 0.0, Color(0.55, 0.55, 0.6) if id == "" else Color.WHITE)
		UiKit.text(b, Vector2(b.size.x / 2.0, TILE + 13.0), nm, 13 if nm.length() < 8 else 11, Color(1, 0.96, 0.86) if on else INK if id != "" else Color(DIM, 0.6), 0.5, 4))
	if id != "":
		_tiles[id] = b
		# arrows and the pad choose by moving the focus; a click first shows, a second one takes
		b.focus_entered.connect(func():
			if not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
				_select(id))
		b.pressed.connect(func():
			if _sel == id:
				_pick(id)
			else:
				_select(id))
	_grid.add_child(b)
	return b


func _select(id: String) -> void:
	if id == "":
		return
	_sel = id
	_tier = 1
	_t = 0.0
	_swung = false
	_st.el = -1.0
	for k in _tiles:
		(_tiles[k] as Button).queue_redraw()
	var classes: Dictionary = Data.get_table("classes")
	var rnd := id == "random"
	for b in _sks:
		b.visible = not rnd
	_skd.visible = not rnd
	_pas.visible = not rnd
	if rnd:
		_name.text = Data.L3("랜덤", "Random", "随机")
		_name.add_theme_color_override("font_color", UiKit.GOLD)
		_sub.text = Data.L3("8% 확률로 히든 직업으로 시작해요", "8% chance to start as a hidden class", "8%概率以隐藏职业开局")
	else:
		var C: Dictionary = classes[id]
		_name.text = C["n"][0]
		_name.add_theme_color_override("font_color", Color(C["col"]).lightened(0.45))
		_sub.text = C["d"]
		var pas: Dictionary = Data.get_table("passives")
		var ps := []
		for i in 2:
			ps.append(ClassSys.pk_text(pas[id][i][0], pas[id][i][1][0]))
		_pas.text = " · ".join(ps)
		_show_skill(0)
	_swap_puppet()
	_view.queue_redraw()


func _show_skill(i: int) -> void:
	_sel_sk = i
	var ids: Array = Data.get_table("classes").get(_sel, {}).get("sk", [])
	if i < ids.size():
		var sd: Dictionary = Data.get_table("skills").get(ids[i], {})
		var when: String = ["", "Lv 3", Data.L3("2차", "T2", "二转"), Data.L3("3차", "T3", "三转")][i]
		_skd.text = "%s%s — %s" % [sd.get("name", ids[i]), " (" + when + ")" if when != "" else "", Hud.clean(sd.get("desc", ""))]
	for b in _sks:
		b.queue_redraw()


func _swap_puppet() -> void:
	var key := "" if _sel == "random" else ClassArt.key(_sel, _tier)
	if key == _pup_key and _pup != null:
		return
	if _pup != null:
		_pup.free_items()
		_pup = null
	_pup_key = key
	var r := Puppet.rig_of(key) if key != "" else null
	if r != null:
		_pup = Puppet.new(r, _cast.get_canvas_item(), _shade.get_canvas_item())


func _exit_tree() -> void:
	if _pup != null:
		_pup.free_items()
		_pup = null
		_pup_key = ""


func _process(dt: float) -> void:
	if not is_visible_in_tree():
		return
	dt = minf(dt, 0.05)
	_t += dt
	# three looks in turn: stand, strike, then the next promotion
	if _t > 3.0:
		_t = 0.0
		_swung = false
		if _sel != "random":
			_tier = _tier % 3 + 1
			_swap_puppet()
			_name.text = Data.get_table("classes")[_sel]["n"][_tier - 1]
			_view.queue_redraw()
	if _t > 1.0 and not _swung:
		_swung = true
		_st.start(Strike.style_of(_sel), 2.0)
		_st.sc = 1.25
	_st.step(dt)
	if _pup == null:
		return
	var p := _pup
	var c := Vector2(_view.size.x / 2.0, _view.size.y * 0.80)
	var k := _view.size.y / 330.0
	p.pos = c
	p.size = 128.0 * k / maxf(10.0, -p.rig.neck.y)
	var pz := _st.pose()
	var l := _st.limbs(p.rig, 0.05)
	p.lift = Vector2(float(pz["f"]) * 2.6 * k, -float(pz["up"]) * 2.0 * k)
	p.sx = float(pz["sx"])
	p.sy = float(pz["sy"])
	p.arm = float(l[0]) + sin(_t * 2.1) * 0.03
	p.off = float(l[1]) - sin(_t * 2.1 + 0.7) * 0.03
	p.head = float(l[2])
	p.twist = float(l[3]) + sin(_t * 1.4) * 0.10
	p.lean = float(pz["rot"]) * 0.8
	p.wind = -0.25 + 0.15 * sin(_t * 1.7) + float(pz["f"]) * 0.05
	p.flash = maxf(0.0, 1.0 - _t / 0.25) * 0.7 if _tier > 1 else 0.0
	p.rim = Color(1.0, 0.86, 0.62, 0.7)
	p.rim_dir = Vector2(-0.6, -0.8)
	p.shade_v = Vector2(0.55, -0.24)
	p.shade = 0.45
	p.push()


## The hero's stone round: light from above in the class colour, dust in it.
func _draw_view() -> void:
	var s := _view.size
	var c := Vector2(s.x / 2.0, s.y * 0.80)
	var k := s.y / 330.0
	var col := UiKit.GOLD if _sel == "random" else Color(Data.get_table("classes").get(_sel, {}).get("col", "#888888"))
	var hi := col.lightened(0.3)
	for i in 10:
		_view.draw_circle(c + Vector2(0, -90.0 * k), (40.0 + i * 17.0) * k, Color(hi, 0.022))
	var top := PackedVector2Array([Vector2(c.x - 34.0 * k, 0), Vector2(c.x + 34.0 * k, 0), Vector2(c.x + 118.0 * k, c.y), Vector2(c.x - 118.0 * k, c.y)])
	_view.draw_polygon(top, PackedColorArray([Color(hi, 0.16), Color(hi, 0.16), Color(hi, 0.02), Color(hi, 0.02)]))
	# the round: a rim and a cobbled top
	var pts := PackedVector2Array()
	var uv := PackedVector2Array()
	var low := PackedVector2Array()
	for i in 49:
		var d := Vector2.from_angle(TAU * i / 48.0)
		pts.append(c + d * Vector2(132.0, 46.0) * k)
		uv.append(Vector2(0.5, 0.5) + d * Vector2(0.42, 0.42))
		low.append(c + d * Vector2(136.0, 50.0) * k + Vector2(0, 14.0 * k))
	_view.draw_colored_polygon(low, Color(0.10, 0.075, 0.06))
	_view.draw_polygon(pts, PackedColorArray([Color(0.78, 0.74, 0.70).lerp(hi, 0.18)]), uv, load("res://assets/ground/cobble.png"))
	_view.draw_polyline(pts, Color(UiKit.BRASS, 0.9), 2.5, true)
	if _sel == "random":
		UiKit.medal(_view, c + Vector2(0, -110.0 * k), 74.0 * k, UiKit.tex("ic/star"))
	else:
		# which promotion is standing here
		for i in 3:
			var q := Vector2(c.x + (i - 1) * 20.0, minf(c.y + 34.0 * k + 26.0, s.y - 8.0))
			_view.draw_circle(q, 5.5, Color(0.05, 0.03, 0.02))
			_view.draw_circle(q, 4.0, UiKit.GOLD if i < _tier else Color(0.35, 0.30, 0.25))


func _lbl(t: String, px: int, c: Color, heavy := false) -> Label:
	var l := Label.new()
	l.text = t
	if heavy:
		l.add_theme_font_override("font", UiKit.head())
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = s
	var wide := s.x >= s.y * 1.05
	_codex_btn.reset_size()
	_codex_btn.position = Vector2(14, 12)
	_title.position = Vector2(0, 14)
	_title.size = Vector2(s.x, 34)
	_title.add_theme_font_size_override("font_size", 26 if s.x >= 600.0 else 20)
	_em.position = Vector2(s.x - 214.0, 22)
	_em.size = Vector2(200, 18)
	_em.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var px: float                       # left pane: x, width, top, height of the round
	var pw: float
	var vy: float
	var vh: float
	var small := s.y < 560.0
	if wide:
		pw = clampf(s.x * 0.42, 300.0, 560.0)
		px = 10.0
		vy = 48.0
		vh = clampf(s.y - 48.0 - (214.0 if not small else 158.0), 120.0, 460.0)
	else:
		pw = s.x - 20.0
		px = 10.0
		vy = 46.0
		vh = clampf(s.y * 0.27, 150.0, 330.0)
	_view.position = Vector2(px, vy)
	_view.size = Vector2(pw, vh)
	var y := vy + vh + (8.0 if small else 14.0)
	_name.position = Vector2(px, vy + 2.0)
	_name.size = Vector2(pw, 42)
	_name.add_theme_font_size_override("font_size", 24 if small else 34)
	_sub.position = Vector2(px + 10.0, y)
	_sub.size = Vector2(pw - 20.0, 20)
	_sub.add_theme_font_size_override("font_size", 13 if small else 15)
	y += maxi(1, _sub.get_line_count()) * _sub.get_line_height() + 8.0
	var m := 40.0 if small else 54.0
	for i in 4:
		_sks[i].size = Vector2(m, m)
		_sks[i].position = Vector2(px + pw / 2.0 + (i - 2) * (m + 14.0) + 7.0, y)
	y += m + 8.0
	_skd.position = Vector2(px + 8.0, y)
	_skd.size = Vector2(pw - 16.0, 36)
	_skd.add_theme_font_size_override("font_size", 12 if small else 13)
	y += 2.0 * _skd.get_line_height() + 2.0
	_pas.position = Vector2(px + 8.0, y)
	_pas.size = Vector2(pw - 16.0, 18)
	_pas.modulate.a = 0.0 if small else 1.0
	y += _pas.get_line_height() + 6.0
	_start.custom_minimum_size = Vector2(190, 52)
	_start.reset_size()
	var gx := px + pw + 16.0 if wide else 12.0
	var gw := s.x - gx - 14.0 if wide else s.x - 24.0
	var gy := 62.0 if wide else y
	# the biggest portraits that still show every class without scrolling (or a comfortable size on a phone)
	var gh := s.y - gy - 84.0
	var n := maxi(1, _grid.get_child_count())
	TILE = 74.0
	for q in range(132, 73, -2):
		if int((gw + 10.0) / (q + 10.0)) * int((gh + 8.0) / (q + 28.0)) >= n:
			TILE = q
			break
	for b in _grid.get_children():
		(b as Control).custom_minimum_size = Vector2(TILE, TILE + 20.0)
	_grid.columns = maxi(3, int((gw + 10.0) / (TILE + 10.0)))
	var tw := _grid.columns * (TILE + 10.0) - 10.0
	_start.position = Vector2(gx + (gw - _start.size.x) / 2.0, s.y - 64.0)
	_scroll.position = Vector2(gx + maxf(0.0, (gw - tw) / 2.0), gy)
	_scroll.size = Vector2(minf(tw + 10.0, gw), s.y - gy - 74.0)


func open() -> void:
	visible = true
	refresh_embers()
	_fit()
	_fit.call_deferred()
	if _tiles.has(_sel):
		(_tiles[_sel] as Button).grab_focus.call_deferred()
	elif _first:
		_first.grab_focus.call_deferred()


func _pick(c: String) -> void:
	visible = false
	picked.emit(c)
