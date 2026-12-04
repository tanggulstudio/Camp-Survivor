## CodexScreen — "Augment Codex" (web gacha.js #ovCodex): Draw / Codex / Starting tabs, opened from the pick screen.
## Draw: the odds as used by Meta (common 60 %, rare 32 %, legendary 8 %, per-card odds, both pity counters and
## how many draws are left to each), ×1 for 15 embers and ×10 for 135. Results flip one card at a time;
## a Legendary glows gold with a fanfare. Codex: every card in a rarity-coloured frame, "?" until drawn, level,
## shards n/needed and the effect at that level. Starting: pick Rare/Legendary cards to carry into a new run
## (1 slot; the Ember Altar sells the 2nd and 3rd for 60 and 150 embers).
## Mouse, touch, Tab/arrows + Enter, a pad; Esc closes the reveal, then the screen.
class_name CodexScreen
extends Control

signal closed

const INK := Color("#f0eedf")
const DIM := Color("#aab59d")
const GOLD := Color("#ffd27a")

var game: Node
var tab := "draw"
var _panel: Panel
var _title: Label
var _em: Label
var _tabs: HFlowContainer
var _close: Button
var _scroll: ScrollContainer
var _body: VBoxContainer
var _rv: Control
var _rv_grid: GridContainer
var _rv_cards: Array[Control] = []
var _rv_res: Array = []
var _rv_k := 0
var _rv_t := 0.0
var _rv_done := false
var _rv_skip: Button
var _rv_ok: Button
var _rv_flash: ColorRect
var _focus_after := ""


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.04, 0.9)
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
	_tabs = HFlowContainer.new()
	_tabs.add_theme_constant_override("h_separation", 6)
	_tabs.add_theme_constant_override("v_separation", 6)
	_panel.add_child(_tabs)
	_scroll = ScrollContainer.new()
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	TouchScroll.attach(_scroll)   # drag the list with a finger
	_panel.add_child(_scroll)
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 8)
	_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll.add_child(_body)
	_build_reveal()
	get_viewport().size_changed.connect(_fit)
	Data.lang_changed.connect(func(_l): if visible: render())
	visible = false


func open() -> void:
	visible = true
	render()
	_fit()
	_fit.call_deferred()
	_focus_tab.call_deferred()


func close() -> void:
	if _rv.visible:
		_rv_close()
	visible = false
	closed.emit()


## Esc: finish the flips, then close the reveal, then the screen.
func back() -> void:
	if _rv.visible:
		if not _rv_done:
			_rv_finish()
		else:
			_rv_close()
		return
	close()


func _sfx(n: String) -> void:
	if game and game.sfx:
		game.sfx.play(n)


func _focus_tab() -> void:
	for b in _tabs.get_children():
		if b is Button and b.get_meta("tab", "") == tab:
			b.grab_focus()


# ---------- building blocks ----------

func _lbl(t: String, px: int, c: Color, al := HORIZONTAL_ALIGNMENT_CENTER) -> Label:
	var l := Label.new()
	l.text = t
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
	sb.content_margin_left = 8
	sb.content_margin_right = 8
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _btn(t: String, px := 15, pri := false) -> Button:
	var b := Button.new()
	b.text = t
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
	b.add_theme_color_override("font_color", Color("#24160a") if pri else INK)
	b.add_theme_color_override("font_hover_color", Color("#24160a") if pri else INK)
	b.add_theme_color_override("font_focus_color", Color("#24160a") if pri else INK)
	b.add_theme_color_override("font_disabled_color", Color(0.55, 0.57, 0.55))
	b.custom_minimum_size = Vector2(0, 42)
	return b


