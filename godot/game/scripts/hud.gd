## Hud — the on-screen card, toasts, round banner, buttons and the game-over screen.
## Web: index.html .hud cards, #toast (one message at a time, queued), phaseTitle banner, btnNight / btnFast,
## the "bonfire went out" screen. Everything is laid out from the current screen size, so folding a phone re-fits it.
## Stage 3 adds the class pick screen, the class panel (K / Class button) and, on PC, a skill bar (R T C V)
## with cooldowns; on phones the round touch buttons show the same.
## Stage 4 adds the morning upgrade pick, tonight's rule next to the phase line and the minimap (top right).
class_name Hud
extends CanvasLayer

const INK := Color("#f0eedf")
const DIM := Color("#aab59d")
const PANEL := UiKit.LEATHER
const LINE := Color(240 / 255.0, 238 / 255.0, 223 / 255.0, 0.14)
const GOLD := Color("#ffd23a")
const CARD_W := 264.0           # the hero plate, closed
const MED := 44.0               # a side medallion on PC
const SK := 31.0                # radius of a skill medallion on PC

var game: Node
var card: Control
var card_hit: Control
var dial: Control                # top middle: the round, day or night, and what is left of it
var _tips: Array[Control] = []   # invisible fields over the skill medallions that carry their tooltips
var _ghost := 1.0               # HP a moment ago: the pale end of the bar runs after the real one
var _ready_t := [9.0, 9.0, 9.0, 9.0]   # seconds since each skill came off its cooldown (a flash)
var _was_cd := [false, false, false, false]
var hint: Label
var pad_hint: RichTextLabel     # the controls line with pad pictures (while the pad is in use)
var night_btn: Button
var risk_btn: Button          # risky night on / off (by day)
var fast_btn: Button
var toast_lbl: Label
var banner_title: Label
var banner_sub: Label
var over: Control
var over_text: Label
var restart_btn: Button
var endless_btn: Button          # after round 100: "Keep going" (endless), restart_btn then ends the run
var relic_pick: Control           # endless mode: pick 1 of 2 relics (main.gd adds it)
var asking := false               # the victory screen is asking: keep going or end here
var cls_btn: Button
var bag_btn: Button
var mate_btn: Button
var keys_panel: KeysPanel
var _opt_grid: GridContainer
var _opt_scroll: ScrollContainer
var _opt_v: VBoxContainer            # companion orders: follow · hold · guard the fire (G, pad RB)
var bomb_btn: Button
var talk_btn: Button
var build_btn: Button
var opt_btn: Button
var net_btn: Button
var more_btn: Button          # short phone screens: class, bag, settings and speed fold into one Menu button
var more_open := false
var net_panel: NetPanel
var _rcol := Rect2()             # the right-hand button column (and minimap), screen space
var _legal: HFlowContainer      # privacy · terms · refunds · cookies · business info links inside Settings
var opt_box: PanelContainer      # settings: sound, graphics, shake (M · O · U), language (F2), full screen (F11), delete my data
var _opt := {}
var _clear_ask := false          # the Clear settings button asks once before deleting
var tray: BuildTray
var _tray_sig := []
var skillbar: Control
var pick: PickScreen
var codex: CodexScreen
var story: Story               # story scenes by the fire (one every 10 rounds)
var title: TitleScreen
var result: ResultScreen
var altar: AltarScreen
var diff: DiffScreen
var panel: ClassPanel
var shop: ShopPanel
var aug: AugScreen
var minimap: Minimap

var _toasts: Array = []        # [text, seconds]
var card_open := false          # the round card shows its details (tap it, or hover it with the mouse)
var _card_hover := false
var log_lines: Array = []       # every message in full, newest last (the open card shows the last few)
var _log_new := false
var _toast_t := 0.0
var _banner_t := 0.0


func _ready() -> void:
	card = Control.new()
	card.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	card.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.draw.connect(_draw_card)
	add_child(card)
	# the round card is small by default: a tap (or the mouse over it) opens the details
	dial = Control.new()
	dial.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	dial.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dial.draw.connect(_draw_dial)
	add_child(dial)
	card_hit = Control.new()
	card_hit.mouse_filter = Control.MOUSE_FILTER_STOP
	card_hit.gui_input.connect(func(ev: InputEvent):
		if (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT) or (ev is InputEventScreenTouch and ev.pressed):
			card_open = not card_open
			_log_new = false
			card_hit.accept_event()
			_fit())
	card_hit.mouse_entered.connect(func():
		if not Controls.touch_mode:
			_card_hover = true
			_log_new = false
			_fit())
	card_hit.mouse_exited.connect(func():
		_card_hover = false
		_fit())
	add_child(card_hit)
	hint = _label(14, DIM)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pad_hint = RichTextLabel.new()
	pad_hint.bbcode_enabled = true
	pad_hint.fit_content = true
	pad_hint.scroll_active = false
	pad_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pad_hint.add_theme_font_size_override("normal_font_size", 14)
	pad_hint.add_theme_color_override("default_color", DIM)
	pad_hint.add_theme_constant_override("outline_size", 4)
	pad_hint.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	pad_hint.visible = false
	add_child(pad_hint)
	Controls.pad_mode_changed.connect(func(_on): refresh())
	toast_lbl = _label(14, INK)
	toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var tsb := UiKit.box(Color(0.06, 0.045, 0.035, 0.80), UiKit.BRASS, 15, 16.0, 1.0, 4)
	tsb.content_margin_top = 2
	tsb.content_margin_bottom = 2
	toast_lbl.add_theme_stylebox_override("normal", tsb)
	banner_title = _label(30, Color("#ffd27a"))
	banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_title.add_theme_font_override("font", UiKit.head())
	banner_title.add_theme_constant_override("outline_size", 9)
	banner_sub = _label(13, INK)
	banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	night_btn = _button()
	night_btn.pressed.connect(func(): game.director.start_night())
	risk_btn = _button()
	risk_btn.pressed.connect(func():
		var dr: RoundDirector = game.director
		dr.risky = not dr.risky
		game.sfx.play("ui")
		note(Data.L3("오늘 밤: 적 체력·수 +40%%, 보상 ×%d", "Tonight: foes +40%% HP and count, rewards ×%d", "今晚：敌人生命与数量+40%%，奖励×%d") % dr.risk_mul() if dr.risky
			else Data.L3("평소 밤으로 돌아갔어요", "Back to a normal night", "恢复普通夜晚"))
		refresh())
	fast_btn = _button()
	fast_btn.pressed.connect(func(): game.toggle_fast())
	cls_btn = _button()
	cls_btn.pressed.connect(toggle_panel)
	bag_btn = _button()
	bag_btn.pressed.connect(func(): open_shop("bag"))
	mate_btn = _button()
	mate_btn.pressed.connect(func(): game.days.next_order())
	bomb_btn = _button()
	bomb_btn.pressed.connect(func(): game.shops.throw_bomb())
	talk_btn = _button()
	talk_btn.pressed.connect(func(): game.shops.open_talk())
	build_btn = _button()
	build_btn.pressed.connect(func(): game.build.set_open(not game.build.open))
	opt_btn = _button()
	opt_btn.pressed.connect(toggle_opts)
	net_btn = _button()
	net_btn.pressed.connect(toggle_net)
	more_btn = _button()
	more_btn.pressed.connect(func(): more_open = not more_open)
	_build_opts()
	tray = BuildTray.new()
	add_child(tray)
	skillbar = Control.new()
	skillbar.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	skillbar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	skillbar.draw.connect(_draw_skills)
	add_child(skillbar)
	for i in 4:
		var tp := Control.new()
		tp.mouse_filter = Control.MOUSE_FILTER_PASS
		skillbar.add_child(tp)
		_tips.append(tp)
	_build_over()
	panel = ClassPanel.new()
	add_child(panel)
	shop = ShopPanel.new()
	add_child(shop)
	minimap = Minimap.new()
	minimap.mouse_filter = Control.MOUSE_FILTER_STOP    # tap: open it big
	add_child(minimap)
	aug = AugScreen.new()
	aug.visible = false
	aug.picked.connect(func(id): game.nights.pick_aug(id))
	aug.rerolled.connect(func(): game.nights.reroll_aug())
	add_child(aug)
	pick = PickScreen.new()
	pick.visible = false
	pick.picked.connect(func(c): game.pick_class(c))
	add_child(pick)
	pick.back.connect(pick_back)
	codex = CodexScreen.new()
	codex.game = game
	codex.closed.connect(func(): _back_to_title("codex"))
	add_child(codex)
	story = Story.new()
	story.game = game
	add_child(story)
	# web #ovStart → #ovDiff → #ovPick, #ovMeta, #ovCodex
	result = ResultScreen.new()
	add_child(result)
	result.again.connect(func(): game.play_again())
	result.to_title.connect(func(): game.restart())
	title = TitleScreen.new()
	title.game = game
	add_child(title)
	altar = AltarScreen.new()
	altar.game = game
	altar.closed.connect(func(): _back_to_title("altar"))
	add_child(altar)
	diff = DiffScreen.new()
	diff.game = game
	diff.max_w = 820.0
	diff.closed.connect(func(): _back_to_title("new"))
	diff.chosen.connect(func(_d):
		pick.open())
	add_child(diff)
	title.new_game.connect(func():
		Meta.net_after_pick = false
		title.visible = false
		diff.open())
	title.cont.connect(func(): game.continue_run())
	title.daily.connect(func():
		Meta.pending = {"mode": "daily"}
		game.restart())
	title.together.connect(func():
		# straight to the class pick on Normal; the room window opens once the class is picked
		Meta.diff = "normal"
		Meta.mut = []
		Meta.net_after_pick = true
		title.visible = false
		pick.open())
	title.altar.connect(func():
		title.visible = false
		altar.open())
	title.codex.connect(func():
		title.visible = false
		codex.game = game
		codex.open())
	title.settings.connect(toggle_opts)
	net_panel = NetPanel.new()
	net_panel.game = game
	add_child(net_panel)
	get_viewport().size_changed.connect(_fit)
	Data.lang_changed.connect(func(_l): refresh())
	_fit()


