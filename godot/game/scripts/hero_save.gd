## HeroSave — your hero in someone else's camp, kept on this device (web dmp.js csd-mp-dc-v1: saveChar /
## clientClass). The host keeps the world; what is yours travels with you: class, promotion, class weapon and its
## upgrades, level and XP, gold, upgrade stones, souls, tower tokens and tickets, bestiary, quest counters and
## hidden pieces, gear and the bag, gems and shop counters, bombs, and the round upgrade cards (with their interest
## and guards). Saved while you play as a friend (every 10 s, at each dawn, after an upgrade pick, on leaving and
## on closing the game), loaded when you join a camp again. Store.MP_CHAR, ConfigFile (keeps number types).
class_name HeroSave
extends RefCounted

const VER := 1


static func state(g: Node) -> Dictionary:
	var c: ClassSys = g.cls
	var p: Player = g.player
	return {
		"ver": VER,
		"cls": c.cls, "tier": c.tier, "wt": c.wt, "wid": c.wid, "enh": c.enh, "bless": c.bless,
		"pc": c.pc, "tok": c.tok, "stt": c.stt,
		"lvl": p.lvl, "xp": p.xp, "max_hp": p.max_hp, "dmg": p.dmg,
		"gold": g.gold, "estone": g.estone, "soul": g.soul, "tokens": g.tokens, "tickets": g.tickets,
		"kills": g.kills, "codex": g.codex, "codex_r": g.codex_r,
		"eq": g.gear.eq, "inv": Array(g.gear.inv),
		"aug": g.nights.aug, "irate": g.nights.irate, "guards": g.nights.guards,
		"buys": g.shops.buys, "gems": g.shops.gems, "bombs": g.shops.bombs,
		"tbuy": g.tower.tbuy, "best": g.tower.best,
		"mates": g.days.mates, "mlv": g.days.mlv, "town": g.days.town, "pq": g.days.pq, "mgw": g.days.mgw, "mga": g.days.mga, "morder": g.days.order,
		"rel": Array(g.relics.own), "rlv": g.relics.lv, "rroll": g.relics.rerolls,
	}


static func save(g: Node) -> void:
	if g.cls.cls == "":
		return
	var f := ConfigFile.new()
	var s := state(g)
	for k in s:
		f.set_value("hero", k, s[k])
	f.set_value("hero", "saved", Time.get_datetime_string_from_system())
	Store.save_cfg(Store.MP_CHAR, f)


static func exists() -> bool:
	return Store.has(Store.MP_CHAR)


## Puts the saved hero in place of the current one. False if there is none (or it can't be read).
static func load_into(g: Node) -> bool:
	var f := Store.load_cfg(Store.MP_CHAR)
	if f == null or not f.has_section("hero"):
		return false
	return load_from(g, f)


## The same from an already open file (RunSave keeps the hero part in the same shape, section "hero").
static func load_from(g: Node, f: ConfigFile) -> bool:
	var v := func(k: String, d: Variant) -> Variant:
		return f.get_value("hero", k, d)
	var cid: String = v.call("cls", "")
	if cid == "" or not Data.get_table("classes").has(cid):
		return false
	var c: ClassSys = g.cls
	c.apply_class(cid)
	c.tier = int(v.call("tier", 1))
	c.wt = int(v.call("wt", 0))
	c.wid = str(v.call("wid", c.wid))
	c.enh = v.call("enh", {c.wid: 0})
	c.bless = int(v.call("bless", 0))
	c.pc = v.call("pc", {})
	c.tok = v.call("tok", {})
	g.days.load_state(v)
	g.relics.own.assign(Array(v.call("rel", [])).filter(func(x): return Relics.R.has(x)))
	g.relics.lv = Dictionary(v.call("rlv", {}))
	g.relics.rerolls = int(v.call("rroll", 0))
	var stt: Dictionary = v.call("stt", {})
	for k in stt:
		c.stt[k] = stt[k]
	var p: Player = g.player
	p.lvl = int(v.call("lvl", 1))
	p.xp = float(v.call("xp", 0.0))
	p.max_hp = float(v.call("max_hp", Rules.P_HP + 12.0 * (p.lvl - 1)))
	p.dmg = float(v.call("dmg", Rules.P_DMG + 2.0 * (p.lvl - 1)))
	p.cls = cid
	p.tier = c.tier
	c.lv_seen = p.lvl
	g.gold = int(v.call("gold", g.gold))
	g.estone = int(v.call("estone", 0))
	g.soul = int(v.call("soul", 0))
	g.tokens = int(v.call("tokens", 0))
	g.tickets = int(v.call("tickets", 0))
	g.kills = int(v.call("kills", 0))
	g.codex = v.call("codex", {})
	g.codex_r = v.call("codex_r", {})
	g.gear.eq = v.call("eq", g.gear.eq)
	g.gear.inv.assign(v.call("inv", []))
	g.nights.aug = v.call("aug", {})
	g.nights.irate = float(v.call("irate", 0.0))
	g.nights.guards = int(v.call("guards", 0))
	g.shops.buys = v.call("buys", {})
	g.shops.gems = v.call("gems", {})
	g.shops.bombs = int(v.call("bombs", 0))
	g.tower.tbuy = v.call("tbuy", {})
	g.tower.best = int(v.call("best", 0))
	p.hp = p.pmax()
	return true


## One line for tests and the toast.
static func summary(g: Node) -> String:
	return "%s %s Lv%d gold=%d stones=%d gear=%d aug=%s" % [g.cls.cls, g.cls.tier_tag(), g.player.lvl, g.gold, g.estone,
		g.gear.eq.values().filter(func(x): return x != "").size(), g.nights.aug]
