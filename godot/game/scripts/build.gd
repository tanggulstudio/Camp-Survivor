## Build — the Defense building set, following the web build:
## data.js B (hp / solid / wall / door), defense.js (BCATS: Walls · Support · Manage, D_UNLOCK, gold-only cost =
## ceil(goldOf(recipe) × (1 − "cheap" passive))), input.js placeCheck / placeAt (within 7 tiles of the hero, not on
## the fire, a shop or the tower's spot, solid ones not on top of anyone; upgrade to Lv 5 with UPG costs, ×1.5 HP;
## demolish refunds half), update.js building ticks (healing brazier, auto-repairer, campfire warmth, spikes,
## scarecrows) and net.js damageBld. Walls get the wall-HP multiplier (token "Wall Reinforcement", the
## "Reinforced Walls" upgrade card); spikes get the "Venom Spikes" multiplier.
## Monsters walk the path field, where a solid building costs 400 steps: they go round when they can, and hit
## whatever solid building stands in their way when they cannot (engine.js cellCost / update.js block).
class_name Build
extends Node2D

## t -> [gold, hp, solid, wall, door, unlock round]
const DEF := {
	"wall": [4, 80, true, true, false, 1],
	"swall": [8, 220, true, true, false, 2],
	"iwall": [22, 520, true, true, false, 5],
	"door": [6, 100, true, true, true, 1],
	"spike": [5, 30, false, false, false, 1],
	"scarecrow": [12, 160, true, false, false, 3],
	"torch": [2, 20, false, false, false, 1],
	"fire": [9, 60, true, false, false, 1],
	"repairer": [42, 120, true, false, false, 4],
	"healfire": [38, 120, true, false, false, 6],
}
const CATS := [["wall", ["wall", "swall", "iwall", "door", "spike", "scarecrow"]],
	["make", ["torch", "fire", "repairer", "healfire"]], ["manage", ["upgrade", "demolish"]]]
## data.js UPG[lv] in gold (DGV): Lv1→2 w6 u4, Lv2→3 i4 a3, Lv3→4 a2 o3, Lv4→5 e3 d3.
const UPG := [0, 18, 34, 36, 84]
const COL := {"wall": "#8a6440", "swall": "#8f969c", "iwall": "#5d6670", "door": "#a0703c", "spike": "#b0b8a0",
	"scarecrow": "#c9a55a", "torch": "#ffb04a", "fire": "#ff7a2a", "repairer": "#7f9ab0", "healfire": "#7fe8aa"}

var game: Node
var bld := {}                 # cell -> {t, hp, max, lv, cd, hurt}
var open := false             # the build tray is out
var cat := 0
var tool := ""
var aim := -1                 # the cell the ghost shows
var mouse_aim := false        # the last aim came from the mouse
var flow_dirty := false
var hits := 0                 # test counters: building hits and buildings lost
var lost := 0


static func bname(t: String) -> String:
	match t:
		"wall": return Data.L3("나무 벽", "Wooden Wall", "木墙")
		"swall": return Data.L3("돌 벽", "Stone Wall", "石墙")
		"iwall": return Data.L3("철벽", "Iron Wall", "铁墙")
		"door": return Data.L3("나무 문", "Wooden Door", "木门")
		"spike": return Data.L3("가시 함정", "Spike Trap", "尖刺陷阱")
		"scarecrow": return Data.L3("허수아비", "Scarecrow", "稻草人")
		"torch": return Data.L3("횃불", "Torch", "火把")
		"fire": return Data.L3("모닥불", "Campfire", "篝火")
		"repairer": return Data.L3("자동 수리기", "Auto Repairer", "自动修理器")
		"healfire": return Data.L3("치유의 화로", "Healing Brazier", "治愈火炉")
		"upgrade": return Data.L3("업그레이드", "Upgrade", "升级")
		_: return Data.L3("철거", "Demolish", "拆除")


static func bdesc(t: String) -> String:
	match t:
		"wall", "swall", "iwall": return Data.L3("적의 길을 막아요", "Blocks the monsters' way", "阻挡怪物的道路")
		"door": return Data.L3("나는 지나가고 적은 막혀요", "You pass, monsters don't", "你能通过，怪物不能")
		"spike": return Data.L3("밟은 적에게 계속 피해", "Hurts monsters standing on it", "持续伤害踩上的敌人")
		"scarecrow": return Data.L3("3.6칸 안의 적을 끌어당겨요", "Draws monsters within 3.6 tiles", "吸引3.6格内的敌人")
		"torch": return Data.L3("밤을 밝혀요", "Lights the night", "照亮夜晚")
		"fire": return Data.L3("가까이 있으면 체력 회복", "Heals you while you stand near", "靠近时回复生命")
		"repairer": return Data.L3("4칸 안의 건물과 화톳불을 고쳐요", "Repairs buildings and the fire within 4 tiles", "修理4格内的建筑和篝火")
		"healfire": return Data.L3("3칸 안에서 매초 체력 회복", "Heals you every second within 3 tiles", "3格内每秒回复生命")
		"upgrade": return Data.L3("건물·화톳불 레벨 올리기 (최대 Lv5)", "Raise a building or the fire (max Lv5)", "提升建筑或篝火等级（最高Lv5）")
		_: return Data.L3("절반을 돌려받아요", "Refunds half", "返还一半")


