## Lords — the four forest lords at 11, 1, 5 and 7 o'clock (defense/js/classes.js "fixed lords", defense.js FBOSS).
## Each waits in its clearing from round 1. Within 6 tiles it marks the hero's spot and slams it 0.9 s later
## (2.2 tiles, ×1.8 damage, every 4.5 s). Beaten, it pays stones, a boss soul, gold and a tower ticket, and comes
## back one level stronger two rounds later (it reappears in the morning).
class_name Lords
extends Node

const HP_F := {"boar": 1.0, "wolf": 1.4, "toad": 0.8, "crystal": 1.2}

var game: Node
var st := {}                  # id -> {lv, at}
var kills := 0


func list() -> Array:
	return Data.get_table("lords")


func alive(id: String) -> Enemy:
	for e in game.live_enemies():
		if e.fb == id:
			return e
	return null


func _st(id: String) -> Dictionary:
	if not st.has(id):
		st[id] = {"lv": 1, "at": 1}
	return st[id]


## fbSpawn: HP 70 × kind × (3 + 4·lv) × (1 + day × 0.12), damage × (1.6 + 0.25·lv).
func _spawn(b: Dictionary) -> void:
	var s := _st(b["id"])
	var w: WorldMap = game.world
	var c := WorldMap.lord_cell(int(b["clock"]))
	var e: Enemy = game.make_wild(b["t"], w.cell_center(w.idx(c.x, c.y)))
	var lv: int = s["lv"]
	e.fb = b["id"]
	e.fb_lv = lv
	e.sz = 1.9
	e.elite = true
	e.set_max(70.0 * HP_F.get(b["id"], 1.0) * (3 + 4 * lv) * (1.0 + game.director.day * 0.12))
	e.m *= 1.6 + 0.25 * lv
	e.fb_t = 3.0


var slam_hits := 0              # slams that landed on a friend (tests)


func tick(dt: float) -> void:
	var d: RoundDirector = game.director
	var p: Player = game.player
	var T := WorldMap.T
	for b in list():
		var s := _st(b["id"])
		var e := alive(b["id"])
		if e == null:
			if d.day >= s["at"] and d.phase == "day":
				_spawn(b)
			continue
		e.fb_t -= dt
		# multiplayer: the nearest living hero, friends included (net.gd target_for)
		p = game.net.target_for(e.position)
		var dp := p.position.distance_to(e.position)
		if e.fb_t <= 0.0 and dp < 6.0 * T and p.dead <= 0.0:
			e.fb_t = 4.5
			e.slam = {"p": p.position, "t": 0.9}
			game.fx.ring(p.position, 2.2 * T, Color("#ff6a4a"), 0.9, true)
			game.net.slam(p.position, false)
		if not e.slam.is_empty():
			e.slam["t"] -= dt
			if e.slam["t"] <= 0.0:
				var at: Vector2 = e.slam["p"]
				e.slam = {}
				game.fx.ring(at, 2.2 * T, Color("#ff8a5a"), 0.3)
				game.fx.burst(at, Color("#ff8a5a"), 18)
				game.shake(4)
				game.net.slam(at, true)
				# everyone under it is hit; a friend's hit goes to their game, which applies their armour
				for h in game.net.heroes():
					if h.dead <= 0.0 and h.position.distance_to(at) < 2.2 * T:
						if h is GhostBody:
							slam_hits += 1
						h.hurt(float(e.st.get("dmg", 5)) * e.m * 1.8)


## killEnemy wrapper: level up, back in 2 rounds; stones 3 + lv, a soul, 40·lv·(1 + day × 0.1) gold,
## a tower-style gear roll for floor min(60, 4 + 5·lv + day / 3), and from Lv 2 a set piece (or 30 gold).
## world: the lord's level and return (host); reward: the killer's rewards (multiplayer splits the two).
func on_kill(e: Enemy, world := true, reward := true) -> void:
	if e.fb == "":
		return
	var lv: int = e.fb_lv
	if world:
		var s := _st(e.fb)
		lv = s["lv"]
		s["lv"] = lv + 1
		s["at"] = game.director.day + 2
		kills += 1
	if not reward:
		return
	game.cls.stt["lord"][e.fb] = game.cls.stt["lord"].get(e.fb, 0) + 1
	var es := 3 + lv
	var g := roundi(40.0 * lv * (1.0 + game.director.day * 0.1))
	game.estone += es
	game.soul += 1
	game.gold += g
	game.gear.tower_drop(mini(60, 4 + lv * 5 + game.director.day / 3), e.position)
	if lv >= 2:
		game.gear.drop_rare(e.position)
	game.fx.ring(e.position, 60.0, Color("#ffe08a"), 0.5)
	if game._rounds > 0:
		print("[lord] %s lv%d killed day=%d stones+%d soul+1 gold+%d" % [e.fb, lv, game.director.day, es, g])
	game.toast(Nights.lord_name(e.fb) + " Lv %d" % lv + Data.L3("을(를) 쓰러뜨렸어요! ", " defeated! ", "被击败了！")
		+ Data.L3("보스의 혼", "Boss Soul", "首领之魂") + " +1 · " + Data.L3("강화석", "Upgrade Stone", "强化石") + " +%d · +%dG · " % [es, g]
		+ Data.L3("2라운드 뒤 더 강해져 돌아와요", "Returns stronger in 2 rounds", "2回合后变得更强回来"), 5.2)
