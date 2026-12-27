## TitleScreen — the first screen: a moving campfire scene (TitleBackdrop) with the big game logo, then
## Continue (only with a saved run) · New game · Today's Challenge · Ember Altar · Codex · Settings, and a small
## row for Play with friends (PC) · Language · Quit (PC). The legal links are inside Settings (hud.gd _legal).
## Mouse, touch, Tab/arrows + Enter and a pad; Continue (or New game) takes the focus.
class_name TitleScreen
extends Control

signal new_game
signal cont
signal together
signal altar
signal codex
signal settings
signal daily

const INK := Color("#f0eedf")
const DIM := Color("#aab59d")
const GOLD := Color("#ffd27a")
const SITE := "https://tanggulstudio.github.io/Camp-Survivor/"

var game: Node
var backdrop: TitleBackdrop
var _panel: Control              # the logo, the buttons and the small lines (scaled down together on small screens)
var _logo: TextureRect           # the painted logo (assets/ui/logo_<lang>.png)
var _h1: Label                   # logo words, when the picture is missing
var _pg: Label                   # logo: DEFENSE / 디펜스
var _p: Label                    # one line under the logo
var _hooks: Label                # best record
var _col: VBoxContainer
var _row: HBoxContainer          # small buttons
var _legal: HFlowContainer
var _ver: Label
var _btn := {}
var _first_open := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop = TitleBackdrop.new()
	add_child(backdrop)
	_panel = Control.new()
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_panel)
	_logo = TextureRect.new()
	_logo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_logo.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_logo.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	_logo.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.add_child(_logo)
	_h1 = _lbl(72, GOLD)
	_h1.add_theme_constant_override("outline_size", 14)
	_h1.add_theme_color_override("font_outline_color", Color(0.18, 0.06, 0.02, 0.9))
	_h1.add_theme_color_override("font_shadow_color", Color(1.0, 0.45, 0.1, 0.45))
	_h1.add_theme_constant_override("shadow_offset_x", 0)
	_h1.add_theme_constant_override("shadow_offset_y", 4)
	_h1.add_theme_constant_override("shadow_outline_size", 22)
	_panel.add_child(_h1)
	_pg = _lbl(30, Color("#ff9a4a"))
	_pg.add_theme_constant_override("outline_size", 8)
	_pg.add_theme_color_override("font_outline_color", Color(0.12, 0.04, 0.01, 0.9))
	_panel.add_child(_pg)
	_p = _lbl(15, INK)
	_p.add_theme_constant_override("outline_size", 5)
	_p.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_panel.add_child(_p)
	_hooks = _lbl(14, GOLD)
	_hooks.add_theme_constant_override("outline_size", 5)
	_hooks.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_panel.add_child(_hooks)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 8)
	_panel.add_child(_col)
	for k in ["cont", "new", "daily", "altar", "codex", "set"]:
		var b := _big(k == "new" or k == "cont")
		_col.add_child(b)
		_btn[k] = b
	_row = HBoxContainer.new()
	_row.add_theme_constant_override("separation", 8)
	_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_panel.add_child(_row)
	for k in ["slot", "net", "lang", "quit"]:
		var b := _small()
		_row.add_child(b)
		_btn[k] = b
	(_btn["new"] as Button).pressed.connect(func(): new_game.emit())
	(_btn["cont"] as Button).pressed.connect(func(): cont.emit())
	(_btn["daily"] as Button).pressed.connect(_open_daily)
	(_btn["net"] as Button).pressed.connect(func(): together.emit())
	(_btn["altar"] as Button).pressed.connect(func(): altar.emit())
	(_btn["codex"] as Button).pressed.connect(func(): codex.emit())
	(_btn["set"] as Button).pressed.connect(func(): settings.emit())
	(_btn["lang"] as Button).pressed.connect(func():
		if game:
			game.next_lang())
	(_btn["quit"] as Button).pressed.connect(func(): get_tree().quit())
	(_btn["slot"] as Button).pressed.connect(func():
		if game:
			game.next_slot()
		refresh()
		(_btn["slot"] as Button).grab_focus.call_deferred())
	_legal = HFlowContainer.new()
	_legal.alignment = FlowContainer.ALIGNMENT_CENTER
	_legal.add_theme_constant_override("h_separation", 12)
	_legal.add_theme_constant_override("v_separation", 2)
	_panel.add_child(_legal)
	_ver = _lbl(12, Color(DIM, 0.8))
	_ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_ver)
	_build_daily()
	get_viewport().size_changed.connect(_fit)
	Data.lang_changed.connect(func(_l): if visible: refresh())
	visible = false


