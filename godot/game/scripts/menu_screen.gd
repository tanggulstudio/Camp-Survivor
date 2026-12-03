## MenuScreen — the full-screen window the Ember Altar and the difficulty screen share (web .overlay > .panel):
## a title, the ember count, a close button and a scrolling body. Subclasses fill the body in render().
## Mouse, touch, Tab/arrows + Enter and a pad all work; Esc calls back().
class_name MenuScreen
extends Control

signal closed

const INK := Color("#f0eedf")
const DIM := Color("#aab59d")
const GOLD := Color("#ffd27a")

var game: Node
var max_w := 760.0
var _panel: Panel
var _title: Label
var _em: Label
var _close: Button
var _scroll: ScrollContainer
var _body: VBoxContainer
var _focus_id := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.04, 0.92)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_panel = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.09, 0.98)
	sb.border_color = Color(GOLD, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	_em = _lbl("", 13, Color("#ff9a4a"), HORIZONTAL_ALIGNMENT_LEFT)
	_panel.add_child(_em)
	_title = _lbl("", 24, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	_panel.add_child(_title)
	_close = _btn("X", 18)
	_close.pressed.connect(close)
	_panel.add_child(_close)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScroll.attach(_scroll)   # drag the list with a finger
	_panel.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_body)
	get_viewport().size_changed.connect(_fit)
	Data.lang_changed.connect(func(_l): if visible: render())
	visible = false


func open() -> void:
	visible = true
	_scroll.scroll_vertical = 0
	render()
	_fit()
	_fit.call_deferred()
	_focus_first.call_deferred()


func close() -> void:
	visible = false
	closed.emit()


func back() -> void:
	close()


func render() -> void:
	pass


func _sfx(n: String) -> void:
	if game and game.sfx:
		game.sfx.play(n)


func _clear_body() -> void:
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()


## After a re-render, focus the button that was pressed (tagged with set_meta("fid", …)), else the first one.
func _focus_first() -> void:
	var want := _focus_id
	_focus_id = ""
	var first: Button = null
	for b in _buttons(_body):
		if b.disabled:
			continue
		if first == null:
			first = b
		if want != "" and b.get_meta("fid", "") == want:
			b.grab_focus()
			return
	if first:
		first.grab_focus()
	else:
		_close.grab_focus()


func _buttons(n: Node) -> Array[Button]:
	var out: Array[Button] = []
	for c in n.get_children():
		if c is Button:
			out.append(c)
		out.append_array(_buttons(c))
	return out


func _rerender(fid: String) -> void:
	_focus_id = fid
	render()
	_fit_body()
	_focus_first.call_deferred()


# ---------- building blocks ----------

func _lbl(t: String, px: int, c: Color, al := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = Hud.clean(t)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = al
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _box(bg: Color, border: Color, w := 2, rad := 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(w)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _btn(t: String, px := 15, pri := false) -> Button:
	var b := Button.new()
	b.text = Hud.clean(t)
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", px)
	var base := Color("#d98a3a") if pri else Color(0.16, 0.22, 0.17)
	var sb := _box(base, Color(GOLD, 0.4), 1, 9)
	var hv := _box(base.lightened(0.12), GOLD, 2, 9)
	var dis := _box(Color(0.14, 0.16, 0.14), Color(0.3, 0.32, 0.3), 1, 9)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.add_theme_stylebox_override("focus", hv)
	b.add_theme_stylebox_override("disabled", dis)
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color("#24160a") if pri else INK)
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.57, 0.55))
	b.custom_minimum_size = Vector2(0, 42)
	return b


## A wide button with a bold first line, a small second line and a price on the right (web .trade).
func _row(name: String, desc: String, right: String, col := INK, border := Color(1, 1, 1, 0.12)) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var sb := _box(Color(1, 1, 1, 0.04), border, 2, 10)
	var hv := _box(Color(1, 1, 1, 0.09), GOLD, 2, 10)
	var dis := _box(Color(1, 1, 1, 0.02), Color(1, 1, 1, 0.08), 2, 10)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", hv)
	b.add_theme_stylebox_override("pressed", hv)
	b.add_theme_stylebox_override("focus", hv)
	b.add_theme_stylebox_override("disabled", dis)
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.offset_left = 12
	h.offset_right = -12
	h.offset_top = 6
	h.offset_bottom = -6
	h.add_theme_constant_override("separation", 10)
	b.add_child(h)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 2)
	h.add_child(v)
	v.add_child(_lbl(name, 15, col, HORIZONTAL_ALIGNMENT_LEFT))
	v.add_child(_lbl(desc, 12, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	var r := _lbl(right, 14, Color("#ff9a4a"), HORIZONTAL_ALIGNMENT_RIGHT)
	r.autowrap_mode = TextServer.AUTOWRAP_OFF
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(r)
	b.set_meta("box", v)
	b.custom_minimum_size = Vector2(0, 60)
	return b


func _head(t: String) -> Label:
	var l := _lbl(t, 16, GOLD, HORIZONTAL_ALIGNMENT_LEFT)
	return l


func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = s
	var pw := minf(max_w, s.x - 16.0)
	var ph := s.y - 16.0
	_panel.position = Vector2((s.x - pw) / 2.0, 8)
	_panel.size = Vector2(pw, ph)
	_em.position = Vector2(18, 10)
	_em.size = Vector2(pw - 90, 18)
	_title.position = Vector2(18, 26)
	_title.size = Vector2(pw - 90, 32)
	_close.position = Vector2(pw - 56, 12)
	_close.size = Vector2(42, 42)
	_scroll.position = Vector2(16, 66)
	_scroll.size = Vector2(pw - 26, ph - 76)
	_body.custom_minimum_size = Vector2(pw - 44, 0)
	_fit_body()


## Rows grow with their wrapped text (a Button does not size itself to its children).
func _fit_body() -> void:
	for b in _buttons(_body):
		if b.has_meta("box"):
			var v: Control = b.get_meta("box")
			_fit_row.call_deferred(b, v)


func _fit_row(b: Button, v: Control) -> void:
	if is_instance_valid(b) and is_instance_valid(v):
		b.custom_minimum_size.y = maxf(60.0, v.get_combined_minimum_size().y + 14.0)
