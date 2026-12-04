## Gear — the hero's armour and trinkets, following the web build: engine.js eqSum / owns / drop / collectPick,
## combat.js SETS / pickRare / dropRare, world.js gearTier / towerGearDrop and the Defense armory in classes.js
## (shopTier, bestBuy, buyPrice, gEnhCost, buyGear). The weapon slot is always the class weapon (ClassSys).
## Bought gear is worn at once; found gear lands on the ground, flies to the hero and goes into the bag (I).
## Stats counted here: attack, defence, max HP and speed (each +10 % per upgrade level except speed),
## HP regeneration, and set bonuses for 2 and 4 pieces (atk / hp / def / spd / regen / dr).
class_name Gear
extends Node2D

const SLOTS := ["head", "body", "hands", "feet", "neck", "acc1", "acc2"]
const ENH_KEYS := ["atk", "def", "hp", "regen"]
const MAT_RANK := {"leather": 0, "w": 0, "s": 0, "c": 0, "u": 1, "i": 2, "a": 3, "o": 4, "e": 5, "d": 6, "b": 7, "m": 8}
## Defense gold value of each material (defense.js DGV), for prices.
const DGV := {"g": 1, "w": 1, "s": 1.5, "u": 3, "i": 4, "a": 6, "c": 10, "o": 8, "e": 12, "d": 16, "b": 20, "m": 24, "token": 5, "ess": 3}
## combat.js SETS: only the bonuses the Defense hero uses.
const SETS := {
	"forest": [{"spd": 0.1}, {}],
	"guard": [{"def": 8, "hp": 50}, {"dr": 0.15, "regen": 3}],
	"blaze": [{}, {"atk": 10}],
	"shadow": [{"spd": 0.12}, {}],
	"titan": [{"hp": 80, "def": 6}, {"atk": 18, "dr": 0.1}],
	"summoner": [{}, {}],
	"wind": [{"spd": 0.1}, {}],
	"arch": [{}, {}],
}
const TOKEN_GEAR := ["twhelm", "twboots", "twheart", "twblade"]

var game: Node
var eq := {}                  # slot -> item id
var inv: Array[String] = []   # the bag
var picks: Array[Dictionary] = []   # gear on the ground {id, p, v, age}


func _ready() -> void:
	for s in SLOTS:
		eq[s] = ""


static func item(id: String) -> Dictionary:
	return Data.get_table("items").get(id, {})


static func slot_name(sl: String) -> String:
	match sl:
		"weapon": return Data.L3("무기", "Weapon", "武器")
		"head": return Data.L3("머리", "Head", "头部")
		"body": return Data.L3("갑옷", "Armor", "铠甲")
		"hands": return Data.L3("장갑", "Gloves", "手套")
		"feet": return Data.L3("신발", "Boots", "鞋子")
		"neck": return Data.L3("목걸이", "Necklace", "项链")
		_: return Data.L3("장신구", "Accessory", "饰品")


static func gold_of(r: Dictionary) -> int:
	var v := 0.0
	for k in r:
		v += float(r[k]) * float(DGV.get(k, 2))
	return ceili(v)


func lv(id: String) -> int:
	return game.cls.enh.get(id, 0)


## eqSum without the weapon slot (the class weapon is counted by ClassSys), plus set bonuses.
func sum(key: String) -> float:
	var v := 0.0
	for s in SLOTS:
		var id: String = eq[s]
		if id == "":
			continue
		var b := float(item(id).get(key, 0))
		if b != 0.0:
			v += b * (1.0 + 0.1 * lv(id)) if key in ENH_KEYS else b
	var c := set_counts()
	for k in c:
		if SETS.has(k):
			if c[k] >= 2: v += float(SETS[k][0].get(key, 0))
			if c[k] >= 4: v += float(SETS[k][1].get(key, 0))
	return v


func set_counts() -> Dictionary:
	var c := {}
	var ids: Array = eq.values()
	ids.append(game.cls.wid)
	for id in ids:
		if id != "" and item(id).has("set"):
			c[item(id)["set"]] = c.get(item(id)["set"], 0) + 1
	return c


func owns(id: String) -> bool:
	return id == game.cls.wid or eq.values().has(id) or inv.has(id)


static func gear_tier(id: String) -> int:
	var r: Dictionary = item(id).get("recipe", {})
	if r.is_empty():
		return -1
	var t := 0
	for k in r:
		t = maxi(t, MAT_RANK.get(k, 0))
	return t


