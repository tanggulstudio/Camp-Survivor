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
	["make", ["torch", "fire", "repairer", "healfire"]], ["manage", ["move", "repair", "upgrade", "evolve", "demolish"]]]
## input.js MANAGE (tools that act on a building already there; a tap first shows what they would do) and EVOLVE.
const MANAGE := ["upgrade", "evolve", "repair", "demolish"]
const EVOLVE := {"wall": "swall", "swall": "iwall", "fire": "healfire"}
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
var mv_from := -1             # move: the building picked up, or -1
var msel := -1                # manage tools: the cell whose info a tap showed (the next tap acts)
var msel_t := ""
var _free := false            # move: the destination check ignores the price
var _remote := false          # placing for a friend (multiplayer): they paid already, the host's gold stays
var _from := Vector2.INF      # placing for a friend: their position decides "too far"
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
		"move": return Data.L3("옮기기", "Move", "移动")
		"repair": return Data.L3("수리", "Repair", "修理")
		"evolve": return Data.L3("진화", "Evolve", "进化")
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
		"move": return Data.L3("건물을 누른 다음 놓을 자리를 눌러요 (무료)", "Tap a building, then where it should go (free)", "点建筑，再点要放的位置（免费）")
		"repair": return Data.L3("깎인 내구도를 채워요 (잃은 비율 × 반값)", "Refills lost durability (half price × share lost)", "补满耐久（损失比例×半价）")
		"evolve": return Data.L3("나무 벽→돌 벽→철벽, 모닥불→치유의 화로 (레벨 유지)", "Wood→stone→iron wall, campfire→healing brazier (keeps level)", "木墙→石墙→铁墙，篝火→治愈火炉（保留等级）")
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


## input.js repairCost: half the price, times the share of durability lost.
func repair_cost(i: int) -> int:
	var b: Dictionary = bld[i]
	return ceili(cost(b["t"]) * 0.5 * (1.0 - b["hp"] / b["max"]))


## input.js evoCost: the new building's price less 60 % of the old one's.
func evo_cost(from: String, to: String) -> int:
	return maxi(0, cost(to) - floori(cost(from) * 0.6))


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
	mv_from = -1
	game.hud.refresh_build()


func select(t: String) -> void:
	tool = "" if tool == t else t
	mv_from = -1
	msel = -1
	if tool == "move":
		game.toast(Data.L3("옮길 건물을 누른 다음, 놓을 자리를 눌러 주세요", "Tap a building, then tap where it should go", "先点要移动的建筑，再点要放的位置"), 2.6)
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
	var far := w.cell_center(i).distance_to(p.position if _from == Vector2.INF else _from) > 7.0 * WorldMap.T
	if t == "move":
		if mv_from < 0 or not bld.has(mv_from):
			mv_from = -1
			return {"ok": bld.has(i) and not far, "why": "far" if far and bld.has(i) else "pick", "pick": true}
		if i == mv_from:
			return {"ok": true, "cancel": true}
		_free = true
		var ck := check(bld[mv_from]["t"], i)
		_free = false
		ck["dest"] = true
		return ck
	# keep the tower's spot clear (3×3 round it)
	var tx := WorldMap.CX - 2
	var ty := WorldMap.CY - 5
	if absi(i % WorldMap.N - tx) <= 1 and absi(i / WorldMap.N - ty) <= 1 and not MANAGE.has(t):
		return {"ok": false, "why": "site"}
	if t == "upgrade":
		var lv: int = game.core.core_lv if i == w.ci() else (bld[i]["lv"] if bld.has(i) else 0)
		if lv == 0:
			return {"ok": false}
		if lv >= 5:
			return {"ok": false, "why": "max"}
		return {"ok": _afford(UPG[lv]) and not far, "why": "far" if far else "gold", "g": UPG[lv]}
	if t == "evolve":
		if not bld.has(i) or not EVOLVE.has(bld[i]["t"]):
			return {"ok": false, "why": "noevo" if i != w.ci() else ""}
		var to: String = EVOLVE[bld[i]["t"]]
		if not unlocked(to):
			return {"ok": false, "why": "lockevo", "to": to}
		var ge := evo_cost(bld[i]["t"], to)
		return {"ok": _afford(ge) and not far, "why": "far" if far else "gold", "g": ge}
	if i == w.ci():
		return {"ok": false}
	if t == "demolish":
		return {"ok": bld.has(i) and not far, "why": "far" if far else ""}
	if t == "repair":
		if not bld.has(i):
			return {"ok": false}
		var gr := repair_cost(i)
		if bld[i]["hp"] >= bld[i]["max"]:
			return {"ok": false, "why": "whole", "g": gr}
		return {"ok": _afford(gr) and not far, "why": "far" if far else "gold", "g": gr}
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
	return {"ok": _afford(g), "why": "gold", "g": g}


