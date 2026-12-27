## KeysPanel — Settings → Keys (PC): every action with its key; choose a row, then press the new key.
## A key another action had is swapped over; Esc cancels the wait; Esc, Enter, F1, F2, F11 and the arrows stay
## fixed. "Defaults" puts every key back. Saved in settings.cfg [keys] by main.gd _save_settings.
class_name KeysPanel
extends Control

signal closed

const INK := Color("#f6eedc")
const DIM := Color("#b9ad94")
const GOLD := Color("#ffd27a")

var game: Node
var _panel: PanelContainer
var _v: VBoxContainer
var _wait := ""           # the action waiting for a key
var _rows := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.6)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.101, 0.075, 0.056, 0.97)
	sb.border_color = Color(GOLD, 0.4)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(12)
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_panel.add_child(sc)
	_v = VBoxContainer.new()
	_v.add_theme_constant_override("separation", 4)
	_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(_v)
	visible = false


func _btn(t: String, px := 14) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", px)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for k in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color(0.179, 0.133, 0.099) if k == "normal" else Color(0.291, 0.216, 0.161)
		s.border_color = GOLD if k != "normal" else Color(1, 1, 1, 0.1)
		s.set_border_width_all(1 if k == "normal" else 2)
		s.set_corner_radius_all(8)
		s.content_margin_left = 10
		s.content_margin_right = 10
		s.content_margin_top = 4
		s.content_margin_bottom = 4
		b.add_theme_stylebox_override(k, s)
	return b


func open() -> void:
	_wait = ""
	visible = true
	render()
	_fit()
	if not _rows.is_empty():
		_focus_row.call_deferred(Controls.ACTIONS[0])


func close() -> void:
	visible = false
	_wait = ""
	closed.emit()


func render() -> void:
	for c in _v.get_children():
		_v.remove_child(c)
		c.queue_free()
	_rows.clear()
	var h := Label.new()
	h.text = Data.L3("키 바꾸기", "Keys", "按键设置")
	h.add_theme_font_size_override("font_size", 20)
	h.add_theme_color_override("font_color", GOLD)
	_v.add_child(h)
	var d := Label.new()
	d.text = Data.L3("바꿀 줄을 고른 뒤 새 키를 누르세요. 다른 동작이 쓰던 키면 서로 바뀌어요. 방향키·Esc·Enter·F1·F2·F11은 고정이에요.",
		"Choose a row, then press the new key. A key in use swaps over. Arrows, Esc, Enter, F1, F2, F11 stay fixed.",
		"选择一行后按下新按键。已被使用的按键会互换。方向键、Esc、Enter、F1、F2、F11 固定。")
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.add_theme_font_size_override("font_size", 12)
	d.add_theme_color_override("font_color", DIM)
	d.custom_minimum_size.x = 360
	_v.add_child(d)
	for a in Controls.ACTIONS:
		var waiting: bool = _wait == a
		var b := _btn("%s   ·   %s" % [Controls.action_name(a), Data.L3("새 키를 누르세요… (Esc 취소)", "Press a key… (Esc cancels)", "请按新按键…（Esc 取消）") if waiting else "[ " + Controls.key_name(a) + " ]"])
		if waiting:
			b.add_theme_color_override("font_color", GOLD)
			b.add_theme_color_override("font_focus_color", GOLD)
		var aa: String = a
		b.pressed.connect(func():
			_wait = aa
			render()
			_focus_row.call_deferred(aa))
		_v.add_child(b)
		_rows[a] = b
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var rs := _btn(Data.L3("기본값으로", "Defaults", "恢复默认"))
	rs.pressed.connect(func():
		Controls.reset_keys()
		_changed()
		render()
		_focus_row.call_deferred(Controls.ACTIONS[0]))
	row.add_child(rs)
	var cl := _btn(Data.L3("닫기 (Esc)", "Close (Esc)", "关闭 (Esc)"))
	cl.pressed.connect(close)
	row.add_child(cl)
	_v.add_child(row)


## Focus a row by its action, looked up when the call runs (the rows may have been rebuilt in between).
func _focus_row(a: String) -> void:
	var b: Button = _rows.get(a)
	if visible and b != null and b.is_inside_tree():
		b.grab_focus()


func _changed() -> void:
	if game:
		game.keys_changed()


func _input(ev: InputEvent) -> void:
	if not visible:
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if _wait != "":
			get_viewport().set_input_as_handled()
			var a := _wait
			_wait = ""
			if ev.keycode != KEY_ESCAPE:
				if not Controls.set_key(a, ev.keycode):
					if game:
						game.toast(Data.L3("그 키는 바꿀 수 없어요", "That key is fixed", "该按键不能使用"), 1.6)
				_changed()
			render()
			_focus_row.call_deferred(a)
		elif ev.keycode == KEY_ESCAPE:
			get_viewport().set_input_as_handled()
			close()
	elif ev is InputEventJoypadButton and ev.pressed and ev.button_index == JOY_BUTTON_B and _wait == "":
		get_viewport().set_input_as_handled()
		close()


func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = s
	var w := minf(460.0, s.x - 16.0)
	var hgt := minf(s.y - 16.0, _v.get_combined_minimum_size().y + 30.0)
	_panel.size = Vector2(w, hgt)
	(_panel.get_child(0) as ScrollContainer).custom_minimum_size = Vector2(w - 24.0, hgt - 24.0)
	_panel.position = (s - _panel.size) / 2.0
