## Controls — registers the input actions in code so keys and pad stay in one place,
## and merges the touch joystick in (input.js: keys + joy + pad, normalized only past length 1).
## Pad: left stick and D-pad left/right move; D-pad up/down are kept free (web: up = start night, down = bag).
extends Node

signal touch_mode_changed(on: bool)
signal pad_mode_changed(on: bool)

const DEADZONE := 0.12

const KEYS := {
	"move_up": [KEY_W, KEY_UP],
	"move_down": [KEY_S, KEY_DOWN],
	"move_left": [KEY_A, KEY_LEFT],
	"move_right": [KEY_D, KEY_RIGHT],
}
const AXES := {
	"move_up": [JOY_AXIS_LEFT_Y, -1.0],
	"move_down": [JOY_AXIS_LEFT_Y, 1.0],
	"move_left": [JOY_AXIS_LEFT_X, -1.0],
	"move_right": [JOY_AXIS_LEFT_X, 1.0],
}
const PAD_DPAD := {
	"move_left": JOY_BUTTON_DPAD_LEFT,
	"move_right": JOY_BUTTON_DPAD_RIGHT,
}

## The pad buttons of the game's actions (main.gd _unhandled_input), and the picture shown for each in the hints
## (assets/ui/pad/<name>.png, tools/make_pad_glyphs.py). In menus: A chooses, B goes back, the D-pad / left stick
## moves the focus, Menu opens or closes Settings.
## Triggers are axes, not buttons: they get numbers of their own here (main.gd reads JOY_AXIS_TRIGGER_*).
const PAD_RT := 100
## 2026-12-05: call night is on Y and only after holding it 0.5 s (main.gd NIGHT_HOLD); skill 2 moved to RT.
const PAD := {
	"skill1": JOY_BUTTON_X, "skill2": PAD_RT, "skill3": JOY_BUTTON_LEFT_SHOULDER, "skill4": JOY_BUTTON_RIGHT_STICK,
	"shop": JOY_BUTTON_A, "bomb": JOY_BUTTON_B, "night": JOY_BUTTON_Y, "bag": JOY_BUTTON_DPAD_DOWN,
	"class": JOY_BUTTON_BACK, "orders": JOY_BUTTON_RIGHT_SHOULDER, "settings": JOY_BUTTON_START, "fast": JOY_BUTTON_DPAD_UP,
}
const GLYPH := {
	JOY_BUTTON_A: "a", JOY_BUTTON_B: "b", JOY_BUTTON_X: "x", JOY_BUTTON_Y: "y", JOY_BUTTON_LEFT_SHOULDER: "lb",
	JOY_BUTTON_RIGHT_SHOULDER: "rb", JOY_BUTTON_LEFT_STICK: "ls", JOY_BUTTON_RIGHT_STICK: "rs", JOY_BUTTON_DPAD_UP: "dpad_up",
	JOY_BUTTON_DPAD_DOWN: "dpad_down", JOY_BUTTON_DPAD_LEFT: "dpad_left", JOY_BUTTON_DPAD_RIGHT: "dpad_right",
	JOY_BUTTON_START: "start", JOY_BUTTON_BACK: "select", PAD_RT: "rt",
}
## PC keys of the game's actions, changeable in Settings → Keys (kept in settings.cfg [keys]). Movement also keeps
## the arrow keys; Esc, Enter, F1, F2, F11 stay fixed. main.gd asks action_of_key() for every key press.
const ACTIONS := ["move_up", "move_left", "move_down", "move_right", "skill1", "skill2", "skill3", "skill4", "shop", "bomb",
	"bag", "class", "night", "orders", "fast"]
const DEF_KEYS := {
	"move_up": KEY_W, "move_left": KEY_A, "move_down": KEY_S, "move_right": KEY_D,
	"skill1": KEY_R, "skill2": KEY_T, "skill3": KEY_C, "skill4": KEY_V, "shop": KEY_F, "bomb": KEY_X,
	"bag": KEY_I, "class": KEY_K, "night": KEY_N, "orders": KEY_G, "fast": KEY_EQUAL,
}
const FIXED := [KEY_ESCAPE, KEY_ENTER, KEY_KP_ENTER, KEY_F1, KEY_F2, KEY_F11, KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]
var keys := DEF_KEYS.duplicate()

## True while the pad was the last thing used: hints show pad pictures instead of keyboard letters.
var pad_mode := false
static var _glyphs := {}

