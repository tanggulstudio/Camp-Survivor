## ClassPanel — the class window (K or the Class button), following classes.js renderCls (#ovCls).
## Shows the class and its tiers, the four actives and passives (locked ones dimmed with how to open them),
## promotion requirements and buttons (including hidden-class switches), the class weapon with upgrade / fuse,
## the campfire blessing, materials and hidden pieces. The game is paused while it is open (S.menu).
## Every button is reachable with Tab / arrows; K, Esc or Close shuts it.
class_name ClassPanel
extends Control

const INK := Color("#f6eedc")
const DIM := Color("#b9ad94")
const GOLD := Color("#ffd27a")

var game: Node
var _box: PanelContainer
var _scroll: ScrollContainer
var _v: VBoxContainer
var _close: Button
var _head: Label


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	# ui.js: windows make a soft sound when they open and close
	visibility_changed.connect(func():
		if game and game.sfx:
			game.sfx.play("open" if visible else "close"))
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.55)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.101, 0.075, 0.056, 0.97)
	sb.border_color = Color(UiKit.BRASS, 0.85)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 12
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	_box.add_theme_stylebox_override("panel", sb)
	add_child(_box)
	var outer := VBoxContainer.new()
	_box.add_child(outer)
	var top := HBoxContainer.new()
	outer.add_child(top)
	var h := Label.new()
	_head = h
	h.add_theme_font_size_override("font_size", 20)
	h.add_theme_color_override("font_color", GOLD)
	h.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(h)
	_close = _button("", false)
	_close.pressed.connect(close)
	top.add_child(_close)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScroll.attach(_scroll)   # drag the list with a finger
	_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	outer.add_child(_scroll)
	_v = VBoxContainer.new()
	_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_v.add_theme_constant_override("separation", 6)
	_scroll.add_child(_v)
	get_viewport().size_changed.connect(_fit)
	visible = false


func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = s
	var w := minf(720.0, s.x - 24.0)
	var hh := s.y - 40.0
	_box.position = Vector2((s.x - w) / 2.0, 20)
	_box.size = Vector2(w, hh)
	_box.custom_minimum_size = Vector2(w, hh)


func open() -> void:
	visible = true
	_fit()
	render()
	_focus_body.call_deferred(0)


## Buttons inside the window that can be used now (Close apart), top to bottom.
func _btns(n: Node = null) -> Array:
	var out := []
	for c in (n if n != null else self).get_children():
		if c.is_queued_for_deletion():
			continue
		if c is Button and c != _close and c.visible and not c.disabled and c.focus_mode != Control.FOCUS_NONE:
			out.append(c)
		out.append_array(_btns(c))
	return out


## Keyboard / pad focus on the i-th usable button (the first by default, Close when there is none), so a pad can
## buy at once and a purchase keeps the focus where it was.
func _focus_body(i := 0) -> void:
	if not visible:
		return
	var bs := _btns()
	if bs.is_empty():
		_close.grab_focus()
	else:
		(bs[clampi(i, 0, bs.size() - 1)] as Button).grab_focus()


func close() -> void:
	visible = false


func _button(t: String, pri: bool) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 13)
	UiKit.style_button(b, pri, 9, 12.0, 6.0)
	return b


func _label(t: String, px := 13, c := INK) -> Label:
	var l := Label.new()
	l.text = Hud.clean(t)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_v.add_child(l)
	return l


func _h3(t: String) -> void:
	var l := _label(t, 17, GOLD)
	l.add_theme_font_override("font", UiKit.head())
	l.add_theme_constant_override("line_spacing", 2)


func _row() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	_v.add_child(r)
	return r


## Rebuild after a purchase and keep keyboard focus inside the window.
func _after() -> void:
	var i := _btns().find(get_viewport().gui_get_focus_owner())
	render()
	_focus_body.call_deferred(maxi(0, i))


func _face(t: Texture2D, px: float, on: bool) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = Vector2(px, px)
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.modulate = Color.WHITE if on else Color(0.22, 0.20, 0.22)
	return r


## One skill: its medallion, the key, the name in the heading font and what it does.
func _sk_row(t: Texture2D, key: String, nm: String, desc: String, on: bool) -> void:
	var r := _row()
	r.add_theme_constant_override("separation", 10)
	r.add_child(_face(t, 46.0, on))
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 0)
	r.add_child(v)
	for line in [[nm + ("  [" + key + "]" if not Controls.touch_mode else ""), 15, GOLD if on else Color(DIM, 0.7)], [Hud.clean(desc), 13, INK if on else Color(DIM, 0.7)]]:
		var l := Label.new()
		l.text = line[0]
		l.add_theme_font_size_override("font_size", line[1])
		l.add_theme_color_override("font_color", line[2])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)