static func score(id: String) -> float:
	if id == "":
		return 0.0
	var e := item(id)
	return float(e.get("atk", 0)) * 2 + float(e.get("def", 0)) * 2 + float(e.get("hp", 0)) * 0.3 + float(e.get("spd", 0)) * 100


func shop_tier() -> int:
	# days.js: every 2 camp levels the shops stock one tier higher
	return mini(8, game.director.day / 7 + game.days.shop_tier_add())


func _best_buy0(sl: String) -> String:
	var t := shop_tier()
	if sl == "acc" or sl == "neck":
		var k := "sring" if sl == "acc" else "samu"
		for i in range(t, -1, -1):
			if not owns(k + str(i)):
				return k + str(i)
		return ""
	var best := ""
	var items: Dictionary = Data.get_table("items")
	for id in items:
		var e: Dictionary = items[id]
		if e.get("slot", "") != sl or not e.has("recipe") or owns(id):
			continue
		if gear_tier(id) > t:
			continue
		if best == "" or score(id) > score(best):
			best = id
	return best


## The best thing for a slot the smith has today, if it beats what is worn.
func best_buy(sl: String) -> String:
	var r := _best_buy0(sl)
	if r == "":
		return ""
	var cur := minf(score(eq["acc1"]), score(eq["acc2"])) if sl == "acc" else score(eq[sl])
	return r if score(r) > cur else ""


func buy_price(id: String) -> int:
	var e := item(id)
	if e.has("shop"):
		return roundi(40.0 * pow(1.55, int(id.right(1))))
	return roundi(gold_of(e.get("recipe", {})) * 2.5 + 20)


## The next class weapon the smith sells: one step past yours, up to the shop tier. "" when none.
func weapon_offer() -> Array:
	var cs: ClassSys = game.cls
	var lw := cs.wline()
	var ti := mini(lw.size() - 1, maxi(cs.wt + 1, mini(lw.size() - 1, shop_tier())))
	if ti <= cs.wt or ti > shop_tier():
		return []
	var id: String = lw[ti]
	return [id, roundi(gold_of(item(id).get("recipe", {"g": 100})) * 3 + 60 * (ti + 1))]


func _slot_for(id: String) -> String:
	var sl: String = item(id).get("slot", "")
	if sl == "acc":
		if eq["acc1"] == "": return "acc1"
		if eq["acc2"] == "": return "acc2"
		return "acc1" if score(eq["acc1"]) <= score(eq["acc2"]) else "acc2"
	return sl


func equip(id: String) -> void:
	var sl := _slot_for(id)
	if not eq.has(sl):
		return
	inv.erase(id)
	if eq[sl] != "":
		inv.append(eq[sl])
	eq[sl] = id
	_clamp_hp()


func unequip(sl: String) -> void:
	if eq.get(sl, "") == "":
		return
	inv.append(eq[sl])
	eq[sl] = ""
	_clamp_hp()


func _clamp_hp() -> void:
	var p: Player = game.player
	p.hp = minf(p.hp, p.pmax())


func buy(id: String, price: int) -> void:
	if game.gold < price:
		game.sfx.play("err")
		return
	game.gold -= price
	game.sfx.play("coin")
	game.fx.burst(game.player.position, Color("#ffd27a"), 16)
	var cs: ClassSys = game.cls
	var wi := cs.wline().find(id)
	if wi > cs.wt:
		cs.wt = wi
		cs.wid = id
		cs.enh[id] = 0
	else:
		equip(id)
	game.toast(Data.L3("장착했어요: ", "Equipped: ", "已装备：") + item(id).get("n", id), 2.2)


## classes.js gEnhCost: 15 × (tier + 1) × (lv + 1) gold and 1 + lv / 3 stones, up to +10.
func enh_cost(id: String) -> Dictionary:
	var l := lv(id)
	var t := int(id.right(1)) if item(id).has("shop") else maxi(0, gear_tier(id))
	return {"g": roundi(15.0 * (t + 1) * (l + 1)), "es": 1 + l / 3}


func can_enhance(id: String) -> bool:
	var c := enh_cost(id)
	return lv(id) < 10 and game.gold >= c["g"] and game.estone >= c["es"]


func enhance(id: String) -> void:
	if not can_enhance(id):
		return
	var c := enh_cost(id)
	game.gold -= c["g"]
	game.estone -= c["es"]
	game.cls.enh[id] = lv(id) + 1
	game.sfx.play("upgrade")


