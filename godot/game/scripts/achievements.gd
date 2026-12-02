## Achievements — Steam achievements for Defense (SteamLink.unlock). Read from the counters the game already
## keeps, once a second, so no rule code has to know about Steam. The API names, Korean / English / Chinese
## names and conditions are listed in STEAM.md ("Godot판 업적"); register them under those names in Steamworks.
## Without Steam the checks still run (SteamLink.got lists what would have unlocked: tests).
class_name Achievements
extends RefCounted

## [api name, kind, value]
const LIST := [
	["ACH_D3", "day", 3], ["ACH_D7", "day", 7], ["ACH_D15", "day", 15], ["ACH_D30", "day", 30],
	["ACH_D50", "day", 50], ["ACH_D100", "day", 100],
	["ACH_K100", "kills", 100], ["ACH_K500", "kills", 500], ["ACH_K2000", "kills", 2000],
	["ACH_B_CHIEF", "chief", 1],
	["ACH_LORD", "lord", 1], ["ACH_LORDALL", "lords", 0],
	["ACH_T10", "tower", 10], ["ACH_T25", "tower", 25], ["ACH_T50", "tower", 50],
	["ACH_PROMO2", "tier", 2], ["ACH_PROMO3", "tier", 3],
	["ACH_COOP", "coop", 1],
]

var _t := 0.0
var coop_dawns := 0             # rounds cleared while playing together (counted by RoundDirector)


func tick(g: Node, dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 1.0
	if g.cls.cls == "":
		return
	for a in LIST:
		if not (a[0] in SteamLink.got) and _met(g, a[1], a[2]):
			SteamLink.unlock(a[0])


func _met(g: Node, kind: String, v: int) -> bool:
	var d: RoundDirector = g.director
	match kind:
		"day":
			# "reach the morning of round N"
			return d.day >= v and d.phase != "over" and (d.day > v or d.phase == "day")
		"kills":
			return g.kills >= v
		"chief":
			return g.cls.stt["k"].get("chief", 0) >= v
		"lord":
			return not (g.cls.stt["lord"] as Dictionary).is_empty()
		"lords":
			return (g.cls.stt["lord"] as Dictionary).size() >= maxi(v, (Data.get_table("lords") as Array).size())
		"tower":
			return g.tower.best >= v
		"tier":
			return g.cls.tier >= v
		"coop":
			return coop_dawns >= v
	return false
