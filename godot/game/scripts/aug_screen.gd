## AugScreen — "Round N cleared! Pick an upgrade" (nights.js openAug, #ovAug): three cards, 1 / 2 / 3 keys,
## touch, mouse or a pad. Risky cards (Devil's Deal, Glass Blade) get a red frame. The game stands still meanwhile;
## Esc does not close it (closeTopOverlay keeps it open), a card has to be picked.
class_name AugScreen
extends Control

signal picked(id: String)
signal rerolled

const INK := Color("#f6eedc")
const DIM := Color("#b9ad94")

var _title: Label
var _row: BoxContainer
var _btns: Array[Button] = []
var _rr: Button


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.056, 0.042, 0.031, 0.82)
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
		sb.bg_color = Color(0.246, 0.183, 0.136) if k == "normal" else Color(0.325, 0.241, 0.180)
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
	_deal()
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
	b.custom_minimum_size = Vector2(230, 320)
	b.focus_mode = Control.FOCUS_ALL
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.set_meta("col", col)
	var sb := UiKit.box(Color(0.20, 0.06, 0.05, 0.98) if risk else Color(0.11, 0.085, 0.066, 0.98), col, 16, 12.0, 2.0, 14)
	var hv: StyleBoxFlat = sb.duplicate()
	hv.border_color = col.lightened(0.25)
	hv.set_border_width_all(4)
	hv.bg_color = sb.bg_color.lightened(0.07)
	hv.shadow_color = Color(col, 0.45)
	hv.shadow_size = 22
	for k in ["normal", "disabled"]:
		b.add_theme_stylebox_override(k, sb)
	for k in ["hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, hv)
	var tx: Texture2D = SpriteArt.tex("aug/" + a["id"]) if SpriteArt.AUG_IMG.has(a["id"]) else null
	b.draw.connect(func():
		# the picture in a halo of its rarity
		var narrow: bool = b.size.x > b.size.y
		var rr := 44.0 if narrow else 62.0
		var c := Vector2(rr + 14.0, b.size.y / 2.0) if narrow else Vector2(b.size.x / 2.0, rr + 24.0)
		for q in 7:
			b.draw_circle(c, rr + 4.0 + q * 5.0, Color(col, 0.045))
		if tx != null:
			var h := rr * 0.92
			b.draw_style_box(UiKit.box(Color(0, 0, 0, 0.6), col, 14, 0.0, 2.0, 6), Rect2(c - Vector2(h + 3, h + 3), Vector2(h + 3, h + 3) * 2.0))
			b.draw_texture_rect(tx, Rect2(c - Vector2(h, h), Vector2(h, h) * 2.0), false)
		else:
			UiKit.medal(b, c, rr * 0.9, UiKit.tex("ic/star"))
		UiKit.key(b, Vector2(18, 18), str(i + 1), 12))
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_BEGIN
	v.offset_left = 12
	v.offset_right = -12
	v.offset_top = 156
	v.offset_bottom = -10
	v.add_theme_constant_override("separation", 6)
	b.add_child(v)
	b.set_meta("v", v)
	var lv := Meta.lv(a["id"])
	var nm := _lbl(Hud.clean(a["n"]) + ("  ×%d" % (n + 1) if n > 0 else ""), 21, col.lightened(0.25))
	nm.add_theme_font_override("font", UiKit.head())
	v.add_child(nm)
	v.add_child(_lbl(Hud.clean(Meta.desc(a)), 14, INK))
	v.add_child(_lbl(Meta.rar_name(r) + (" Lv %d" % lv if lv > 1 else "") + (Data.L3(" · 위험", " · Risky", " · 风险") if risk else ""), 12, Color(Meta.RCOL[r], 0.9)))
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
	var narrow := s.x < 3 * 244.0 + 24.0
	var short := s.y < 480.0
	var cw := minf(420.0, s.x - 24.0) if narrow else 230.0
	var ch := clampf((s.y - 170.0) / maxf(1.0, _btns.size()) - 12.0, 96.0, 128.0) if narrow else minf(320.0, s.y - 130.0)
	for b in _btns:
		b.custom_minimum_size = Vector2(cw, ch)
		b.pivot_offset = Vector2(cw, ch) / 2.0
		var v: Control = b.get_meta("v")
		v.offset_left = 128.0 if narrow else 12.0
		v.offset_top = 10.0 if narrow else (150.0 if short else 160.0)
		b.queue_redraw()
	if narrow and _row is HBoxContainer:
		_swap_row(VBoxContainer.new())
	elif not narrow and _row is VBoxContainer:
		_swap_row(HBoxContainer.new())
	var h := (_btns.size() * (ch + 12.0) - 12.0) if narrow else ch
	var w := cw if narrow else _btns.size() * 244.0 - 14.0
	_title.position = Vector2(16, maxf(14.0, (s.y - h) / 2.0 - 64.0))
	_title.size = Vector2(s.x - 32, 34)
	_row.position = Vector2((s.x - w) / 2.0, _title.position.y + 48.0)
	_row.size = Vector2(w, h)
	_rr.size = Vector2(260, 40)
	_rr.position = Vector2((s.x - 260.0) / 2.0, minf(s.y - 48.0, _row.position.y + h + 16.0))


## The cards are dealt in one after another.
func _deal() -> void:
	for i in _btns.size():
		var b := _btns[i]
		b.scale = Vector2(0.6, 0.6)
		b.modulate.a = 0.0
		var tw := create_tween().set_parallel()
		tw.tween_property(b, "scale", Vector2.ONE, 0.32).set_delay(i * 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(b, "modulate:a", 1.0, 0.16).set_delay(i * 0.09)


func _swap_row(n: BoxContainer) -> void:
	n.add_theme_constant_override("separation", 14 if n is HBoxContainer else 12)
	n.alignment = BoxContainer.ALIGNMENT_CENTER
	for b in _btns:
		_row.remove_child(b)
		n.add_child(b)
	_row.queue_free()
	_row = n
	add_child(n)