# ---------- drops ----------

func drop(id: String, at: Vector2) -> void:
	var a := randf() * TAU
	picks.append({"id": id, "p": at, "v": Vector2.from_angle(a) * (50.0 + randf() * 50.0), "age": 0.0})


## combat.js pickRare / dropRare: a set piece you do not own yet, else 30 gold.
func drop_rare(at: Vector2) -> void:
	var pool: Array = []
	var items: Dictionary = Data.get_table("items")
	for id in items:
		if items[id].get("rare", "") == "set" and not owns(id):
			pool.append(id)
	if pool.is_empty():
		game.add_gold(30, at + Vector2(0, -30))
	else:
		drop(pool[randi() % pool.size()], at)


## world.js towerGearDrop: 10 % (30 % on boss floors) for a crafted piece of the floor's tier, tower gear from
## floor 15, a set piece from floor 8.
func tower_drop(f: int, at: Vector2) -> void:
	var boss := f % 5 == 0
	var ft := mini(8, 1 + f / 6)
	var items: Dictionary = Data.get_table("items")
	if randf() < (0.3 if boss else 0.1):
		var tier := maxi(0, ft - 1) if randf() < 0.3 else ft
		var pool: Array = []
		for id in items:
			if items[id].has("recipe") and gear_tier(id) == tier and not owns(id):
				pool.append(id)
		if pool.is_empty():
			for id in items:
				if items[id].has("recipe") and gear_tier(id) <= ft and not owns(id):
					pool.append(id)
		if not pool.is_empty():
			drop(pool[randi() % pool.size()], at)
	if f >= 15 and randf() < (0.06 if boss else 0.015):
		var tp: Array = TOKEN_GEAR.filter(func(id): return not owns(id))
		if not tp.is_empty():
			drop(tp[randi() % tp.size()], at)
	if f >= 8 and randf() < (0.08 if boss else 0.02):
		var pool2: Array = []
		for id in items:
			if items[id].get("rare", "") == "set" and not owns(id):
				pool2.append(id)
		if not pool2.is_empty():
			drop(pool2[randi() % pool2.size()], at)


## Pickups slide out, then fly to the hero within 2.2 tiles after 0.4 s (update.js picks).
func step(dt: float) -> void:
	var p: Player = game.player
	var T := WorldMap.T
	for k in picks:
		k["age"] += dt
		k["p"] += k["v"] * dt
		k["v"] *= maxf(0.0, 1.0 - dt * 4.0)
		var d: float = p.position.distance_to(k["p"])
		if k["age"] > 0.4 and d < T * 2.2 and d > 1.0 and p.dead <= 0.0:
			k["p"] += (p.position - k["p"]) / d * minf(d, 280.0 * dt)
		if k["age"] > 0.4 and d < T * 0.6 and p.dead <= 0.0:
			k["got"] = true
			collect(k["id"], k["p"])
	picks.assign(picks.filter(func(k): return not k.get("got", false)))
	queue_redraw()


func collect(id: String, at: Vector2) -> void:
	inv.append(id)
	var e := item(id)
	game.sfx.play("rare" if e.get("rare", "") == "set" else "pickup")
	game.fx.float_text(at + Vector2(0, -16), e.get("n", id), Color("#ffd27a"))
	var head := Data.L3("세트 장비 획득! ", "Set gear! ", "获得套装！") if e.get("rare", "") == "set" else Data.L3("장비 획득: ", "Gear: ", "获得装备：")
	game.toast(head + "[" + slot_name(e.get("slot", "")) + "] " + e.get("n", id) + (Data.L3(" — 가방(%s)에서 장착하세요", " — equip it from the bag (%s)", " — 在背包 (%s) 中装备") % Controls.key_name("bag")), 3.4)


func _draw() -> void:
	var now := Time.get_ticks_msec()
	for k in picks:
		var at: Vector2 = k["p"] + Vector2(0, sin(now / 180.0 + k["p"].x) * 2.0)
		var set: bool = item(k["id"]).get("rare", "") == "set"
		draw_circle(at, 9.0, Color(1.0, 0.85, 0.4, 0.25))
		draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Color("#c9a6ff") if set else Color("#ffd27a"))
		draw_rect(Rect2(at - Vector2(5, 5), Vector2(10, 10)), Color(0, 0, 0, 0.6), false, 1.0)
