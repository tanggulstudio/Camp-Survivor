## Shops — the town shops of the Defense build (classes.js dShopItems / dBuy / dPrice, DSHOP_N), the jeweler's
## permanent gems (added to the class passives, classes.js pv) and bombs (combat.js throwBomb / bombBlast).
## Prices that grow: stones ×1.08, gems ×1.4, guards ×2, souls ×1.5 per purchase.
## A row may also cost stones ("es"): relic upgrades and rerolls (altar), companion gear (inn).
## The smith's gear lives in Gear, the tower's token shop in Tower.
class_name Shops
extends Node2D

## Town NPC spots (world.js NPCS: dx, dy) and what each opens.
const NPCS := WorldMap.NPCS

var game: Node
var buys := {}                # price key -> times bought
var gems := {}                # gem -> level
var bombs := 0
var bomb_cd := 0.0
var talk := ""                # the shop in reach (update.js S.talk)


static func shop_name(id: String) -> Array:
	match id:
		"smith": return [Data.L3("대장장이", "Blacksmith", "铁匠"), Data.L3("무기·방어구·신발·장신구 판매, 장비 강화", "Weapons, armor, boots and accessories; gear upgrades", "出售武器、防具、鞋子、饰品；强化装备")]
		"shop": return [Data.L3("잡화점", "General Store", "杂货店"), Data.L3("물약·수리 키트·폭탄·강화석", "Potions, repair kits, bombs, stones", "药水、修理包、炸弹、强化石")]
		"gem": return [Data.L3("보석상", "Jeweler", "珠宝商"), Data.L3("영구 보석: 살수록 계속 강해져요", "Permanent gems that keep stacking", "永久宝石：越买越强")]
		"inn": return [Data.L3("여관", "Inn", "旅馆"), Data.L3("휴식과 경비병 고용", "Rest and hire guards", "休息与雇佣守卫")]
		"wander": return [Data.L3("떠돌이 상인", "Wandering Merchant", "流浪商人"), Data.L3("오늘만 파는 희귀한 물건", "Rare goods, today only", "仅今日出售的稀有物品")]
		"altar": return [Data.L3("태양의 제단", "Sun Altar", "太阳祭坛"), Data.L3("화톳불 축복과 보스의 혼", "Campfire blessing and boss souls", "篝火祝福与首领之魂")]
		_: return [Data.L3("도전의 탑", "Challenge Tower", "挑战之塔"), ""]


func npc_pos(k: int) -> Vector2:
	return Vector2((WorldMap.CX + NPCS[k][1] + 0.5) * WorldMap.T, (WorldMap.CY + NPCS[k][2] + 0.5) * WorldMap.T)


## update.js S.talk = nearTalk(1.9 tiles): the shop the hero stands next to, or "".
func near() -> String:
	var p: Player = game.player
	var best := ""
	var bd := 1.9 * WorldMap.T
	for k in NPCS.size():
		var d := p.position.distance_to(npc_pos(k))
		if d < bd:
			bd = d
			best = NPCS[k][0]
	return best


func price(k: String, base: float, grow: float) -> int:
	return roundi(base * pow(grow, buys.get(k, 0)))


## Gems add to the class passive of the same name (classes.js pv: gems[k] × GEMS[k].v).
func gem_v(k: String) -> float:
	var G: Dictionary = Data.get_table("gems").get(k, {})
	return gems.get(k, 0) * float(G.get("v", 0)) if not G.is_empty() else 0.0