## Set by the touch UI: the virtual joystick vector (length 0..1).
var touch_vec := Vector2.ZERO
## True after a finger touched the screen; a real mouse click turns it off again (web: touchUI).
var touch_mode := false


## A phone or tablet: the Android app, or the web build opened on Android / iOS. PC-only and web-only things
## (play together, the legal link row, Steam) are hidden there.
static func is_mobile() -> bool:
	return OS.has_feature("mobile") or OS.has_feature("web_android") or OS.has_feature("web_ios")


func _ready() -> void:
	# phones start in touch mode, so the first screen already shows the touch controls, not the keyboard hints
	if is_mobile():
		touch_mode = true
	if is_deck():
		pad_mode = true
	_pad_ui()
	for a in KEYS:
		if not InputMap.has_action(a):
			InputMap.add_action(a, DEADZONE)
		for k in KEYS[a]:
			var e := InputEventKey.new()
			e.physical_keycode = k
			InputMap.action_add_event(a, e)
		var j := InputEventJoypadMotion.new()
		j.axis = AXES[a][0]
		j.axis_value = AXES[a][1]
		InputMap.action_add_event(a, j)
		if PAD_DPAD.has(a):
			var b := InputEventJoypadButton.new()
			b.button_index = PAD_DPAD[a]
			InputMap.action_add_event(a, b)


static func action_name(a: String) -> String:
	match a:
		"move_up": return Data.L3("위로 이동", "Move up", "向上移动")
		"move_left": return Data.L3("왼쪽으로 이동", "Move left", "向左移动")
		"move_down": return Data.L3("아래로 이동", "Move down", "向下移动")
		"move_right": return Data.L3("오른쪽으로 이동", "Move right", "向右移动")
		"skill1": return Data.L3("스킬 1", "Skill 1", "技能1")
		"skill2": return Data.L3("스킬 2", "Skill 2", "技能2")
		"skill3": return Data.L3("스킬 3", "Skill 3", "技能3")
		"skill4": return Data.L3("스킬 4", "Skill 4", "技能4")
		"shop": return Data.L3("상점·말 걸기", "Shop · talk", "商店·交谈")
		"bomb": return Data.L3("폭탄", "Bomb", "炸弹")
		"bag": return Data.L3("가방", "Bag", "背包")
		"class": return Data.L3("직업 창", "Class panel", "职业面板")
		"night": return Data.L3("밤 부르기", "Call night", "呼唤夜晚")
		"orders": return Data.L3("동료 명령", "Companion orders", "同伴指令")
		"fast": return Data.L3("밤 2배속", "Night 2×", "夜晚2倍速")
	return a


## The key of an action as shown in hints ("K", "Equal" → "=").
func key_name(a: String) -> String:
	var k: int = keys.get(a, 0)
	match k:
		KEY_EQUAL: return "="
		KEY_MINUS: return "-"
		KEY_SPACE: return Data.L3("스페이스", "Space", "空格")
		KEY_TAB: return "Tab"
		KEY_SHIFT: return "Shift"
		KEY_CTRL: return "Ctrl"
	return OS.get_keycode_string(k) if k != 0 else "?"


## Which action a pressed key stands for ("" for none).
func action_of_key(k: int) -> String:
	for a in keys:
		if keys[a] == k:
			return a
	return ""


## Binds a key to an action. A key another action had swaps over to it. False for a fixed key.
func set_key(a: String, k: int) -> bool:
	if k in FIXED or not keys.has(a):
		return false
	var other := action_of_key(k)
	if other != "" and other != a:
		keys[other] = keys[a]
	keys[a] = k
	_apply_move_keys()
	return true


func reset_keys() -> void:
	keys = DEF_KEYS.duplicate()
	_apply_move_keys()


func load_keys(d: Dictionary) -> void:
	for a in d:
		if keys.has(a) and int(d[a]) > 0 and not int(d[a]) in FIXED:
			keys[a] = int(d[a])
	_apply_move_keys()


