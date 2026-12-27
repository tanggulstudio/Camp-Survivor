## TouchUI — phone controls, laid out so the game keeps most of the screen (portrait, landscape, an unfolded Fold):
## - Joystick: hidden until a finger lands in the move zone (the left half, below the round card, never in the
##   skill zone); it comes up right there (ring 56 px, knob 20 px) and is held clear of the skill zone. Lifting that
##   finger stops the hero. Only one finger steers at a time.
## - Skills, bottom right like a mobile action game: one big R (72 px) and a fan of small buttons (54 px) round it
##   for T · C · V and the bomb. A skill not learned yet (T before Lv 3, C before the 2nd promotion, V before the 3rd)
##   is hidden; the bomb shows while you hold bombs. Cooldown: the button darkens from the top and shows the seconds.
## - Shop · Class · Bag: three small 40 px icons in a row under the resources, top right.
## - Every finger is tracked by its index, so you can steer and press buttons together.
## - Hidden on PC; the first touch shows it, a real mouse click hides it again.
## Sizes are in logical (CSS-like) pixels; main.gd sets the window's content scale to the screen's pixel ratio.
## Positions come from the current size every frame, so folding or rotating a phone keeps everything in place.
class_name TouchUI
extends Control

signal skill_pressed(slot: int)
signal bomb_pressed()
signal small_pressed(id: String)

const START_DRAG := 14.0
const JOY_R := 56.0
const KNOB_R := 20.0
const KEYS := ["R", "T", "C", "V"]
const BTN := 72.0          # the big R
const SBTN := 54.0         # T · C · V · bomb
const FAN_R := 100.0       # their distance from R's centre
## fan angles (degrees, 180 = left of R, 270 = straight up): T, C, V, bomb
const FAN := [166.0, 200.0, 234.0, 268.0]
const RIGHT := 16.0        # R's gap from the right edge
const BOTTOM := 24.0       # R's gap from the bottom edge
const STACK := 176.0       # height of the skill fan above BOTTOM (toasts and the story box keep above it)
const GAP := 8.0
const ICON := 40.0         # the small Shop · Class · Bag icons
const ICON_GAP := 6.0
const TOP := 44.0          # their row's top (under the resources)
const SMALL := ["shop", "class", "bag"]
const INK := Color("#f0eedf")

var _ptrs := {}            # touch index -> {p0, moved, btn}
var _joy_id := -1
var _joy_base := Vector2.ZERO
var _held := {}            # button slot -> touch index
var cooldown: Callable     # slot -> 0..1 of the cooldown left
var cd_left: Callable      # slot -> seconds of the cooldown left
var locked: Callable       # slot -> true while the skill is not learned yet
var blocked: Callable      # true while a menu (pick screen, class panel, big map) takes the touches
var bombs: Callable        # how many bombs are left (the bomb button shows when > 0)
var small_on: Callable     # true while the small buttons are offered (a class is chosen)
var face_tex: Callable     # the hero's round portrait for the Class icon
var skill_of: Callable     # slot -> skill id (its picture)
var _was := [false, false, false, false]
var _ready_at := [-9999, -9999, -9999, -9999]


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
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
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


# ---------- zones ----------

## The skill fan's box (R, the fan and a margin): no joystick starts here.
func skill_zone() -> Rect2:
	var top := size.y - BOTTOM - STACK - GAP
	var left := button_center(0).x - FAN_R - SBTN / 2.0 - GAP
	return Rect2(left, top, size.x - left, size.y - top)


## Where a finger brings up the joystick: the left half below the round card, outside the skill zone.
func move_zone_has(p: Vector2) -> bool:
	return p.x < size.x * 0.5 and p.y > minf(size.y * 0.35, 120.0) and not skill_zone().has_point(p)


## The Shop · Class · Bag icons' box (top right), for the HUD to lay out round it.
func icons_rect() -> Rect2:
	var r0 := small_rect(0)
	return Rect2(r0.position, Vector2(small_rect(SMALL.size() - 1).end.x - r0.position.x, ICON))


# ---------- buttons ----------

## Centre of skill button `slot`: 0 = R (big, bottom right), 1..3 = T · C · V in the fan.
func button_center(slot: int) -> Vector2:
	var c := Vector2(size.x - RIGHT - BTN / 2.0, size.y - BOTTOM - BTN / 2.0)
	if slot == 0:
		return c
	return c + Vector2.from_angle(deg_to_rad(FAN[slot - 1])) * FAN_R


func button_r(slot: int) -> float:
	return (BTN if slot == 0 else SBTN) / 2.0


## The bomb sits at the end of the fan, straight above R.
func bomb_center() -> Vector2:
	return button_center(0) + Vector2.from_angle(deg_to_rad(FAN[3])) * FAN_R


func shown(slot: int) -> bool:
	return slot == 0 or not (locked.is_valid() and locked.call(slot))