func _label(px: int, col: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", col)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(l)
	return l


func _button() -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 13)
	b.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	UiKit.style_button(b, false, 10, 12.0, 6.0)
	add_child(b)
	return b


## Turns a button into a round picture with its key in a little cap; the words move to its tooltip.
func _medal(b: Button, ic: String, key: String, px: float) -> void:
	if b.text != "":
		b.tooltip_text = b.text
		b.text = ""
	if not b.has_meta("medal"):
		b.set_meta("medal", true)
		var e := StyleBoxEmpty.new()
		for k in ["normal", "hover", "pressed", "focus", "disabled"]:
			b.add_theme_stylebox_override(k, e)
		b.draw.connect(func():
			var c := b.size / 2.0
			var hot := b.is_hovered() or b.has_focus() and not Controls.touch_mode
			var r: float = b.size.x / 2.0 * (0.97 if b.is_pressed() else 1.05 if hot else 1.0)
			if hot:
				b.draw_circle(c, r + 2.5, Color(1.0, 0.82, 0.45, 0.35))
			UiKit.medal(b, c, r, UiKit.tex("ic/" + str(b.get_meta("ic"))))
			var kt: String = b.get_meta("key", "")
			if b.has_meta("pad"):
				var g: Texture2D = b.get_meta("pad")
				b.draw_texture_rect(g, Rect2(b.size - Vector2(18, 18), Vector2(20, 20 * g.get_height() / float(g.get_width()))), false)
			elif kt != "":
				UiKit.key(b, Vector2(b.size.x - 7.0, b.size.y - 6.0), kt, 10)
			var n: String = b.get_meta("n", "")
			if n != "":
				UiKit.text(b, Vector2(b.size.x - 3.0, 11.0), n, 12, UiKit.GOLD, 1.0, 4))
	b.icon = null
	b.set_meta("ic", ic)
	b.set_meta("key", key)
	b.custom_minimum_size = Vector2(px, px)
	b.size = Vector2(px, px)
	b.queue_redraw()


