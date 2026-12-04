## RunSave — the run in progress, written each morning (web ui.js save() and the morning copy SAVE_KEY-am):
## "Continue" on the title picks it up at that morning, and losing a life (the campfire goes out with lives left)
## goes back to it, keeping the gear you had (ui.js: eq, inv, enh, lives, embers this run).
## What is kept: the hero (HeroSave.state: class, promotion, level, gold, stones, souls, tokens, gear, upgrade
## cards…), the map seed, the round, the campfire, every building, the forest lords, the card effects on the world
## (wall HP, spikes, Devil's Deal, Phoenix used), difficulty and challenge rules, lives, embers earned this run.
## Only the host or a solo player keeps one (a friend's hero is HeroSave). Store.RUN, ConfigFile.
class_name RunSave
extends RefCounted

const VER := 1


static func state(g: Node) -> Dictionary:
	var s := HeroSave.state(g)
	var d: RoundDirector = g.director
	var n: Nights = g.nights
	s.merge({
		"run_ver": VER,
		"seed": g.world.seed_v, "day": d.day, "prog": d.prog, "awak_k": d.awak_k, "won": d.won,
		"core": [g.core.hp, g.core.max_hp, g.core.core_lv],
		"bld": g.build.bld, "lords": g.lords.st, "lkills": g.lords.kills,
		"n_wall": n.wall_hp, "n_spike": n.spike, "n_enemy": n.mods_enemy, "n_phx": n.phx, "n_extra": n.extra_aug, "n_stack": n.stack, "n_rr": n.rr_used, "n_tower": n.tower_m,
		"soul_floors": g.tower.soul_floors,
		"diff": Meta.diff, "mut": Meta.mut, "lives": g.lives, "run_em": Meta.run, "kills_all": g.kills,
		"stats": {"dmg": g.stats.dmg, "kills": g.stats.kills, "mates": g.stats.mates},
	}, true)
	return s


static func save(g: Node) -> void:
	if g.cls.cls == "" or g.net.is_client() or g.director.phase == "over":
		return
	var f := ConfigFile.new()
	var s := state(g)
	for k in s:
		f.set_value("run", k, s[k])
	f.set_value("run", "saved", Time.get_datetime_string_from_system())
	Store.save_cfg(Store.RUN, f)


static func exists() -> bool:
	return Store.has(Store.RUN)


static func clear() -> void:
	Store.remove(Store.RUN)


## Everything in the file ({} if there is none or it can't be read).
static func read() -> Dictionary:
	var f := Store.load_cfg(Store.RUN)
	if f == null or not f.has_section("run"):
		return {}
	var out := {}
	for k in f.get_section_keys("run"):
		out[k] = f.get_value("run", k)
	if str(out.get("cls", "")) == "" or not Data.get_table("classes").has(str(out.get("cls", ""))):
		return {}
	return out


## For the title's Continue button: {day, cls, diff} or {}.
static func info() -> Dictionary:
	var r := read()
	if r.is_empty():
		return {}
	return {"day": int(r.get("day", 1)), "cls": r["cls"], "diff": r.get("diff", "normal")}


## Puts a saved run in place (the map was already generated from r["seed"]).
static func apply(g: Node, r: Dictionary) -> bool:
	if r.is_empty():
		return false
	# the hero part goes through HeroSave's reader so both stay in step
	var f := ConfigFile.new()
	for k in r:
		f.set_value("hero", k, r[k])
	if not HeroSave.load_from(g, f):
		return false
	Meta.diff = str(r.get("diff", "normal"))
	Meta.mut = Array(r.get("mut", []))
	Meta.run = int(r.get("run_em", 0))
	g.lives = int(r.get("lives", 3))
	var d: RoundDirector = g.director
	d.day = int(r.get("day", 1))
	d.prog = int(r.get("prog", 0))
	d.awak_k = int(r.get("awak_k", 0))
	d.won = bool(r.get("won", false))
	var c: Array = r.get("core", [])
	if c.size() == 3:
		g.core.core_lv = int(c[2])
		g.core.max_hp = float(c[1])
		g.core.hp = float(c[0])
	var b: Build = g.build
	for i in b.bld.keys():
		b.bld.erase(i)
		b.refresh_flags(i)
	var saved: Dictionary = r.get("bld", {})
	for i in saved:
		b.bld[int(i)] = (saved[i] as Dictionary).duplicate()
		b.refresh_flags(int(i))
	b.flow_dirty = true
	g.lords.st = (r.get("lords", {}) as Dictionary).duplicate(true)
	g.lords.kills = int(r.get("lkills", 0))
	var n: Nights = g.nights
	n.wall_hp = float(r.get("n_wall", 1.0))
	n.spike = float(r.get("n_spike", 1.0))
	n.mods_enemy = float(r.get("n_enemy", 1.0))
	n.phx = bool(r.get("n_phx", false))
	n.tower_m = float(r.get("n_tower", 1.0))
	n.stack.assign(r.get("n_stack", []))
	g.tower.soul_floors = (r.get("soul_floors", {}) as Dictionary).duplicate()
	var st: Dictionary = r.get("stats", {})
	g.stats.dmg = (st.get("dmg", {}) as Dictionary).duplicate()
	g.stats.kills = (st.get("kills", {}) as Dictionary).duplicate()
	g.stats.mates = (st.get("mates", {}) as Dictionary).duplicate(true)
	return true