func _lbl(px: int, c: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", c)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _sb(bg: Color, border: Color, w: int) -> StyleBoxFlat:
	return UiKit.box(bg, border, 14, 14.0, w)


func _big(pri: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", UiKit.head())
	b.add_theme_font_size_override("font_size", 21 if pri else 17)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	b.add_theme_constant_override("icon_max_width", 34)
	b.add_theme_constant_override("h_separation", 10)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(0, 46)
	UiKit.style_button(b, pri, 12, 14.0, 5.0)
	return b


func _small() -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 13)
	b.custom_minimum_size = Vector2(0, 34)
	UiKit.style_button(b, false, 9, 12.0, 4.0)
	b.add_theme_color_override("font_color", UiKit.DIM)
	return b


func _link(t: String, url: String) -> LinkButton:
	var l := LinkButton.new()
	l.text = t
	l.focus_mode = Control.FOCUS_ALL
	l.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", DIM)
	l.add_theme_color_override("font_hover_color", GOLD)
	l.add_theme_color_override("font_focus_color", GOLD)
	l.pressed.connect(func(): OS.shell_open(url))
	return l


func open() -> void:
	visible = true
	refresh()
	_fit.call_deferred()
	if _first_open or not _focused():
		_first_open = false
		(_btn["cont"] if (_btn["cont"] as Button).visible else _btn["new"]).grab_focus.call_deferred()


## "v0.9.0 · build 12 · abc1234": the build number goes up with every web export (tools/export_web.py writes
## data/build.json), so a player can tell at a glance whether the page is the newest one.
static func version_text() -> String:
	var t := "v" + str(ProjectSettings.get_setting("application/config/version", ""))
	var b = Data.get_table("build") if Data.has_table("build") else null
	if b is Dictionary and int(b.get("build", 0)) > 0:
		t += " · build %d" % int(b["build"])
		if str(b.get("commit", "")) != "":
			t += " · " + str(b["commit"])
	return t


## All three slots in one line: "1: Round 12 · 40 embers | 2: empty | 3: …".
static func slot_line() -> String:
	var parts := []
	for n in range(1, Store.SLOTS + 1):
		var i := Store.slot_info(n)
		var t := Data.L3("비어 있음", "empty", "空")
		if i["used"]:
			t = Data.L3("불씨 %d", "%d embers", "余烬 %d") % i["em"]
			if i["day"] > 0:
				t = Data.L3("라운드 %d · ", "Round %d · ", "第%d回合 · ") % i["day"] + t
		parts.append("%d: %s" % [n, t])
	return " | ".join(parts)


func _focused() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f != null and is_ancestor_of(f)


func refresh() -> void:
	_logo.texture = UiKit.tex("logo_" + Data.lang)
	_h1.visible = _logo.texture == null
	_pg.visible = _h1.visible
	for it in [["new", "night"], ["cont", "sun"], ["daily", "star"], ["altar", "altar"], ["codex", "book"], ["set", "gear"]]:
		(_btn[it[0]] as Button).icon = UiKit.tex("ic/" + it[1])
	_h1.text = Data.L3("캠프 서바이버", "CAMP SURVIVOR", "营地幸存者")
	_pg.text = Data.L3("디 펜 스", "D E F E N S E", "防 御")
	_p.text = Data.L3("화톳불을 지키며 100라운드를 버티세요", "Guard the campfire through 100 rounds", "守护篝火，坚持100回合")
	_hooks.text = ""
	# the best round held on this device; past 100 it is an endless-mode record
	if Meta.best > Rules.DWIN:
		_hooks.text = Data.L3("최고 기록 · 무한 모드 %d라운드", "Best · Endless round %d", "最高纪录 · 无尽第%d回合") % Meta.best
	elif Meta.best > 0:
		_hooks.text = Data.L3("최고 기록 · %d라운드", "Best · round %d", "最高纪录 · 第%d回合") % Meta.best
	_hooks.visible = _hooks.text != ""
	var rs := RunSave.info()
	(_btn["new"] as Button).text = Data.L3("새로 시작", "New game", "新游戏")
	(_btn["cont"] as Button).visible = not rs.is_empty()
	if not rs.is_empty():
		(_btn["cont"] as Button).text = Data.L3("이어하기 · 라운드 %d", "Continue · Round %d", "继续 · 第%d回合") % int(rs["day"])
	(_btn["daily"] as Button).text = Data.L3("오늘의 도전", "Today's Challenge", "今日挑战") + (Data.L3(" ✓", " ✓", " ✓") if Daily.tried_today() else "")
	(_btn["net"] as Button).text = Data.L3("함께하기", "Co-op", "联机")
	(_btn["net"] as Button).visible = not Controls.is_mobile()
	_legal.visible = false
	(_btn["altar"] as Button).text = Data.L3("불씨 제단 · %d", "Ember Altar · %d", "余烬祭坛 · %d") % Meta.em
	var n := Meta.draws_left()
	(_btn["codex"] as Button).text = Data.L3("도감", "Codex", "图鉴") + (Data.L3(" · 뽑기 %d", " · draws %d", " · 可抽%d") % n if n > 0 else "")
	(_btn["set"] as Button).text = Data.L3("설정", "Settings", "设置")
	(_btn["lang"] as Button).text = Data.L3("한국어 → EN", "English → 中文", "中文 → 한국어")
	(_btn["quit"] as Button).text = Data.L3("종료", "Quit", "退出")
	(_btn["slot"] as Button).text = Data.L3("저장 칸 %d/%d", "Save slot %d/%d", "存档 %d/%d") % [Store.slot, Store.SLOTS]
	(_btn["slot"] as Button).tooltip_text = slot_line()
	(_btn["quit"] as Button).visible = OS.get_name() != "Web" and OS.get_name() != "Android" and OS.get_name() != "iOS"
	for c in _legal.get_children():
		_legal.remove_child(c)
		c.queue_free()
	for l in [["privacy", Data.L3("개인정보처리방침", "Privacy Policy", "隐私政策")], ["terms", Data.L3("이용약관", "Terms of Service", "服务条款")],
			["refund", Data.L3("환불정책", "Refund Policy", "退款政策")], ["cookies", Data.L3("쿠키정책", "Cookie Policy", "Cookie政策")],
			["business", Data.L3("사업자 정보", "Business Info", "经营者信息")]]:
		_legal.add_child(_link(l[1], SITE + l[0] + ".html"))
	_ver.text = version_text()
	_fit()


# ---------- Today's Challenge panel ----------

var _dp: PanelContainer
var _dv: VBoxContainer


func _build_daily() -> void:
	_dp = PanelContainer.new()
	var sb := _sb(Color(0.08, 0.11, 0.09, 0.98), Color(GOLD, 0.5), 1)
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	sb.set_corner_radius_all(16)
	_dp.add_theme_stylebox_override("panel", sb)
	_dv = VBoxContainer.new()
	_dv.add_theme_constant_override("separation", 8)
	_dp.add_child(_dv)
	_dp.visible = false
	add_child(_dp)


func _open_daily() -> void:
	for c in _dv.get_children():
		_dv.remove_child(c)
		c.queue_free()
	var day := Daily.today()
	var cid := Daily.cls_for(day)
	var cn: String = Data.get_table("classes").get(cid, {}).get("n", ["?"])[0]
	var h := _lbl(22, GOLD)
	h.text = Data.L3("오늘의 도전", "Today's Challenge", "今日挑战") + " · " + day
	_dv.add_child(h)
	var d := _lbl(14, INK)
	d.text = Data.L3("오늘은 모두 같은 지도·직업(%s)·밤 규칙·강화 카드로 싸워요. 하루 한 번만 기록돼요. 목숨 1개, 보통 난이도, 불씨 제단·시작 증강 효과 없음.",
		"Everyone gets the same map, class (%s), night rules and upgrade cards today. One recorded try a day. One life, Normal, no Ember Altar or starting augments.",
		"今天大家使用相同的地图、职业（%s）、夜晚规则和强化卡。每天只记录一次。一条命、普通难度、无余烬祭坛与初始增强效果。") % cn
	_dv.add_child(d)
	var tried := Daily.tried_today()
	var go := _big(true)
	go.text = Data.L3("오늘은 이미 도전했어요", "Already tried today", "今天已挑战") if tried else Data.L3("도전 시작", "Start", "开始挑战")
	go.disabled = tried
	go.pressed.connect(func(): daily.emit())
	_dv.add_child(go)
	var rh := _lbl(15, GOLD)
	rh.text = Data.L3("내 기록", "My records", "我的记录")
	_dv.add_child(rh)
	var ls := Daily.lines()
	var rl := _lbl(13, INK)
	rl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	rl.text = "
".join(ls) if not ls.is_empty() else Data.L3("아직 기록이 없어요", "No records yet", "还没有记录")
	_dv.add_child(rl)
	var nb := _lbl(11, DIM)
	nb.text = Data.L3("온라인 순위(Steam·Google Play)는 준비 중이에요. 지금은 내 기록만 보여요.", "Online boards (Steam, Google Play) are coming. For now only your own records show.", "在线排行（Steam·Google Play）准备中。目前只显示自己的记录。")
	_dv.add_child(nb)
	var back := _big(false)
	back.text = Data.L3("뒤로", "Back", "返回")
	back.pressed.connect(_close_daily)
	_dv.add_child(back)
	_panel.visible = false
	_dp.visible = true
	_fit()
	# autowrapped labels know their height only after a layout pass
	await get_tree().process_frame
	_fit()
	(back if tried else go).grab_focus.call_deferred()


func _close_daily() -> void:
	_dp.visible = false
	_panel.visible = true
	(_btn["daily"] as Button).grab_focus.call_deferred()


func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = s
	backdrop.size = s
	_ver.size = Vector2(minf(420.0, s.x - 16.0), 18)
	_ver.position = Vector2(s.x - _ver.size.x - 10.0, s.y - 24.0)
	if _dp != null and _dp.visible:
		var w := minf(520.0, s.x - 16.0)
		_dp.custom_minimum_size = Vector2(w, 0)
		_dp.size = Vector2(w, _dp.get_combined_minimum_size().y)
		_dp.position = Vector2((s.x - w) / 2.0, maxf(8.0, (s.y - _dp.size.y) / 2.0))
	# wide screens: logo across the top, the fire in the middle, the buttons in a column on the left;
	# tall screens: logo at the top, the fire under it, the buttons under the fire.
	# Everything in _panel is laid out at scale 1 in a W × H box, then _panel is scaled by k to the screen.
	var wide := s.x >= s.y * 1.15
	var bh := 46.0
	var shown := 0
	for b in _col.get_children():
		(b as Button).custom_minimum_size.y = bh
		if (b as Button).visible:
			shown += 1
	var colh := shown * bh + (shown - 1) * 8.0
	var roww := _row.get_combined_minimum_size().x
	var cw := maxf(300.0, roww)
	var k := clampf(minf(s.y / 720.0, s.x / 1100.0), 0.5, 1.6) if wide else clampf(minf(s.x / 440.0, s.y / 900.0), 0.5, 1.6)
	var W := s.x / k
	_h1.add_theme_font_size_override("font_size", 72 if W >= 640.0 else 50)
	_pg.add_theme_font_size_override("font_size", 30 if W >= 640.0 else 22)
	var logo_h := _lay_logo(W)
	var fire_h := 0.0 if wide else 170.0
	var need := logo_h + fire_h + colh + 10.0 + 34.0 + 36.0
	if need * k > s.y:
		k = maxf(0.4, s.y / need)
		W = s.x / k
		logo_h = _lay_logo(W)
	var H := s.y / k
	_panel.scale = Vector2(k, k)
	_panel.position = Vector2.ZERO
	_panel.size = Vector2(W, H)
	_col.size = Vector2(cw, colh)
	_row.size = Vector2(cw, 34)
	if wide:
		var top := logo_h + 8.0
		var cy := top + maxf(0.0, (H - top - colh - 44.0 - 30.0) / 2.0)
		var cx := maxf(16.0, W * 0.06)
		_col.position = Vector2(cx, cy)
		_row.position = Vector2(cx, cy + colh + 10.0)
		backdrop.fire_at = Vector2(0.60, 0.72)
	else:
		var bw := minf(cw + 40.0, W - 24.0)
		_col.size.x = bw
		_row.size.x = bw
		var y0 := maxf(0.0, (H - need) / 2.0)
		for l in [_logo, _h1, _pg, _p, _hooks]:
			l.position.y += y0
		_col.position = Vector2((W - bw) / 2.0, y0 + logo_h + fire_h)
		_row.position = Vector2((W - bw) / 2.0, y0 + logo_h + fire_h + colh + 10.0)
		backdrop.fire_at = Vector2(0.5, (y0 + logo_h + fire_h - 24.0) * k / s.y)


## The logo lines across the width W; returns their height.
func _lay_logo(W: float) -> float:
	var y := 14.0
	if _logo.texture != null:
		var ls := _logo.texture.get_size()
		var w := minf(W * 0.94, 660.0 if W >= 640.0 else 470.0)
		_logo.size = Vector2(w, w * ls.y / ls.x)
		_logo.position = Vector2((W - w) / 2.0, 6.0)
		y = _logo.size.y - 4.0
	for l in [_h1, _pg, _p, _hooks]:
		if not l.visible:
			continue
		l.position = Vector2(0, y)
		l.size = Vector2(W, 0)
		l.reset_size()
		l.size.x = W
		y += l.get_combined_minimum_size().y + (-14.0 if l == _h1 else 2.0)
	return y
