## TitleScreen — the first screen (web #ovStart with the Defense text from classes.js and gacha.js):
## "Camp Defense", the four feature lines, then New game · Continue (only with a saved run) · Play with friends ·
## Ember Altar · Augment Codex · Settings (· Quit on PC) and the language button. The legal links (privacy, terms,
## refunds, cookies, business info) are inside Settings (hud.gd _legal).
## Mouse, touch, Tab/arrows + Enter and a pad; New game takes the focus.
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
var _panel: Panel
var _h1: Label
var _pg: Label
var _p: Label
var _hooks: Label
var _col: VBoxContainer
var _legal: HFlowContainer
var _ver: Label
var _btn := {}
var _first_open := true


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = Color(0.03, 0.05, 0.04, 0.86)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	_panel = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.08, 0.11, 0.09, 0.97)
	sb.border_color = Color(GOLD, 0.35)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(16)
	_panel.add_theme_stylebox_override("panel", sb)
	add_child(_panel)
	_h1 = _lbl(38, GOLD)
	_panel.add_child(_h1)
	_pg = _lbl(12, Color("#ff9a4a"))
	_panel.add_child(_pg)
	_p = _lbl(14, INK)
	_panel.add_child(_p)
	_hooks = _lbl(13, DIM)
	_panel.add_child(_hooks)
	_col = VBoxContainer.new()
	_col.add_theme_constant_override("separation", 8)
	_panel.add_child(_col)
	for k in ["new", "cont", "daily", "net", "altar", "codex", "set", "lang", "quit"]:
		var b := _big(k == "new")
		_col.add_child(b)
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
	_legal = HFlowContainer.new()
	_legal.alignment = FlowContainer.ALIGNMENT_CENTER
	_legal.add_theme_constant_override("h_separation", 12)
	_legal.add_theme_constant_override("v_separation", 2)
	_panel.add_child(_legal)
	_ver = _lbl(11, Color(DIM, 0.7))
	_panel.add_child(_ver)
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
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(w)
	s.set_corner_radius_all(10)
	s.content_margin_left = 12
	s.content_margin_right = 12
	return s


func _big(pri: bool) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 17)
	b.custom_minimum_size = Vector2(0, 44)
	var base := Color("#d98a3a") if pri else Color(0.16, 0.22, 0.17)
	b.add_theme_stylebox_override("normal", _sb(base, Color(GOLD, 0.4), 1))
	for k in ["hover", "pressed", "focus"]:
		b.add_theme_stylebox_override(k, _sb(base.lightened(0.12), GOLD, 2))
	for k in ["font_color", "font_hover_color", "font_focus_color", "font_pressed_color"]:
		b.add_theme_color_override(k, Color("#24160a") if pri else INK)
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
		(_btn["new"] as Button).grab_focus.call_deferred()


## "v0.8.0 · build 12 · abc1234": the build number goes up with every web export (tools/export_web.py writes
## data/build.json), so a player can tell at a glance whether the page is the newest one.
static func version_text() -> String:
	var t := "v" + str(ProjectSettings.get_setting("application/config/version", ""))
	var b = Data.get_table("build") if Data.has_table("build") else null
	if b is Dictionary and int(b.get("build", 0)) > 0:
		t += " · build %d" % int(b["build"])
		if str(b.get("commit", "")) != "":
			t += " · " + str(b["commit"])
	return t


func _focused() -> bool:
	var f := get_viewport().gui_get_focus_owner()
	return f != null and is_ancestor_of(f)


func refresh() -> void:
	_h1.text = Data.L3("캠프 디펜스", "Camp Defense", "营地防御")
	_pg.text = "CAMP SURVIVOR: DEFENSE"
	_p.text = Data.L3("직업을 골라 100라운드 동안 화톳불을 지키세요. 직접 싸우며 장비를 사 모으고, 레벨을 올려 전직하고, 숨겨진 히든 직업을 찾아보세요.",
		"Pick a class and defend the campfire for 100 rounds. Fight yourself, gear up, level up, promote, and hunt for hidden classes.",
		"选择职业，守护篝火100回合。亲自战斗、购买装备、升级转职，寻找隐藏职业。")
	_hooks.text = " · ".join([Data.L3("직업 13종 + 히든 4종", "13 classes + 4 hidden", "13种职业+4种隐藏"), Data.L3("100라운드 디펜스", "100-round defense", "100回合防御"),
		Data.L3("3차 전직 · 궁극기", "3 tiers · ultimates", "三转·终极技"), Data.L3("무기 강화 · 합성", "Weapon upgrade · fuse", "武器强化·合成")])
	# the best round held on this device; past 100 it is an endless-mode record
	if Meta.best > Rules.DWIN:
		_hooks.text += "
