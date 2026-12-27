## Strike — the three beats of one attack, shared by the hero, companions and monsters:
##   wind-up (0.08 s: lean back, squashed) → swing (0.1 s: turn and lunge toward the target, stretched sideways;
##   the hit lands at its start) → follow-through (0.15 s: spring back past rest and settle).
## At fast attack speeds all three shrink together (scale_for), so the motion never gets cut off.
## Styles change the shape of the motion: melee · bow (draw back, recoil on release) · magic (raise up, then
## cast forward) · throw (a big arm whip) · claw (a deep lunge) · note (a pulse).
## The class → style table lives here too, with the colours of each class's effects.
class_name Strike
extends RefCounted

const W := 0.10
const S := 0.10
const R := 0.20
const FULL := W + S + R

## class id -> attack style
const STYLE := {
	"warrior": "melee", "berserker": "melee", "engineer": "melee", "goldking": "throw",
	"archer": "bow",
	"assassin": "throw", "shadow": "throw", "merchant": "throw", "tamer": "throw",
	"frostmage": "magic", "stormcaller": "magic", "priest": "magic", "summoner": "magic", "ember": "magic",
	"shifter": "magic",
	"beast": "claw",
	"bard": "note",
}
## class id -> effect colour
const COL := {
	"warrior": "#fff4d8", "berserker": "#ff4a3a", "engineer": "#ffd9a0", "goldking": "#ffd23a",
	"archer": "#ffe6a0", "assassin": "#e8ecf8", "shadow": "#b07aff", "merchant": "#ffd23a", "tamer": "#c89a5a",
	"frostmage": "#9fe8ff", "stormcaller": "#ffe86a", "priest": "#fff2b0", "summoner": "#c9a6ff",
	"ember": "#ff8a3a", "shifter": "#8aff9a", "beast": "#ff6a5a", "bard": "#ff9ad8",
}

var el := -1.0          # seconds since this attack started (< 0: idle)
var sc := 1.0           # time scale (1 = 0.4 s in all)
var style := "melee"
var fired := false


## class id -> the picture its shots use (assets/fx/attack), "" for the plain drawn bolt / arrow.
const LOOK := {
	"assassin": "dagger", "shadow": "shadow_dagger", "merchant": "coin", "goldking": "coin",
	"frostmage": "ice_shard", "ember": "fireball", "priest": "holy_orb", "bard": "notes", "archer": "arrow",
}


static func look_of(cls: String) -> String:
	return LOOK.get(cls, "")


static func style_of(cls: String) -> String:
	return STYLE.get(cls, "melee")


static func col_of(cls: String) -> Color:
	return Color(COL.get(cls, "#fff4d8"))


## A full attack fits in 80 % of the time between attacks, never longer than 0.4 s, never under 35 %.
static func scale_for(period: float) -> float:
	return clampf(period * 0.8 / FULL, 0.35, 1.0)


func start(st: String, period: float) -> void:
	style = st
	sc = scale_for(period)
	el = 0.0
	fired = false


func active() -> bool:
	return el >= 0.0


## Seconds from the start to the moment the blow lands (the end of the wind-up).
func windup() -> float:
	return W * sc


## Moves time on. Returns true once, on the frame the blow should land.
func step(dt: float) -> bool:
	if el < 0.0:
		return false
	el += dt
	if el > FULL * sc:
		el = -1.0
		var was := fired
		fired = true
		return not was
	if not fired and el >= W * sc:
		fired = true
		return true
	return false


