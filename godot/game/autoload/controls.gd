## Controls — registers the input actions in code so keys and pad stay in one place,
## and merges the touch joystick in (input.js: keys + joy + pad, normalized only past length 1).
## Pad: left stick and D-pad left/right move; D-pad up/down are kept free (web: up = start night, down = bag).
extends Node

signal touch_mode_changed(on: bool)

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
