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
const PAD := {
	"skill1": JOY_BUTTON_X, "skill2": JOY_BUTTON_Y, "skill3": JOY_BUTTON_LEFT_SHOULDER, "skill4": JOY_BUTTON_RIGHT_STICK,
	"shop": JOY_BUTTON_A, "bomb": JOY_BUTTON_B, "night": JOY_BUTTON_DPAD_UP, "bag": JOY_BUTTON_DPAD_DOWN,
	"class": JOY_BUTTON_BACK, "orders": JOY_BUTTON_RIGHT_SHOULDER, "settings": JOY_BUTTON_START, "fast": JOY_BUTTON_LEFT_STICK,
}
const GLYPH := {
	JOY_BUTTON_A: "a", JOY_BUTTON_B: "b", JOY_BUTTON_X: "x", JOY_BUTTON_Y: "y", JOY_BUTTON_LEFT_SHOULDER: "lb",
	JOY_BUTTON_RIGHT_SHOULDER: "rb", JOY_BUTTON_LEFT_STICK: "ls", JOY_BUTTON_RIGHT_STICK: "rs", JOY_BUTTON_DPAD_UP: "dpad_up",
	JOY_BUTTON_DPAD_DOWN: "dpad_down", JOY_BUTTON_DPAD_LEFT: "dpad_left", JOY_BUTTON_DPAD_RIGHT: "dpad_right",
	JOY_BUTTON_START: "start", JOY_BUTTON_BACK: "select",
}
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
