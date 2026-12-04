## TouchUI — phone controls, following the web Defense build (input.js pointer handlers, art.js joystick, .abil buttons).
## - A finger on the left half of the screen brings the joystick up right there (ring 56 px, knob 20 px); on the
##   right half a drag past 14 px does the same. Lifting that finger stops the hero. Only one finger steers at a time.
## - Three small buttons (Shop · Class · Bag) sit in a row over the first three skill buttons, the bomb over the last.
## - Four round skill buttons (R·T·C·V) sit bottom-right and cast the class skills; a dark sweep shows the cooldown,
##   locked slots are dimmed.
## - Every finger is tracked by its index, so you can steer and press buttons together.
## - Hidden on PC; the first touch shows it, a real mouse click hides it again.
## Sizes are in logical (CSS-like) pixels; main.gd sets the window's content scale to the screen's pixel ratio.
## Positions come from the current size every frame, so folding or rotating a phone keeps everything in place.
class_name TouchUI
extends Control

signal skill_pressed(slot: int)

const START_DRAG := 14.0
const JOY_R := 56.0
const KNOB_R := 20.0
const KEYS := ["R", "T", "C", "V"]
const BTN := 60.0          # finger-sized (web .ab was 52)
const GAP := 8.0           # .abil gap
const RIGHT := 16.0        # .abil right
const BOTTOM := 98.0       # .abil bottom
const SMALL_H := 40.0      # the Shop · Class · Bag row
const STACK := BTN + GAP + SMALL_H   # height of the whole touch block above BOTTOM
const SMALL := ["shop", "class", "bag"]
const INK := Color("#f0eedf")
const PANEL := Color(14 / 255.0, 22 / 255.0, 16 / 255.0, 0.84)
const EDGE := Color(1.0, 210 / 255.0, 122 / 255.0, 0.45)

var _ptrs := {}            # touch index -> {p0, moved, btn}
var _joy_id := -1
var _joy_base := Vector2.ZERO
var _held := {}            # button slot -> touch index
var cooldown: Callable     # slot -> 0..1 of the cooldown left
var locked: Callable       # slot -> true while the skill is not learned yet
var blocked: Callable      # true while a menu (pick screen, class panel) takes the touches
var bombs: Callable        # how many bombs are left (the bomb button shows when > 0)
signal bomb_pressed()
signal small_pressed(id: String)
var small_on: Callable     # true while the small buttons are offered (a class is chosen)


func _process(_dt: float) -> void:
	if blocked.is_valid() and blocked.call():
		if not _ptrs.is_empty():
			_reset()
		if self_modulate.a > 0.0:
			self_modulate.a = 0.0
		return
	self_modulate.a = 1.0
	if visible:
		queue_redraw()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = Controls.touch_mode
	Controls.touch_mode_changed.connect(func(on): visible = on; queue_redraw())
	# under a CanvasLayer anchors have no parent rect to follow, so size to the screen by hand
	get_viewport().size_changed.connect(_fit)
	_fit()


func _fit() -> void:
	position = Vector2.ZERO
	size = get_viewport().get_visible_rect().size
	queue_redraw()


func _input(ev: InputEvent) -> void:
	if blocked.is_valid() and blocked.call():
		if ev is InputEventScreenTouch:
			Controls.set_touch_mode(true)
		return
	if ev is InputEventScreenTouch:

		Controls.set_touch_mode(true)
		if ev.pressed:
			_press(ev.index, ev.position)
		else:
			_release(ev.index)
	elif ev is InputEventScreenDrag:
		_drag(ev.index, ev.position)
	elif ev is InputEventMouseButton and ev.pressed and ev.device != InputEvent.DEVICE_ID_EMULATION:
		Controls.set_touch_mode(false)
		_reset()


func _press(id: int, pos: Vector2) -> void:
	var b := button_at(pos)
	_ptrs[id] = {"p0": pos, "moved": false, "btn": b}
	if b >= 0:
		_held[b] = id
		if b == 4:
			bomb_pressed.emit()
		elif b >= 5:
			small_pressed.emit(SMALL[b - 5])
		else:
			skill_pressed.emit(b)
		get_viewport().set_input_as_handled()
	elif pos.x < size.x * 0.5 and _joy_id < 0:
		# left half: the stick comes up under the finger at once
		_ptrs[id]["moved"] = true
		_joy_id = id
		_joy_base = pos
		Controls.touch_vec = Vector2.ZERO
	queue_redraw()


func _drag(id: int, pos: Vector2) -> void:
	var p = _ptrs.get(id)
	if p == null or p["btn"] >= 0:
		return
	var d: Vector2 = pos - p["p0"]
	if not p["moved"] and d.length() > START_DRAG and _joy_id < 0:
		p["moved"] = true
		_joy_id = id
		_joy_base = p["p0"]
	if _joy_id == id:
		var m := d.length()
		Controls.touch_vec = d / m * minf(1.0, m / JOY_R) if m > 0.0 else Vector2.ZERO
		queue_redraw()


func _release(id: int) -> void:
	var p = _ptrs.get(id)
	_ptrs.erase(id)
	if p != null and p["btn"] >= 0:
		_held.erase(p["btn"])
	if _joy_id == id:
		_joy_id = -1
		Controls.touch_vec = Vector2.ZERO
	queue_redraw()