## The rows of a town shop: {k, n, d, g, off}.
func items(id: String) -> Array:
	var d: int = game.director.day
	var p: Player = game.player
	var core: Campfire = game.core
	var L := []
	if id == "wander":
		return game.events.stall()
	match id:
		"shop":
			L.append({"k": "potion", "n": Data.L3("회복 물약", "Healing Potion", "治疗药水"), "d": Data.L3("지금 체력 60% 회복", "Heal 60% HP now", "立即回复60%生命"), "g": 15 + d * 2})
			L.append({"k": "kit", "n": Data.L3("화톳불 수리 키트", "Campfire Repair Kit", "篝火修理包"), "d": Data.L3("화톳불 30% 회복", "Heal the campfire 30%", "篝火回复30%"), "g": 40 + d * 4, "off": core.hp >= core.max_hp})
			L.append({"k": "bomb", "n": Data.L3("폭탄 3개", "3 Bombs", "3个炸弹"), "d": Data.L3("%s키로 던져요", "Throw with %s", "按%s投掷") % Controls.key_name("bomb"), "g": 30 + d})
			L.append({"k": "stone", "n": Data.L3("강화석", "Upgrade Stone", "强化石") + " ×2", "d": Data.L3("무기 강화 재료. 살 때마다 조금씩 비싸져요", "Weapon upgrade material. Price rises each time", "武器强化材料。每次购买略微涨价"), "g": price("stone", 30, 1.08)})
		"gem":
			var G: Dictionary = Data.get_table("gems")
			for k in G:
				var lv: int = gems.get(k, 0)
				var mx: bool = G[k].has("max") and lv >= int(G[k]["max"])
				L.append({"k": "gem_" + k, "n": G[k]["n"] + " Lv %d" % lv + (" (MAX)" if mx else ""),
					"d": ClassSys.pk_text(k, snappedf(float(G[k]["v"]) * (lv + 1), 0.001)) + Data.L3(" (영구, 계속 올릴 수 있어요)", " (permanent, stackable)", "（永久，可叠加）"),
					"g": price("gem_" + k, 100, 1.4), "off": mx})
		"inn":
			L.append({"k": "rest", "n": Data.L3("휴식", "Rest", "休息"), "d": Data.L3("체력을 모두 채워요", "Restore full HP", "回满生命"), "g": 10 + d, "off": p.hp >= p.pmax()})
			var gs: int = game.nights.guards
			L.append({"k": "guard", "n": Data.L3("경비병 고용", "Hire a Guard", "雇佣守卫") + " (%d/3)" % gs, "d": Data.L3("계속 곁에서 싸우는 경비병 (최대 3명)", "A guard who fights beside you for good (up to 3)", "永久并肩作战的守卫（最多3名）"), "g": price("guard", 150, 2), "off": gs >= 3})
		"altar":
			var cs: ClassSys = game.cls
			L.append({"k": "bless", "n": Data.L3("화톳불 축복", "Campfire Blessing", "篝火祝福") + (" Lv %d" % cs.bless if cs.bless > 0 else ""), "d": Data.L3("화톳불 최대 체력 +12%, 내 공격력 +3%", "+12% campfire max HP, +3% ATK", "篝火最大生命+12%，攻击+3%"), "g": cs.bless_cost()})
			L.append({"k": "soul", "n": Data.L3("보스의 혼", "Boss Soul", "首领之魂") + " ×1", "d": Data.L3("금화로 보스의 혼을 사요. 살 때마다 비싸져요", "Buy a boss soul with gold. Price rises each time", "用金币购买首领之魂。每次涨价"), "g": price("soul", 400, 1.5)})
			var rl: Relics = game.relics
			for rid in rl.own:
				var n: int = int(rl.lv.get(rid, 0))
				var mx := n >= Relics.UP_MAX
				var c := rl.up_cost(rid)
				L.append({"k": "rup_" + rid, "n": Data.L3("유물 강화: ", "Relic upgrade: ", "遗物强化：") + Relics.name_of(rid) + (" +%d" % n if n > 0 else "") + (" (MAX)" if mx else " → +%d" % (n + 1)),
					"d": Data.L3("효과 +25%씩 (최대 +3)", "+25% effect per step (up to +3)", "效果每级+25%（最多+3）"), "g": c["g"], "es": c["es"], "off": mx})
			if not rl.own.is_empty():
				var rc := rl.reroll_cost()
				L.append({"k": "rroll", "n": Data.L3("유물 다시 굴리기", "Reroll a relic", "重掷遗物"),
					"d": Data.L3("%s → 가지지 않은 유물 하나 (강화 단계는 그대로)", "%s → a relic you don't have (keeps its upgrade)", "%s → 一个未拥有的遗物（保留强化等级）") % Relics.name_of(rl.reroll_target()),
					"g": rc["g"], "es": rc["es"], "off": not rl.can_reroll()})
	game.days.shop_rows(id, L)
	# dmp.js: the campfire belongs to the host, so a friend can't buy what changes it
	if game.net.is_client():
		for o in L:
			if o["k"] in ["kit", "bless"]:
				o["off"] = true
				o["d"] = Data.L3("호스트만 쓸 수 있어요", "Only the host can use this", "只有房主可以使用")
	return L