## Rect of small icon k (0 Shop, 1 Class, 2 Bag): a row at the top right, under the resources.
func small_rect(k: int) -> Rect2:
	var n := SMALL.size()
	var x0 := size.x - RIGHT - n * ICON - (n - 1) * ICON_GAP
	return Rect2(x0 + k * (ICON + ICON_GAP), TOP, ICON, ICON)


func has_small() -> bool:
	return small_on.is_valid() and small_on.call()


func has_bomb() -> bool:
	return bombs.is_valid() and int(bombs.call()) > 0


func button_at(pos: Vector2) -> int:
	if not visible:
		return -1
	for i in KEYS.size():
		if shown(i) and pos.distance_to(button_center(i)) <= button_r(i) + 4.0:
			return i
	if has_bomb() and pos.distance_to(bomb_center()) <= SBTN / 2.0 + 4.0:
		return 4
	if has_small():
		for k in SMALL.size():
			if small_rect(k).grow(3.0).has_point(pos):
				return 5 + k
	return -1


# ---------- fingers ----------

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
	elif move_zone_has(pos) and _joy_id < 0:
		# the stick comes up under the finger, held clear of the skill zone and the screen edges
		_ptrs[id]["moved"] = true
		_joy_id = id
		_joy_base = _clamp_base(pos)
		Controls.touch_vec = Vector2.ZERO
	queue_redraw()


func _clamp_base(p: Vector2) -> Vector2:
	var m := JOY_R + 6.0
	var x_max := minf(size.x - m, skill_zone().position.x - m)
	return Vector2(clampf(p.x, m, maxf(m, x_max)), clampf(p.y, m, size.y - m))


func _drag(id: int, pos: Vector2) -> void:
	var p = _ptrs.get(id)
	if p == null or p["btn"] >= 0 or _joy_id != id:
		return
	var d: Vector2 = pos - _joy_base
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


# ---------- drawing ----------

func _round_btn(c: Vector2, r: float, on: bool, tex: Texture2D, cdf: float, secs: float) -> void:
	var k := 0.94 if on else 1.0
	if on:
		draw_circle(c, r + 5.0, Color(1.0, 0.82, 0.45, 0.35))
	UiKit.medal(self, c, r * k, tex, cdf, secs)


func _draw() -> void:
	for i in KEYS.size():
		if not shown(i):
			continue
		var cdf: float = cooldown.call(i) if cooldown.is_valid() else 0.0
		var secs: float = cd_left.call(i) if cd_left.is_valid() else 0.0
		var c := button_center(i)
		var was: bool = _was[i]
		if was and cdf <= 0.0:
			_ready_at[i] = Time.get_ticks_msec()
		_was[i] = cdf > 0.0
		var pop := maxf(0.0, 1.0 - (Time.get_ticks_msec() - int(_ready_at[i])) / 350.0)
		if pop > 0.0:
			draw_circle(c, button_r(i) * (1.1 + 0.4 * (1.0 - pop)), Color(1.0, 0.86, 0.5, 0.55 * pop))
		_round_btn(c, button_r(i) * (1.0 + 0.1 * pop), _held.has(i), UiKit.skill(skill_of.call(i)) if skill_of.is_valid() else null, cdf, secs)
	if has_bomb():
		_round_btn(bomb_center(), SBTN / 2.0, _held.has(4), UiKit.tex("ic/bomb"), 0.0, 0.0)
		UiKit.text(self, bomb_center() + Vector2(SBTN / 2.0 - 2.0, -SBTN / 2.0 + 12.0), "%d" % int(bombs.call()), 15, UiKit.GOLD, 1.0, 5)
	if has_small():
		var tex := [UiKit.tex("ic/shop"), face_tex.call() if face_tex.is_valid() else UiKit.tex("ic/cls"), UiKit.tex("ic/bag")]
		for k in SMALL.size():
			var r := small_rect(k)
			_round_btn(r.get_center(), ICON / 2.0, _held.has(5 + k), tex[k], 0.0, 0.0)
	# the joystick only while a finger steers
	if _joy_id >= 0:
		draw_circle(_joy_base, JOY_R, Color(0.03, 0.02, 0.01, 0.30))
		draw_arc(_joy_base, JOY_R, 0.0, TAU, 48, Color(0.03, 0.02, 0.01, 0.6), 5.0, true)
		draw_arc(_joy_base, JOY_R, 0.0, TAU, 48, Color(UiKit.BRASS, 0.9), 2.5, true)
		var v := Controls.touch_vec
		if v.length() > 0.2:
			draw_arc(_joy_base, JOY_R, v.angle() - 0.45, v.angle() + 0.45, 16, Color("#ffe0a0"), 5.0, true)
		var k := _joy_base + v * JOY_R
		draw_circle(k + Vector2(0, 2), KNOB_R + 1.0, Color(0, 0, 0, 0.4))
		draw_circle(k, KNOB_R, Color("#8a6434"))
		draw_circle(k + Vector2(-1, -2), KNOB_R - 3.5, Color("#c79a5a"))
		draw_circle(k + Vector2(-3, -5), KNOB_R * 0.42, Color(1, 0.95, 0.8, 0.45))
