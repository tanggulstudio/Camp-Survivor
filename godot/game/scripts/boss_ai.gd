## BossAI — attack patterns for the big monsters. Every attack is shown first (a red circle, cone or charge
## lane on the ground) and lands 1 s later; whoever has stepped out of it takes nothing.
## - Forest lords: 1–2 patterns each (boar: slam + charge · wolf: charge + cone · toad: slam + cone ·
##   crystal: slam + nova), every 4.5 s when a hero is within 6 tiles.
## - Raid bosses (Goblin Chief, awakened bosses): 3 patterns, every 5 s within 7 tiles. Below 50 % HP they
##   turn red (phase 2), act 30 % faster and start calling minions.
## Patterns: slam (circle 2.2 tiles on the hero) · cone (70°, 5 tiles, from the boss) · charge (a lane to and past
## the hero; the boss rushes along it) · nova (a ring 3.5 tiles around the boss) · summon (3 goblins, at most 6).
## Rounds 1–10 are gentler: 1.3 s of warning and 20 % less damage (EASY_*).
class_name BossAI
extends Node2D

const WARN := 1.0
const EASY_DAY := 10        # up to this round bosses warn longer and hit softer
const EASY_WARN := 1.3
const EASY_DMG := 0.8
const PAT := {
	"boar": ["slam", "charge"], "wolf": ["charge", "cone"], "toad": ["slam", "cone"], "crystal": ["slam", "nova"],
	"chief": ["slam", "charge", "nova"], "awak": ["slam", "cone", "charge"],
}
const PH2 := {"chief": "summon", "awak": "summon"}
const DMG := {"slam": 1.8, "cone": 1.5, "charge": 2.0, "nova": 1.4}

var game: Node
var st := {}            # enemy instance id -> {cd, i, ph2, kind, mins: []}
var tel: Array = []     # telegraphs: {k, e, at, a, len, r, t, dm}
var dash: Array = []    # {e, from, to, t}
var fired := 0          # attacks that went off (tests)
var hits := 0           # attacks that hit a hero (tests)


static func kind_of(e: Enemy) -> String:
	if e.fb != "":
		return e.fb
	if e.awak:
		return "awak"
	if e.night_boss and not e.wild:
		return "chief"
	return ""


func tick(dt: float) -> void:
	var T := WorldMap.T
	for e in game.live_enemies():
		var k := kind_of(e)
		if k == "" or e.puppet:
			continue
		var id: int = e.get_instance_id()
		if not st.has(id):
			st[id] = {"cd": 2.5, "i": randi() % 2, "ph2": false, "kind": k, "mins": []}
		var s: Dictionary = st[id]
		var raid := k == "chief" or k == "awak"
		if raid and not s["ph2"] and e.hp < e.max_hp * 0.5:
			s["ph2"] = true
			e.modulate = Color(1.4, 0.7, 0.65)
			game.fx.burst(e.position, Color("#ff5a4a"), 30)
			game.fx.ring(e.position, 3.0 * T, Color("#ff5a4a"), 0.6)
			game.shake(5)
			game.hud.note(Names.enemy(e.t) + Data.L3(" 분노! 공격이 거세져요", " is enraged!", " 暴怒了！"))
		if e.stun > 0.0 or tel.any(func(x): return x["e"] == e) or dash.any(func(x): return x["e"] == e):
			continue
		s["cd"] -= dt
		if s["cd"] > 0.0:
			continue
		var p: Node2D = game.net.target_for(e.position)
		if p.unseen() or p.position.distance_to(e.position) > (7.0 if raid else 6.0) * T:
			continue
		var pats: Array = PAT[k].duplicate()
		if s["ph2"]:
			pats.append(PH2[k])
		var pat: String = pats[s["i"] % pats.size()]
		s["i"] += 1
		s["cd"] = (5.0 if raid else 4.5) * (0.7 if s["ph2"] else 1.0)
		start(e, pat, p.position)
	# telegraphs count down, then land
	for x in tel.duplicate():
		x["t"] -= dt
		if not is_instance_valid(x["e"]) or x["e"].dead:
			tel.erase(x)
			continue
		if x["k"] == "nova":
			x["at"] = x["e"].position
		if x["t"] <= 0.0:
			tel.erase(x)
			_land(x)
	for d in dash.duplicate():
		d["t"] += dt
		if not is_instance_valid(d["e"]) or d["e"].dead:
			dash.erase(d)
			continue
		var f := minf(1.0, d["t"] / 0.3)
		d["e"].position = d["from"].lerp(d["to"], f)
		if f >= 1.0:
			dash.erase(d)
	queue_redraw()


