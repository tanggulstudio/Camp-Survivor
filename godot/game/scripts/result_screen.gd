## ResultScreen — the end of a run on one screen: rounds held, kills, level, embers, damage by skill (bars), the
## relics and upgrade cards taken, the companions' work, and a big "Play again" that starts a new run at once with
## the same class and difficulty (Today's Challenge: back to the title, it is one try a day). "Title" goes back.
## main.gd builds the summary (run_summary) and also keeps it in Meta.hist (the last 10 runs, codex "Records").
## Pad / keys: the focus starts on Play again; ←→ between the two buttons, A / Enter to choose, B / Esc = Title.
class_name ResultScreen
extends Control

signal again
signal to_title

const INK := Color("#f0eedf")
const DIM := Color("#aab59d")
const GOLD := Color("#ffd27a")
const BAR := [Color("#ff9a4a"), Color("#ffd27a"), Color("#7fe8aa"), Color("#6ab8ff"), Color("#c9a6ff"), Color("#ff7a8a"), Color("#c3ccd5")]

var _panel: PanelContainer
var _scroll: ScrollContainer
var _v: VBoxContainer
var again_btn: Button
var title_btn: Button
var _bars := []           # [name, damage, share]
var _bar_box: Control
var data := {}


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.02, 0.03, 0.02, 0.88)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.1, 0.08, 0.98)
	sb.border_color = Color(GOLD, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", 10)
	_panel.add_child(outer)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(_scroll)
	_v = VBoxContainer.new()
	_v.add_theme_constant_override("separation", 10)
	_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_v)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	outer.add_child(row)
	again_btn = _btn(true)
	again_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	again_btn.size_flags_stretch_ratio = 2.0
	again_btn.pressed.connect(func(): again.emit())
	row.add_child(again_btn)
	title_btn = _btn(false)
	title_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_btn.pressed.connect(func(): to_title.emit())
	row.add_child(title_btn)
	TouchScroll.attach(_scroll)   # drag with a finger
	get_viewport().size_changed.connect(_fit)
	visible = false


func _btn(pri: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 24 if pri else 17)
	b.custom_minimum_size = Vector2(0, 58 if pri else 58)
	var base := Color("#d98a3a") if pri else Color(0.14, 0.19, 0.15)
	for k in ["normal", "hover", "pressed", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = base if k == "normal" else base.lightened(0.12)
		s.border_color = GOLD if k != "normal" else Color(GOLD, 0.4)
		s.set_border_width_all(1 if k == "normal" else 3)
		s.set_corner_radius_all(12)
		b.add_theme_stylebox_override(k, s)
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color("#24160a") if pri else INK)
	return b