func buy(id: String, k: String) -> void:
	if id == "wander":
		game.events.buy(k)
		return
	var it := {}
	for o in items(id):
		if o["k"] == k:
			it = o
	if it.is_empty() or it.get("off", false) or game.gold < it["g"] or game.estone < int(it.get("es", 0)):
		game.sfx.play("err")
		return
	game.gold -= it["g"]
	game.estone -= int(it.get("es", 0))
	game.sfx.play("coin")
	buys[k] = buys.get(k, 0) + 1
	var p: Player = game.player
	var core: Campfire = game.core
	if game.days.shop_buy(k) and k != "rest":
		return
	match k:
		"potion": p.hp = minf(p.pmax(), p.hp + p.pmax() * 0.6)
		"kit":
			var h := core.max_hp * 0.3
			core.hp = minf(core.max_hp, core.hp + h)
			game.fx.float_text(core.position + Vector2(0, -30), "+%d" % roundi(h), Color("#a8ff9a"))
		"bomb": bombs += 3
		"stone": game.estone += 2
		"rest": p.hp = p.pmax()
		"guard": game.nights.guards += 1
		"bless":
			game.gold += it["g"]      # do_bless takes the gold itself
			game.cls.do_bless()
		"soul": game.soul += 1
		"rroll": game.relics.reroll()
		_:
			if k.begins_with("rup_"):
				game.relics.upgrade(k.substr(4))
			if k.begins_with("gem_"):
				var g := k.substr(4)
				gems[g] = gems.get(g, 0) + 1
				p.hp = minf(p.hp, p.pmax())


## X: throw a bomb at the nearest foe within 6 tiles (else 3.2 tiles ahead); 1.9-tile blast for ATK × 2.5 + 25.
func throw_bomb() -> void:
	var p: Player = game.player
	if p.dead > 0.0 or game.menu_open() or game.director.phase == "over":
		return
	if bombs <= 0:
		game.toast(Data.L3("폭탄이 없어요. 잡화점에서 살 수 있어요", "No bombs. Buy them at the general store", "没有炸弹。可以在杂货店购买"), 2.4)
		return
	if bomb_cd > 0.0:
		return
	bomb_cd = 0.6
	bombs -= 1
	var tg: Enemy = null
	var td := 6.0 * WorldMap.T
	for e in game.live_enemies():
		var dd: float = e.position.distance_to(p.position)
		if dd < td:
			td = dd
			tg = e
	var to := tg.position if tg else p.position + Vector2.from_angle(p.face) * 3.2 * WorldMap.T
	game.shots.throw_bomb(p.position + Vector2(0, -8), to)


func tick(dt: float) -> void:
	bomb_cd = maxf(0.0, bomb_cd - dt)
	var t := near() if not game.tower.active() else ""
	if t == "" and game.events.near_merchant():
		t = "wander"
	if t != talk:
		talk = t
	queue_redraw()


## F / Space / the pad's A, or a tap within 3.2 tiles: open the shop in reach.
func open_talk() -> bool:
	if talk == "":
		return false
	game.hud.open_shop("tower" if talk == "tower" else talk)
	return true


