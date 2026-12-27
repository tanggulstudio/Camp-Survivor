## RelicPick — endless mode, every 10th round: "pick 1 of 2 relics".
## With a free slot the picked relic is simply taken. With all 6 slots full the screen offers two ways instead:
## pick a new relic and then the held one it replaces, or upgrade one held relic by +1 (up to +3, free here).
## The game waits while it is open; it has to be answered (no Esc).
class_name RelicPick
extends Control

const INK := Color("#f6eedc")
const DIM := Color("#b9ad94")
const GOLD := Color("#ffd27a")

var game: Node
var _ids: Array = []        # the two offered relics
var _new := ""              # full: the new relic chosen, waiting for which one it replaces
var _box: VBoxContainer
var _bg: ColorRect


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	_bg = ColorRect.new()
	_bg.color = Color(0.056, 0.042, 0.031, 0.85)
	add_child(_bg)
	_box = VBoxContainer.new()
	_box.add_theme_constant_override("separation", 10)
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(_box)
	visible = false
	get_viewport().size_changed.connect(_fit)


func open(ids: Array) -> void:
	_ids = ids
	_new = ""
	visible = true
	_build()


func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = s
	_bg.size = s
	_box.size = Vector2.ZERO
	var m := _box.get_combined_minimum_size()
	_box.size = Vector2(minf(s.x - 24.0, maxf(m.x, 420.0)), m.y)
	_box.position = ((s - _box.size) / 2.0).max(Vector2(12, 12))


func _label(t: String, px: int, c: Color) -> Label:
	var l := Label.new()
	l.text = Hud.clean(t)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _btn(t: String, icon_id := "", w := 0.0) -> Button:
	var b := Button.new()
	b.text = Hud.clean(t)
	b.focus_mode = Control.FOCUS_ALL
	b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b.add_theme_font_size_override("font_size", 14)
	b.custom_minimum_size = Vector2(w, 44)
	if icon_id != "":
		b.icon = Relics.icon(icon_id)
		b.expand_icon = false
		b.add_theme_constant_override("icon_max_width", 40)
	for k in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.190, 0.141, 0.105) if k == "normal" else Color(0.302, 0.224, 0.167)
		sb.border_color = Color(GOLD, 0.35 if k == "normal" else 1.0)
		sb.set_border_width_all(1 if k == "normal" else 2)
		sb.set_corner_radius_all(9)
		sb.set_content_margin_all(8)
		b.add_theme_stylebox_override(k, sb)
	return b


func _clear() -> void:
	for c in _box.get_children():
		_box.remove_child(c)
		c.queue_free()


func _build() -> void:
	_clear()
	var rl: Relics = game.relics
	var full := rl.own.size() >= Relics.MAX
	if _new != "":
		# full, a new relic chosen: which held one goes
		_box.add_child(_label(Data.L3("어떤 유물과 바꿀까요?", "Which relic does it replace?", "要替换哪件遗物？"), 20, GOLD))
		_box.add_child(_label(Relics.name_of(_new) + " — " + Relics.desc_of(_new), 14, INK))
		for id in rl.own:
			var b := _btn(Relics.name_of(id) + ("  +%d" % int(rl.lv[id]) if int(rl.lv.get(id, 0)) > 0 else "") + Data.L3("  → 바꾸기", "  → replace", "  → 替换"), id)
			b.pressed.connect(func(): _swap(id))
			_box.add_child(b)
		var back := _btn(Data.L3("뒤로", "Back", "返回"))
		back.pressed.connect(func(): _new = ""; _build())
		_box.add_child(back)
	else:
		var head := Data.L3("유물 하나를 골라요", "Pick one relic", "选择一件遗物") if not full else \
			Data.L3("유물이 가득 찼어요 — 새 유물과 바꾸거나, 가진 유물 하나를 강화해요", "Relics are full — swap one for a new relic, or upgrade one you hold", "遗物已满 — 换成新遗物，或强化一件已有遗物")
		_box.add_child(_label(head, 20, GOLD))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		_box.add_child(row)
		for id in _ids:
			var b := _btn(Relics.name_of(id) + "\n" + Relics.desc_of(id), id, 230.0)
			b.custom_minimum_size.y = 96
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.pressed.connect(func(): _choose(id))
			row.add_child(b)
		if full:
			_box.add_child(_label(Data.L3("또는 가진 유물 강화 (+1, 최대 +3)", "Or upgrade a relic you hold (+1, up to +3)", "或强化已有遗物（+1，最多+3）"), 15, DIM))
			var grid := GridContainer.new()
			grid.columns = 2 if get_viewport().get_visible_rect().size.x < 640.0 else 3
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 8)
			_box.add_child(grid)
			for id in rl.own:
				var n := int(rl.lv.get(id, 0))
				var b := _btn(Relics.name_of(id) + "  +%d → +%d" % [n, n + 1] if n < Relics.UP_MAX else Relics.name_of(id) + "  +%d" % n, id, 180.0)
				b.disabled = n >= Relics.UP_MAX
				b.pressed.connect(func(): _upgrade(id))
				grid.add_child(b)
	_fit.call_deferred()
	var first: Control = null
	for c in _box.get_children():
		if c is Button:
			first = c
			break
		if c is Container and c.get_child_count() > 0 and c.get_child(0) is Button:
			first = c.get_child(0)
			break
	if first:
		first.grab_focus.call_deferred()


func _choose(id: String) -> void:
	game.sfx.play("tap")
	if game.relics.own.size() < Relics.MAX:
		game.relics.take(id)
		visible = false
	else:
		_new = id
		_build()


func _swap(old: String) -> void:
	game.relics.swap(old, _new)
	visible = false


func _upgrade(id: String) -> void:
	game.relics.upgrade(id)
	visible = false