func _afford(g: int) -> bool:
	return _free or _remote or game.gold >= g


func _pay(g: int) -> void:
	if not _remote:
		game.gold -= g


func flags_at(i: int) -> void:
	_flags(i)
	queue_redraw()


## net.js: a friend's build request, placed by the host where they stand. Returns false if it can't go there.
func remote_place(i: int, at: Vector2) -> bool:
	_remote = true
	_from = at
	var ok: bool = check(tool, i)["ok"]
	if ok:
		place_at(i)
	_remote = false
	_from = Vector2.INF
	return ok


## net.js move request from a friend.
func remote_move(f: int, to: int, at: Vector2) -> bool:
	if not bld.has(f) or f == to:
		return false
	_from = at
	var keep := mv_from
	mv_from = f
	var ck := check("move", to)
	mv_from = keep
	_from = Vector2.INF
	if not ck["ok"] or not ck.has("dest"):
		return false
	bld[to] = bld[f]
	bld.erase(f)
	_flags(f)
	_flags(to)
	game.fx.ring(game.world.cell_center(to), WorldMap.T * 0.8, Color("#8ad0ff"), 0.4)
	queue_redraw()
	return true


## input.js manageInfo: what a manage tool would do to the building at i — {title, lines, ok}, or {} if nothing.
func manage_info(t: String, i: int) -> Dictionary:
	var w: WorldMap = game.world
	if i < 0 or (i != w.ci() and not bld.has(i)):
		return {}
	var nm := Data.L3("화톳불", "Campfire", "篝火") if i == w.ci() else bname(bld[i]["t"])
	var gl := func(g: int) -> String:
		return Data.L3("금화 %d", "%d gold", "金币 %d") % g + (Data.L3(" (보유 %d)", " (have %d)", "（持有 %d）") % game.gold if game.gold < g else "")
	if t == "upgrade":
		var lv: int = game.core.core_lv if i == w.ci() else bld[i]["lv"]
		if lv >= 5:
			return {"title": nm + " Lv%d" % lv + Data.L3(" · 최고 단계", " · top level", " · 最高等级"), "lines": "", "ok": false}
		var sub := Data.L3("최대 체력 +150", "max HP +150", "最大生命+150") if i == w.ci() else Data.L3("내구도 ×1.5", "durability ×1.5", "耐久×1.5")
		return {"title": nm + " Lv%d → Lv%d" % [lv, lv + 1] + " · " + sub, "lines": gl.call(UPG[lv]), "ok": game.gold >= UPG[lv]}
	if i == w.ci():
		return {}
	var b: Dictionary = bld[i]
	match t:
		"repair":
			if b["hp"] >= b["max"]:
				return {"title": nm + Data.L3(" · 멀쩡해요", " · in good shape", " · 完好无损"), "lines": "", "ok": false}
			var g := repair_cost(i)
			return {"title": nm + Data.L3(" 수리 (%d/%d)", " repair (%d/%d)", " 修理（%d/%d）") % [roundi(b["hp"]), roundi(b["max"])], "lines": gl.call(g), "ok": game.gold >= g}
		"evolve":
			if not EVOLVE.has(b["t"]):
				return {"title": nm + Data.L3(" · 더 위 단계 건물이 없어요", " · nothing higher", " · 没有更高阶的建筑"), "lines": "", "ok": false}
			var to: String = EVOLVE[b["t"]]
			if not unlocked(to):
				return {"title": nm + " → " + bname(to), "lines": Data.L3("아직 %s이(가) 열리지 않았어요", "%s is not open yet", "%s尚未解锁") % bname(to), "ok": false}
			var g := evo_cost(b["t"], to)
			return {"title": nm + " → " + bname(to) + Data.L3(" · 레벨 유지", " · keeps its level", " · 保留等级"), "lines": gl.call(g), "ok": game.gold >= g}
		"demolish":
			return {"title": nm + Data.L3(" 철거 · 돌려받는 금화", " demolish · gold back", " 拆除 · 返还金币"), "lines": "+%d" % (cost(b["t"]) / 2), "ok": true}
	return {}


