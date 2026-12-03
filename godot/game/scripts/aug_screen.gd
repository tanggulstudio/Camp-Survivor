## AugScreen — "Round N cleared! Pick an upgrade" (nights.js openAug, #ovAug): three cards, 1 / 2 / 3 keys,
## touch, mouse or a pad. Risky cards (Devil's Deal, Glass Blade) get a red frame. The game stands still meanwhile;
## Esc does not close it (closeTopOverlay keeps it open), a card has to be picked.
class_name AugScreen
extends Control

signal picked(id: String)
signal rerolled

const INK := Color("#f0eedf")
const DIM := Color("#aab59d")

var _title: Label
var _row: BoxContainer
var _btns: Array[Button] = []
var _rr: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.04, 0.82)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 22)
	_title.add_theme_color_override("font_color", Color("#ffd27a"))
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_title)
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 12)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_row)
	_rr = Button.new()
	_rr.add_theme_font_size_override("font_size", 15)
	_rr.focus_mode = Control.FOCUS_ALL
	for k in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.16, 0.22, 0.17) if k == "normal" else Color(0.22, 0.29, 0.22)
		sb.border_color = Color("#ffd27a", 0.4 if k == "normal" else 1.0)
		sb.set_border_width_all(1 if k == "normal" else 2)
		sb.set_corner_radius_all(9)
		_rr.add_theme_stylebox_override(k, sb)
	_rr.pressed.connect(func(): rerolled.emit())
	add_child(_rr)
	get_viewport().size_changed.connect(_fit)


func open(offer: Array, head: String) -> void:
	_title.text = Hud.clean(head)
	for b in _btns:
		_row.remove_child(b)
		b.queue_free()
	_btns.clear()
	for i in offer.size():
		var a: Dictionary = offer[i]
		var n: int = owner_game().nights.aug_n(a["id"])
		var b := _card(i, a, n)
		_row.add_child(b)
		_btns.append(b)
	var rl: int = owner_game().nights.rr_left()
	_rr.visible = rl > 0
	_rr.text = Hud.clean(Data.L3("🎲 다시 뽑기 (이번 판 %d번 남음)" % rl, "🎲 Reroll (%d left this run)" % rl, "🎲 重新抽取（本局剩余%d次）" % rl))
	visible = true
	_fit()
	if not _btns.is_empty():
		_btns[0].grab_focus.call_deferred()


func owner_game() -> Node:
	return get_parent().game


func pick_slot(i: int) -> void:
	if visible and i >= 0 and i < _btns.size():
		_btns[i].pressed.emit()


func _card(i: int, a: Dictionary, n: int) -> Button:
	var risk := a.has("risk")
	var r: String = a.get("r", "c")
	var col: Color = Color("#ff6a5a") if risk else Meta.RCOL[r]
	var b := Button.new()
	b.custom_minimum_size = Vector2(200, 150)
	b.focus_mode = Control.FOCUS_ALL
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.2, 0.08, 0.07, 0.96) if risk else Color(0.09, 0.13, 0.1, 0.96)
	sb.border_color = Color(col, 0.55)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(10)
	var hv: StyleBoxFlat = sb.duplicate()
	hv.border_color = col
	hv.set_border_width_all(3)
	hv.bg_color = sb.bg_color.lightened(0.08)
	for k in ["normal", "disabled"]:
		b.add_theme_stylebox_override(k, sb)
	for k in ["hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, hv)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.offset_left = 10
	v.offset_right = -10
	v.offset_top = 8
	v.offset_bottom = -8
	v.add_theme_constant_override("separation", 6)
	b.add_child(v)
	var lv := Meta.lv(a["id"])
	var ic := SpriteArt.aug_icon(a["id"], 44.0)
	if ic != null:
		b.custom_minimum_size.y = 196
		v.add_child(ic)
	v.add_child(_lbl("%d · " % (i + 1) + Meta.rar_name(r) + (" Lv %d" % lv if lv > 1 else "") + (Data.L3(" · 위험", " · Risky", " · 风险") if risk else ""), 12, Color(Meta.RCOL[r], 0.9)))
	v.add_child(_lbl(Hud.clean(a["n"]) + ("  ×%d" % (n + 1) if n > 0 else ""), 17, col))
	v.add_child(_lbl(Hud.clean(Meta.desc(a)), 13, INK))
	var id: String = a["id"]
	b.pressed.connect(func(): picked.emit(id))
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


## Three cards side by side; on a narrow phone they stack.
func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = s
	var narrow := s.x < 3 * 212.0 + 24.0
	var cw := minf(260.0, s.x - 32.0) if narrow else 200.0
	for b in _btns:
		b.custom_minimum_size = Vector2(cw, 118 if narrow else 150)
	if narrow and _row is HBoxContainer:
		_swap_row(VBoxContainer.new())
	elif not narrow and _row is VBoxContainer:
		_swap_row(HBoxContainer.new())
	var h := (_btns.size() * 130.0) if narrow else 150.0
	var w := cw if narrow else _btns.size() * 212.0 - 12.0
	_title.position = Vector2(16, maxf(20.0, (s.y - h) / 2.0 - 60.0))
	_title.size = Vector2(s.x - 32, 30)
	_row.position = Vector2((s.x - w) / 2.0, _title.position.y + 52.0)
	_row.size = Vector2(w, h)
	_rr.size = Vector2(260, 40)
	_rr.position = Vector2((s.x - 260.0) / 2.0, minf(s.y - 52.0, _row.position.y + h + 18.0))


func _swap_row(n: BoxContainer) -> void:
	n.add_theme_constant_override("separation", 12)
	n.alignment = BoxContainer.ALIGNMENT_CENTER
	for b in _btns:
		_row.remove_child(b)
		n.add_child(b)
	_row.queue_free()
	_row = n
	add_child(n)
