## TouchScroll — drag a list with a finger (pick screen, class panel and shops, codex, Ember Altar, difficulty).
## Godot's buttons keep the touch to themselves, so a drag that starts on a button never reached the ScrollContainer
## and phones could only scroll by grabbing the thin bar. This watches touches over the container in _input:
## once a finger has moved 10 px up or down it becomes a scroll, the button under it forgets the press
## (so lifting the finger does not press it), and a flick keeps gliding and slows down (inertia).
class_name TouchScroll
extends Node

const START := 10.0          # px of finger travel before a touch counts as a scroll
const FRICTION := 4.0        # inertia: speed × e^(−4 t)
const MIN_V := 12.0          # px/s below which the glide stops

var sc: ScrollContainer
var dragging := false
var _id := -1
var _p0 := Vector2.ZERO
var _pos := 0.0
var _vel := 0.0
var _t_last := 0
var _btn: BaseButton = null    # the button the finger came down on


static func attach(s: ScrollContainer) -> TouchScroll:
	var t := TouchScroll.new()
	t.sc = s
	s.add_child(t)
	return t


func _input(ev: InputEvent) -> void:
	if sc == null:
		return
	if not sc.is_visible_in_tree():
		_id = -1
		dragging = false
		_vel = 0.0
		return
	if ev is InputEventScreenTouch:
		if ev.pressed:
			if _id == -1 and sc.get_global_rect().has_point(ev.position):
				_btn = _button_at(ev.position)
				_id = ev.index
				_p0 = ev.position
				_pos = sc.scroll_vertical
				_vel = 0.0
				_t_last = Time.get_ticks_msec()
				dragging = false
		elif ev.index == _id:
			_id = -1
			if dragging:
				# a finger that stopped before lifting does not fling
				if Time.get_ticks_msec() - _t_last > 100:
					_vel = 0.0
				_pos = sc.scroll_vertical
				dragging = false
				get_viewport().set_input_as_handled()
	elif ev is InputEventScreenDrag and ev.index == _id:
		if not dragging and absf(ev.position.y - _p0.y) > START:
			dragging = true
			_cancel_press()
		if dragging:
			var now := Time.get_ticks_msec()
			var dt := maxf(0.001, (now - _t_last) / 1000.0)
			_t_last = now
			_pos = clampf(_pos - ev.relative.y, 0.0, _max())
			sc.scroll_vertical = roundi(_pos)
			_vel = lerpf(_vel, -ev.relative.y / dt, 0.4)
			get_viewport().set_input_as_handled()
	elif ev is InputEventMouseMotion and dragging and ev.device == InputEvent.DEVICE_ID_EMULATION:
		# the mouse copy of the drag must not reach the button (it would count as back inside it)
		get_viewport().set_input_as_handled()


## The button under the finger already took the press: switching it off for a moment forgets that press,
## so lifting the finger after the scroll is not a click (whatever order the touch and its mouse copy come in).
func _cancel_press() -> void:
	if _btn and is_instance_valid(_btn) and not _btn.disabled:
		_btn.disabled = true
		_btn.set_deferred("disabled", false)
	_btn = null


func _button_at(p: Vector2) -> BaseButton:
	for n in sc.find_children("*", "BaseButton", true, false):
		var b := n as BaseButton
		if b.is_visible_in_tree() and b.get_global_rect().has_point(p):
			return b
	return null


func _max() -> float:
	var vb := sc.get_v_scroll_bar()
	return maxf(0.0, vb.max_value - vb.page) if vb else 0.0


func _process(dt: float) -> void:
	if dragging or _id != -1 or absf(_vel) < MIN_V or sc == null:
		return
	var before := sc.scroll_vertical
	_pos = clampf(_pos + _vel * dt, 0.0, _max())
	sc.scroll_vertical = roundi(_pos)
	_vel *= exp(-FRICTION * dt)
	if sc.scroll_vertical == before and (_pos <= 0.0 or _pos >= _max()):
		_vel = 0.0