## Seconds between the warning and the hit.
func warn() -> float:
	return EASY_WARN if game.director.day <= EASY_DAY else WARN


## Shows the warning for one attack (tests call it straight).
func start(e: Enemy, pat: String, at: Vector2) -> void:
	var T := WorldMap.T
	var dm := float(e.st.get("dmg", 5)) * e.m * float(DMG.get(pat, 1.5))
	var W := warn()
	if game.director.day <= EASY_DAY:
		dm *= EASY_DMG
	var a := (at - e.position).angle()
	match pat:
		"slam":
			tel.append({"k": "slam", "e": e, "at": at, "r": 2.2 * T, "t": W, "w": W, "dm": dm})
			game.fx.ring(at, 2.2 * T, Color("#ff6a4a"), W, true)
			game.net.slam(at, false)
		"cone":
			tel.append({"k": "cone", "e": e, "at": e.position, "a": a, "r": 5.0 * T, "t": W, "w": W, "dm": dm})
		"charge":
			var ln := clampf(e.position.distance_to(at) + 1.5 * T, 3.0 * T, 7.0 * T)
			tel.append({"k": "charge", "e": e, "at": e.position, "a": a, "len": ln, "r": 0.9 * T, "t": W, "w": W, "dm": dm})
		"nova":
			tel.append({"k": "nova", "e": e, "at": e.position, "r": 3.5 * T, "t": W, "w": W, "dm": dm})
		"summon":
			var s: Dictionary = st.get(e.get_instance_id(), {"mins": []})
			s["mins"] = s["mins"].filter(func(m): return is_instance_valid(m) and not m.dead)
			var n: int = mini(3, 6 - s["mins"].size())
			for k in n:
				var m: Enemy = game.make_enemy("goblin", e.position + Vector2.from_angle(TAU * k / 3.0) * 1.6 * T)
				m.angry = 6.0
				s["mins"].append(m)
				game.fx.smoke(m.position, 4)
			game.fx.ring(e.position, 2.0 * T, Color("#b8ff7a"), 0.5)
			game.sfx.play("level", e.position)
	# friends see the same warning
	if pat in ["slam", "cone", "charge", "nova"]:
		game.net.tel(tel[-1])


func _inside(x: Dictionary, q: Vector2) -> bool:
	var at: Vector2 = x["at"]
	match x["k"]:
		"slam", "nova":
			return q.distance_to(at) < x["r"]
		"cone":
			var d := q - at
			return d.length() < x["r"] and absf(angle_difference(x["a"], d.angle())) < deg_to_rad(35)
		"charge":
			var dir := Vector2.from_angle(x["a"])
			var d := q - at
			var along := d.dot(dir)
			return along > -10.0 and along < x["len"] and absf(d.cross(dir)) < x["r"]
	return false


func _land(x: Dictionary) -> void:
	fired += 1
	var e: Enemy = x["e"]
	var at: Vector2 = x["at"]
	var col := Color("#ff8a5a")
	match x["k"]:
		"slam":
			game.fx.ring(at, x["r"], col, 0.3)
			game.fx.burst(at, col, 18)
			game.net.slam(at, true)
		"cone":
			for k in 7:
				var a: float = x["a"] + deg_to_rad(-30 + k * 10)
				game.fx.thrust(at, a, x["r"], 0.25)
		"charge":
			var to: Vector2 = at + Vector2.from_angle(x["a"]) * x["len"]
			dash.append({"e": e, "from": e.position, "to": to, "t": 0.0})
			game.fx.thrust(at, x["a"], x["len"], 0.3)
		"nova":
			game.fx.ring(at, x["r"], Color("#ff5a4a"), 0.4)
			game.fx.burst(at, Color("#ff5a4a"), 24)
	game.shake(4)
	game.sfx.play("explode", at)
	for h in game.net.heroes():
		if h.dead <= 0.0 and _inside(x, h.position):
			hits += 1
			if h is GhostBody:
				game.lords.slam_hits += 1
			h.hurt(x["dm"])