func _build_opts() -> void:
	opt_box = PanelContainer.new()
	opt_box.add_theme_stylebox_override("panel", UiKit.box(Color(0.07, 0.054, 0.042, 0.97), UiKit.BRASS, 14, 14.0))
	opt_box.visible = false
	add_child(opt_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	# scrolls when the screen is too short for every setting (a phone held upright)
	_opt_scroll = ScrollContainer.new()
	_opt_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	opt_box.add_child(_opt_scroll)
	_opt_scroll.add_child(v)
	_opt_v = v
	# two columns on a wide screen (hud _fit_opts)
	_opt_grid = GridContainer.new()
	_opt_grid.add_theme_constant_override("h_separation", 6)
	_opt_grid.add_theme_constant_override("v_separation", 6)
	v.add_child(_opt_grid)
	for k in ["sound", "music", "fxvol", "gfx", "shake", "dmgnum", "text", "cb", "rebind", "photo", "keys", "guide", "lang", "full"]:
		var b := _button()
		remove_child(b)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		_opt_grid.add_child(b)
		match k:
			"lang": b.pressed.connect(func(): game.next_lang())
			"full": b.pressed.connect(func(): game.set_full(not game.full))
			"rebind": b.pressed.connect(func(): keys_panel.open())
			"photo": b.pressed.connect(func(): game.set_photo(true))
			_: b.pressed.connect(func(): game.toggle_opt(k))
		_opt[k] = b
	keys_panel = KeysPanel.new()
	keys_panel.game = game
	add_child(keys_panel)
	keys_panel.closed.connect(func(): (_opt["rebind"] as Button).grab_focus.call_deferred())
	var cb := _button()
	remove_child(cb)
	v.add_child(cb)
	cb.pressed.connect(func():
		if _clear_ask:
			_clear_ask = false
			game.clear_data()
		else:
			_clear_ask = true
		refresh())
	_opt["clear"] = cb
	# the legal pages live here (not on the game or title screen); they open in the browser
	var lg := HFlowContainer.new()
	lg.add_theme_constant_override("h_separation", 12)
	lg.add_theme_constant_override("v_separation", 2)
	lg.custom_minimum_size.x = 260
	v.add_child(lg)
	_legal = lg


func toggle_opts() -> void:
	opt_box.visible = not opt_box.visible
	_clear_ask = false
	refresh()
	if opt_box.visible:
		(_opt["sound"] as Button).grab_focus.call_deferred()


func opts_open() -> bool:
	return opt_box.visible


func _build_over() -> void:
	over = ColorRect.new()
	(over as ColorRect).color = Color(0.02, 0.03, 0.02, 0.82)
	over.visible = false
	add_child(over)
	over_text = Label.new()
	over_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	over_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	over_text.add_theme_font_size_override("font_size", 20)
	over_text.add_theme_color_override("font_color", INK)
	over.add_child(over_text)
	restart_btn = _button()
	remove_child(restart_btn)
	over.add_child(restart_btn)
	restart_btn.add_theme_font_size_override("font_size", 18)
	restart_btn.pressed.connect(func():
		if asking:
			game.end_victory()
		else:
			game.restart())
	endless_btn = _button()
	remove_child(endless_btn)
	over.add_child(endless_btn)
	endless_btn.add_theme_font_size_override("font_size", 18)
	endless_btn.visible = false
	endless_btn.pressed.connect(func(): game.go_endless())


func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	card.position = Vector2(10, 8)
	if is_card_open():
		card.size = Vector2(minf(330.0, s.x - 20.0), 194.0 + _detail_lines().size() * 17.0 + 8.0)
	else:
		card.size = Vector2(minf(CARD_W, s.x * 0.54), 96)
	card_hit.position = card.position
	card_hit.size = card.size
	hint.position = Vector2(0, s.y - 58)
	hint.size = Vector2(s.x, 24)
	# one short message at a time, low in the middle, above the skill buttons: the centre of the field stays clear
	var ty := _toast_y(s)
	toast_lbl.size = Vector2.ZERO
	var tw := toast_lbl.get_combined_minimum_size().x
	toast_lbl.position = Vector2((s.x - tw) / 2.0, ty)
	toast_lbl.size = Vector2(tw, 30)
	# round titles: small, at the top middle, gone after 3 s
	var by := 176.0 if s.x < 760.0 else 124.0
	banner_title.position = Vector2(0, by)
	banner_title.size = Vector2(s.x, 38)
	banner_sub.position = Vector2(16, by + 38)
	banner_sub.size = Vector2(s.x - 32, 20)
	over.position = Vector2.ZERO
	over.size = s
	over_text.position = Vector2(0, s.y * 0.25)
	over_text.size = Vector2(s.x, s.y * 0.35)
	refresh()


func _process(dt: float) -> void:
	# toasts and banners run on real time so they read the same at 2× speed
	dt = minf(dt / maxf(0.01, Engine.time_scale), 0.1)
	if _toast_t > 0.0:
		_toast_t -= dt
		if _toast_t <= 0.0:
			toast_lbl.text = ""
	if _toast_t <= 0.0 and not _toasts.is_empty():
		var m: Array = _toasts.pop_front()
		toast_lbl.text = m[0]
		_toast_t = m[1]
	toast_lbl.modulate.a = clampf(_toast_t / 0.25, 0.0, 1.0)
	toast_lbl.visible = toast_lbl.text != ""
	if toast_lbl.visible:
		var s := get_viewport().get_visible_rect().size
		toast_lbl.size = Vector2.ZERO
		var tw := toast_lbl.get_combined_minimum_size().x
		toast_lbl.position = Vector2((s.x - tw) / 2.0, _toast_y(s))
	# the card's height follows its details while open
	if is_card_open() and absf(card.size.y - (194.0 + _detail_lines().size() * 17.0 + 8.0)) > 1.0:
		_fit()
	if _banner_t > 0.0:
		_banner_t -= dt
		var a := clampf(_banner_t / 0.5, 0.0, 1.0)
		banner_title.modulate.a = a
		banner_sub.modulate.a = a
	if game != null and game.player != null and game.cls.cls != "":
		var fr: float = game.player.hp / maxf(1.0, game.player.pmax())
		_ghost = fr if fr >= _ghost else move_toward(_ghost, fr, dt * maxf(0.25, (_ghost - fr) * 1.6))
		for i in 4:
			var on: bool = game.cls.cd_frac(i) > 0.0
			_ready_t[i] = 0.0 if _was_cd[i] and not on else float(_ready_t[i]) + dt
			_was_cd[i] = on
	refresh()


## Where a message stands: over the skills; on a phone held sideways at the bottom, beside them.
func _toast_y(s: Vector2) -> float:
	if not Controls.touch_mode:
		return s.y - (192.0 if talk_btn != null and talk_btn.visible else 150.0)
	return s.y - 46.0 if s.y < 600.0 else s.y - (TouchUI.BOTTOM + TouchUI.STACK + 72.0)


## A short message: one at a time, about 15 characters, 2 s. The full text goes to the log (open the round card).
## The same kind of message waiting in line is replaced, so a burst shows only once.
func toast(text: String, _secs: float) -> void:
	var full := clean(text)
	if full == "":
		return
	log_add(full)
	var sh := short(full)
	if toast_lbl.text == sh and _toast_t > 0.0:
		_toast_t = 2.0
		return
	var key := sh.left(3)
	for i in range(_toasts.size() - 1, -1, -1):
		if str(_toasts[i][0]).left(3) == key:
			_toasts.remove_at(i)
	if _toasts.size() >= 2:
		_toasts.pop_front()
	_toasts.append([sh, 2.0])


## Less important news (rounds to the next pick, settings changed…): only the log, with a dot on the card.
func note(text: String, _secs := 0.0) -> void:
	log_add(clean(text))
	_log_new = true


func log_add(t: String) -> void:
	if t == "" or (not log_lines.is_empty() and log_lines[-1] == t):
		return
	log_lines.append(t)
	if log_lines.size() > 30:
		log_lines.pop_front()


## The first part of a message: up to its first "!", ". ", " — ", " · ", " (", or 20 characters.
static func short(t: String) -> String:
	if t.length() <= 16:
		return t
	var cut := t.length()
	for m in ["! ", "!", ". ", "? ", " — ", " · ", " (", ": ", ", "]:
		var i := t.find(m)
		if i >= 4 and i < cut:
			cut = i + (1 if m.begins_with("!") or m.begins_with("?") else 0)
	var o := t.left(cut).strip_edges()
	if o.length() > 20:
		o = o.left(19) + "…"
	return o


func is_card_open() -> bool:
	return card_open or _card_hover


## Drop characters the bundled fonts cannot draw (the web's emoji like ⚠ 🌫), so no boxes show up.
## The icons come back as pictures with the art.
static func clean(text: String) -> String:
	var f: Font = ThemeDB.fallback_font
	var out := ""
	for ch in text:
		var c := ch.unicode_at(0)
		if c < 0x80 or f.has_char(c) or _fallback_has(f, c):
			out += ch
	return out.strip_edges().replace("  ", " ")


static func _fallback_has(f: Font, c: int) -> bool:
	for fb in f.fallbacks:
		if fb.has_char(c):
			return true
	return false


func banner(title: String, sub: String, big: bool) -> void:
	banner_title.text = clean(title)
	banner_title.add_theme_color_override("font_color", Color("#ff8a5a") if big else Color("#ffd27a"))
	banner_sub.text = Hud.short(clean(sub)) if clean(sub).length() > 40 else clean(sub)
	if sub != "":
		log_add(clean(title) + " · " + clean(sub))
	_banner_t = 3.0


## ask: the round-100 victory — "Keep going" (endless mode) or "End here"; the game waits meanwhile.
func show_over(text: String, ask := false) -> void:
	over_text.text = text
	asking = ask
	restart_btn.text = Data.L3("여기서 끝내기", "End here", "到此结束") if ask else Data.L3("다시 시작", "Try again", "再试一次") + " (" + Controls.key_name("skill1") + ")"
	endless_btn.text = Data.L3("계속하기 · 무한 모드", "Keep going · Endless", "继续 · 无尽模式")
	endless_btn.visible = ask
	over.visible = true
	var s := over.size
	for b in [restart_btn, endless_btn]:
		b.size = Vector2.ZERO
		b.custom_minimum_size = Vector2(200 if ask else 180, 44)
	if ask:
		var w := minf(200.0, (s.x - 36.0) / 2.0)
		endless_btn.custom_minimum_size.x = w
		restart_btn.custom_minimum_size.x = w
		endless_btn.position = Vector2(s.x / 2.0 - w - 6.0, s.y * 0.62)
		restart_btn.position = Vector2(s.x / 2.0 + 6.0, s.y * 0.62)
		endless_btn.grab_focus()
	else:
		restart_btn.position = Vector2((s.x - 180.0) / 2.0, s.y * 0.62)
		restart_btn.grab_focus()


## The results screen at the end of a run (main.gd run_summary).
func show_result(d: Dictionary) -> void:
	over.visible = false
	result.open(d)


## Keep the game-over screen, class panel and pick screen above the touch controls added later by main.gd.
func raise_menus() -> void:
	for n in [over, result, aug, panel, shop, title, pick, diff, altar, codex, net_panel, opt_box, keys_panel, story]:
		move_child(n, get_child_count() - 1)


func open_pick() -> void:
	pick.open()


func open_title() -> void:
	title.open()


func _back_to_title(focus: String) -> void:
	if game.cls.cls != "":
		return
	title.open()
	var b: Button = title._btn.get(focus)
	if b and b.visible:
		b.grab_focus.call_deferred()


## Esc or "Back" on the class pick: the difficulty screen (or the title when it came from Play with friends).
func pick_back() -> void:
	pick.visible = false
	if Meta.net_after_pick:
		Meta.net_after_pick = false
		_back_to_title("net")
	else:
		diff.open()


func pick_open() -> bool:
	return pick.visible


## While the pick screen or the class panel is up the game stands still (web S.menu).
func menu_open() -> bool:
	return (keys_panel != null and keys_panel.visible) or (relic_pick != null and relic_pick.visible) or (over.visible and asking) or result.visible or story.visible or pick.visible or codex.visible or title.visible or altar.visible or diff.visible or panel.visible or aug.visible or shop.visible or net_panel.visible


func toggle_net() -> void:
	net_panel.game = game
	net_panel.toggle()


func aug_open() -> bool:
	return aug.visible


func open_aug(offer: Array, head: String) -> void:
	panel.close()
	aug.open(offer, head)


func close_aug() -> void:
	aug.visible = false


func pick_aug_slot(i: int) -> void:
	aug.pick_slot(i)


func open_panel() -> void:
	if game.cls.cls == "" or game.director.phase == "over" or pick.visible:
		return
	panel.game = game
	panel.open()


func close_panel() -> void:
	panel.close()


## Town shops, the tower, the bag (I) and the tower's floor card share one window (ShopPanel).
func open_shop(m: String) -> void:
	if game.cls.cls == "" or game.director.phase == "over" or pick.visible or aug.visible:
		return
	panel.close()
	shop.game = game
	shop.open_mode(m)


func close_shop() -> void:
	if shop.mode != "floor":
		shop.visible = false


func shop_open() -> bool:
	return shop.visible


func open_floor(_t: Tower) -> void:
	open_shop("floor")


func close_floor() -> void:
	if shop.mode == "floor":
		shop.visible = false


func refresh_build() -> void:
	tray.game = game
	tray.refresh()


## Esc: close whichever window is up (on the floor card that means leaving the tower).
func close_any() -> void:
	if net_panel.visible:
		net_panel.toggle()
	elif shop.visible:
		shop.close()
	else:
		panel.close()


## Which pad action a HUD button stands for (its picture while the pad is in use).
func _pad_action(b: Button) -> String:
	if b == night_btn: return "night"
	if b == cls_btn: return "class"
	if b == bag_btn: return "bag"
	if b == mate_btn: return "orders"
	if b == bomb_btn: return "bomb"
	if b == opt_btn: return "settings"
	if b == talk_btn: return "shop"
	if b == fast_btn: return "fast"
	return ""


func toggle_panel() -> void:
	if panel.visible:
		close_panel()
	else:
		open_panel()


## The web page's legal-link line (godot-web, export_presets head_include #cs-legal): on the title screen only.
var _web_legal := -1


func _sync_web_legal() -> void:
	if not OS.has_feature("web"):
		return
	var on := 1 if title.visible else 0
	if on == _web_legal:
		return
	_web_legal = on
	JavaScriptBridge.eval("var e=document.getElementById('cs-legal');if(e)e.style.display='%s';" % ("" if on else "none"))


func refresh() -> void:
	if game == null or game.director == null:
		return
	_sync_web_legal()
	var d: RoundDirector = game.director
	var s := get_viewport().get_visible_rect().size
	var right := s.x - 16.0
	night_btn.visible = d.phase == "day" and game.cls.cls != ""
	var K := func(a: String) -> String: return " (" + Controls.key_name(a) + ")"
	night_btn.text = Data.L3("밤 부르기", "Call night", "呼唤夜晚") + K.call("night")
	risk_btn.visible = night_btn.visible and not game.net.is_client()
	risk_btn.text = (Data.L3("위험한 밤: 켬", "Risky night: on", "危险之夜：开") if d.risky else Data.L3("위험한 밤: 끔", "Risky night: off", "危险之夜：关")) + " ×%d" % d.risk_mul()
	fast_btn.text = ">> 2×" if game.fast else "> 1×"
	cls_btn.visible = game.cls.cls != "" and d.phase != "over"
	cls_btn.text = Data.L3("직업", "Class", "职业") + K.call("class")
	bag_btn.visible = cls_btn.visible
	mate_btn.visible = cls_btn.visible and not game.days.mates.is_empty() and not game.tower.active()
	mate_btn.text = game.days.order_line() + K.call("orders")
	if Controls.touch_mode:
		# on a phone the Class and Bag buttons live in the touch row by the skill buttons
		cls_btn.visible = false
		bag_btn.visible = false
	build_btn.visible = false      # days.js: building is gone
	# the tray rebuilds its buttons only when something it shows has changed
	var sig := [game.build.open, game.build.cat, game.build.tool, game.gold, d.day, Controls.touch_mode, game.tower.active(), Data.lang, s]
	if sig != _tray_sig:
		_tray_sig = sig
		refresh_build()
	build_btn.text = Data.L3("건설 (B)", "Build (B)", "建造 (B)") if not game.build.open else Data.L3("건설 닫기 (B)", "Close build (B)", "关闭建造 (B)")
	bag_btn.text = Data.L3("가방", "Bag", "背包") + K.call("bag")
	bomb_btn.visible = cls_btn.visible and game.shops.bombs > 0
	bomb_btn.text = Data.L3("폭탄", "Bomb", "炸弹") + K.call("bomb") + " ×%d" % game.shops.bombs
	talk_btn.visible = cls_btn.visible and game.shops.talk != ""
	talk_btn.text = Controls.key_name("shop") + " · " + Shops.shop_name(game.shops.talk)[0] if talk_btn.visible else ""
	if game.tower.active():
		night_btn.visible = false
		risk_btn.visible = false
	minimap.game = game
	minimap.visible = game.cls.cls != ""
	opt_btn.text = Data.L3("설정", "Settings", "设置")
	net_btn.visible = d.phase != "over" and not Controls.is_mobile()
	net_btn.text = Data.L3("함께하기 (J)", "Together (J)", "一起玩 (J)") + (" · %d" % (game.net.names().size()) if game.net.active() else "")
	fast_btn.visible = not game.net.active()
	var on_off := func(on: bool) -> String:
		return Data.L3("켬", "on", "开") if on else Data.L3("끔", "off", "关")
	(_opt["sound"] as Button).text = Data.L3("소리", "Sound", "声音") + ": " + on_off.call(game.sfx.on) + " (M)"
	(_opt["gfx"] as Button).text = Data.L3("고급 그래픽 (빛 번짐·색감)", "Enhanced graphics (glow, colour)", "高级画质（光晕、色调）") + ": " + on_off.call(game.gfx_on) + " (O)"
	(_opt["clear"] as Button).text = Data.L3("정말 지울까요? 한 번 더 누르면 모두 지워요",
		"Really delete it all? Press again", "确定全部删除吗？再按一次") if _clear_ask 		else Data.L3("내 데이터 삭제 (이 기기에 저장된 모든 것)", "Delete my data (everything saved on this device)", "删除我的数据（本设备上保存的全部内容）")
	(_opt["lang"] as Button).text = Data.L3("언어", "Language", "语言") + ": " + Data.L3("한국어", "English", "中文") + " (F2)"
	(_opt["full"] as Button).visible = game.can_full()
	(_opt["full"] as Button).text = Data.L3("전체 화면", "Full screen", "全屏") + ": " + on_off.call(game.full) + " (F11)"
	(_opt["shake"] as Button).text = Data.L3("화면 흔들림·멈칫", "Screen shake · hit-stop", "屏幕震动·顿帧") + ": " + on_off.call(game.shake_on) + " (U)"
	(_opt["keys"] as Button).text = Data.L3("조작키 안내 계속 보기", "Always show controls", "一直显示操作说明") + ": " + on_off.call(game.keys_on)
	(_opt["keys"] as Button).visible = not Controls.touch_mode
	(_opt["music"] as Button).text = Data.L3("음악 음량", "Music volume", "音乐音量") + ": %d%%" % roundi(game.music.vol * 100.0)
	(_opt["fxvol"] as Button).text = Data.L3("효과음 음량", "Effects volume", "音效音量") + ": %d%%" % roundi(game.sfx.level * 100.0)
	(_opt["guide"] as Button).text = Data.L3("처음 안내 다시 보기", "Show the guide again", "重新查看新手引导")
	(_opt["text"] as Button).text = Data.L3("글자 크기", "Text size", "文字大小") + ": " + {"small": Data.L3("작게", "small", "小"), "normal": Data.L3("보통", "normal", "中"), "large": Data.L3("크게", "large", "大")}[game.text_size]
	(_opt["dmgnum"] as Button).text = Data.L3("데미지 숫자", "Damage numbers", "伤害数字") + ": " + on_off.call(game.dmg_nums)
	(_opt["cb"] as Button).text = Data.L3("색약 모드 (모양으로 구분)", "Colour-blind mode (shapes)", "色弱模式（用形状区分）") + ": " + on_off.call(game.cb_on)
	(_opt["rebind"] as Button).text = Data.L3("키 바꾸기", "Change keys", "按键设置") + " ›"
	(_opt["rebind"] as Button).visible = not Controls.touch_mode and not Controls.is_mobile()
	(_opt["photo"] as Button).text = Data.L3("사진 모드 (HUD 숨김·시간 멈춤·카메라 자유)", "Photo mode (no HUD, time stops, free camera)", "拍照模式（隐藏界面·时间静止·自由镜头）") + " ›"
	(_opt["photo"] as Button).visible = game.can_photo()
	_opt_grid.columns = 2 if s.x >= 860.0 else 1
	if _legal.get_child_count() == 0 or str(_legal.get_meta("lang", "")) != Data.lang:
		_legal.set_meta("lang", Data.lang)
		for c in _legal.get_children():
			_legal.remove_child(c)
			c.queue_free()
		for l in [["privacy", Data.L3("개인정보처리방침", "Privacy Policy", "隐私政策")], ["terms", Data.L3("이용약관", "Terms of Service", "服务条款")],
				["refund", Data.L3("환불정책", "Refund Policy", "退款政策")], ["cookies", Data.L3("쿠키정책", "Cookie Policy", "Cookie政策")],
				["business", Data.L3("사업자 정보", "Business Info", "经营者信息")]]:
			var lb := LinkButton.new()
			lb.text = l[1]
			lb.focus_mode = Control.FOCUS_ALL
			lb.underline = LinkButton.UNDERLINE_MODE_ON_HOVER
			lb.add_theme_font_size_override("font_size", 13)
			lb.add_theme_color_override("font_color", Color("#aab59d"))
			lb.add_theme_color_override("font_hover_color", Color("#ffd27a"))
			lb.add_theme_color_override("font_focus_color", Color("#ffd27a"))
			var url: String = TitleScreen.SITE + l[0] + ".html"
			lb.pressed.connect(func(): OS.shell_open(url))
			_legal.add_child(lb)
	var colw := 0.0
	if Controls.touch_mode and not title.visible:
		colw = _layout_touch(s)
	else:
		colw = _layout_pc(s)
	if opt_box.visible:
		# left of the button column, its bottom level with the Settings button
		var vm := _opt_v.get_combined_minimum_size()
		_opt_scroll.custom_minimum_size = Vector2(minf(vm.x, s.x - 32.0), minf(vm.y, s.y - 32.0))
		opt_box.reset_size()
		var osz := opt_box.get_combined_minimum_size()
		opt_box.position = Vector2(maxf(8.0, right - colw - osz.x - 8.0), maxf(8.0, opt_btn.position.y + opt_btn.size.y - osz.y))
		if title.visible:
			opt_box.position = ((s - osz) / 2.0).max(Vector2(8, 8))
	if Controls.touch_mode:
		hint.text = Data.L3("왼쪽을 누르고 끌어서 이동 · 공격은 자동",
			"Hold the left side and drag to move · Attacks on its own",
			"按住左侧拖动来移动 · 自动攻击")
	else:
		var KN := func(a: String) -> String: return Controls.key_name(a)
		var mv: String = KN.call("move_up") + KN.call("move_left") + KN.call("move_down") + KN.call("move_right")
		var sk: String = " ".join([KN.call("skill1"), KN.call("skill2"), KN.call("skill3"), KN.call("skill4")])
		hint.text = Data.L3("%s 이동 · 공격은 자동 · %s 스킬 · %s 상점 · %s 밤 부르기", "%s move · Attacks on its own · %s skills · %s shop · %s call night", "%s 移动 · 自动攻击 · %s 技能 · %s 商店 · %s 呼唤夜晚") % [mv, sk, KN.call("shop"), KN.call("night")]
	# the controls line only in the very first round, unless Settings keeps it; it shows with the options box
	hint.visible = (game.director.day <= 1 and game.director.phase != "over") or game.keys_on or opt_box.visible
	pad_hint.visible = hint.visible and Controls.pad_mode and not Controls.touch_mode
	if pad_hint.visible:
		hint.visible = false
		var G := func(a: String) -> String: return Controls.glyph_bb(a, 20)
		pad_hint.text = "[center]" + "  ·  ".join([
			G.call("shop") + " " + Data.L3("상점", "Shop", "商店"),
			G.call("skill1") + G.call("skill2") + G.call("skill3") + G.call("skill4") + " " + Data.L3("스킬", "Skills", "技能"),
			G.call("bomb") + " " + Data.L3("폭탄", "Bomb", "炸弹"),
			G.call("night") + " " + Data.L3("꾹 눌러 밤 부르기", "hold: call night", "长按：呼唤夜晚"),
			G.call("bag") + " " + Data.L3("가방", "Bag", "背包"),
			G.call("class") + " " + Data.L3("직업", "Class", "职业"),
			G.call("orders") + " " + Data.L3("동료 명령", "Orders", "同伴指令"),
			G.call("settings") + " " + Data.L3("설정", "Settings", "设置")]) + "[/center]"
	if Controls.touch_mode:
		# never under a finger: bottom left beside the skill fan when it fits (a wide screen), else above the fan
		var z: Rect2 = game.touch_ui.skill_zone()
		if z.position.x > s.x * 0.62:
			hint.position = Vector2(0, s.y - 34.0)
			hint.size = Vector2(z.position.x - 8.0, 24)
		else:
			hint.position = Vector2(0, z.position.y - 30.0)
			hint.size = Vector2(s.x, 24)
	else:
		# wraps onto more lines when it is wider than the screen (English is the longest), growing upwards
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.size = Vector2(s.x - 16.0, 0)
		var lines := maxi(1, hint.get_line_count())
		hint.position = Vector2(8, s.y - 134 - 20.0 * (lines - 1))
		hint.size = Vector2(s.x - 16.0, 24.0 + 20.0 * (lines - 1))
	pad_hint.position = Vector2(8, s.y - 138)
	pad_hint.size = Vector2(s.x - 16, 0)
	if Controls.touch_mode:
		# on a phone the move hint is for the first run only, rounds 1–2
		hint.visible = game.first_run and game.director.day <= 2 and game.director.phase != "over"
	skillbar.visible = not Controls.touch_mode and game.cls.cls != ""
	skillbar.size = Vector2(4 * 78.0, 96)
	skillbar.position = Vector2((s.x - skillbar.size.x) / 2.0, s.y - 100)
	if skillbar.visible:
		for i in 4:
			_tips[i].position = Vector2(i * 78.0 + 39.0 - SK, 8)
			_tips[i].size = Vector2(SK, SK) * 2.0
			var sd: Dictionary = game.cls.skill(game.cls.skill_id(i))
			_tips[i].tooltip_text = "%s  (%ds)\n%s" % [sd["name"], int(sd["cd"]), clean(sd["desc"])]
	dial.visible = game.cls.cls != "" and d.phase != "over"
	var dw := 216.0 if s.x >= 760.0 else 188.0
	dial.size = Vector2(dw, 62)
	dial.position = Vector2((s.x - dw) / 2.0, 6) if s.x >= 760.0 else Vector2(8, 104)
	dial.queue_redraw()
	skillbar.queue_redraw()
	card.queue_redraw()


## PC skill bar: four painted medallions with their key; a dark sweep and the seconds while cooling down, a flash when
## ready again. Locked ones show a padlock and what opens them; names only while learning.
func _draw_skills() -> void:
	var cs: ClassSys = game.cls
	for i in 4:
		var c := Vector2(i * 78.0 + 39.0, 8.0 + SK)
		var o := cs.skill_open(i)
		var id := cs.skill_id(i)
		if not o:
			UiKit.medal(skillbar, c, SK * 0.86, UiKit.skill(id), 0.0, 0.0, Color(0.32, 0.32, 0.36, 0.85))
			UiKit.medal(skillbar, c, SK * 0.46, UiKit.tex("ic/lock"))
			UiKit.text(skillbar, c + Vector2(0, SK + 12.0), ["", "Lv 3", Data.L3("2차", "T2", "二转"), Data.L3("3차", "T3", "三转")][i], 12, UiKit.DIM, 0.5)
			continue
		var rt: float = _ready_t[i]
		var pop := maxf(0.0, 1.0 - rt / 0.35)
		if pop > 0.0:
			skillbar.draw_circle(c, SK * (1.05 + 0.35 * (1.0 - pop)), Color(1.0, 0.86, 0.5, 0.55 * pop))
		UiKit.medal(skillbar, c, SK * (1.0 + 0.12 * pop), UiKit.skill(id), cs.cd_frac(i), cs.acd.get(id, 0.0))
		var gt: Texture2D = Controls.action_glyph("skill%d" % (i + 1)) if Controls.pad_mode else null
		if gt != null:
			var gw := 22.0 * gt.get_width() / gt.get_height()
			skillbar.draw_texture_rect(gt, Rect2(c + Vector2(-gw / 2.0, SK - 12.0), Vector2(gw, 22)), false)
		else:
			UiKit.key(skillbar, c + Vector2(0, SK - 1.0), Controls.key_name("skill%d" % (i + 1)), 12, cs.cd_frac(i) <= 0.0)
		if game.director.day <= 2:
			UiKit.text(skillbar, c + Vector2(0, SK + 24.0), cs.skill(id)["name"], 11, UiKit.INK, 0.5)


## The round dial: sun or moon in the middle with the time running round it, the round on the left, the seconds
## (by day) or the monsters left (at night) on the right.
func _draw_dial() -> void:
	var d: RoundDirector = game.director
	var night := d.phase == "night"
	var w := dial.size.x
	var c := Vector2(w / 2.0, 30.0)
	UiKit.plate(dial, Rect2(0, 10, w, 40), 0.92)
	var boss := d.day % 10 == 0
	UiKit.text(dial, Vector2(42, 25), Data.L3("라운드", "ROUND", "回合"), 10, UiKit.DIM, 0.5, 3)
	UiKit.text(dial, Vector2(42, 44), str(d.day), 21, Color("#ff8a6a") if boss else UiKit.INK, 0.5, 4, -1.0, true)
	var frac := clampf(1.0 - d.t / maxf(1.0, d.day_len()), 0.0, 1.0)
	var left: int = d.spawn_q.size() + game.alive_raiders()
	if night:
		_night_max = maxi(_night_max, left)
		frac = float(left) / maxf(1.0, _night_max)
		UiKit.text(dial, Vector2(w - 42, 25), Data.L3("남은 적", "FOES", "剩余"), 10, UiKit.DIM, 0.5, 3)
		UiKit.text(dial, Vector2(w - 42, 44), str(left), 21, Color("#ff9a8a"), 0.5, 4, -1.0, true)
	else:
		_night_max = 1
		var tl := ceili(d.time_left())
		UiKit.text(dial, Vector2(w - 42, 25), Data.L3("밤까지", "NIGHT IN", "入夜"), 10, UiKit.DIM, 0.5, 3)
		UiKit.text(dial, Vector2(w - 42, 44), "%d:%02d" % [tl / 60, tl % 60], 21, Color("#ff9a5a") if tl <= 10 else UiKit.INK, 0.5, 4, -1.0, true)
	dial.draw_circle(c, 30.0, Color(0.03, 0.02, 0.015, 0.95))
	dial.draw_arc(c, 27.5, -PI / 2.0, -PI / 2.0 + TAU * maxf(0.001, frac), 48, Color("#9a86ff") if night else Color("#ffb84a"), 4.0, true)
	UiKit.medal(dial, c, 24.0, UiKit.tex("ic/night" if night else "ic/sun"))


var _night_max := 1


## PC: the map, its row of small medallions under it, "Call night" under the dial, the shop in reach over the skills.
## Returns the width taken from the right edge (for the settings box).
func _layout_pc(s: Vector2) -> float:
	var right := s.x - 14.0
	var mm := 132.0 if s.y >= 560.0 else 96.0
	if not minimap.big:
		minimap.size = Vector2(mm, mm)
		minimap.position = Vector2(right - mm, 46)
	var on_title := title.visible
	more_btn.visible = false
	var K := func(a: String) -> String: return Controls.key_name(a)
	var y := 46.0 + mm + 10.0
	var fold: bool = minimap.big or not minimap.visible
	if fold and not minimap.visible:
		y = 46.0
	var set_ := [
		[cls_btn, "cls", "class", ""], [bag_btn, "bag", "bag", ""],
		[mate_btn, {"follow": "o_follow", "hold": "o_hold", "fire": "o_fire"}.get(game.days.order, "o_follow"), "orders", ""],
		[bomb_btn, "bomb", "bomb", str(game.shops.bombs)],
		[fast_btn, "fast2" if game.fast else "fast1", "fast", ""], [net_btn, "team", "", str(game.net.names().size()) if game.net.active() else ""],
		[opt_btn, "gear", "settings" if Controls.pad_mode else "", ""]]
	var gap := 6.0
	var px := (mm - gap * 2.0) / 3.0 if mm > 120.0 else MED - 4.0
	var per := 3 if mm > 120.0 else 2
	var k := 0
	for it in set_:
		var b: Button = it[0]
		if on_title:
			b.visible = false
		if not b.visible:
			continue
		var kt: String = K.call(it[2]) if it[2] != "" and not Controls.pad_mode else ""
		b.set_meta("pad", Controls.action_glyph(it[2]) if Controls.pad_mode and it[2] != "" else null)
		b.set_meta("n", it[3])
		_medal(b, it[1], kt if kt.length() <= 5 else "", px)
		var col := k % per
		b.position = Vector2(right - px - (per - 1 - col) * (px + gap), y + (k / per) * (px + gap))
		k += 1
	y += ceilf(float(k) / per) * (px + gap)
	_rcol = Rect2(right - mm - 8.0, 0.0, mm + 16.0, y)
	# Call night: the one thing to press by day, under the dial, with the risky-night mask beside it
	var ny := 72.0 if s.x >= 760.0 else 172.0
	night_btn.text = "  " + Data.L3("밤 부르기", "Call night", "呼唤夜晚") + ("" if Controls.pad_mode else "  " + K.call("night"))
	night_btn.icon = Controls.action_glyph("night") if Controls.pad_mode else UiKit.tex("ic/night")
	night_btn.add_theme_constant_override("icon_max_width", 24)
	if not night_btn.has_meta("main"):
		night_btn.set_meta("main", true)
		UiKit.style_button(night_btn, true, 17, 14.0, 4.0)
	night_btn.add_theme_font_size_override("font_size", 15)
	night_btn.add_theme_font_override("font", UiKit.head())
	night_btn.custom_minimum_size = Vector2(0, 34)
	night_btn.reset_size()
	var x0 := (s.x - night_btn.size.x) / 2.0 if s.x >= 760.0 else 10.0
	night_btn.position = Vector2(x0, ny)
	risk_btn.set_meta("n", "×%d" % game.director.risk_mul() if game.director.risky else "")
	_medal(risk_btn, "risk", "", 34.0)
	risk_btn.position = Vector2(x0 + night_btn.size.x + 8.0, ny)
	risk_btn.modulate = Color.WHITE if game.director.risky else Color(0.62, 0.62, 0.66, 0.9)
	# the shop in reach
	if talk_btn.visible:
		talk_btn.icon = UiKit.tex("ic/shop")
		talk_btn.add_theme_constant_override("icon_max_width", 26)
		talk_btn.add_theme_font_size_override("font_size", 15)
		if Controls.pad_mode:
			talk_btn.icon = Controls.action_glyph("shop")
			talk_btn.text = Shops.shop_name(game.shops.talk)[0]
		talk_btn.custom_minimum_size = Vector2(0, 38)
		talk_btn.reset_size()
		talk_btn.position = Vector2((s.x - talk_btn.size.x) / 2.0, s.y - 150.0)
	return mm + 10.0


func _draw_card() -> void:
	if game.cls.cls == "":
		return
	if is_card_open():
		_draw_card_full()
	else:
		_draw_card_small()
	_draw_res_edges()


## The hero plate when closed: portrait with the level, HP (the pale end shows what was just lost), XP, the campfire,
## and a row of today's icons under it. Everything else waits behind a tap.
func _draw_card_small() -> void:
	var p: Player = game.player
	var c: Campfire = game.core
	var w: float = card.size.x
	UiKit.plate(card, Rect2(22, 6, w - 22, 58), 0.94)
	var at := Vector2(35, 35)
	var low := p.hp / p.pmax() < 0.3 and p.dead <= 0.0
	if low:
		card.draw_circle(at, 36.0, Color(1.0, 0.2, 0.12, 0.35 + 0.3 * sin(Time.get_ticks_msec() / 130.0)))
	UiKit.medal(card, at, 32.0, UiKit.face(game.cls.cls, game.cls.tier), 0.0, 0.0, Color(0.5, 0.5, 0.55) if p.dead > 0.0 else Color(1.0, 0.75, 0.7) if low else Color.WHITE)
	card.draw_circle(at + Vector2(22, 24), 11.0, Color("#2a1a0c"))
	card.draw_circle(at + Vector2(22, 24), 9.5, Color("#c98a3a"))
	UiKit.text(card, at + Vector2(22, 28.5), str(p.lvl), 13, Color.WHITE, 0.5, 3, -1.0, true)
	var x := 76.0
	var bw := w - x - 12.0
	UiKit.bar(card, Rect2(x, 14, bw, 15), p.hp / p.pmax(), UiKit.HP, "%d / %d" % [ceili(p.hp), int(p.pmax())], _ghost)
	UiKit.bar(card, Rect2(x, 34, bw, 5), p.xp / Rules.xp_need(p.lvl), UiKit.XP)
	UiKit.medal(card, Vector2(x + 6, 52), 9.0, UiKit.tex("ic/fire"))
	UiKit.bar(card, Rect2(x + 19, 47.5, bw - 19, 9), c.hp / c.max_hp, UiKit.FIRE, "%d" % ceili(c.hp), -1.0, 9)
	if game.cb_on:
		_mark(Vector2(x + bw - 6, 21), "hp")
		_mark(Vector2(x + bw - 6, 52), "fire")
	_draw_day_row(Vector2(30, 85))
	# a dot: something new waits in the log
	if _log_new:
		card.draw_circle(Vector2(w - 5, 9), 5.0, Color("#2a1408"))
		card.draw_circle(Vector2(w - 5, 9), 3.6, Color("#ffb27a"))


## "Next goal" folded into one line: the promotion and where its trial stands.
func _goal_line() -> String:
	var cs: ClassSys = game.cls
	if cs.tier >= 3:
		return ""
	var t := cs.tier + 1
	var nm := Data.L3("%d차 전직" % t, "Promotion %d" % t, "%d转" % t)
	if cs.tok.get(cs.tok_key(t), false):
		return nm + " · " + Data.L3("증표 ✓", "token ✓", "证物 ✓")
	var dy: Days = game.days
	if not dy.pq.is_empty() and int(dy.pq["t"]) == t:
		var pr := dy.trial_prog()
		return nm + " · " + Data.L3("시련 %d/3", "trial %d/3", "试炼 %d/3") % (int(dy.pq["step"]) + 1) + (" (%d/%d)" % pr if pr[1] > 1 else "")
	var lv: int = Data.get_table("promo")[t]["lv"]
	return nm + " · Lv %d/%d" % [game.player.lvl, lv]


## Lines under the open card: the contract, the wanted monster, tonight, the camp, the trial, then the log.
func _detail_lines() -> Array:
	var out := []
	if game == null or game.days == null or game.cls.cls == "":
		return out
	var dy: Days = game.days
	if game.director.phase == "day":
		if not dy.dq.is_empty():
			out.append([Data.L3("의뢰: ", "Contract: ", "委托：") + dy.dq_text() + (" ✓" if dy.dq["done"] else ""), Color("#ffd27a")])
			var b: Dictionary = dy.dq.get("bty", {})
			if not b.is_empty():
				out.append([Data.L3("현상수배: ", "Wanted: ", "通缉：") + Days.bty_name(b["t"]) + (" ✓" if b["done"] else ""), Color("#ff8a5a")])
		out.append([dy.tonight_line(), Color("#ffb27a")])
	out.append([Data.L3("처치 %d", "Kills %d", "击杀 %d") % game.kills, DIM])
	out.append([Data.L3("캠프 Lv %d · 동료 %d/%d", "Camp Lv %d · Companions %d/%d", "营地 Lv %d · 同伴 %d/%d") % [dy.town, dy.mates.size(), dy.mate_cap()], INK])
	var pn = game.cls.promo_need()
	if pn != null:
		out.append([_goal_line(), Color("#d8b0ff")])
		if not dy.pq.is_empty():
			out.append([dy.trial_text(), DIM])
	var n := mini(4, log_lines.size())
	for i in n:
		out.append([log_lines[log_lines.size() - n + i], Color(DIM, 0.85)])
	return out


func _draw_card_full() -> void:
	var d: RoundDirector = game.director
	var p: Player = game.player
	var c: Campfire = game.core
	var f := ThemeDB.fallback_font
	var w: float = card.size.x
	var s := get_viewport().get_visible_rect().size
	if game.cls.cls == "":
		return
	UiKit.plate(card, Rect2(0, 0, w, card.size.y))
	var ch := Rules.chapter_of(d.day)
	var title := Data.L3("라운드 %d" % d.day, "Round %d" % d.day, "第%d回合" % d.day)
	card.draw_string(f, Vector2(10, 30), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22, INK)
	var tw := f.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 22).x
	var sub := (" / %d" % Rules.DWIN if d.day <= Rules.DWIN else Data.L3(" (무한)", " (endless)", "（无尽）")) \
		+ " · " + Data.L3("%d장" % (ch + 1), "Ch.%d" % (ch + 1), "第%d章" % (ch + 1))
	card.draw_string(f, Vector2(12 + tw, 30), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, DIM)
	var ph := ""
	var frac := 0.0
	var bar := Color("#ffa047")
	if d.phase == "day":
		ph = Data.L3("낮 · 밤까지 %d초", "Day · night in %ds", "白天 · %d秒后入夜") % ceili(d.time_left())
		frac = clampf(d.t / d.day_len(), 0.0, 1.0)
	elif d.phase == "night":
		ph = Data.L3("밤 · 남은 적 %d", "Night · %d foes left", "夜晚 · 剩余敌人 %d") % (d.spawn_q.size() + game.alive_raiders())
		frac = 1.0
		bar = Color("#8a6fd8")
	else:
		ph = Data.L3("화톳불이 꺼졌다", "The bonfire went out", "篝火熄灭了")
	if game.nights.aff != "" and d.phase != "over":
		ph += " · " + Hud.clean(game.nights.aff_name())
	if not game.nights.stack.is_empty() and d.phase != "over":
		ph += " · " + Data.L3("쌓임 ", "Stack ", "叠加 ") + "%d" % game.nights.stack.size()
	card.draw_string(f, Vector2(10, 50), ph, HORIZONTAL_ALIGNMENT_LEFT, w - 16, 13, Color("#ffb27a") if game.nights.aff != "" or not game.nights.stack.is_empty() else DIM)
	_bar(Vector2(10, 56), w - 20, frac, bar)
	var rows := [
		[Data.L3("체력", "HP", "生命"), p.hp / p.pmax(), "%d / %d" % [ceili(p.hp), int(p.pmax())], Color("#e0573f")],
		[Data.L3("Lv %d", "Lv %d", "Lv %d") % p.lvl, p.xp / Rules.xp_need(p.lvl), "%d / %d" % [int(p.xp), Rules.xp_need(p.lvl)], Color("#7fb4e0")],
		[Data.L3("화톳불", "Campfire", "篝火"), c.hp / c.max_hp, "%d / %d" % [ceili(c.hp), int(c.max_hp)], Color("#ffa047")],
	]
	var y := 80.0
	for r in rows:
		card.draw_string(f, Vector2(10, y + 4), r[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, DIM)
		_bar(Vector2(70, y - 4), w - 160, r[1], r[3])
		card.draw_string(f, Vector2(w - 84, y + 4), r[2], HORIZONTAL_ALIGNMENT_LEFT, 76, 12, INK)
		y += 20.0
	var cs: ClassSys = game.cls
	var lv_txt := "" if game.net.is_client() or cs.cls == "" else "  ·  " + Data.L3("목숨 %d", "Lives %d", "命数 %d") % game.lives
	card.draw_string(f, Vector2(10, 144), cs.cname() + " " + cs.tier_tag() + lv_txt, HORIZONTAL_ALIGNMENT_LEFT, w - 16, 13, cs.col().lightened(0.25))
	if d.phase == "day":
		var pl := Data.L3("오늘 밤: ", "Tonight: ", "今晚：") + d.plan_line()
		card.draw_string(f, Vector2(10, 162), pl, HORIZONTAL_ALIGNMENT_LEFT, w - 16, 12, Color("#ffb27a"))
	var ly := 212.0
	for ln in _detail_lines():
		card.draw_string(f, Vector2(10, ly), ln[0], HORIZONTAL_ALIGNMENT_LEFT, w - 18, 12, ln[1])
		ly += 17.0


## Phone layout, top right, kept small so the game stays in view (TouchUI draws the Shop · Class · Bag icons):
##   resources · [Shop][Class][Bag] · [2×][Settings][minimap, half size: tap to open it big] · [risky night][Call night]
## (Call night by day only). Returns the width it takes from the right edge (for the options box).
func _layout_touch(s: Vector2) -> float:
	var tu: TouchUI = game.touch_ui
	var right := s.x - TouchUI.RIGHT
	for b in [talk_btn, more_btn, cls_btn, bag_btn, bomb_btn, build_btn, net_btn]:
		b.visible = false
	var ir: Rect2 = tu.icons_rect()
	var y := ir.end.y + 8.0
	var mm := 60.0 if s.x >= 700.0 else 48.0
	var x_min := ir.position.x
	if not minimap.big:
		minimap.size = Vector2(mm, mm)
		minimap.position = Vector2(right - mm, y)
	var ix := right - mm
	for it in [[opt_btn, "gear"], [fast_btn, "fast2" if game.fast else "fast1"], [mate_btn, {"follow": "o_follow", "hold": "o_hold", "fire": "o_fire"}.get(game.days.order, "o_follow")]]:
		var b: Button = it[0]
		if not b.visible:
			continue
		ix -= TouchUI.ICON + 6.0
		b.set_meta("n", "")
		b.set_meta("pad", null)
		_medal(b, it[1], "", TouchUI.ICON)
		b.position = Vector2(ix, y + (mm - TouchUI.ICON) / 2.0)
		x_min = minf(x_min, ix)
	# a short screen (a phone on its side): Call night goes on the same row, left of the small buttons
	var short := s.y < 600.0
	if short:
		right = ix - 10.0
	else:
		y += mm + 10.0
	if night_btn.visible:
		night_btn.text = " " + Data.L3("밤 부르기", "Call night", "呼唤夜晚")
		night_btn.icon = UiKit.tex("ic/night")
		night_btn.add_theme_constant_override("icon_max_width", 28)
		if not night_btn.has_meta("main"):
			night_btn.set_meta("main", true)
			UiKit.style_button(night_btn, true, 22, 14.0, 4.0)
		night_btn.add_theme_font_size_override("font_size", 17)
		night_btn.add_theme_font_override("font", UiKit.head())
		night_btn.custom_minimum_size = Vector2(0, 46)
		night_btn.reset_size()
		var w: float = night_btn.get_combined_minimum_size().x
		night_btn.position = Vector2(right - w, y)
		x_min = minf(x_min, right - w)
		if risk_btn.visible:
			# the risky-night switch: a demon mask next to it (dull while off)
			risk_btn.set_meta("n", "×%d" % game.director.risk_mul() if game.director.risky else "")
			risk_btn.set_meta("pad", null)
			_medal(risk_btn, "risk", "", TouchUI.ICON)
			risk_btn.modulate = Color.WHITE if game.director.risky else Color(0.62, 0.62, 0.66, 0.9)
			risk_btn.position = Vector2(right - w - 6.0 - TouchUI.ICON, y + 3.0)
			x_min = minf(x_min, risk_btn.position.x)
		y += 48.0 + 8.0
	if short:
		y = maxf(y, ir.end.y + 8.0 + mm + 8.0)
	var r0 := s.x - TouchUI.RIGHT
	_rcol = Rect2(x_min - 6.0, 0.0, r0 - x_min + 12.0, y)
	return r0 - x_min


## Top right: gold, stones and souls as small pictures; edge arrows by day.
func _draw_res_edges() -> void:
	var d: RoundDirector = game.director
	var f := ThemeDB.fallback_font
	var s := get_viewport().get_visible_rect().size
	var x := s.x - 16.0 - card.position.x
	var items := [["i/soul", str(game.soul)], ["i/estone", str(game.estone)], ["i/gold", str(game.gold)]]
	var tot := 0.0
	for it in items:
		tot += 22.0 + f.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 8.0
	UiKit.plate(card, Rect2(x - tot - 8.0, 0, tot + 12.0, 30))
	for it in items:
		var tw := f.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		x -= tw + 8.0
		UiKit.text(card, Vector2(x, 20), it[1], 14, UiKit.INK, 0.0, 3)
		x -= 22.0
		var im := SpriteArt.tex(it[0])
		if im != null:
			card.draw_texture_rect(im, Rect2(x, 4, 20, 20), false)
	if d.phase == "day" and not game.tower.active():
		_edge_marker(d)
		_day_arrows()


## days.js HUD line as one row of icons: contract, wanted monster, tonight, camp level and companions.
func _draw_day_row(at: Vector2) -> void:
	var dy: Days = game.days
	if dy == null:
		return
	var f := ThemeDB.fallback_font
	var x := at.x
	var items := []
	if game.director.phase == "day" and not dy.dq.is_empty():
		var t := "✓" if dy.dq["done"] else ("0/1" if dy.dq["k"] == "lord" else dy.dq_text().get_slice(" ", dy.dq_text().get_slice_count(" ") - 1))
		items.append(["aug/h_scroll", t, Color("#ffd27a")])
		var b: Dictionary = dy.dq.get("bty", {})
		if not b.is_empty():
			items.append(["aug/h_wanted", "✓" if b["done"] else "", Color("#ff8a5a")])
	if game.director.phase == "day":
		var aff: String = game.nights.aff
		if aff != "":
			items.append(["aff/" + aff, "", Color("#ffb27a")])
		elif game.director.day % 5 == 0:
			items.append(["aug/h_moon", "!", Color("#ff6a4a")])
		else:
			items.append(["aug/h_moon", "", DIM])
		# endless mode: the stacked rules, every night
		for r in game.nights.stack:
			items.append(["aff/" + r, "+", Color("#ff7a5a")])
	items.append(["aug/h_camp", "%d · %d/%d" % [dy.town, dy.mates.size(), dy.mate_cap()], INK])
	for it in items:
		var im := SpriteArt.tex(it[0])
		if im != null:
			card.draw_texture_rect(im, Rect2(x - 1, at.y - 16, 20, 20), false)
		x += 21.0
		if it[1] != "":
			UiKit.text(card, Vector2(x, at.y - 1), it[1], 12, it[2], 0.0, 4)
			x += f.get_string_size(it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 4.0
		x += 8.0


## Day goals at the screen edge (days.js / trials.js edgeArrow): crates, the lost companion, the lord,
## the wanted monster, the future self and the hunting ground.
func _day_arrows() -> void:
	var s := get_viewport().get_visible_rect().size
	var cam: Camera2D = game.cam
	var c := s / 2.0
	for a in game.days.arrows():
		var sp: Vector2 = ((a[0] as Vector2) - cam.get_screen_center_position()) * cam.zoom + c
		if Rect2(Vector2(30, 30), s - Vector2(60, 60)).has_point(sp):
			continue
		var dir := sp - c
		var lim := Vector2(s.x / 2.0 - 30.0, s.y / 2.0 - 60.0)
		var k := minf(lim.x / maxf(1.0, absf(dir.x)), lim.y / maxf(1.0, absf(dir.y)))
		var at := c + dir * minf(1.0, k) - card.position
		var ang := dir.angle()
		var pu := 0.75 + 0.25 * sin(Time.get_ticks_msec() / 200.0)
		var tip := at + Vector2.from_angle(ang) * 13.0
		var col: Color = a[1]
		card.draw_colored_polygon(PackedVector2Array([tip, at + Vector2.from_angle(ang + 2.5) * 9.0, at + Vector2.from_angle(ang - 2.5) * 9.0]), Color(col, pu))


func _bar(at: Vector2, w: float, frac: float, col: Color, kind := "") -> void:
	UiKit.bar(card, Rect2(at, Vector2(w, 7)), frac, col)
	if game.cb_on and kind != "":
		_mark(at + Vector2(w - 4.0, 3.5), kind)


## colour-blind mode: a mark on each bar (HP a cross, XP a dot, campfire a flame) so they read without colour
func _mark(m: Vector2, kind: String) -> void:
	match kind:
		"hp":
			card.draw_rect(Rect2(m - Vector2(3, 1), Vector2(6, 2)), Color.WHITE)
			card.draw_rect(Rect2(m - Vector2(1, 3), Vector2(2, 6)), Color.WHITE)
		"xp":
			card.draw_circle(m, 2.2, Color.WHITE)
		"fire":
			card.draw_colored_polygon(PackedVector2Array([m + Vector2(0, -3.5), m + Vector2(2.5, 2.5), m + Vector2(-2.5, 2.5)]), Color.WHITE)


## By day, an arrow at the screen edge points to where tonight's wave will come from (rounds.js planEdges).
func _edge_marker(d: RoundDirector) -> void:
	var s := get_viewport().get_visible_rect().size
	var cam: Camera2D = game.cam
	var f := ThemeDB.fallback_font
	var fs := 12 if Controls.touch_mode else 14
	for sm in d.side_summary():
		var wp: Vector2 = game.world.side_pos(sm["sd"])
		var sp := (wp - cam.get_screen_center_position()) * cam.zoom + s / 2.0
		var c := s / 2.0
		var dir := (sp - c)
		var m := Vector2(40, 190)
		var lim := Vector2(s.x / 2.0 - m.x, s.y / 2.0 - 90.0)
		var k := minf(lim.x / maxf(1.0, absf(dir.x)), lim.y / maxf(1.0, absf(dir.y)))
		var at := c + dir * minf(1.0, k)
		if Controls.touch_mode:
			# a phone: inside the edges, above the skill fan and clear of the corner blocks
			var tu: TouchUI = game.touch_ui
			at.x = clampf(at.x, 34.0, s.x - 34.0)
			at.y = clampf(at.y, 120.0, tu.skill_zone().position.y - 26.0)
		else:
			at.y = minf(at.y, s.y - 190.0)      # above the skills and the line of news
		at -= card.position
		# keep it off the round card in the top-left corner
		if at.x < card.size.x + 30.0 and at.y < card.size.y + 24.0:
			at.y = card.size.y + 24.0
		var a := dir.angle()
		var col := Color("#ff6a4a") if sm["boss"] else Color("#ffb27a")
		var txt := "%s ×%d" % [Names.side(sm["sd"]), sm["n"]]
		var tw := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# keep the marker and its words left of the right-hand buttons
		var edge := _rcol.position.x - card.position.x - 8.0
		var sy := at.y + card.position.y
		if _rcol.size.x > 0.0 and at.x > edge - tw / 2.0 - 30.0 and sy > _rcol.position.y - 20.0 and sy < _rcol.end.y + 20.0:
			if edge - tw / 2.0 - 30.0 + card.position.x > s.x * 0.7:
				at.x = edge - tw / 2.0 - 30.0
			else:
				# a narrow screen: under the buttons instead, still at the edge
				at.y = _rcol.end.y + 30.0 - card.position.y
		var tip := at + Vector2.from_angle(a) * 14.0
		card.draw_colored_polygon(PackedVector2Array([tip, at + Vector2.from_angle(a + 2.5) * 10.0, at + Vector2.from_angle(a - 2.5) * 10.0]), col)
		var tp := at - Vector2.from_angle(a) * (16.0 + absf(cos(a)) * tw / 2.0 + absf(sin(a)) * 9.0) - Vector2(tw / 2.0, -5)
		if at.y + card.position.y < _rcol.end.y:
			tp.x = minf(tp.x, edge - tw)
		card.draw_string_outline(f, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 4, Color(0, 0, 0, 0.8))
		card.draw_string(f, tp, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