## A tap or click (input.js tap): manage tools show what they would do first and act on the second tap.
func tap(i: int) -> void:
	if MANAGE.has(tool):
		var m := manage_info(tool, i)
		if m.is_empty():
			msel = -1
			queue_redraw()
			return
		if msel != i or msel_t != tool:
			msel = i
			msel_t = tool
			var msg: String = m["title"] + (" · " + m["lines"] if m["lines"] != "" else "")
			if m["ok"]:
				msg += Data.L3(" — 한 번 더 누르면 ", " — tap again to ", " — 再点一次") + bname(tool)
			game.toast(msg, 2.6)
			queue_redraw()
			return
		msel = -1
	place_at(i)


func place_at(i: int) -> void:
	if tool == "":
		return
	if tool == "move":
		_move_tap(i)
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
			"noevo": msg = Data.L3("이 건물은 더 위 단계가 없어요", "This building has no higher stage", "这个建筑没有更高阶")
			"lockevo": msg = Data.L3("%s은(는) 아직 열리지 않았어요", "%s is not open yet", "%s尚未解锁") % bname(ck["to"])
			"whole": msg = Data.L3("멀쩡해요", "It's in good shape", "完好无损")
		if msg != "":
			game.toast(msg, 1.4)
			game.sfx.play("err")
		return
	var w: WorldMap = game.world
	var c := w.cell_center(i)
	if game.net.is_client():
		# a friend pays from their own gold and asks the host to do it (refunded if the host can't)
		var g: int = int(ck.get("g", 0))
		if tool == "demolish":
			g = -(cost(bld[i]["t"]) / 2)
		game.gold -= g
		game.net.send_host({"build": tool, "i": i, "g": g})
		game.sfx.play("upgrade" if tool in ["upgrade", "evolve"] else "build")
		game.fx.ring(c, 18.0, Color("#e8d6a8"), 0.3)
		return
	match tool:
		"upgrade":
			_pay(ck["g"])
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
			game.fx.burst(c, Color("#ffe08a"), 14)
			game.sfx.play("upgrade")
		"demolish":
			var b: Dictionary = bld[i]
			_pay(-(cost(b["t"]) / 2))
			_remove(i)
			game.fx.burst(c, Color("#a06a3c"), 6)
			game.sfx.play("build")
		"repair":
			_pay(ck["g"])
			bld[i]["hp"] = bld[i]["max"]
			game.fx.float_text(c + Vector2(0, -12), Data.L3("수리", "Repaired", "修理"), Color("#bfe3a8"))
			game.sfx.play("build")
		"evolve":
			# input.js placeAt evolve: the level stays, HP is the new building's × wall multiplier × 1.5^(lv−1)
			var b: Dictionary = bld[i]
			var to: String = EVOLVE[b["t"]]
			_pay(ck["g"])
			var lv: int = b["lv"]
			var hp := roundf(float(DEF[to][1]) * (game.nights.wall_hp if DEF[to][3] else 1.0) * pow(1.5, lv - 1))
			bld[i] = {"t": to, "hp": hp, "max": hp, "lv": lv, "cd": 0.0, "hurt": 0.0}
			_flags(i)
			game.fx.ring(c, float(WorldMap.T), Color("#7fe8aa"), 0.5)
			game.fx.burst(c, Color("#7fe8aa"), 20)
			game.sfx.play("upgrade")
			game.toast(bname(b["t"]) + Data.L3("이(가) %s(으)로 바뀌었어요! 레벨은 그대로예요", " became a %s! Its level stays", "变成了%s！等级不变") % bname(to), 2.6)
		_:
			_pay(ck["g"])
			var hp := float(DEF[tool][1])
			if DEF[tool][3]:
				hp = roundf(hp * game.nights.wall_hp)
			bld[i] = {"t": tool, "hp": hp, "max": hp, "lv": 1, "cd": 0.0, "hurt": 0.0}
			_flags(i)
			game.fx.ring(c, 18.0, Color("#e8d6a8"), 0.3)
			game.fx.burst(c, Color("#e8d6a8"), 5)
			game.sfx.play("build")
	queue_redraw()