func _lbl(t: String, px: int, c: Color, al := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = al
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _section(t: String) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_child(_lbl(t, 16, GOLD))
	return box


## d: main.gd run_summary(): {win, cls_name, diff, day, kills, lvl, em, draws, bars, relics [[id, lv]], augs [[name, n]],
## mates [[name, role, damage, kills]], daily}
func open(d: Dictionary) -> void:
	data = d
	for c in _v.get_children():
		_v.remove_child(c)
		c.queue_free()
	var win: bool = d.get("win", false)
	_v.add_child(_lbl(Data.L3("승리!", "VICTORY!", "胜利！") if win else Data.L3("화톳불이 꺼졌다", "The bonfire went out", "篝火熄灭了"),
		34, GOLD if win else Color("#ff8a5a"), HORIZONTAL_ALIGNMENT_CENTER))
	_v.add_child(_lbl("%s · %s" % [d.get("cls_name", ""), d.get("diff", "")], 14, DIM, HORIZONTAL_ALIGNMENT_CENTER))
	# the four big numbers
	var tiles := HBoxContainer.new()
	tiles.add_theme_constant_override("separation", 8)
	for t in [[Data.L3("버틴 라운드", "Rounds held", "坚持回合"), str(d.get("day", 0))], [Data.L3("처치", "Kills", "击杀"), str(d.get("kills", 0))],
			[Data.L3("레벨", "Level", "等级"), str(d.get("lvl", 1))], [Data.L3("받은 불씨", "Embers", "获得余烬"), "+%d" % int(d.get("em", 0))]]:
		var pc := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.11, 0.15, 0.12)
		sb.set_corner_radius_all(10)
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		pc.add_theme_stylebox_override("panel", sb)
		pc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 0)
		vb.add_child(_lbl(t[1], 28, INK, HORIZONTAL_ALIGNMENT_CENTER))
		vb.add_child(_lbl(t[0], 13, DIM, HORIZONTAL_ALIGNMENT_CENTER))
		pc.add_child(vb)
		tiles.add_child(pc)
	_v.add_child(tiles)
	if int(d.get("draws", 0)) > 0:
		_v.add_child(_lbl(Data.L3("불씨로 증강 뽑기 %d회 가능 (모은 불씨 %d)", "%d augment draw(s) available (%d embers)", "可用余烬抽取增强%d次（共%d）") % [int(d["draws"]), Meta.em],
			13, Color("#ff9a4a"), HORIZONTAL_ALIGNMENT_CENTER))
	# two columns side by side, or under each other on a narrow screen
	var narrow := get_viewport().get_visible_rect().size.x < 700.0
	var cols: BoxContainer = VBoxContainer.new() if narrow else HBoxContainer.new()
	cols.add_theme_constant_override("separation", 18 if not narrow else 10)
	_v.add_child(cols)
	# left: damage by source
	var left := _section(Data.L3("피해 비율", "Damage share", "伤害占比"))
	_bars = d.get("bars", [])
	_bar_box = Control.new()
	_bar_box.custom_minimum_size = Vector2(0, maxf(1, _bars.size()) * 26.0)
	_bar_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bar_box.draw.connect(_draw_bars)
	if _bars.is_empty():
		left.add_child(_lbl(Data.L3("기록된 피해가 없어요", "No damage recorded", "没有伤害记录"), 13, DIM))
	else:
		left.add_child(_bar_box)
	cols.add_child(left)
	# right: relics, upgrades, companions
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cols.add_child(right)
	var rs := _section(Data.L3("얻은 유물", "Relics", "获得的遗物"))
	var rl: Array = d.get("relics", [])
	if rl.is_empty():
		rs.add_child(_lbl(Data.L3("없음", "None", "无"), 13, DIM))
	else:
		var fl := HFlowContainer.new()
		fl.add_theme_constant_override("h_separation", 10)
		fl.add_theme_constant_override("v_separation", 4)
		for r in rl:
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 4)
			hb.add_child(Relics.icon_ctl(r[0], 24))
			hb.add_child(_lbl(Relics.name_of(r[0]) + (" +%d" % int(r[1]) if int(r[1]) > 0 else ""), 13, INK))
			fl.add_child(hb)
		rs.add_child(fl)
	right.add_child(rs)
	var au := _section(Data.L3("강화 카드", "Upgrade cards", "强化卡"))
	var al: Array = d.get("augs", [])
	au.add_child(_lbl(" · ".join(al.map(func(a): return a[0] + (" ×%d" % a[1] if int(a[1]) > 1 else ""))) if not al.is_empty() else Data.L3("없음", "None", "无"), 13, INK if not al.is_empty() else DIM))
	right.add_child(au)
	var ms := _section(Data.L3("동료 활약", "Companions", "同伴表现"))
	var ml: Array = d.get("mates", [])
	if ml.is_empty():
		ms.add_child(_lbl(Data.L3("함께한 동료가 없어요", "No companions this run", "本局没有同伴"), 13, DIM))
	for m in ml:
		ms.add_child(_lbl("%s (%s) · %s %d · %s %d" % [m[0], m[1], Data.L3("피해", "dmg", "伤害"), int(m[2]), Data.L3("처치", "kills", "击杀"), int(m[3])], 13, INK))
	right.add_child(ms)
	again_btn.text = Data.L3("오늘의 도전 끝 · 타이틀로", "Challenge over · Title", "挑战结束 · 返回标题") if d.get("daily", false) else Data.L3("다시 하기", "Play again", "再来一局")
	title_btn.text = Data.L3("타이틀로", "Title", "返回标题")
	title_btn.visible = not d.get("daily", false)
	visible = true
	_fit()
	_scroll.scroll_vertical = 0
	# wrapped labels know their height after a layout pass
	await get_tree().process_frame
	_fit()
	again_btn.grab_focus.call_deferred()


func _draw_bars() -> void:
	var w := _bar_box.size.x
	var f := get_theme_default_font()
	var name_w := minf(170.0, w * 0.42)
	for i in _bars.size():
		var b: Array = _bars[i]
		var y := i * 26.0
		var c: Color = BAR[i % BAR.size()]
		_bar_box.draw_string(f, Vector2(0, y + 17), String(b[0]), HORIZONTAL_ALIGNMENT_LEFT, name_w - 6.0, 13, INK)
		var bw := w - name_w - 58.0
		_bar_box.draw_rect(Rect2(name_w, y + 5, bw, 14), Color(1, 1, 1, 0.06))
		_bar_box.draw_rect(Rect2(name_w, y + 5, maxf(2.0, bw * float(b[2])), 14), c)
		_bar_box.draw_string(f, Vector2(name_w + bw + 6.0, y + 17), "%d%%" % roundi(float(b[2]) * 100.0), HORIZONTAL_ALIGNMENT_LEFT, 52, 13, DIM)


func _fit() -> void:
	if not visible:
		return
	var s := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = s
	var w := minf(900.0, s.x - 16.0)
	var h := clampf(_v.get_combined_minimum_size().y + 110.0, 320.0, minf(680.0, s.y - 16.0))
	_panel.size = Vector2(w, h)
	_panel.position = (s - _panel.size) / 2.0
	if _bar_box != null:
		_bar_box.queue_redraw()


func _unhandled_input(ev: InputEvent) -> void:
	if not visible:
		return
	if ev.is_action_pressed("ui_cancel") and title_btn.visible:
		get_viewport().set_input_as_handled()
		to_title.emit()
