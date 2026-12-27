## Motion — how a figure on two legs carries itself (hero, friends, companions; monsters keep their own in enemy.gd):
## - Turning: `face` slides from one side to the other in TURN seconds; the puppet folds round its upright axis.
## - Walking: the step phase follows the real distance moved, so feet do not skate; walking backwards while aiming
##   runs the steps in reverse. The body leans into speed-ups and trails its cloth behind (`wind`).
## - Running: a puff of dust under a landing foot. Dashing (much faster than walking): afterimages along the path.
## The owner calls step() every frame, then apply() fills a puppet.
class_name Motion
extends RefCounted

const TURN := 0.16
var flip := 1.0          # −1 left … 1 right, linear
var want := 1.0
var hurry := 0.0         # > 0: an attack needs the turn done now
var ph := 0.0            # step phase (radians); one full turn = two steps
var mv := 0.0            # 0 standing … 1 walking, smoothed
var vx := 0.0            # smoothed horizontal speed (px/s)
var vy := 0.0
var spd := 0.0           # smoothed speed (px/s)
var lean := 0.0
var wind := 0.0
var land := 0.0          # a small squash when a dash or a fall ends
var last := Vector2.INF
var foot := false
var trail: Array = []    # [{p, a}] afterimages while dashing
var t := 0.0


func step(pos: Vector2, dt: float, face_dir: float, walk_spd: float, fx: Node = null, _seed := 0.0) -> void:
	t += dt
	if last == Vector2.INF:
		last = pos
	var d := pos - last
	last = pos
	var sp := d.length() / maxf(dt, 0.001)
	if sp > 3000.0:          # a teleport (respawn, rescue) is not a dash
		sp = 0.0
		d = Vector2.ZERO
	var v := d / maxf(dt, 0.001)
	var was := spd
	spd = lerpf(spd, sp, 1.0 - exp(-14.0 * dt))
	vx = lerpf(vx, v.x, 1.0 - exp(-10.0 * dt))
	vy = lerpf(vy, v.y, 1.0 - exp(-10.0 * dt))
	mv = move_toward(mv, 1.0 if spd > 12.0 else 0.0, dt * 7.0)
	want = face_dir
	hurry = maxf(0.0, hurry - dt)
	flip = move_toward(flip, want, dt * 2.0 / (TURN * (0.45 if hurry > 0.0 else 1.0)))
	# forward along the way he looks; backwards when he backs off from what he is aiming at
	var back := vx * want < -20.0 and absf(vx) > absf(vy) * 0.6
	ph += d.length() * 0.165 * (-1.0 if back else 1.0)
	if mv < 0.05:
		ph = 0.0
	var k := clampf(vx * want / maxf(1.0, walk_spd), -1.3, 1.3)
	lean = lerpf(lean, k * 0.13, 1.0 - exp(-9.0 * dt))
	wind = lerpf(wind, -minf(1.6, spd / maxf(1.0, walk_spd)) * (0.55 + 0.45 * maxf(0.0, k)), 1.0 - exp(-7.0 * dt))
	if was > walk_spd * 1.6 and spd < was - 60.0 and spd < walk_spd * 1.6:
		land = 1.0
	land = move_toward(land, 0.0, dt * 5.0)
	# dust under a landing foot, afterimages while dashing
	var f := sin(ph) >= 0.0
	if f != foot:
		foot = f
		if fx != null and mv > 0.6 and spd > walk_spd * 0.6:
			fx.puff(pos + Vector2(-signf(vx) * 5.0, 13))
	if spd > walk_spd * 1.7:
		trail.push_front({"p": pos, "a": 0.4})
		if trail.size() > 5:
			trail.pop_back()
	for g in trail:
		g["a"] -= dt * 2.2
	while not trail.is_empty() and trail[-1]["a"] <= 0.0:
		trail.pop_back()


## The eased facing for the puppet: quick through the middle, soft at both ends.
func facing() -> float:
	return sin(flip * PI / 2.0)


## Fills a puppet: turn, steps, lean, cloth, and the attack on top (strike.gd). aim = the attack's direction.
func apply(p: Puppet, st: Strike, aim: float, hurt := 0.0) -> void:
	var pz := st.pose() if st else {"f": 0.0, "up": 0.0, "rot": 0.0, "sx": 1.0, "sy": 1.0}
	var fw := Vector2.from_angle(aim) * float(pz["f"])
	var side := signf(flip) if flip != 0.0 else 1.0
	p.face = facing()
	p.phase = ph
	p.walk = mv
	p.lean = lean + float(pz["rot"]) * 0.8 - hurt * 0.22
	p.wind = wind + float(pz["f"]) * 0.05
	p.lift = Vector2(fw.x - side * hurt * 3.0, fw.y * 0.5 - float(pz["up"]))
	p.sx = float(pz["sx"]) * (1.0 + land * 0.12)
	p.sy = float(pz["sy"]) * (1.0 - land * 0.12)
	p.rot = 0.0
	var l: Array = st.limbs(p.rig, aim) if st else [0.0, 0.0, 0.0, 0.0]
	# arms swing against the legs while walking
	var sw := sin(ph) * mv
	p.arm = float(l[0]) + sw * 0.16 + (1.0 - mv) * sin(t * 1.9) * 0.025
	p.off = float(l[1]) - sw * 0.20 - (1.0 - mv) * sin(t * 1.9 + 0.7) * 0.03
	p.head = float(l[2]) - hurt * 0.25
	p.twist = float(l[3]) + sw * 0.14