func refresh_flags(i: int) -> void:
	_flags(i)


## Sets the map flags for cell i from what stands there: walls (not doors) stop the hero, solid buildings
## stop monsters and change the path field.
func _flags(i: int) -> void:
	var w: WorldMap = game.world
	var t: String = bld[i]["t"] if bld.has(i) else ""
	var was := w.bsolid[i]
	w.solid[i] = 1 if t != "" and DEF[t][3] and not DEF[t][4] else 0
	w.bsolid[i] = 1 if t != "" and DEF[t][2] else 0
	if was != w.bsolid[i]:
		flow_dirty = true


## input.js moveTap / moveBld: pick a building up, then tap the new spot (same building again cancels). Free.
func _move_tap(i: int) -> void:
	var ck := check("move", i)
	if ck.has("pick"):
		if not ck["ok"]:
			if ck["why"] == "far":
				game.toast(Data.L3("조금 더 가까이 가서 지어 볼까?", "Step a little closer to build", "再靠近一点来建造吧"), 1.5)
			else:
				game.toast(Data.L3("옮길 건물을 눌러 주세요", "Tap the building you want to move", "请点击要移动的建筑"), 1.5)
			return
		mv_from = i
		game.toast(Data.L3("[%s] 건물을 집었어요. 옮길 자리를 눌러 주세요 (같은 건물을 다시 누르면 취소)", "Picked up %s. Tap where it should go (tap it again to cancel)", "拿起了[%s]。请点击要放的位置（再点同一建筑取消）") % bname(bld[i]["t"]), 3.2)
		queue_redraw()
		return
	if ck.has("cancel"):
		mv_from = -1
		game.toast(Data.L3("옮기기를 취소했어요", "Move cancelled", "已取消移动"), 1.4)
		queue_redraw()
		return
	if not ck["ok"]:
		var why: String = ck.get("why", "")
		if why == "far":
			game.toast(Data.L3("너무 멀어요. 조금 더 가까이 가서 놓아 주세요", "Too far. Step closer to place it", "太远了，请靠近一点再放"), 1.8)
		elif why == "site":
			game.toast(Data.L3("여긴 탑이 다시 세워질 자리라 비워 두자", "Keep the tower's spot clear", "这里是塔的位置，空着吧"), 1.8)
		else:
			game.toast(Data.L3("여기에는 놓을 수 없어요. 빈 땅을 골라 주세요", "It cannot go here. Pick an empty spot", "这里放不了，请选空地"), 1.8)
		return
	var from := mv_from
	mv_from = -1
	var nm := bname(bld[from]["t"])
	if game.net.is_client():
		game.net.send_host({"mv": [from, i]})
		game.sfx.play("build")
		queue_redraw()
		return
	bld[i] = bld[from]
	bld.erase(from)
	_flags(from)
	_flags(i)
	game.fx.ring(game.world.cell_center(i), WorldMap.T * 0.8, Color("#8ad0ff"), 0.4)
	game.fx.burst(game.world.cell_center(i), Color("#e8d6a8"), 10)
	game.sfx.play("build")
	game.toast(Data.L3("[%s] 건물을 옮겼어요", "Moved %s", "已移动[%s]") % nm, 2.0)
	queue_redraw()