static func cat_name(k: int) -> String:
	return [Data.L3("벽", "Walls", "墙"), Data.L3("지원", "Support", "辅助"), Data.L3("관리", "Manage", "管理")][k]


## The eight torches round the town square (world.js applyTown).
func place_town_torches() -> void:
	for o in WorldMap.TORCHES:
		var i: int = game.world.idx(WorldMap.CX + o[0], WorldMap.CY + o[1])
		bld[i] = {"t": "torch", "hp": 20.0, "max": 20.0, "lv": 1, "cd": 0.0, "hurt": 0.0}


func unlocked(t: String) -> bool:
	return not DEF.has(t) or game.director.day >= int(DEF[t][5])


func list() -> Array:
	return CATS[cat][1].filter(func(t): return unlocked(t))


func cost(t: String) -> int:
	return ceili(float(DEF[t][0]) * (1.0 - game.cls.pv("cheap")))


func is_solid(i: int) -> bool:
	return bld.has(i) and DEF[bld[i]["t"]][2]


# ---------- the tray ----------

func set_open(on: bool) -> void:
	open = on
	if not on:
		tool = ""
	game.hud.refresh_build()


func set_cat(k: int) -> void:
	cat = (k + CATS.size()) % CATS.size()
	tool = ""
	game.hud.refresh_build()


func select(t: String) -> void:
	tool = "" if tool == t else t
	if not open:
		open = true
	game.hud.refresh_build()


## 1–9: the n-th tool of the open tab (opens the tray).
func pick_slot(k: int) -> void:
	var L := list()
	if not open:
		open = true
	if k < L.size():
		select(L[k])
	else:
		game.hud.refresh_build()


# ---------- placing ----------

## placeCheck: {ok, why, g}
func check(t: String, i: int) -> Dictionary:
	var w: WorldMap = game.world
	if i < 0 or game.tower.active():
		return {"ok": false}
	var p: Player = game.player
	var far := w.cell_center(i).distance_to(p.position) > 7.0 * WorldMap.T
	# keep the tower's spot clear (3×3 round it)
	var tx := WorldMap.CX - 2
	var ty := WorldMap.CY - 5
	if absi(i % WorldMap.N - tx) <= 1 and absi(i / WorldMap.N - ty) <= 1 and t != "upgrade" and t != "demolish":
		return {"ok": false, "why": "site"}
	if t == "upgrade":
		var lv: int = game.core.core_lv if i == w.ci() else (bld[i]["lv"] if bld.has(i) else 0)
		if lv == 0:
			return {"ok": false}
		if lv >= 5:
			return {"ok": false, "why": "max"}
		return {"ok": game.gold >= UPG[lv] and not far, "why": "far" if far else "gold", "g": UPG[lv]}
	if i == w.ci():
		return {"ok": false}
	if t == "demolish":
		return {"ok": bld.has(i) and not far, "why": "far" if far else ""}
	if w.rock[i] or w.npc[i] or w.twall[i] or bld.has(i):
		return {"ok": false}
	var g := cost(t)
	if far:
		return {"ok": false, "why": "far", "g": g}
	if DEF[t][2]:
		var c := w.cell_center(i)
		var occ := func(q: Vector2, r: float) -> bool:
			return absf(q.x - c.x) < WorldMap.T / 2.0 + r and absf(q.y - c.y) < WorldMap.T / 2.0 + r
		if p.dead <= 0.0 and occ.call(p.position, 10.0):
			return {"ok": false, "g": g}
		for e in game.live_enemies():
			if occ.call(e.position, e.r):
				return {"ok": false, "g": g}
	return {"ok": game.gold >= g, "why": "gold", "g": g}