## F / the Shop button: the shop in reach; by day the general store opens from anywhere, by night only up close.
func open_any() -> bool:
	if open_talk():
		return true
	if game.director.phase == "day" and not game.tower.active():
		game.hud.open_shop("shop")
		return true
	return false


const HUT := {"shop": "#c98a4a", "smith": "#8a8f99", "gem": "#7a5ac9", "inn": "#b0623a", "tower": "#6a6a8a", "altar": "#e0b84a"}


## Town buildings (sprites.js drawTownArt; a coloured stall if a picture is missing) with their sign, and "F · name" over the one in reach.
func _draw() -> void:
	var T := float(WorldMap.T)
	var font := ThemeDB.fallback_font
	for k in NPCS.size():
		var id: String = NPCS[k][0]
		var c := npc_pos(k)
		var col := Color(HUT[id])
		var im := SpriteArt.tex(SpriteArt.TOWN[id])
		var top := -0.95 * T
		if im != null:
			# sprites.js drawTownArt: the building stands on the tile, a shadow under it, a violet shimmer on the altar and tower
			var h: float = SpriteArt.TOWN_H[id]
			var w := h * im.get_width() / im.get_height()
			var by := c.y + 16.0
			draw_set_transform(Vector2(c.x, by - 2.0), 0.0, Vector2(w * 0.42, 7.0))
			draw_circle(Vector2.ZERO, 1.0, Color(0, 0, 0, 0.28))
			draw_set_transform(Vector2.ZERO)
			draw_texture_rect(im, Rect2(c.x - w / 2.0, by - h, w, h), false)
			if id == "altar" or id == "tower":
				var pu := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 400.0)
				draw_set_transform(Vector2(c.x, by - h * 0.35), 0.0, Vector2(w * 0.45, h * 0.4))
				draw_circle(Vector2.ZERO, 1.0, Color(180 / 255.0, 140 / 255.0, 1.0, 0.08 + 0.08 * pu))
				draw_set_transform(Vector2.ZERO)
			top = 16.0 - h - 4.0
		else:
			draw_rect(Rect2(c - Vector2(T * 0.45, T * 0.3), Vector2(T * 0.9, T * 0.75)), col.darkened(0.35))
			draw_colored_polygon(PackedVector2Array([c + Vector2(-T * 0.6, -T * 0.25), c + Vector2(T * 0.6, -T * 0.25), c + Vector2(0, -T * 0.8)]), col)
			if id == "tower":
				draw_rect(Rect2(c - Vector2(T * 0.22, T * 1.3), Vector2(T * 0.44, T * 1.05)), col.lightened(0.1))
				top = -1.4 * T
		var big := id == talk
		# name tags only when the hero is close (4 tiles), so the town is not covered in words
		if not big and c.distance_to(game.player.position) > 4.0 * T:
			continue
		var nm: String = shop_name(id)[0]
		var txt := ((Data.L3("상점 버튼 · ", "Shop button · ", "商店按钮 · ") if Controls.touch_mode else Controls.key_name("shop") + " · ") + nm) if big else nm
		var fs := 13 if big else 10
		var y := top - 8.0 if big else top
		var w := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		# the sign steps up over the hero's head instead of covering the hero
		var pp: Vector2 = game.player.position
		var hero := Rect2(pp.x - 20.0, pp.y - 62.0, 40.0, 76.0)
		if Rect2(c.x - w / 2.0 - 6.0, c.y + y - fs - 3.0, w + 12.0, fs + 9.0).intersects(hero):
			y = minf(y, pp.y - (80.0 if Meta.title != "" else 66.0) - c.y)
		if big:
			draw_rect(Rect2(c + Vector2(-w / 2 - 6, y - fs - 3), Vector2(w + 12, fs + 9)), Color(0, 0, 0, 0.65))
		draw_string_outline(font, c + Vector2(-w / 2, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, 3, Color(0, 0, 0, 0.8))
		draw_string(font, c + Vector2(-w / 2, y), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color("#ffd27a") if big else Color("#f0eedf"))