func _remove(i: int) -> void:
	if not bld.has(i):
		return
	bld.erase(i)
	if mv_from == i:
		mv_from = -1
	_flags(i)
	queue_redraw()


## net.js damageBld.
func damage(i: int, d: float) -> void:
	if not bld.has(i):
		return
	var b: Dictionary = bld[i]
	b["hp"] -= d
	b["hurt"] = 0.12
	hits += 1
	game.sfx.play("thud", game.world.cell_center(i))
	if b["hp"] <= 0.0:
		game.fx.ring(game.world.cell_center(i), 16.0, Color("#a06a3c"), 0.3)
		game.fx.burst(game.world.cell_center(i), Color("#a06a3c"), 10)
		game.fx.smoke(game.world.cell_center(i), 4)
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


## pictures for what stands in the camp: [picture, height]
const ART := {"torch": ["b/torch", 46.0], "fire": ["b/core", 30.0], "healfire": ["b/brazier", 44.0], "scarecrow": ["b/scarecrow", 46.0],
	"wall": ["b/palisade", 38.0], "swall": ["b/stonewall", 38.0], "iwall": ["b/stonewall2", 38.0], "door": ["b/gate", 42.0],
	"spike": ["b/spikes", 28.0], "repairer": ["b/workshop", 44.0]}


func _draw() -> void:
	var w: WorldMap = game.world
	var T := float(WorldMap.T)
	game.stage.begin("bld")
	for i in bld:
		var b: Dictionary = bld[i]
		var c := w.cell_center(i)
		var col := Color(COL[b["t"]])
		if b["hurt"] > 0.0:
			col = col.lerp(Color.WHITE, 0.6)
		var ar: Array = ART.get(b["t"], [])
		var im: Texture2D = SpriteArt.tex(ar[0]) if not ar.is_empty() else null
		if im != null:
			var h: float = ar[1]
			game.stage.prop("bld", i, im, c + Vector2(0, T * 0.45), h * im.get_width() / im.get_height(), h)
		match b["t"] if im == null else "":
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
	game.stage.end("bld")
	# the ghost for the chosen tool
	if open and tool == "move" and mv_from >= 0 and bld.has(mv_from):
		var mc := w.cell_center(mv_from)
		draw_rect(Rect2(mc - Vector2(T, T) / 2.0, Vector2(T, T)), Color("#8ad0ff"), false, 2.5)
	if open and MANAGE.has(tool) and msel >= 0:
		var sc := w.cell_center(msel)
		draw_rect(Rect2(sc - Vector2(T, T) / 2.0, Vector2(T, T)), Color("#ffe08a"), false, 2.5)
	if open and tool != "" and aim >= 0:
		var ck := check(tool, aim)
		var c := w.cell_center(aim)
		var gc := Color(0.5, 1.0, 0.5, 0.35) if ck["ok"] else Color(1.0, 0.4, 0.35, 0.35)
		draw_rect(Rect2(c - Vector2(T, T) / 2.0, Vector2(T, T)), gc)
		draw_rect(Rect2(c - Vector2(T, T) / 2.0, Vector2(T, T)), Color(gc, 0.9), false, 1.5)