func place_at(i: int) -> void:
	if tool == "":
		return
	var ck := check(tool, i)
	if not ck["ok"]:
		var why: String = ck.get("why", "")
		var msg := ""
		match why:
			"site": msg = Data.L3("여긴 탑이 다시 세워질 자리라 비워 두자", "Keep the tower's spot clear", "这里是塔的位置，空着吧")
			"max": msg = Data.L3("이미 더 올릴 수 없을 만큼 튼튼해", "It can't go any higher", "已经无法再提升了")
			"far": msg = Data.L3("조금 더 가까이 가서 지어 볼까?", "Step a little closer to build", "再靠近一点来建造吧")
			"gold": msg = Data.L3("금화가 조금 모자라", "Not quite enough gold", "金币有点不够")
		if msg != "":
			game.toast(msg, 1.4)
		return
	var w: WorldMap = game.world
	var c := w.cell_center(i)
	match tool:
		"upgrade":
			game.gold -= ck["g"]
			if i == w.ci():
				game.core.core_lv += 1
				game.core.max_hp += 150
				game.core.hp = game.core.max_hp
				game.toast(Data.L3("화톳불 Lv%d · 최대 체력 +150", "Campfire Lv%d · max HP +150", "篝火 Lv%d · 最大生命+150") % game.core.core_lv, 2.4)
			else:
				var b: Dictionary = bld[i]
				b["lv"] += 1
				b["max"] = roundf(b["max"] * 1.5)
				b["hp"] = b["max"]
				game.toast(bname(b["t"]) + " Lv%d" % b["lv"] + Data.L3(" · 내구도 증가", " · sturdier", " · 耐久提升"), 2.0)
			game.fx.ring(c, 26.0, Color("#ffe08a"), 0.4)
		"demolish":
			var b: Dictionary = bld[i]
			game.gold += cost(b["t"]) / 2
			_remove(i)
		_:
			game.gold -= ck["g"]
			var hp := float(DEF[tool][1])
			if DEF[tool][3]:
				hp = roundf(hp * game.nights.wall_hp)
			bld[i] = {"t": tool, "hp": hp, "max": hp, "lv": 1, "cd": 0.0, "hurt": 0.0}
			if DEF[tool][3] and not DEF[tool][4]:
				w.solid[i] = 1
			if DEF[tool][2]:
				w.bsolid[i] = 1
				flow_dirty = true
			game.fx.ring(c, 18.0, Color("#e8d6a8"), 0.3)
	queue_redraw()


func _remove(i: int) -> void:
	if not bld.has(i):
		return
	var t: String = bld[i]["t"]
	bld.erase(i)
	game.world.solid[i] = 0
	game.world.bsolid[i] = 0
	if DEF[t][2]:
		flow_dirty = true
	queue_redraw()


## net.js damageBld.
func damage(i: int, d: float) -> void:
	if not bld.has(i):
		return
	var b: Dictionary = bld[i]
	b["hp"] -= d
	b["hurt"] = 0.12
	hits += 1
	if b["hp"] <= 0.0:
		game.fx.ring(game.world.cell_center(i), 16.0, Color("#a06a3c"), 0.3)
		lost += 1
		_remove(i)


## Reinforced Walls card: every building back to full.
func repair_all() -> void:
	for i in bld:
		bld[i]["hp"] = bld[i]["max"]


# ---------- each frame ----------

func tick(dt: float) -> void:
	var w: WorldMap = game.world
	var p: Player = game.player
	var T := float(WorldMap.T)
	for i in bld.keys():
		if not bld.has(i):
			continue
		var b: Dictionary = bld[i]
		b["hurt"] = maxf(0.0, b["hurt"] - dt)
		var c := w.cell_center(i)
		match b["t"]:
			"healfire":
				b["cd"] -= dt
				if b["cd"] <= 0.0:
					b["cd"] = 1.0
					if p.dead <= 0.0 and p.position.distance_to(c) < 3.0 * T and p.hp < p.pmax():
						var h: float = 5 + b["lv"] * 2
						p.hp = minf(p.pmax(), p.hp + h)
						game.fx.float_text(p.position + Vector2(0, -22), "+%d" % h, Color("#7fe8aa"))
			"repairer":
				var rate: float = 8.0 * (1.0 + (b["lv"] - 1) * 0.5) * dt
				var x0: int = i % WorldMap.N
				var y0: int = i / WorldMap.N
				for dy in range(-4, 5):
					for dx in range(-4, 5):
						var j := w.idx(x0 + dx, y0 + dy)
						if j == w.ci():
							if game.core.hp < game.core.max_hp:
								game.core.hp = minf(game.core.max_hp, game.core.hp + rate * 0.5)
							continue
						if j != i and bld.has(j) and bld[j]["hp"] < bld[j]["max"]:
							bld[j]["hp"] = minf(bld[j]["max"], bld[j]["hp"] + rate)
			"fire":
				if p.dead <= 0.0 and c.distance_to(p.position) < 2.6 * T:
					p.hp = minf(p.pmax(), p.hp + 5.0 * dt)
	if flow_dirty:
		flow_dirty = false
		w.compute_flow()
	queue_redraw()


## update.js: a monster on a spike takes 18 × Venom Spikes per second, and the spike wears down 2 HP a second.
func spike_tick(e: Enemy, dt: float) -> void:
	var i: int = game.world.cell_of(e.position)
	if i < 0 or not bld.has(i) or bld[i]["t"] != "spike" or e.dig:
		return
	e.hit_dot(18.0 * game.nights.spike * dt)
	bld[i]["hp"] -= dt * 2.0
	if bld[i]["hp"] <= 0.0:
		_remove(i)


