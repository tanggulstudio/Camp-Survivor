## Motion — makes one still picture look alive (hero and companions; monsters have their own styles in enemy.gd).
## - Turning: no instant flip. The picture narrows to a sliver and opens the other way over 0.15 s.
## - Walking: the step phase follows the real distance moved, so the bounce matches the speed; a side sway,
##   a small squash when a foot lands, a lean into the direction of travel.
## - Standing: a slow breath. Running: a puff of dust at the feet now and then. Dashing (much faster than
##   walking, e.g. Charge): afterimages along the path.
## The owner calls step() every frame, then draws with off / rot / sx / sy / shadow.
class_name Motion
extends RefCounted

const TURN := 0.15
var flip := 1.0          # current horizontal scale sign (passes through 0 while turning)
var want := 1.0
var ph := 0.0            # step phase (radians)
var mv := 0.0            # 0 standing … 1 walking, smoothed
var vx := 0.0            # smoothed horizontal speed (px/s), for the lean
var spd := 0.0           # smoothed speed (px/s)
var last := Vector2.INF
var dust_t := 0.0
var trail: Array = []    # [{p, a}] afterimages while dashing
var t := 0.0
# results for drawing
var off := Vector2.ZERO
var rot := 0.0
var sx := 1.0
var sy := 1.0
var shadow := 1.0


func step(pos: Vector2, dt: float, face_dir: float, walk_spd: float, fx: Node = null, seed := 0.0) -> void:
	t += dt
	if last == Vector2.INF:
		last = pos
	var d := pos - last
	last = pos
	var sp := d.length() / maxf(dt, 0.001)
	if sp > 3000.0:          # a teleport (respawn, rescue) is not a dash
		sp = 0.0
	spd = lerpf(spd, sp, 1.0 - exp(-14.0 * dt))
	vx = lerpf(vx, d.x / maxf(dt, 0.001) if sp > 0.0 else 0.0, 1.0 - exp(-10.0 * dt))
	mv = move_toward(mv, 1.0 if spd > 12.0 else 0.0, dt * 6.0)
	ph += d.length() * 0.2 if sp > 0.0 else 0.0
	# turning: flip slides from one side to the other in TURN seconds, flattening on the way
	want = face_dir
	flip = move_toward(flip, want, dt * 2.0 / TURN)
	var a := absf(sin(ph))
	var land := mv * maxf(0.0, 1.0 - a * 3.0) * 0.07
	var bob := mv * a * 3.2
	var breath := (1.0 - mv) * sin(t * 2.4 + seed) * 0.022
	sx = flip * (1.0 + land - breath * 0.5)
	if absf(sx) < 0.06:
		sx = 0.06 * signf(want)
	sy = 1.0 - land + breath
	rot = mv * sin(ph) * 0.07 + clampf(vx / maxf(1.0, walk_spd), -1.0, 1.0) * 0.1
	off = Vector2(0, -bob)
	shadow = 1.0 - minf(0.4, bob / 12.0)
	# dust while running, afterimages while dashing
	if fx != null and mv > 0.6 and spd > walk_spd * 0.6:
		dust_t -= dt
		if dust_t <= 0.0:
			dust_t = 0.22
			fx.smoke(pos + Vector2(-signf(vx) * 6.0, 12), 1, Color(0.72, 0.64, 0.5))
	if spd > walk_spd * 1.7:
		trail.push_front({"p": pos, "a": 0.4})
		if trail.size() > 5:
			trail.pop_back()
	for g in trail:
		g["a"] -= dt * 2.2
	while not trail.is_empty() and trail[-1]["a"] <= 0.0:
		trail.pop_back()
