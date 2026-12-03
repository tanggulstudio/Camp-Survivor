## PickScreen — "Choose your class" before round 1 (classes.js openPick / pickClass, #ovPick).
## 13 class cards (picture, name, description, the four skills with the ultimate marked, the first two passives),
## four locked hidden-class cards and a Random card (8 % chance of a hidden class).
## Cards are buttons: mouse, touch, Tab / arrow keys + Enter and a pad all work; the first card takes focus.
class_name PickScreen
extends Control

signal picked(c: String)
signal back

const INK := Color("#f0eedf")
const DIM := Color("#aab59d")

var _grid: GridContainer
var _scroll: ScrollContainer
var _title: Label
var _sub: Label
var _first: Button
var _codex_btn: Button
var _em: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.04, 0.94)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 26)
	_title.add_theme_color_override("font_color", Color("#ffd27a"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_title)
	_sub = Label.new()
	_sub.add_theme_font_size_override("font_size", 13)
	_sub.add_theme_color_override("font_color", DIM)
	_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_sub)
	# Back: to the difficulty screen (Esc does the same); the codex and the altar are on the title screen
	_codex_btn = Button.new()
	_codex_btn.focus_mode = Control.FOCUS_ALL
	_codex_btn.add_theme_font_size_override("font_size", 15)
	var cs := StyleBoxFlat.new()
	cs.bg_color = Color("#d98a3a")
	cs.set_corner_radius_all(9)
	cs.content_margin_left = 12
	cs.content_margin_right = 12
	var ch: StyleBoxFlat = cs.duplicate()
	ch.bg_color = Color("#f0a24a")
	ch.border_color = Color("#ffd27a")
	ch.set_border_width_all(2)
	_codex_btn.add_theme_stylebox_override("normal", cs)
	for k in ["hover", "pressed", "focus"]:
		_codex_btn.add_theme_stylebox_override(k, ch)
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		_codex_btn.add_theme_color_override(k, Color("#24160a"))
	_codex_btn.pressed.connect(func(): back.emit())
	add_child(_codex_btn)
	_em = Label.new()
	_em.add_theme_font_size_override("font_size", 12)
	_em.add_theme_color_override("font_color", Color("#ff9a4a"))
	_em.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_em)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScroll.attach(_scroll)   # drag the list with a finger
	add_child(_scroll)
	_grid = GridContainer.new()
	_grid.add_theme_constant_override("h_separation", 10)
	_grid.add_theme_constant_override("v_separation", 10)
	_scroll.add_child(_grid)
	get_viewport().size_changed.connect(_fit)
	Data.lang_changed.connect(func(_l): build())
	build()


func build() -> void:
	for c in _grid.get_children():
		c.queue_free()
	_title.text = Data.L3("직업을 골라 주세요", "Choose your class", "选择你的职业")
	refresh_embers()
	_sub.text = Data.L3("직업마다 스킬이 전부 달라요. 레벨을 올리고 보스의 혼을 모아 2차·3차 전직을 하면 새 스킬과 궁극기가 열려요. 히든 피스를 찾으면 히든 직업으로 전직할 수 있어요.",
		"Every class has its own skills. Level up and collect boss souls to promote twice for new skills and an ultimate. Find hidden pieces to switch into hidden classes.",
		"每个职业的技能都不同。升级并收集首领之魂进行第二、三次转职，解锁新技能和终极技。找到隐藏碎片可转职为隐藏职业。")
	var classes: Dictionary = Data.get_table("classes")
	var skills: Dictionary = Data.get_table("skills")
	var pas: Dictionary = Data.get_table("passives")
	_first = null
	for c in ClassSys.BASE_CLS:
		var C: Dictionary = classes[c]
		var sk := []
		for i in 4:
			var n: String = skills.get(C["sk"][i], {}).get("name", C["sk"][i])
			sk.append(("★ " if i == 3 else "") + n)
		var ps := []
		for i in 2:
			ps.append(ClassSys.pk_text(pas[c][i][0], pas[c][i][1][0]))
		var b := _card(ClassArt.tex(c, 1), C["n"][0], Color(C["col"]), C["d"], " · ".join(sk), " · ".join(ps))
		b.pressed.connect(func(): _pick(c))
		if _first == null:
			_first = b
	for c in ClassSys.HID_CLS:
		var b := _card(null, "???", DIM, Data.L3("히든 직업 · 히든 피스로 전직하거나 랜덤으로 만나요",
			"Hidden class · unlock with a hidden piece or roll it at random", "隐藏职业 · 用隐藏碎片转职或随机获得"), "", "")
		b.disabled = true
		b.focus_mode = Control.FOCUS_NONE
	var r := _card(null, Data.L3("랜덤", "Random", "随机"), Color("#ffd27a"),
		Data.L3("8% 확률로 히든 직업으로 시작해요", "8% chance to start as a hidden class", "8%概率以隐藏职业开局"), "", "")
	r.pressed.connect(func(): _pick("random"))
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