" + Data.L3("최고 기록 · 무한 모드 %d라운드", "Best · Endless round %d", "最高纪录 · 无尽第%d回合") % Meta.best
	elif Meta.best > 0:
		_hooks.text += "
" + Data.L3("최고 기록 · %d라운드", "Best · round %d", "最高纪录 · 第%d回合") % Meta.best
	var rs := RunSave.info()
	(_btn["new"] as Button).text = Data.L3("새로 시작", "New game", "新游戏")
	(_btn["cont"] as Button).visible = not rs.is_empty()
	if not rs.is_empty():
		(_btn["cont"] as Button).text = Data.L3("이어하기 · 라운드 %d", "Continue · Round %d", "继续 · 第%d回合") % int(rs["day"])
	(_btn["daily"] as Button).text = Data.L3("오늘의 도전", "Today's Challenge", "今日挑战") + (Data.L3(" ✓", " ✓", " ✓") if Daily.tried_today() else "")
	(_btn["net"] as Button).text = Data.L3("친구와 함께하기", "Play with friends", "和朋友一起玩")
	(_btn["net"] as Button).visible = not Controls.is_mobile()
	_legal.visible = false
	(_btn["altar"] as Button).text = Data.L3("불씨 제단 · %d", "Ember Altar · %d", "余烬祭坛 · %d") % Meta.em
	var n := Meta.draws_left()
	(_btn["codex"] as Button).text = Data.L3("증강 도감", "Augment Codex", "增强图鉴") + (Data.L3(" · 뽑기 %d", " · draws %d", " · 可抽%d") % n if n > 0 else "")
	(_btn["set"] as Button).text = Data.L3("설정", "Settings", "设置")
	(_btn["lang"] as Button).text = Data.L3("언어: 한국어 → English", "Language: English → 中文", "语言：中文 → 한국어")
	(_btn["quit"] as Button).text = Data.L3("게임 종료", "Quit game", "退出游戏")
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
	if _dp != null and _dp.visible:
		var w := minf(520.0, s.x - 16.0)
		_dp.custom_minimum_size = Vector2(w, 0)
		_dp.size = Vector2(w, _dp.get_combined_minimum_size().y)
		_dp.position = Vector2((s.x - w) / 2.0, maxf(8.0, (s.y - _dp.size.y) / 2.0))
	var pw := minf(460.0, s.x - 16.0)
	var wide := s.x >= 900.0 and s.y < 640.0
	if wide:
		pw = minf(860.0, s.x - 16.0)
	_panel.size.x = pw
	var y := 14.0
	var tw := pw - 32.0
	if wide:
		tw = pw * 0.5 - 24.0
	for l in [_h1, _pg, _p, _hooks]:
		l.position = Vector2(16, y)
		l.size = Vector2(tw, 0)
		l.reset_size()
		l.size.x = tw
		y += l.get_combined_minimum_size().y + (2.0 if l == _h1 else 8.0)
	var bh := 40.0 if s.y < 700.0 else 44.0
	var shown := 0
	for b in _col.get_children():
		(b as Button).custom_minimum_size.y = bh
		if (b as Button).visible:
			shown += 1
	var colh := shown * bh + (shown - 1) * 8.0
	if wide:
		_col.position = Vector2(pw * 0.5 + 8.0, 16)
		_col.size = Vector2(pw * 0.5 - 24.0, colh)
		y = maxf(y, 0.0)
	else:
		_col.position = Vector2(16 + tw * 0.1, y + 4.0)
		_col.size = Vector2(tw * 0.8, colh)
		y += colh + 16.0
	_legal.position = Vector2(16, y)
	_legal.size = Vector2(tw, 0)
	var lh := _legal.get_combined_minimum_size().y if _legal.visible else 0.0
	y += lh + 4.0
	_ver.position = Vector2(16, y)
	_ver.size = Vector2(tw, 16)
	y += 20.0
	var ph := maxf(y, (_col.position.y + colh + 16.0) if wide else 0.0)
	_panel.size = Vector2(pw, ph)
	_panel.position = Vector2((s.x - pw) / 2.0, maxf(8.0, (s.y - ph) / 2.0))
	# too tall for a short landscape phone: shrink to fit
	var k := minf(1.0, (s.y - 16.0) / ph)
	_panel.scale = Vector2(k, k)
	_panel.position = Vector2((s.x - pw * k) / 2.0, maxf(8.0, (s.y - ph * k) / 2.0))