func _draw() -> void:
	for x in tel:
		var f: float = 1.0 - x["t"] / float(x.get("w", WARN))
		var c := Color(1.0, 0.25, 0.2, 0.18 + 0.22 * f)
		var edge := Color(1.0, 0.35, 0.25, 0.85)
		var at: Vector2 = x["at"]
		match x["k"]:
			"slam", "nova":
				if x["k"] == "nova":
					draw_circle(at, x["r"], c)
					draw_arc(at, x["r"], 0, TAU, 48, edge, 2.5)
				draw_circle(at, x["r"] * f, Color(1.0, 0.3, 0.2, 0.25))
			"cone":
				var pts := PackedVector2Array([at])
				for k in 13:
					pts.append(at + Vector2.from_angle(x["a"] + deg_to_rad(-35 + k * 70.0 / 12.0)) * x["r"])
				draw_colored_polygon(pts, c)
				pts.append(at)
				draw_polyline(pts, edge, 2.0)
				var fill := PackedVector2Array([at])
				for k in 13:
					fill.append(at + Vector2.from_angle(x["a"] + deg_to_rad(-35 + k * 70.0 / 12.0)) * x["r"] * f)
				if f > 0.03:
					draw_colored_polygon(fill, Color(1.0, 0.3, 0.2, 0.22))
			"charge":
				var dir := Vector2.from_angle(x["a"])
				var n: Vector2 = dir.orthogonal() * float(x["r"])
				var end: Vector2 = at + dir * x["len"]
				draw_colored_polygon(PackedVector2Array([at + n, end + n, end - n, at - n]), c)
				draw_polyline(PackedVector2Array([at + n, end + n, end - n, at - n, at + n]), edge, 2.0)
				var mid: Vector2 = at + dir * x["len"] * f
				if f > 0.03:
					draw_colored_polygon(PackedVector2Array([at + n, mid + n, mid - n, at - n]), Color(1.0, 0.3, 0.2, 0.22))


## A friend's game: a warning the host sent ([k, x, y, a, r, len, secs, monster id]); only drawn, the host
## decides who is hit. A nova follows its boss (the puppet) like on the host.
func show_remote(a: Array, e: Enemy) -> void:
	var x := {"k": str(a[0]), "at": Vector2(a[1], a[2]), "a": float(a[3]), "r": float(a[4]), "len": float(a[5]), "t": float(a[6]),
		"w": float(a[6]), "remote": true, "e": e}
	tel.append(x)
	set_process(true)


func _process(dt: float) -> void:
	if not game or not game.net.is_client():
		set_process(false)
		return
	for x in tel.duplicate():
		x["t"] -= dt
		if x["k"] == "nova" and is_instance_valid(x["e"]):
			x["at"] = (x["e"] as Enemy).position
		if x["t"] <= 0.0:
			tel.erase(x)
			_land_fx(x)
	queue_redraw()


## The flash when an attack lands (no damage: that is the host's).
func _land_fx(x: Dictionary) -> void:
	var at: Vector2 = x["at"]
	match x["k"]:
		"cone":
			for k in 7:
				game.fx.thrust(at, x["a"] + deg_to_rad(-30 + k * 10), x["r"], 0.25)
		"charge":
			game.fx.thrust(at, x["a"], x["len"], 0.3)
		"nova":
			game.fx.ring(at, x["r"], Color("#ff5a4a"), 0.4)
			game.fx.burst(at, Color("#ff5a4a"), 24)


func clear() -> void:
	tel.clear()
	dash.clear()
	st.clear()
