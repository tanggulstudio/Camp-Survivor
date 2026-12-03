## TitleScreen — the first screen (web #ovStart with the Defense text from classes.js and gacha.js):
## "Camp Defense", the four feature lines, then New game · Continue (only with a saved run) · Play with friends ·
## Ember Altar · Augment Codex · Settings (· Quit on PC), the language button, and the legal links
## (privacy, terms, refunds, cookies, business info: they open in the browser).
## Mouse, touch, Tab/arrows + Enter and a pad; New game takes the focus.
class_name TitleScreen
extends Control

signal new_game
signal cont
signal together
signal altar
signal codex
signal settings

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
	for k in ["new", "cont", "net", "altar", "codex", "set", "lang", "quit"]:
		var b := _big(k == "new")
		_col.add_child(b)
		_btn[k] = b
	(_btn["new"] as Button).pressed.connect(func(): new_game.emit())
	(_btn["cont"] as Button).pressed.connect(func(): cont.emit())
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
	var rs := RunSave.info()
	(_btn["new"] as Button).text = Data.L3("새로 시작", "New game", "新游戏")
	(_btn["cont"] as Button).visible = not rs.is_empty()
	if not rs.is_empty():
		(_btn["cont"] as Button).text = Data.L3("이어하기 · 라운드 %d", "Continue · Round %d", "继续 · 第%d回合") % int(rs["day"])
	(_btn["net"] as Button).text = Data.L3("친구와 함께하기", "Play with friends", "和朋友一起玩")
	(_btn["net"] as Button).visible = not Controls.is_mobile()
	_legal.visible = not Controls.is_mobile()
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
	_ver.text = "v" + str(ProjectSettings.get_setting("application/config/version", ""))
	_fit()


func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	position = Vector2.ZERO
	size = s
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
	var lh := _legal.get_combined_minimum_size().y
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