## The move actions: the chosen key plus the arrow key (the pad's stick and D-pad stay).
func _apply_move_keys() -> void:
	var arrow := {"move_up": KEY_UP, "move_down": KEY_DOWN, "move_left": KEY_LEFT, "move_right": KEY_RIGHT}
	for a in arrow:
		if not InputMap.has_action(a):
			continue
		for e in InputMap.action_get_events(a):
			if e is InputEventKey:
				InputMap.action_erase_event(a, e)
		for k in [keys[a], arrow[a]]:
			var e := InputEventKey.new()
			# the default WASD by position (AZERTY keyboards get ZQSD); a chosen key by its letter
			if k == DEF_KEYS[a] or k == arrow[a]:
				e.physical_keycode = k
			else:
				e.keycode = k
			InputMap.action_add_event(a, e)


## A Steam Deck (Steam sets SteamDeck=1 there): the pad is the main input and the screen is small (1280 × 800, 7").
static func is_deck() -> bool:
	return OS.get_environment("SteamDeck") == "1"


func _input(ev: InputEvent) -> void:
	if (ev is InputEventJoypadButton and ev.pressed) or (ev is InputEventJoypadMotion and absf(ev.axis_value) > 0.5):
		set_pad_mode(true)
	elif (ev is InputEventKey and ev.pressed) or (ev is InputEventMouseButton and ev.pressed) or ev is InputEventScreenTouch:
		set_pad_mode(false)


func set_pad_mode(on: bool) -> void:
	if on == pad_mode:
		return
	pad_mode = on
	pad_mode_changed.emit(on)


## The picture of a pad button (null when missing).
static func glyph_tex(button: int) -> Texture2D:
	var n: String = GLYPH.get(button, "")
	if n == "":
		return null
	if not _glyphs.has(n):
		var p := "res://assets/ui/pad/%s.png" % n
		_glyphs[n] = load(p) if ResourceLoader.exists(p) else null
	return _glyphs[n]


## The picture of the pad button for one of the game's actions ("skill1", "bag" …).
static func action_glyph(action: String) -> Texture2D:
	return glyph_tex(PAD.get(action, -1))


## "[img=20]res://…/x.png[/img]" for a RichTextLabel.
static func glyph_bb(action: String, px := 20) -> String:
	var n: String = GLYPH.get(PAD.get(action, -1), "")
	return "[img height=%d]res://assets/ui/pad/%s.png[/img]" % [px, n] if n != "" else ""


## Menus with a pad: A presses the focused button, B goes back, the D-pad and the left stick move the focus,
## LB / RB switch tabs where a menu has them. Godot's own ui_* actions have no pad buttons here, so they are added.
func _pad_ui() -> void:
	var add_btn := func(action: String, b: int) -> void:
		for e in InputMap.action_get_events(action):
			if e is InputEventJoypadButton and e.button_index == b:
				return
		var j := InputEventJoypadButton.new()
		j.button_index = b
		InputMap.action_add_event(action, j)
	var add_axis := func(action: String, axis: int, v: float) -> void:
		for e in InputMap.action_get_events(action):
			if e is InputEventJoypadMotion and e.axis == axis and signf(e.axis_value) == signf(v):
				return
		var j := InputEventJoypadMotion.new()
		j.axis = axis
		j.axis_value = v
		InputMap.action_add_event(action, j)
	add_btn.call("ui_accept", JOY_BUTTON_A)
	add_btn.call("ui_cancel", JOY_BUTTON_B)
	add_btn.call("ui_up", JOY_BUTTON_DPAD_UP)
	add_btn.call("ui_down", JOY_BUTTON_DPAD_DOWN)
	add_btn.call("ui_left", JOY_BUTTON_DPAD_LEFT)
	add_btn.call("ui_right", JOY_BUTTON_DPAD_RIGHT)
	add_axis.call("ui_up", JOY_AXIS_LEFT_Y, -1.0)
	add_axis.call("ui_down", JOY_AXIS_LEFT_Y, 1.0)
	add_axis.call("ui_left", JOY_AXIS_LEFT_X, -1.0)
	add_axis.call("ui_right", JOY_AXIS_LEFT_X, 1.0)
	for a in ["ui_up", "ui_down", "ui_left", "ui_right"]:
		InputMap.action_set_deadzone(a, 0.5)


func set_touch_mode(on: bool) -> void:
	if on == touch_mode:
		return
	touch_mode = on
	if not on:
		touch_vec = Vector2.ZERO
	touch_mode_changed.emit(on)


## Movement vector like the web build: summed inputs, normalized only when longer than 1.
func move_vector() -> Vector2:
	var v := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up"))
	v += touch_vec
	if v.length() > 1.0:
		v = v.normalized()
	return v