## The nearest scarecrow within 3.6 tiles, or -1.
func scarecrow_near(at: Vector2) -> int:
	var best := -1
	var bd := 3.6 * WorldMap.T
	for i in bld:
		if bld[i]["t"] == "scarecrow":
			var d: float = game.world.cell_center(i).distance_to(at)
			if d < bd:
				bd = d
				best = i
	return best


## The nearest solid building within 5 cells (archers shoot at it when nothing else is in range).
func solid_near(at: Vector2, rng: float) -> int:
	var best := -1
	var bd := rng
	for i in bld:
		if DEF[bld[i]["t"]][2]:
			var d: float = game.world.cell_center(i).distance_to(at)
			if d < bd:
				bd = d
				best = i
	return best


# ---------- aim and ghost ----------

## The cell in front of the hero (keyboard / pad aim).
func front_cell() -> int:
	var p: Player = game.player
	return game.world.cell_of(p.position + Vector2.from_angle(p.face) * WorldMap.T * 1.1)


func _draw() -> void:
	var w: WorldMap = game.world
	var T := float(WorldMap.T)
	for i in bld:
		var b: Dictionary = bld[i]
		var c := w.cell_center(i)
		var col := Color(COL[b["t"]])
		if b["hurt"] > 0.0:
			col = col.lerp(Color.WHITE, 0.6)
		match b["t"]:
			"wall", "swall", "iwall":
				draw_rect(Rect2(c - Vector2(T, T) / 2.0, Vector2(T, T)), col)
				draw_rect(Rect2(c - Vector2(T, T) / 2.0, Vector2(T, T)), col.darkened(0.4), false, 2.0)
				if b["t"] != "wall":
					draw_line(c + Vector2(-T / 2, 0), c + Vector2(T / 2, 0), col.darkened(0.3), 1.0)
			"door":
				draw_rect(Rect2(c - Vector2(T, T) / 2.0, Vector2(T, T)), col.darkened(0.2))
				draw_rect(Rect2(c - Vector2(T * 0.3, T * 0.45), Vector2(T * 0.6, T * 0.9)), col)
			"spike":
				for k in 4:
					var o := Vector2(-8 + (k % 2) * 16, -8 + (k / 2) * 16) * 0.6
					draw_colored_polygon(PackedVector2Array([c + o + Vector2(-4, 4), c + o + Vector2(4, 4), c + o + Vector2(0, -6)]), col)
			"scarecrow":
				draw_line(c + Vector2(0, 12), c + Vector2(0, -10), Color("#6b4a2c"), 3.0)
				draw_line(c + Vector2(-10, -4), c + Vector2(10, -4), Color("#6b4a2c"), 3.0)
				draw_circle(c + Vector2(0, -12), 6.0, col)
			"torch":
				draw_line(c + Vector2(0, 10), c + Vector2(0, -4), Color("#6b4a2c"), 3.0)
				draw_circle(c + Vector2(0, -7), 4.5, col)
			"fire", "healfire":
				draw_circle(c + Vector2(0, 6), 10.0, Color("#5a4a3a"))
				draw_colored_polygon(PackedVector2Array([c + Vector2(-7, 6), c + Vector2(7, 6), c + Vector2(0, -12)]), col)
			"repairer":
				draw_rect(Rect2(c - Vector2(11, 11), Vector2(22, 22)), col)
				draw_line(c + Vector2(-6, 6), c + Vector2(6, -6), Color("#2a3440"), 3.0)
		if b["lv"] > 1:
			draw_string(ThemeDB.fallback_font, c + Vector2(-T / 2 + 2, -T / 2 + 10), str(b["lv"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color("#ffe08a"))
		if b["hp"] < b["max"]:
			var fr: float = clampf(b["hp"] / b["max"], 0.0, 1.0)
			draw_rect(Rect2(c + Vector2(-T / 2 + 3, T / 2 - 5), Vector2(T - 6, 3)), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(c + Vector2(-T / 2 + 3, T / 2 - 5), Vector2((T - 6) * fr, 3)), Color("#7fe87a"))
	# the ghost for the chosen tool
	if open and tool != "" and aim >= 0:
		var ck := check(tool, aim)
		var c := w.cell_center(aim)
		var gc := Color(0.5, 1.0, 0.5, 0.35) if ck["ok"] else Color(1.0, 0.4, 0.35, 0.35)
		draw_rect(Rect2(c - Vector2(T, T) / 2.0, Vector2(T, T)), gc)
		draw_rect(Rect2(c - Vector2(T, T) / 2.0, Vector2(T, T)), Color(gc, 0.9), false, 1.5)