## One codex card. btn = a toggle for the Starting tab.
func _card(a: Dictionary, btn := false, sel := false) -> Control:
	var r: String = a.get("r", "c")
	var col: Color = Meta.RCOL[r]
	var own := Meta.ok(a)
	var c: Control
	var bg := Color(0.11, 0.14, 0.12, 0.96) if not sel else Color(0.3, 0.24, 0.12, 0.98)
	if btn:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_ALL
		b.toggle_mode = false
		var sb := _box(bg, col, 3 if sel else 2)
		var hv := _box(bg.lightened(0.08), GOLD if sel else col.lightened(0.2), 3)
		for k in ["normal", "disabled"]:
			b.add_theme_stylebox_override(k, sb)
		for k in ["hover", "pressed", "focus"]:
			b.add_theme_stylebox_override(k, hv)
		var id: String = a["id"]
		b.pressed.connect(func():
			Meta.toggle_start(id)
			_sfx("tap")
			_focus_after = "sa:" + id
			render())
		b.set_meta("sa", id)
		c = b
	else:
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", _box(bg, Color(col, 0.6) if not own else col, 2))
		c = p
	c.custom_minimum_size = Vector2(170, 176 if btn else 132)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 2)
	if btn:
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_left = 9
		v.offset_right = -9
		v.offset_top = 7
		v.offset_bottom = -7
	c.add_child(v)
	if not own:
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.add_child(_lbl("?", 40, Color(col, 0.55)))
		v.add_child(_lbl("???", 14, Color(INK, 0.6)))
		v.add_child(_lbl(Meta.rar_name(r) + " · " + Data.L3("뽑기로 해금", "Unlock by drawing", "通过抽取解锁"), 11, Color(col, 0.75)))
		return c
	var lv := Meta.lv(a["id"])
	var sh: int = Meta.cx[a["id"]][1] if Meta.cx.has(a["id"]) else 0
	var mx := lv >= Meta.MAX_LV
	var ic := SpriteArt.aug_icon(a["id"], 40.0)
	if ic != null:
		c.custom_minimum_size.y += 42
		v.add_child(ic)
	v.add_child(_lbl(Hud.clean(a["n"]) + (Data.L3(" · 선택됨", " · selected", " · 已选") if sel else ""), 15, col, HORIZONTAL_ALIGNMENT_LEFT))
	v.add_child(_lbl(Meta.rar_name(r) + " · Lv %d" % lv + (" MAX" if mx else ""), 11, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 6)
	bar.max_value = 1.0
	bar.value = 1.0 if mx else float(sh) / Meta.need(lv)
	bar.add_theme_stylebox_override("background", _box(Color(0, 0, 0, 0.4), Color(0, 0, 0, 0), 0, 3))
	var fill := _box(Color("#ff9a4a"), Color(0, 0, 0, 0), 0, 3)
	fill.content_margin_top = 0
	fill.content_margin_bottom = 0
	bar.add_theme_stylebox_override("fill", fill)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(bar)
	v.add_child(_lbl(Data.L3("최대 레벨", "Max level", "满级") if mx else Data.L3("조각 %d/%d", "Shards %d/%d", "碎片 %d/%d") % [sh, Meta.need(lv)], 11, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	v.add_child(_lbl(Meta.desc(a, lv), 12, INK, HORIZONTAL_ALIGNMENT_LEFT))
	if btn and Net.WORLD_AUG.has(a["id"]):
		v.add_child(_lbl(Data.L3("함께하기 참가 중엔 적용 안 됨", "Not applied when joining a friend", "参加联机时不生效"), 10, Color(DIM, 0.8), HORIZONTAL_ALIGNMENT_LEFT))
	return c


func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	g.columns = maxi(1, int((_scroll.size.x - 14.0 + 8.0) / 178.0))
	g.set_meta("grid", true)
	return g


# ---------- tabs ----------

func render() -> void:
	_title.text = Data.L3("도감", "Codex", "图鉴")
	_em.text = Data.L3("불씨 %d", "Embers %d", "余烬 %d") % Meta.em
	for b in _tabs.get_children():
		_tabs.remove_child(b)
		b.queue_free()
	for t in [["draw", Data.L3("뽑기", "Draw", "抽取")], ["codex", Data.L3("도감", "Codex", "图鉴")], ["start", Data.L3("시작 증강", "Starting", "初始增强")], ["relic", Data.L3("유물", "Relics", "遗物")], ["mon", Data.L3("몬스터", "Monsters", "怪物")], ["story", Data.L3("이야기", "Story", "故事")], ["hist", Data.L3("기록", "Records", "记录")]]:
		var b := _btn(t[1], 15, tab == t[0])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.set_meta("tab", t[0])
		var k: String = t[0]
		b.pressed.connect(func():
			tab = k
			_sfx("tab")
			_focus_after = "tab"
			render())
		_tabs.add_child(b)
	for c in _body.get_children():
		_body.remove_child(c)
		c.queue_free()
	match tab:
		"draw": _render_draw()
		"codex": _render_codex()
		"relic": _render_relics()
		"mon": _render_mon()
		"story": _render_story()
		"hist": _render_hist()
		_: _render_start()
	_fit_grids()
	if _focus_after == "tab":
		_focus_tab.call_deferred()
	elif _focus_after.begins_with("sa:"):
		var id := _focus_after.trim_prefix("sa:")
		for g in _body.get_children():
			for c in g.get_children():
				if c.get_meta("sa", "") == id:
					c.grab_focus.call_deferred()
	_focus_after = ""


func _render_draw() -> void:
	var cnt := {"c": 0, "r": 0, "l": 0}
	for a in Meta.cards():
		cnt[a.get("r", "c")] += 1
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.03), Color(INK, 0.18), 1, 12))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	box.add_child(v)
	v.add_child(_lbl(Data.L3("뽑기 확률", "Draw odds", "抽取概率"), 15, INK, HORIZONTAL_ALIGNMENT_LEFT))
	var rates := RichTextLabel.new()
	rates.bbcode_enabled = true
	rates.fit_content = true
	rates.scroll_active = false
	rates.add_theme_font_size_override("normal_font_size", 17)
	var parts := []
	for r in ["c", "r", "l"]:
		parts.append("[color=#%s]%s %d%%[/color]" % [Meta.RCOL[r].to_html(false), Meta.rar_name(r), roundi(Meta.P[r] * 100)])
	rates.text = "   ".join(parts)
	v.add_child(rates)
	var per := []
	for r in ["c", "r", "l"]:
		per.append(Data.L3("%s %d장 각 %s%%", "%s %d cards, %s%% each", "%s %d张，各%s%%") % [Meta.rar_name(r), cnt[r], str(snappedf(Meta.P[r] / cnt[r] * 100.0, 0.01))])
	v.add_child(_lbl(Data.L3("같은 등급 안에서는 모든 카드가 같은 확률이에요: ", "Every card in a rarity is equally likely: ", "同一等级内每张卡概率相同：") + " · ".join(per), 12, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	v.add_child(_lbl(Data.L3("천장: 10회 안에 희귀 이상이 안 나오면 10번째는 희귀 이상 확정, 40회 안에 전설이 안 나오면 40번째는 전설 확정",
		"Pity: if 9 draws in a row give no Rare or better, the 10th is Rare or better; if 39 draws give no Legendary, the 40th is Legendary",
		"保底：连续9次未出稀有以上，第10次必出稀有以上；连续39次未出传说，第40次必出传说"), 12, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	v.add_child(_lbl(Data.L3("희귀 이상 확정까지 %d회 · 전설 확정까지 %d회", "Rare+ guaranteed in %d draw(s) · Legendary guaranteed in %d draw(s)",
		"距稀有以上保底 %d次 · 距传说保底 %d次") % [Meta.PITY_R - int(Meta.pity["r"]), Meta.PITY_L - int(Meta.pity["l"])], 15, GOLD, HORIZONTAL_ALIGNMENT_LEFT))
	_body.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	for n in [1, 10]:
		var cost: int = Meta.TEN if n == 10 else Meta.ONE
		var b := _btn(Data.L3("%d회 뽑기 · 불씨 %d", "Draw ×%d · %d embers", "抽%d次 · 余烬%d") % [n, cost], 16, true)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 50)
		b.disabled = Meta.em < cost
		b.set_meta("draw", n)
		var nn: int = n
		b.pressed.connect(func(): _do_draw(nn))
		row.add_child(b)
	_body.add_child(row)
	_body.add_child(_lbl(Data.L3("새 카드는 도감에 해금돼 판 중 강화 3택1(5라운드마다)에 나와요. 이미 있는 카드는 조각 1개가 되고, 조각이 모이면 레벨업(레벨×2개, 최대 Lv 5, 레벨마다 효과 +15%%). 일반 카드는 처음부터 모두 해금돼 있어요. 불씨는 게임 안에서만 벌고 써요. 실제 돈으로 사거나 파는 방법은 없어요. 지금까지 %d회 뽑았어요.",
		"New cards unlock in the codex and can appear in the in-run pick of 3. Duplicates become 1 shard; shards level a card up (level×2 shards, max Lv 5, +15%% effect per level). Common cards are unlocked from the start. Embers are earned and spent only in the game. There is no way to buy or sell them for real money. Draws so far: %d.",
		"新卡会在图鉴中解锁，并出现在局内三选一强化中。重复的卡变为1个碎片，碎片集满即升级（等级×2个，最高Lv5，每级效果+15%%）。普通卡一开始就全部解锁。余烬只能在游戏中获得和使用，无法用真实货币购买或出售。累计抽取%d次。") % Meta.pulls, 12, DIM, HORIZONTAL_ALIGNMENT_LEFT))


func _render_codex() -> void:
	var got := 0
	for a in Meta.cards():
		if Meta.ok(a):
			got += 1
	_body.add_child(_lbl(Data.L3("해금 %d/%d", "Unlocked %d/%d", "已解锁 %d/%d") % [got, Meta.cards().size()], 13, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	for r in ["l", "r", "c"]:
		_body.add_child(_lbl(Meta.rar_name(r), 16, Meta.RCOL[r], HORIZONTAL_ALIGNMENT_LEFT))
		var g := _grid()
		for a in Meta.cards():
			if a.get("r", "c") == r:
				g.add_child(_card(a))
		_body.add_child(g)


## Relics found at least once (Meta.rel). Unseen ones are "???".
func _render_relics() -> void:
	_body.add_child(_lbl(Data.L3("발견 %d/%d · 숲의 군주(10%%)와 습격 보스(30%%)가 떨어뜨려요. 같은 판에 공명 카드가 있으면 효과 ×1.5",
		"Found %d/%d · Forest lords (10%%) and raid bosses (30%%) drop them. With the resonance card in the same run, effect ×1.5",
		"已发现 %d/%d · 森林领主（10%%）和突袭首领（30%%）掉落。同一局有共鸣卡时效果×1.5") % [Meta.rel.size(), Relics.R.size()], 13, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	var g := _grid()
	for id in Relics.R:
		var seen: bool = Meta.rel.has(id)
		var p := PanelContainer.new()
		var col := Color(Relics.R[id]["col"])
		p.add_theme_stylebox_override("panel", _box(Color(0.11, 0.14, 0.12, 0.96), col if seen else Color(INK, 0.2), 2))
		p.custom_minimum_size = Vector2(170, 132)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 3)
		p.add_child(v)
		var ic := Relics.icon_ctl(id, 34, seen)
		ic.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(ic)
		if seen:
			v.add_child(_lbl(Relics.name_of(id), 15, col))
			v.add_child(_lbl(Relics.desc_of(id), 12, INK, HORIZONTAL_ALIGNMENT_LEFT))
			v.add_child(_lbl(Data.L3("공명: ", "Resonance: ", "共鸣：") + Hud.clean(Relics.pair_name(id)), 11, DIM, HORIZONTAL_ALIGNMENT_LEFT))
		else:
			v.add_child(_lbl("???", 14, Color(INK, 0.6)))
		g.add_child(p)
	_body.add_child(g)


## The monster codex (Bestiary): first kills, with picture and a line or two. Unseen ones are a dark shape.
func _render_mon() -> void:
	_body.add_child(_lbl(Data.L3("기록 %d/%d · 처음 쓰러뜨리면 기록돼요. 10마리마다 불씨 10, 모두 채우면 불씨 100",
		"Recorded %d/%d · written in on the first kill. 10 embers every 10 entries, 100 for the whole book",
		"已记录 %d/%d · 首次击败时记录。每10种余烬10，全部集齐余烬100") % [Meta.mon.size(), Bestiary.BOOK.size()], 13, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	for grp in [["b", Data.L3("보스", "Bosses", "首领")], ["l", Data.L3("숲의 군주", "Forest lords", "森林领主")], ["m", Data.L3("몬스터", "Monsters", "怪物")]]:
		_body.add_child(_lbl(grp[1], 16, GOLD, HORIZONTAL_ALIGNMENT_LEFT))
		var g := _grid()
		for k in Bestiary.BOOK:
			var row: Array = Bestiary.BOOK[k]
			if row[0] != grp[0]:
				continue
			var seen: bool = Meta.mon.has(k)
			var p := PanelContainer.new()
			p.add_theme_stylebox_override("panel", _box(Color(0.11, 0.14, 0.12, 0.96), Color(GOLD, 0.5) if seen else Color(INK, 0.15), 2))
			p.custom_minimum_size = Vector2(170, 150)
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", 3)
			p.add_child(v)
			var tex := SpriteArt.tex(row[1])
			if tex != null:
				var tr := TextureRect.new()
				tr.texture = tex
				tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
				tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
				tr.custom_minimum_size = Vector2(0, 56)
				tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
				if not seen:
					tr.modulate = Color(0, 0, 0, 0.55)
				v.add_child(tr)
			v.add_child(_lbl(Bestiary.name_of(k) if seen else "???", 14, INK if seen else Color(INK, 0.5)))
			if seen:
				v.add_child(_lbl(Bestiary.line_of(k), 11, DIM, HORIZONTAL_ALIGNMENT_LEFT))
			g.add_child(p)
		_body.add_child(g)


## Story scenes seen at least once, to watch again.
func _render_story() -> void:
	_body.add_child(_lbl(Data.L3("본 장면 %d/%d · 10라운드마다 하나, 100라운드에 마지막 장면", "Seen %d/%d · one every 10 rounds, the last after round 100", "已看 %d/%d · 每10回合一幕，第100回合后是最后一幕") % [Meta.story.size(), Story.SCENES.size()], 13, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	var i := 0
	for sid in Story.SCENES:
		var seen: bool = Meta.story.has(sid)
		var when := Data.L3("시작", "Start", "开始") if sid == "s0" else Data.L3("라운드 100", "Round 100", "第100回合") if sid == "end" else Data.L3("라운드 %d", "Round %d", "第%d回合") % (i * 10)
		var b := _btn(("%s · %s" % [when, Story.title_of(sid)]) if seen else ("%s · ???" % when), 14, false)
		b.disabled = not seen
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var s2: String = sid
		b.pressed.connect(func():
			var st: Story = game.hud.story if game != null else null
			if st != null:
				st.play(s2))
		_body.add_child(b)
		i += 1


## The last 10 finished runs (Meta.hist, written by the results screen), newest first.
func _render_hist() -> void:
	if Meta.hist.is_empty():
		_body.add_child(_lbl(Data.L3("아직 끝낸 판이 없어요. 판이 끝나면 여기에 최근 10판이 남아요.", "No finished runs yet. The last 10 runs show here.", "还没有结束的对局。这里会显示最近10局。"), 14, DIM, HORIZONTAL_ALIGNMENT_LEFT))
		return
	_body.add_child(_lbl(Data.L3("최근 %d판", "Last %d runs", "最近%d局") % Meta.hist.size(), 13, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	var cs: Dictionary = Data.get_table("classes")
	for h in Meta.hist:
		var cn: String = str(cs.get(h.get("c", ""), {}).get("n", ["?"])[clampi(int(h.get("tr", 1)) - 1, 0, 2)]) if cs.has(h.get("c", "")) else "?"
		var res: String = Data.L3("승리", "Won", "胜利") if h.get("w", false) else Data.L3("패배", "Lost", "失败")
		var line := "%s · %s · %s · %s" % [str(h.get("date", "")), cn, Meta.diff_name(str(h.get("d", "normal"))), res]
		var sub := Data.L3("라운드 %d · 처치 %d · 레벨 %d · 불씨 +%d", "Round %d · %d kills · level %d · embers +%d", "第%d回合 · 击杀%d · 等级%d · 余烬+%d") % [int(h.get("r", 0)), int(h.get("k", 0)), int(h.get("l", 1)), int(h.get("em", 0))]
		if str(h.get("sk", "")) != "":
			var sk := str(h["sk"])
			sub += Data.L3(" · 주력 스킬 ", " · top skill ", " · 主力技能 ") + (RunStats.name_of(sk, game.cls) if sk.begins_with("sk:") and game != null else sk)
		if h.get("daily", false):
			line += Data.L3(" · 오늘의 도전", " · Today's Challenge", " · 今日挑战")
		var box := PanelContainer.new()
		box.add_theme_stylebox_override("panel", _box(Color(0.1, 0.14, 0.11), Color(GOLD if h.get("w", false) else DIM, 0.4), 1, 8))
		var v := VBoxContainer.new()
		v.add_child(_lbl(line, 14, INK, HORIZONTAL_ALIGNMENT_LEFT))
		v.add_child(_lbl(sub, 12, DIM, HORIZONTAL_ALIGNMENT_LEFT))
		box.add_child(v)
		_body.add_child(box)


func _render_start() -> void:
	var n := Meta.slots()
	_body.add_child(_lbl(Data.L3("새 게임을 시작하면 고른 카드를 처음부터 고른 것처럼 적용해요. 희귀·전설 카드만 고를 수 있어요.",
		"Chosen cards are applied as if picked at the start of a new game. Only Rare and Legendary cards.",
		"开始新游戏时，所选卡如同一开始就选过一样生效。只能选稀有·传说卡。"), 12, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	var slots := HBoxContainer.new()
	slots.add_theme_constant_override("separation", 8)
	for k in 3:
		var id: String = Meta.sa[k] if k < n and k < Meta.sa.size() else ""
		var a := Meta.card(id) if id != "" else {}
		var col: Color = Meta.RCOL[a.get("r", "c")] if not a.is_empty() else Color(INK, 0.3)
		var p := PanelContainer.new()
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		p.add_theme_stylebox_override("panel", _box(Color(1, 1, 1, 0.03), col, 2, 10))
		var t := Data.L3("(불씨 제단에서 열기)", "(open at the Ember Altar)", "（在余烬祭坛开启）") if k >= n else (Hud.clean(a["n"]) if not a.is_empty() else Data.L3("빈 칸", "Empty", "空栏"))
		p.add_child(_lbl(Hud.clean(t), 13, INK if k < n else DIM))
		slots.add_child(p)
	_body.add_child(slots)
	if Meta.slots() < 3:
		_body.add_child(_lbl(Data.L3("칸은 불씨 제단에서 늘려요 (2칸째 불씨 60, 3칸째 불씨 150)", "Add slots at the Ember Altar (2nd: 60 embers, 3rd: 150)", "栏位在余烬祭坛增加（第2格60余烬，第3格150余烬）"), 12, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	var ok := Meta.cards().filter(func(a): return Meta.start_ok(a))
	if ok.is_empty():
		_body.add_child(_lbl(Data.L3("아직 희귀·전설 카드가 없어요. 뽑기에서 해금해 보세요", "No Rare or Legendary cards yet. Unlock some by drawing", "还没有稀有·传说卡。去抽取解锁吧"), 13, DIM))
		return
	var g := _grid()
	var sel := Meta.sa.slice(0, n)
	for a in ok:
		g.add_child(_card(a, true, sel.has(a["id"])))
	_body.add_child(g)


# ---------- the reveal ----------

func _build_reveal() -> void:
	_rv = Control.new()
	_rv.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rv.mouse_filter = Control.MOUSE_FILTER_STOP
	_rv.visible = false
	add_child(_rv)
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.04, 0.06, 0.93)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rv.add_child(bg)
	_rv_flash = ColorRect.new()
	_rv_flash.color = Color(1.0, 0.84, 0.43, 0.0)
	_rv_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rv_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rv.add_child(_rv_flash)
	_rv_grid = GridContainer.new()
	_rv_grid.add_theme_constant_override("h_separation", 10)
	_rv_grid.add_theme_constant_override("v_separation", 10)
	_rv.add_child(_rv_grid)
	_rv_skip = _btn(Data.L3("모두 뒤집기", "Reveal all", "全部翻开"), 16)
	_rv_skip.pressed.connect(_rv_finish)
	_rv.add_child(_rv_skip)
	_rv_ok = _btn(Data.L3("확인", "OK", "确定"), 16, true)
	_rv_ok.pressed.connect(_rv_close)
	_rv.add_child(_rv_ok)


func _do_draw(n: int) -> void:
	var res := Meta.draw(n)
	if res.is_empty():
		_sfx("err")
		return
	_sfx("open")
	render()
	reveal(res)


func reveal(res: Array) -> void:
	_rv_res = res
	for c in _rv_cards:
		c.queue_free()
	_rv_cards.clear()
	for o in res:
		var c := _rv_card(o)
		_rv_grid.add_child(c)
		_rv_cards.append(c)
	_rv_k = 0
	_rv_t = 0.35
	_rv_done = false
	_rv_skip.text = Data.L3("모두 뒤집기", "Reveal all", "全部翻开")
	_rv_ok.text = Data.L3("확인", "OK", "确定")
	_rv_skip.visible = true
	_rv_ok.visible = false
	_rv.visible = true
	_fit()
	_rv_skip.grab_focus.call_deferred()


## A card: the back ("?" on ember brown) until flipped, then the front in its rarity colours.
func _rv_card(o: Dictionary) -> Control:
	var r: String = o["r"]
	var a := Meta.card(o["id"])
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var face := PanelContainer.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	face.set_anchors_preset(Control.PRESET_FULL_RECT)
	face.add_theme_stylebox_override("panel", _box(Color("#2a1d14"), Color("#7a5a3a"), 2, 12))
	holder.add_child(face)
	var back := _lbl("?", 34, Color("#ff9a4a"))
	back.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	face.add_child(back)
	var front := VBoxContainer.new()
	front.alignment = BoxContainer.ALIGNMENT_CENTER
	front.add_theme_constant_override("separation", 3)
	front.visible = false
	face.add_child(front)
	var gi := SpriteArt.aug_icon(str(o.get("id", "")), 40.0)
	if gi != null:
		front.add_child(gi)
	front.add_child(_lbl(Hud.clean(a.get("n", "")), 14, Color.WHITE))
	front.add_child(_lbl(Meta.rar_name(r) + " · Lv %d" % Meta.lv(o["id"]), 11, Color(Meta.RCOL[r], 0.95)))
	var tag := "NEW!" if o.get("new", false) else ("Lv %d!" % int(o["up"]) if o.has("up") else ("MAX" if o.get("max", false) else Data.L3("조각 +1", "Shard +1", "碎片 +1")))
	front.add_child(_lbl(tag, 12, Color("#ffb070") if (o.get("new", false) or o.has("up")) else Color(1, 1, 1, 0.8)))
	holder.set_meta("face", face)
	holder.set_meta("back", back)
	holder.set_meta("front", front)
	holder.set_meta("r", r)
	return holder


func _flip(i: int, quick := false) -> void:
	var h: Control = _rv_cards[i]
	if h.get_meta("open", false):
		return
	h.set_meta("open", true)
	var face: PanelContainer = h.get_meta("face")
	var r: String = h.get_meta("r")
	var col: Color = Meta.RCOL[r]
	var bgc := Color("#141a20") if r == "c" else (Color("#121c28") if r == "r" else Color("#2a1f08"))
	var turn := func():
		face.add_theme_stylebox_override("panel", _box(bgc, col, 3, 12))
		(h.get_meta("back") as Control).visible = false
		(h.get_meta("front") as Control).visible = true
	if quick:
		turn.call()
	else:
		face.pivot_offset = face.size / 2.0
		var tw := create_tween()
		tw.tween_property(face, "scale:x", 0.0, 0.18)
		tw.tween_callback(turn)
		tw.tween_property(face, "scale:x", 1.0, 0.18)
	if r == "l":
		var glow: StyleBoxFlat = _box(bgc, col, 3, 12)
		glow.shadow_color = Color(1.0, 0.8, 0.3, 0.85)
		glow.shadow_size = 14
		var t2 := create_tween()
		t2.tween_interval(0.0 if quick else 0.2)
		t2.tween_callback(func(): face.add_theme_stylebox_override("panel", glow))
		if not quick:
			_sfx("achieve")
			get_tree().create_timer(0.26).timeout.connect(func(): _sfx("upgrade"))
			_rv_flash.color.a = 0.7
			create_tween().tween_property(_rv_flash, "color:a", 0.0, 0.9)
	elif not quick:
		_sfx("rare" if r == "r" else "tap")


func _process(dt: float) -> void:
	if not _rv.visible or _rv_done:
		return
	_rv_t -= dt
	if _rv_t > 0.0:
		return
	if _rv_k >= _rv_cards.size():
		_rv_finish()
		return
	var r: String = _rv_res[_rv_k]["r"]
	_flip(_rv_k)
	_rv_k += 1
	_rv_t = 0.9 if r == "l" else (0.26 if _rv_cards.size() > 1 else 0.42)


func _rv_finish() -> void:
	for i in _rv_cards.size():
		_flip(i, true)
	_rv_done = true
	_rv_skip.visible = false
	_rv_ok.visible = true
	_rv_ok.grab_focus.call_deferred()


func _rv_close() -> void:
	_rv.visible = false
	render()
	for c in _body.get_children():
		for b in c.get_children():
			if b is Button and b.get_meta("draw", 0) != 0 and not b.disabled:
				b.grab_focus.call_deferred()
				return
	_focus_tab.call_deferred()


# ---------- layout (PC, phone, folded/unfolded) ----------

func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = s
	var pw := minf(980.0, s.x - 16.0)
	var ph := s.y - 16.0
	_panel.position = Vector2((s.x - pw) / 2.0, 8)
	_panel.size = Vector2(pw, ph)
	_em.position = Vector2(18, 10)
	_em.size = Vector2(pw - 90, 18)
	_title.position = Vector2(18, 26)
	_title.size = Vector2(pw - 90, 32)
	_close.position = Vector2(pw - 56, 12)
	_close.size = Vector2(42, 42)
	_tabs.position = Vector2(16, 64)
	# the tabs wrap onto a second row on a narrow screen
	var tw := 0.0
	for b in _tabs.get_children():
		tw += (b as Control).get_combined_minimum_size().x + 6.0
	var trows := maxi(1, ceili(tw / maxf(1.0, pw - 32.0)))
	var th := 42.0 * trows + 6.0 * (trows - 1)
	_tabs.size = Vector2(pw - 32, th)
	_scroll.position = Vector2(16, 72 + th)
	_scroll.size = Vector2(pw - 26, ph - 82 - th)
	_body.custom_minimum_size = Vector2(pw - 44, 0)
	_fit_grids()
	# reveal: 5 columns for ten cards (3 on a narrow phone), one large card for a single draw
	var n := maxi(1, _rv_cards.size())
	var cols := 1 if n == 1 else (5 if s.x >= 520 else 3)
	var rows := ceili(float(n) / cols)
	var gap := 10.0
	var cw := 150.0 if n == 1 else clampf((minf(s.x - 24.0, 700.0) - gap * (cols - 1)) / cols, 70.0, 130.0)
	var avail_h := s.y - 90.0
	var ch := 200.0 if n == 1 else clampf((avail_h - gap * (rows - 1)) / rows, 86.0, 168.0)
	_rv_grid.columns = cols
	for c in _rv_cards:
		c.custom_minimum_size = Vector2(cw, ch)
	var gw := cols * cw + gap * (cols - 1)
	var gh := rows * ch + gap * (rows - 1)
	_rv_grid.position = Vector2((s.x - gw) / 2.0, maxf(10.0, (s.y - gh - 60.0) / 2.0))
	_rv_grid.size = Vector2(gw, gh)
	var by := minf(s.y - 52.0, _rv_grid.position.y + gh + 12.0)
	for b in [_rv_skip, _rv_ok]:
		b.size = Vector2(160, 44)
		b.position = Vector2((s.x - 160.0) / 2.0, by)


func _fit_grids() -> void:
	var w := _scroll.size.x - 14.0
	for g in _body.get_children():
		if g is GridContainer and g.has_meta("grid"):
			g.columns = maxi(1, int((w + 8.0) / 178.0))
			for c in g.get_children():
				c.custom_minimum_size.x = (w - 8.0 * (g.columns - 1)) / g.columns
