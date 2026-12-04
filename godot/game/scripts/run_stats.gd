## RunStats — what this run did, for the results screen: damage and kills by source, per companion.
## main.gd sets game.dmg_src to whoever is hitting right now (the hero's attack, a skill, a companion, the fire…);
## Enemy.hit / hit_dot report each blow here (only the damage that actually came off, not overkill).
## Sources: "atk" basic attack · "sk:<skill id>" a skill · "pas" passives · "mate:<i>" companion i · "summon" summons
## · "build" walls, spikes, towers · "fire" the campfire · "relic" relics · "bomb" hand bombs · "dot" poison, bleed
## and burns · "" or "other" anything else.
class_name RunStats
extends RefCounted

var dmg := {}            # source -> damage
var kills := {}          # source -> kills
var mates := {}          # companion index -> {d damage, k kills}


func add(src: String, d: float) -> void:
	if d <= 0.0:
		return
	if src == "":
		src = "other"
	dmg[src] = float(dmg.get(src, 0.0)) + d
	if src.begins_with("mate:"):
		var i := int(src.substr(5))
		var m: Dictionary = mates.get(i, {"d": 0.0, "k": 0})
		m["d"] += d
		mates[i] = m


func kill(src: String) -> void:
	if src == "":
		src = "other"
	kills[src] = int(kills.get(src, 0)) + 1
	if src.begins_with("mate:"):
		var i := int(src.substr(5))
		var m: Dictionary = mates.get(i, {"d": 0.0, "k": 0})
		m["k"] += 1
		mates[i] = m


func total() -> float:
	var t := 0.0
	for k in dmg:
		t += dmg[k]
	return t


## [[name, damage, share 0..1], …] biggest first, companions summed into one row, at most n rows (the rest is "Other").
func bars(cls: ClassSys, n := 7) -> Array:
	var sum := {}
	for k in dmg:
		var key: String = "mate" if String(k).begins_with("mate:") else String(k)
		sum[key] = float(sum.get(key, 0.0)) + dmg[k]
	var keys := sum.keys()
	keys.sort_custom(func(a, b): return sum[a] > sum[b])
	var tot := maxf(1.0, total())
	var out := []
	var rest := 0.0
	for i in keys.size():
		var k: String = keys[i]
		if i < n - 1 or keys.size() == n:
			out.append([name_of(k, cls), sum[k], sum[k] / tot])
		else:
			rest += sum[k]
	if rest > 0.0:
		out.append([Data.L3("기타", "Other", "其他"), rest, rest / tot])
	return out


static func name_of(k: String, cls: ClassSys) -> String:
	if k.begins_with("sk:"):
		return str(cls.skill(k.substr(3)).get("name", k.substr(3))) if cls else k.substr(3)
	match k:
		"atk": return Data.L3("기본 공격", "Basic attack", "普通攻击")
		"pas": return Data.L3("패시브", "Passives", "被动")
		"mate": return Data.L3("동료", "Companions", "同伴")
		"summon": return Data.L3("소환수", "Summons", "召唤物")
		"build": return Data.L3("방어 시설", "Defences", "防御设施")
		"fire": return Data.L3("화톳불", "Campfire", "篝火")
		"relic": return Data.L3("유물", "Relics", "遗物")
		"bomb": return Data.L3("폭탄", "Bombs", "炸弹")
		"dot": return Data.L3("독·출혈·화상", "Poison, bleed, burn", "中毒·流血·灼烧")
	return Data.L3("기타", "Other", "其他")


## The biggest skill's key ("sk:<id>", for the run history; shown with name_of), "" when no skill hit anything.
func top_skill() -> String:
	var best := ""
	var bd := 0.0
	for k in dmg:
		if String(k).begins_with("sk:") and dmg[k] > bd:
			bd = dmg[k]
			best = k
	return best