func _reset() -> void:
	_ptrs.clear()
	_held.clear()
	_joy_id = -1
	Controls.touch_vec = Vector2.ZERO
	queue_redraw()


## Centre of skill button `slot` (0..3, left to right) for the current screen size.
func button_center(slot: int) -> Vector2:
	var right_edge := size.x - RIGHT
	var x := right_edge - (KEYS.size() - slot) * BTN - (KEYS.size() - 1 - slot) * GAP + BTN / 2.0
	return Vector2(x, size.y - BOTTOM - BTN / 2.0)


## The bomb button (slot 4) sits above the rightmost skill button.
func bomb_center() -> Vector2:
	return button_center(KEYS.size() - 1) + Vector2(0, -BTN - GAP - 4.0)


## Rect of small button k (0 Shop, 1 Class, 2 Bag): a row over skill buttons R·T·C.
func small_rect(k: int) -> Rect2:
	var l := button_center(0).x - BTN / 2.0
	var r := button_center(2).x + BTN / 2.0
	var w := (r - l - 2.0 * 6.0) / 3.0
	var y := button_center(0).y - BTN / 2.0 - GAP - SMALL_H
	return Rect2(l + k * (w + 6.0), y, w, SMALL_H)


func has_small() -> bool:
	return small_on.is_valid() and small_on.call()


func has_bomb() -> bool:
	return bombs.is_valid() and int(bombs.call()) > 0


func button_at(pos: Vector2) -> int:
	if not visible:
		return -1
	for i in KEYS.size():
		if pos.distance_to(button_center(i)) <= BTN / 2.0 + 4.0:
			return i
	if has_bomb() and pos.distance_to(bomb_center()) <= BTN * 0.42 + 4.0:
		return 4
	if has_small():
		for k in SMALL.size():
			if small_rect(k).grow(3.0).has_point(pos):
				return 5 + k
	return -1


func _draw() -> void:
	var font := get_theme_default_font()
	for i in KEYS.size():
		var c := button_center(i)
		var on := _held.has(i)
		draw_circle(c, BTN / 2.0, PANEL.lightened(0.25) if on else PANEL)
		draw_arc(c, BTN / 2.0, 0.0, TAU, 40, Color(EDGE, 0.9) if on else EDGE, 1.5, true)
		var off: bool = locked.is_valid() and locked.call(i)
		var cdf: float = cooldown.call(i) if cooldown.is_valid() else 0.0
		# a sliver of a pie has no area to fill (the triangulation fails), so skip the last 1 %
		if cdf > 0.01:
			var pts := PackedVector2Array([c])
			for k in 25:
				pts.append(c + Vector2.from_angle(-PI / 2.0 + TAU * cdf * k / 24.0) * (BTN / 2.0 - 1.0))
			draw_colored_polygon(pts, Color(0, 0, 0, 0.55))
		var s := font.get_string_size(KEYS[i], HORIZONTAL_ALIGNMENT_CENTER, -1, 18)
		draw_string(font, c + Vector2(-s.x / 2.0, 6.0), KEYS[i], HORIZONTAL_ALIGNMENT_CENTER, -1, 18, Color(INK, 0.3 if off else 0.85))

	if has_bomb():
		var c := bomb_center()
		var r := BTN * 0.42
		draw_circle(c, r, PANEL.lightened(0.25) if _held.has(4) else PANEL)
		draw_arc(c, r, 0.0, TAU, 36, Color("#ff9a5a"), 1.5, true)
		var t := "X %d" % int(bombs.call())
		var ts := font.get_string_size(t, HORIZONTAL_ALIGNMENT_CENTER, -1, 14)
		draw_string(font, c + Vector2(-ts.x / 2.0, 5.0), t, HORIZONTAL_ALIGNMENT_CENTER, -1, 14, Color("#ffd2a0"))
	if has_small():
		var names := [Data.L3("상점", "Shop", "商店"), Data.L3("직업", "Class", "职业"), Data.L3("가방", "Bag", "背包")]
		for k in SMALL.size():
			var r := small_rect(k)
			draw_rect(r, PANEL.lightened(0.25) if _held.has(5 + k) else PANEL)
			draw_rect(r, EDGE, false, 1.5)
			var ts := font.get_string_size(names[k], HORIZONTAL_ALIGNMENT_CENTER, -1, 15)
			draw_string(font, r.get_center() + Vector2(-ts.x / 2.0, 5.0), names[k], HORIZONTAL_ALIGNMENT_CENTER, -1, 15, Color(INK, 0.9))
	# the joystick: a faint ring bottom-left shows where to steer; a finger anywhere on the left side brings it there
	if _joy_id < 0:
		var home := Vector2(24.0 + JOY_R, size.y - BOTTOM - JOY_R + BTN / 2.0)
		draw_arc(home, JOY_R, 0.0, TAU, 48, Color(INK, 0.18), 2.0, true)
		draw_circle(home, KNOB_R, Color(INK, 0.15))
	if _joy_id >= 0:
		draw_arc(_joy_base, JOY_R, 0.0, TAU, 48, Color(INK, 0.5), 2.0, true)
		draw_circle(_joy_base + Controls.touch_vec * JOY_R, KNOB_R, Color(INK, 0.75))
