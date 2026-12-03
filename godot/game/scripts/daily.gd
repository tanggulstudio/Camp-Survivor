## Daily — "Today's Challenge" (오늘의 도전). The date (local, YYYY-MM-DD) is the seed: everyone gets the same map,
## class, night rules and upgrade offers that day. One try a day, one life, Normal, no challenge rules, and no
## Ember Altar or starting-augment bonuses (Meta.mlv is 0 in it), so the score is fair. The upgrade offers come
## from every card (the codex unlocks don't matter).
## The try is written to Meta.daily[date] = {c, r (rounds held), t (seconds), k (kills)} at the start, every morning
## and when the fire goes out. The title's daily panel lists the last records. Online boards: Leaderboard (stub).
class_name Daily
extends RefCounted


static func today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]


static func seed_for(date: String) -> int:
	# a stable number from the date (hash() is stable for the same string across runs and devices)
	return absi(hash("campsurvivor-daily-" + date)) % 1000000000


static func cls_for(date: String) -> String:
	var r := RandomNumberGenerator.new()
	r.seed = seed_for(date)
	return ClassSys.BASE_CLS[r.randi() % ClassSys.BASE_CLS.size()]


## A random number source for one choice of the day (salt: "rule3", "aug5_0" …), so tonight's rule and the offers
## don't depend on how the fight went.
static func rng(salt: String) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = absi(hash(Meta.daily_run + ":" + salt))
	return r


static func active() -> bool:
	return Meta.daily_run != ""


static func tried_today() -> bool:
	return Meta.daily.has(today())


## Writes this try's score (rounds held, seconds, kills).
static func record(g: Node) -> void:
	if not active():
		return
	var held: int = maxi(0, g.director.day - 1)
	var row := {"c": g.cls.cls, "r": held, "t": int((Time.get_ticks_msec() - int(g.daily_t0)) / 1000), "k": g.kills}
	Meta.daily[Meta.daily_run] = row
	Meta.save_meta()
	Leaderboard.submit("daily_" + Meta.daily_run, held * 100000 + mini(g.kills, 99999))


## Lines for the panel: the newest 7 records, best round marked.
static func lines() -> Array:
	var keys: Array = Meta.daily.keys()
	keys.sort()
	keys.reverse()
	var best := 0
	for k in keys:
		best = maxi(best, int(Meta.daily[k].get("r", 0)))
	var out := []
	for k in keys.slice(0, 7):
		var r: Dictionary = Meta.daily[k]
		var t := int(r.get("t", 0))
		out.append("%s · %s · %s %d · %d:%02d · %s %d%s" % [k, Data.get_table("classes").get(r.get("c", ""), {}).get("n", ["?"])[0],
			Data.L3("라운드", "Round", "回合"), int(r.get("r", 0)), t / 60, t % 60, Data.L3("처치", "Kills", "击杀"), int(r.get("k", 0)),
			" ★" if int(r.get("r", 0)) == best and best > 0 else ""])
	return out
