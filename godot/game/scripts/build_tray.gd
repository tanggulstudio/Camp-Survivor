## BuildTray — the build bar (input.js #tray: category tabs and tool buttons with their gold cost).
## B opens and closes it, Q / E switch tabs, 1–9 pick a tool; on a phone the Build button opens it and a tap on
## the ground places the chosen tool. Tools you cannot afford show their cost dimmed; locked ones are hidden
## until their round (D_UNLOCK).
class_name BuildTray
extends Control

const INK := Color("#f6eedc")
const DIM := Color("#b9ad94")
const GOLD := Color("#ffd27a")

var game: Node
var _tabs: HBoxContainer
var _tools: HFlowContainer
var _info: Label
var _bg: PanelContainer


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.101, 0.075, 0.056, 0.92)
	sb.border_color = Color(UiKit.BRASS, 0.85)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 12
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(10)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	_bg.add_theme_stylebox_override("panel", sb)
	add_child(_bg)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_bg.add_child(v)
	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 6)
	v.add_child(_tabs)
	_tools = HFlowContainer.new()
	_tools.add_theme_constant_override("h_separation", 6)
	_tools.add_theme_constant_override("v_separation", 6)
	v.add_child(_tools)
	_info = Label.new()
	_info.add_theme_font_size_override("font_size", 12)
	_info.add_theme_color_override("font_color", DIM)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_info)
	visible = false


func _btn(t: String, on: bool, dim: bool) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", 13)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#7a4a1c") if on else Color(0.179, 0.133, 0.099)
	sb.border_color = Color("#ffa047") if on else Color(1, 1, 1, 0.2)
	sb.set_border_width_all(2 if on else 1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	for k in ["normal", "hover", "pressed"]:
		b.add_theme_stylebox_override(k, sb)
	b.add_theme_color_override("font_color", Color(DIM, 0.7) if dim else INK)
	b.add_theme_color_override("font_hover_color", INK)
	return b


func refresh() -> void:
	var bs: Build = game.build
	visible = bs.open and game.cls.cls != "" and not game.tower.active()
	if not visible:
		return
	for c in _tabs.get_children():
		_tabs.remove_child(c)
		c.queue_free()
	for c in _tools.get_children():
		_tools.remove_child(c)
		c.queue_free()
	for k in Build.CATS.size():
		var b := _btn(Build.cat_name(k) + ("  Q/E" if k == bs.cat and not Controls.touch_mode else ""), k == bs.cat, false)
		b.pressed.connect(func(): bs.set_cat(k))
		_tabs.add_child(b)
	var L := bs.list()
	for j in L.size():
		var t: String = L[j]
		var g := bs.cost(t) if Build.DEF.has(t) else -1
		var key := "%d " % (j + 1) if not Controls.touch_mode else ""
		var b := _btn(key + Build.bname(t) + (" %dG" % g if g >= 0 else ""), t == bs.tool, g > game.gold)
		b.pressed.connect(func(): bs.select(t))
		_tools.add_child(b)
	_info.text = _tip()
	_fit()
	# the flow rows and wrapped text only know their height once laid out at the final width
	_fit.call_deferred()


## The info line: what the chosen tool does, and for a manage tool what it would do to the building under aim
## (input.js bInfo / manageInfo).
func _tip() -> String:
	var bs: Build = game.build
	var tip := ""
	if bs.tool == "":
		tip = Data.L3("금화로만 지어요. 라운드가 오르면 새 건물이 열려요 · B 닫기", "Gold only. New buildings open as rounds go up · B to close", "只用金币建造。回合提升会解锁新建筑 · B 关闭")
		return Hud.clean(tip)
	var m := bs.manage_info(bs.tool, bs.aim) if Build.MANAGE.has(bs.tool) else {}
	if not m.is_empty():
		tip = m["title"] + (" · " + m["lines"] if m["lines"] != "" else "")
	elif bs.tool == "move" and bs.mv_from >= 0 and bs.bld.has(bs.mv_from):
		tip = Data.L3("[%s] 들고 있어요 · 놓을 자리를 고르세요 (같은 건물을 다시 고르면 취소)", "Holding %s · pick where it goes (pick it again to cancel)", "拿着[%s] · 选择放置位置（再选同一建筑取消）") % Build.bname(bs.bld[bs.mv_from]["t"])
	else:
		tip = Build.bname(bs.tool) + " — " + Build.bdesc(bs.tool)
	tip += " · "
	tip += Data.L3("땅을 눌러요 (7칸 안)", "Tap the ground (within 7 tiles)", "点击地面（7格内）") if Controls.touch_mode \
		else Data.L3("마우스로 누르거나 Enter로 앞 칸 (7칸 안)", "Click, or Enter for the tile in front (within 7 tiles)", "鼠标点击或按Enter选前方格子（7格内）")
	return Hud.clean(tip)


func _process(_dt: float) -> void:
	if not visible or game == null:
		return
	var t := _tip()
	if t != _info.text:
		_info.text = t
		_fit.call_deferred()


func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = s
	var w := minf(620.0, s.x - 24.0)
	# give the wrapping parts a width first, or an autowrapped label asks for a very tall box
	_info.custom_minimum_size = Vector2(w - 20.0, 0)
	_tools.custom_minimum_size = Vector2(w - 20.0, 0)
	_bg.custom_minimum_size = Vector2(w, 0)
	_bg.size = Vector2(w, 0)
	_bg.reset_size()
	var bottom := s.y - (230.0 if Controls.touch_mode else 116.0)
	var h := _bg.get_combined_minimum_size().y
	_bg.size = Vector2(w, h)
	_bg.position = Vector2((s.x - w) / 2.0, bottom - h)