## {f: px toward the target, up: px lifted, rot: radians toward the facing side, sx, sy} for this moment.
func pose() -> Dictionary:
	var o := {"f": 0.0, "up": 0.0, "rot": 0.0, "sx": 1.0, "sy": 1.0}
	if el < 0.0:
		return o
	var w := W * sc
	var s := S * sc
	var r := R * sc
	var big := 1.4 if style == "claw" else 1.0
	if el < w:
		var u := el / w
		u = u * u * (3.0 - 2.0 * u)
		match style:
			"bow":
				o = {"f": -6.0 * u, "up": 0.0, "rot": -0.08 * u, "sx": 1.0 - 0.06 * u, "sy": 1.0 - 0.1 * u}
			"magic":
				o = {"f": -2.0 * u, "up": 4.0 * u, "rot": -0.05 * u, "sx": 1.0 - 0.06 * u, "sy": 1.0 + 0.1 * u}
			"note":
				o = {"f": 0.0, "up": 2.0 * u, "rot": -0.06 * u, "sx": 1.0 - 0.05 * u, "sy": 1.0 + 0.06 * u}
			"throw":
				o = {"f": -4.0 * u, "up": 0.0, "rot": -0.24 * u, "sx": 1.0 - 0.04 * u, "sy": 1.0 - 0.08 * u}
			_:
				o = {"f": -4.0 * u, "up": 0.0, "rot": -0.15 * u, "sx": 1.0 - 0.04 * u, "sy": 1.0 - 0.08 * u}
	elif el < w + s:
		var u := (el - w) / s
		u = 1.0 - (1.0 - u) * (1.0 - u)
		var st := sin(u * PI)
		match style:
			"bow":
				# the string lets go: a quick kick back, then up straight
				o = {"f": -6.0 - 3.0 * st + 6.0 * u, "up": 0.0, "rot": -0.08 + 0.12 * u, "sx": 1.0 + 0.08 * st, "sy": 1.0 - 0.06 * st}
			"magic":
				o = {"f": -2.0 + 8.0 * u, "up": 4.0 - 4.0 * u, "rot": -0.05 + 0.2 * u, "sx": 1.0 + 0.12 * st, "sy": 1.1 - 0.16 * u}
			"note":
				o = {"f": 2.0 * u, "up": 2.0 - 2.0 * u, "rot": -0.06 + 0.14 * u, "sx": 1.0 + 0.12 * st, "sy": 1.06 - 0.12 * u}
			"throw":
				o = {"f": -4.0 + 12.0 * u, "up": 0.0, "rot": -0.24 + 0.6 * u, "sx": 1.0 + 0.16 * st, "sy": 1.0 - 0.07 * st}
			_:
				o = {"f": (-4.0 + 14.0 * u) * big, "up": 0.0, "rot": -0.15 + 0.42 * u, "sx": 1.0 + 0.18 * st * big, "sy": 1.0 - 0.07 * st}
	else:
		# follow-through: a damped spring back to rest
		var u := clampf((el - w - s) / r, 0.0, 1.0)
		var k := (1.0 - u) * (1.0 - u)
		var wob := cos(u * PI * 2.5)
		var f0 := 2.0 if style == "bow" else 6.0 if style in ["magic", "note"] else 8.0 if style == "throw" else 10.0 * big
		var r0 := 0.06 if style == "bow" else 0.15 if style in ["magic", "note"] else 0.36 if style == "throw" else 0.27
		o = {"f": f0 * k * wob, "up": 0.0, "rot": r0 * k * wob, "sx": 1.0 + 0.1 * k * wob, "sy": 1.0 - 0.06 * k * wob}
	return o


# ---------- arms ----------

## Where each arm swings to and from: [raised, struck, back to rest] turned from the rest angle `th` (radians, y down).
## A blade hanging down behind goes up over the shoulder, down in front and on round to where it started; one held in
## front is lifted back and brought down.
static func _way(th: float, st: String) -> Array:
	var g := rad_to_deg(th)
	if g > 60.0 or g < -115.0:                # behind or hanging
		if g < 0.0:
			g += 360.0
		var a := 252.0 - g
		var b := 392.0 - g
		return [deg_to_rad(a), deg_to_rad(b), TAU if a > 75.0 else 0.0]
	return [deg_to_rad(minf(-102.0 - g, -40.0)), deg_to_rad(clampf(48.0 - g, 30.0, 112.0)), 0.0]