func render() -> void:
	var cs: ClassSys = game.cls
	var p: Player = game.player
	var L := Data.L3
	_head.text = L.call("직업", "Class", "职业")
	_close.text = L.call("닫기", "Close", "关闭") + " (" + Controls.key_name("class") + ")"
	for c in _v.get_children():
		c.queue_free()
	if cs.cls == "":
		return
	# header: the round portrait, the name, and the three promotions as faces (what is still ahead stays dark)
	var hr := _row()
	hr.add_child(_face(UiKit.face(cs.cls, cs.tier), 92.0, true))
	var hv := VBoxContainer.new()
	hv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hr.add_child(hv)
	for line in [[cs.cname() + " " + cs.tier_tag(), 22, cs.col().lightened(0.35)], ["Lv %d · %s" % [p.lvl, cs.C().get("d", "")], 13, INK]]:
		var l := Label.new()
		l.text = line[0]
		l.add_theme_font_size_override("font_size", line[1])
		if line[1] > 20:
			l.add_theme_font_override("font", UiKit.head())
		l.add_theme_color_override("font_color", line[2])
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hv.add_child(l)
	var ch := HBoxContainer.new()
	ch.add_theme_constant_override("separation", 8)
	hv.add_child(ch)
	for t in [1, 2, 3]:
		ch.add_child(_face(UiKit.face(cs.cls, t), 40.0, t <= cs.tier))
	# actives
	_h3(L.call("액티브 스킬", "Active skills", "主动技能") + " · Lv %d" % cs.tier)
	var unlock := [L.call("Lv 1", "Lv 1", "Lv 1"), L.call("Lv 3에 해금", "Unlocks at Lv 3", "Lv 3 解锁"),
		L.call("2차 전직 때 해금", "Unlocks at 2nd promotion", "第二次转职解锁"), L.call("3차 전직 때 해금 (궁극기)", "Unlocks at 3rd promotion (Ultimate)", "第三次转职解锁（终极）")]
	for i in 4:
		var o := cs.skill_open(i)
		var w := cs.skill(cs.skill_id(i))
		_sk_row(UiKit.skill(cs.skill_id(i)), Controls.key_name("skill%d" % (i + 1)), w["name"], w["desc"] if o else unlock[i], o)
	_label(L.call("전직할 때마다 피해 +30%, 재사용 대기 -10%, 소환 수 +1",
		"Each promotion: +30% damage, −10% cooldown, +1 summon",
		"每次转职：伤害+30%、冷却-10%、召唤数+1"), 11, DIM)
	# passives
	_h3(L.call("패시브", "Passives", "被动") + " · Lv %d" % cs.tier)
	var punlock := [L.call("Lv 1", "Lv 1", "Lv 1"), L.call("Lv 3에 해금", "Unlocks at Lv 3", "Lv 3 解锁"),
		L.call("2차 전직 때 해금", "Unlocks at 2nd promotion", "第二次转职解锁"), L.call("3차 전직 때 해금", "Unlocks at 3rd promotion", "第三次转职解锁")]
	for i in (Data.get_table("passives").get(cs.cls, []) as Array).size():
		var o := cs.pas_open(i)
		_label(("· " if o else "- ") + cs.pas_text(i) + (cs.pas_next(i) if o else " — " + punlock[mini(i, 3)]), 13, INK if o else Color(DIM, 0.7))
	# promotion
	_h3(L.call("전직", "Promotion", "转职"))
	var pn = cs.promo_need()
	if pn == null:
		_label(L.call("최종 직업이에요", "Final class reached", "已是最终职业"), 12, DIM)
	else:
		_label(pn["text"], 13)
		var r := _row()
		for c in cs.promo_options():
			var hid: bool = c != cs.cls
			var b := _button(cs.cname(c, cs.tier + 1) + " " + cs.tier_tag(cs.tier + 1, c)
				+ (" · " + L.call("히든 피스로 전직", "via hidden piece", "以隐藏碎片转职") if hid else ""), cs.can_promote(c))
			b.disabled = not cs.can_promote(c)
			b.pressed.connect(func(): cs.promote(c); _after())
			r.add_child(b)
		_label(L.call("전직하려면 레벨·보스의 혼·금화와 함께 직업마다 다른 전직 아이템이 필요해요. 위 조건을 채우면 자동으로 얻어요",
			"Promotion needs level, souls, gold and a class-specific item, earned automatically by the condition above",
			"转职需要等级、首领之魂、金币以及各职业不同的转职道具，满足上述条件后自动获得"), 11, DIM)
	# class weapon
	_h3(L.call("직업 무기", "Class weapon", "职业武器"))
	var it := cs.item(cs.wid)
	var lv: int = cs.enh.get(cs.wid, 0)
	_label("%s%s · %s %d/%d · %s %d" % [it.get("n", cs.wid), " +%d" % lv if lv > 0 else "", L.call("단계", "Tier", "阶段"), cs.wt + 1,
		cs.wline().size(), L.call("공격력", "ATK", "攻击"), roundi(cs.weapon_atk())], 14)
	var wr := _row()
	var stone: String = L.call("강화석", "Upgrade Stone", "强化石")
	var soul: String = L.call("보스의 혼", "Boss Soul", "首领之魂")
	if lv < cs.enh_max():
		var ec := cs.enh_cost()
		var b := _button("%s +%d · %dG · %s %d" % [L.call("강화", "Upgrade", "强化"), lv + 1, ec["g"], stone, ec["es"]], true)
		b.disabled = not cs.can_enhance()
		b.pressed.connect(func(): cs.enhance(); _after())
		wr.add_child(b)
	elif cs.wt >= cs.wline().size() - 1:
		_label(L.call("최고 단계 무기 · +30 완성", "Top-tier weapon · maxed at +30", "最高阶武器 · 已满+30"), 12, DIM)
	else:
		var fc := cs.fuse_cost()
		var nx: String = cs.item(cs.wline()[cs.wt + 1]).get("n", "")
		var b := _button("%s%s · %dG · %s %d%s" % [L.call("합성 → ", "Fuse → ", "合成 → "), nx, fc["g"], stone, fc["es"],
			(" · %s %d" % [soul, fc["soul"]]) if fc["soul"] > 0 else ""], true)
		b.disabled = not cs.can_fuse()
		b.pressed.connect(func(): cs.fuse(); _after())
		wr.add_child(b)
	_label(L.call("+5까지 강화하면 상위 무기로 합성할 수 있어요(마지막 무기는 +30까지, +21부터는 두 배 비용). 강화석은 라운드 보상·정예·보스에게서, 보스의 혼은 보스 라운드에서 얻어요",
		"Upgrade to +5 to fuse into the next weapon (the last one goes to +30; from +21 it costs double). Stones come from round rewards, elites and bosses; souls from boss rounds",
		"强化到+5即可合成上位武器（最终武器可强化到+30，+21起费用翻倍）。强化石来自回合奖励、精英和首领；首领之魂来自首领回合"), 11, DIM)
	# blessing
	_h3(L.call("화톳불 축복", "Campfire blessing", "篝火祝福") + (" Lv %d" % cs.bless if cs.bless > 0 else ""))
	_label(L.call("화톳불 최대 체력 +12%, 내 공격력 +3%. 횟수 제한 없이 올릴 수 있어요", "+12% campfire max HP and +3% ATK. No limit", "篝火最大生命+12%，攻击+3%。无上限"), 11, DIM)
	var br := _row()
	var bb := _button("%s · %dG" % [L.call("축복", "Bless", "祝福"), cs.bless_cost()], true)
	bb.disabled = game.gold < cs.bless_cost()
	bb.pressed.connect(func(): cs.do_bless(); _after())
	br.add_child(bb)
	# materials
	_h3(L.call("재료", "Materials", "材料"))
	_label("%s %d · %s %d · %s %dG" % [stone, game.estone, soul, game.soul, L.call("금화", "Gold", "金币"), game.gold], 13)
	# hidden pieces
	_h3(L.call("히든 피스", "Hidden pieces", "隐藏碎片"))
	for k in ["ember", "shadow", "gold", "beast"]:
		var P := cs.piece(k)
		var got: bool = cs.pc.get(k, false)
		var pr := ""
		if not got and k == "shadow":
			pr = " (%d / 500)" % mini(game.kills, 500)
		elif not got and k == "gold":
			pr = " (%s%d / 2000G)" % [L.call("지금 ", "now ", "当前 "), game.gold]
		_label("%s — %s%s" % [P.get("n", k) if got else "???", P.get("h", ""), pr], 12, GOLD if got else INK)