func _card(tex: Texture2D, title: String, col: Color, desc: String, sk: String, ps: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(196, 248)
	b.focus_mode = Control.FOCUS_ALL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.13, 0.1, 0.95)
	sb.border_color = Color(col, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	var hv: StyleBoxFlat = sb.duplicate()
	hv.border_color = col
	hv.set_border_width_all(3)
	hv.bg_color = Color(0.13, 0.18, 0.14, 0.98)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.add_theme_stylebox_override("focus", hv)
	b.add_theme_stylebox_override("disabled", sb)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 8
	v.offset_right = -8
	v.offset_top = 6
	v.offset_bottom = -6
	v.add_theme_constant_override("separation", 3)
	b.add_child(v)
	var pic := TextureRect.new()
	pic.custom_minimum_size = Vector2(0, 92)
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pic.texture = tex
	v.add_child(pic)
	if tex == null:
		var q := Label.new()
		q.text = "?"
		q.add_theme_font_size_override("font_size", 40)
		q.add_theme_color_override("font_color", Color(col, 0.6))
		q.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		q.set_anchors_preset(Control.PRESET_FULL_RECT)
		q.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		pic.add_child(q)
	v.add_child(_lbl(title, 16, col))
	v.add_child(_lbl(desc, 11, INK))
	if sk != "":
		v.add_child(_lbl(sk, 10, Color("#ffd27a")))
	if ps != "":
		v.add_child(_lbl(ps, 10, DIM))
	_grid.add_child(b)
	return b


func _lbl(t: String, px: int, c: Color) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = s
	_title.position = Vector2(0, 14)
	_title.size = Vector2(s.x, 34)
	_codex_btn.size = Vector2.ZERO
	_codex_btn.custom_minimum_size = Vector2(0, 40)
	_codex_btn.reset_size()
	var bw := maxf(_codex_btn.size.x, 120.0)
	_codex_btn.position = Vector2(s.x - bw - 14.0, 10)
	_em.position = Vector2(s.x - 260.0, 52)
	_em.size = Vector2(246, 16)
	# narrow screens: keep the title clear of the button
	if s.x < 760.0:
		_title.position = Vector2(14, 14)
		_title.size = Vector2(s.x - bw - 40.0, 34)
		_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	else:
		_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sub.position = Vector2(20, 70)
	_sub.size = Vector2(s.x - 40, 20)
	# the description wraps to more lines on narrow screens: start the cards below it
	var top := 70.0 + maxi(1, _sub.get_line_count()) * _sub.get_line_height() + 12.0
	_grid.columns = maxi(1, int((s.x - 32.0 + 10.0) / 206.0))
	var gw := _grid.columns * 206.0 - 10.0
	_scroll.position = Vector2(maxf(16.0, (s.x - gw) / 2.0), top)
	_scroll.size = Vector2(minf(gw + 12.0, s.x - 16.0), s.y - top - 12.0)


func open() -> void:
	visible = true
	refresh_embers()
	_fit()
	_fit.call_deferred()
	if _first:
		_first.grab_focus.call_deferred()


func _pick(c: String) -> void:
	visible = false
	picked.emit(c)