## [weapon arm, other arm, head, twist] for this moment of the attack.
func limbs(r: Puppet.Rig, aim: float) -> Array:
	if el < 0.0 or r == null:
		return [0.0, 0.0, 0.0, 0.0]
	if r.kind == 3:                                         # the mimic snaps its lid
		return [_beat([-1.0, 0.08, 0.0], el), 0.0, 0.0, _beat([-0.2, 0.3, 0.0], el)]
	if r.key == "en/scorp":                                 # the sting comes over the top
		return [_beat([-0.45, 0.5, 0.0], el), _beat([-0.3, 0.35, 0.0], el), 0.0, _beat([-0.2, 0.25, 0.0], el)]
	if r.key in ["en/hydra", "en/dragon"]:
		return [_beat([-0.3, 0.42, 0.0], el), 0.0, _beat([-0.28, 0.34, 0.0], el), _beat([-0.2, 0.3, 0.0], el)]
	if not r.has0:                                          # no arms to speak of: rear back, then bite
		return [0.0, 0.0, _beat([-0.32, 0.36, 0.0], el), _beat([-0.3, 0.35, 0.0], el)]
	var pitch := asin(clampf(sin(aim), -1.0, 1.0))          # up or down to the target
	var a0 := [0.0, 0.0, 0.0]
	var a1 := [0.0, 0.0, 0.0]
	match style:
		"bow":
			# the bow comes up toward the target, the string hand pulls back, lets go, both drop
			var up := clampf(pitch * 0.7 - 0.32, -1.0, 0.7)
			a0 = [up, up - 0.16, 0.0]
			a1 = [0.75, -0.25, 0.0]
		"magic":
			var g := rad_to_deg(r.rest0)
			if g > 40.0 and g < 175.0:
				# bare hands: thrown forward from the hip
				a0 = [0.5, -r.rest0 + 0.1, 0.0]
				a1 = [-0.7, clampf(-r.rest1 - 0.3, -2.2, -0.6) if r.rest1 > 0.0 else -0.6, 0.0]
			elif g <= -90.0 or g >= 175.0:
				a0 = [-0.30, 1.05, 0.0]
				a1 = [-0.5, 0.35, 0.0]
			else:
				a0 = [-0.62, 0.55, 0.0]
				a1 = [0.4, -0.3, 0.0]
		"note":
			var s := sin(el / maxf(0.01, sc) * 48.0) * 0.42 * (1.0 - clampf(el / (FULL * sc), 0.0, 1.0))
			return [s, 0.0, sin(el * 30.0) * 0.12, s * 0.4]
		"claw":
			a0 = _way(r.rest0, style)
			a1 = _way(r.rest1, style)
		"slam":
			a0 = _way(r.rest0, style)
			a1 = _way(r.rest1, style)
		_:
			a0 = _way(r.rest0, style)
			# the other arm goes back for balance as the blow lands
			a1 = [-0.28, 0.42, 0.0]
	var k0 := _beat(a0, el)
	var k1 := _beat(a1, el - (0.05 * sc if style == "claw" else 0.0))
	var tw := _beat([-0.48, 0.56, 0.0], el)
	var hd := _beat([-0.10, 0.13, 0.0], el)
	if style == "bow":
		tw *= 0.35
	return [k0, k1, hd, tw]


## Runs one joint through the three beats.
func _beat(v: Array, e: float) -> float:
	var w := W * sc
	var s := S * sc
	var r := R * sc
	if e <= 0.0:
		return 0.0
	if e < w:
		var u := e / w
		return float(v[0]) * (1.0 - (1.0 - u) * (1.0 - u))
	if e < w + s:
		var u := (e - w) / s
		return lerpf(v[0], v[1], 1.0 - pow(1.0 - u, 3.0))
	var u := clampf((e - w - s) / r, 0.0, 1.0)
	return lerpf(v[1], v[2], u * u * (3.0 - 2.0 * u))
