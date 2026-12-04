## Relics — rare finds that change how a run plays. Forest lords drop one 10 % of the time, raid bosses (Goblin
## Chief, awakened bosses) 30 %. At most 6 per run. A relic comes down as a glowing orb, flies to the hero and is
## kept for the rest of the run (saved with the hero, HeroSave "rel").
## Each relic adds to the class stats (ClassSys.pv) and/or has its own trick (hooks below). Each one also has a
## partner upgrade card ("pair"): with that card taken this run, the relic resonates — stats ×1.5 and its trick
## comes more often.
## The first time a relic is found it goes into the codex (Meta.rel, meta.cfg) — Augment Codex → Relics tab.
## At the Sun Altar a relic can be upgraded to +1 … +3 (each +25 % to its effect) and the weakest one rerolled
## into a relic not yet held (it keeps its upgrade); both cost gold and stones (BALANCE.md "쓸 곳").
## Pictures: assets/relic/<id>.png (menus and the orb on the ground); a coloured disc if one is missing.
class_name Relics
extends Node2D

const MAX := 6
const P_LORD := 0.10
const P_BOSS := 0.30
const UP_MAX := 3
const UP_STEP := 0.25

## id -> {n:[ko,en,zh], d:[ko,en,zh], st:{pv key: value}, pair: upgrade card id, col}
const R := {
	"chalice": {"n": ["피의 성배", "Blood Chalice", "血之圣杯"], "d": ["흡혈 +6%, 최대 체력 −10%", "Lifesteal +6%, max HP −10%", "吸血+6%，最大生命−10%"],
		"st": {"leech": 0.06, "hp": -0.1}, "pair": "leech", "col": "#c0344a"},
	"eye": {"n": ["매의 눈", "Hawk Eye", "鹰之眼"], "d": ["치명타 확률 +12%", "Crit chance +12%", "暴击率+12%"],
		"st": {"crit": 12.0}, "pair": "crit", "col": "#e8c040"},
	"stormcore": {"n": ["폭풍 핵", "Storm Core", "风暴核心"], "d": ["때릴 때 15% 확률로 번개가 적 3명에게 튀어요", "15% of hits arc lightning to 3 foes", "攻击时15%几率闪电弹射3名敌人"],
		"st": {}, "pair": "storm", "col": "#7ab8ff"},
	"hourglass": {"n": ["모래시계", "Hourglass", "沙漏"], "d": ["스킬 재사용 −20%, 공격 속도 −10%", "Skill cooldowns −20%, attack speed −10%", "技能冷却−20%，攻速−10%"],
		"st": {"cdr": 0.2, "aspd": -0.1}, "pair": "cdr", "col": "#d8b878"},
	"heart": {"n": ["불씨 심장", "Ember Heart", "余烬之心"], "d": ["화톳불이 스스로 회복, 화톳불 근처에서 내 체력 초당 2% 회복", "The campfire mends itself; near it you heal 2% HP a second", "篝火自我恢复；在篝火附近每秒恢复2%生命"],
		"st": {"coreregen": 0.003}, "pair": "coreregen", "col": "#ff8a3a"},
	"drum": {"n": ["전쟁 북", "War Drum", "战鼓"], "d": ["동료·소환수 공격력 +30%", "Companions and summons +30% damage", "同伴与召唤物攻击+30%"],
		"st": {"summ": 0.3}, "pair": "summ", "col": "#a86a3a"},
	"tooth": {"n": ["황금 이빨", "Gold Tooth", "金牙"], "d": ["처치 금화 +25%", "Kill gold +25%", "击杀金币+25%"],
		"st": {"gold": 0.25}, "pair": "gold", "col": "#ffd24a"},
	"thorn": {"n": ["가시 갑옷", "Thorn Mail", "荆棘甲"], "d": ["맞으면 받은 피해의 2배를 가까운 적들에게 돌려줘요", "When hit, deal twice the damage taken to foes nearby", "受击时对附近敌人造成受到伤害的2倍"],
		"st": {"def": 6.0}, "pair": "hp", "col": "#6a8a4a"},
	"frost": {"n": ["서리 조각", "Frost Shard", "霜之碎片"], "d": ["때린 적이 2초 동안 느려져요", "Foes you hit slow down for 2 s", "被击中的敌人减速2秒"],
		"st": {"chill": 2.0}, "pair": "splash", "col": "#9fe8ff"},
	"keg": {"n": ["화약통", "Powder Keg", "火药桶"], "d": ["적을 쓰러뜨리면 그 자리가 터져 주변에 공격력 40% 피해", "Kills blow up for 40% ATK around them", "击杀时爆炸，对周围造成40%攻击力伤害"],
		"st": {}, "pair": "bounce", "col": "#e0602a"},
	"fang": {"n": ["쌍송곳니", "Twin Fang", "双獠牙"], "d": ["공격이 적 1명 더 때려요, 공격력 −8%", "Attacks hit 1 more foe, ATK −8%", "攻击多打1名敌人，攻击−8%"],
		"st": {"multi": 1.0, "atk": -0.08}, "pair": "multi", "col": "#e8e0d0"},
	"boots": {"n": ["바람 장화", "Wind Boots", "疾风靴"], "d": ["이동 속도 +20%, 공격 속도 +8%", "Move speed +20%, attack speed +8%", "移速+20%，攻速+8%"],
		"st": {"spd": 0.2, "aspd": 0.08}, "pair": "aspd", "col": "#8ad0a0"},
	"moon": {"n": ["달의 부적", "Moon Charm", "月之护符"], "d": ["밤에는 공격력 +25%", "ATK +25% at night", "夜晚攻击+25%"],
		"st": {}, "pair": "atk", "col": "#c8c8ff"},
	"phoenix": {"n": ["불사조 깃털", "Phoenix Feather", "凤凰之羽"], "d": ["밤마다 한 번, 쓰러질 때 체력 50%로 일어나요", "Once a night, a fatal blow leaves you at 50% HP", "每晚一次，致命一击后以50%生命站起"],
		"st": {}, "pair": "phoenix", "col": "#ff6a2a"},
	"mask": {"n": ["광전사 가면", "Berserker Mask", "狂战士面具"], "d": ["체력 40% 아래일 때 공격력 +40%, 공격 속도 +20%", "Below 40% HP: ATK +40%, attack speed +20%", "生命低于40%时攻击+40%，攻速+20%"],
		"st": {}, "pair": "glass", "col": "#a02a2a"},
	"coin": {"n": ["행운 동전", "Lucky Coin", "幸运硬币"], "d": ["처치할 때 6% 확률로 강화석 1개", "Kills have a 6% chance to give 1 Upgrade Stone", "击杀时6%几率获得1个强化石"],
		"st": {}, "pair": "stones", "col": "#f0c050"},
	"lantern": {"n": ["혼의 등불", "Soul Lantern", "魂之灯"], "d": ["보스를 쓰러뜨리면 보스의 혼 +1, 약한 적 마무리 피해 +40%", "Bosses give +1 Boss Soul; +40% finishing damage", "击败首领额外+1首领之魂；斩杀伤害+40%"],
		"st": {"execute": 0.4}, "pair": "soul", "col": "#b89aff"},
	"ring": {"n": ["메아리 반지", "Echo Ring", "回响戒指"], "d": ["스킬을 쓰면 15% 확률로 바로 다시 쓸 수 있어요", "Skills have a 15% chance to come back at once", "使用技能时15%几率立即冷却完毕"],
		"st": {}, "pair": "echo", "col": "#ffe08a"},
	"root": {"n": ["무쇠 뿌리", "Iron Root", "铁之根"], "d": ["가만히 서 있으면 방어 +15, 체력 초당 1% 회복", "Standing still: DEF +15 and 1% HP a second", "站着不动时防御+15，每秒恢复1%生命"],
		"st": {}, "pair": "core", "col": "#7a6a52"},
	"vial": {"n": ["독 병", "Poison Vial", "毒瓶"], "d": ["때린 적이 3초 동안 독에 걸려요", "Foes you hit are poisoned for 3 s", "被击中的敌人中毒3秒"],
		"st": {"burn": 3.0}, "pair": "deal", "col": "#6ac04a"},
}

var game: Node
var own: Array[String] = []
var lv := {}                    # id -> upgrade 1..3 (saved with the hero, "rlv")
var rerolls := 0                # rerolls this run (the price grows)
var ground: Array = []          # [{p, id, t}] orbs on their way to the hero
var phoenix_day := -1
var _keg_n := 0                 # explosions this frame (a keg chain stops after a few)
var _still := 0.0


func L(a: Array) -> String:
	return Data.L3(a[0], a[1], a[2])


static func name_of(id: String) -> String:
	var n: Array = R[id]["n"]
	return Data.L3(n[0], n[1], n[2])


static func desc_of(id: String) -> String:
	var d: Array = R[id]["d"]
	return Data.L3(d[0], d[1], d[2])


static func pair_name(id: String) -> String:
	var pid: String = R[id]["pair"]
	for a in Meta.cards():
		if a["id"] == pid:
			return a.get("n", pid)
	return pid


func has(id: String) -> bool:
	return own.has(id)


## With its partner upgrade card taken this run, a relic resonates.
func res(id: String) -> bool:
	return own.has(id) and game.nights.aug_n(R[id]["pair"]) > 0


func _mul(id: String) -> float:
	return (1.5 if res(id) else 1.0) * (1.0 + UP_STEP * int(lv.get(id, 0)))


## Sun Altar: +1 → +2 → +3. Late-round prices (see BALANCE.md).
func up_cost(id: String) -> Dictionary:
	var n: int = int(lv.get(id, 0)) + 1
	return {"g": 1200 * n * n, "es": 15 * n}


func upgrade(id: String) -> void:
	lv[id] = int(lv.get(id, 0)) + 1
	game.fx.burst(game.player.position, Color(R[id]["col"]), 24)
	game.sfx.play("upgrade")
	game.toast(name_of(id) + " +%d" % lv[id], 2.2)


## Endless reward with all slots full: a held relic gives way to a new one (its upgrades go with it).
func swap(old: String, nw: String) -> void:
	var i := own.find(old)
	if i < 0 or own.has(nw):
		return
	own[i] = nw
	lv.erase(old)
	take_fx(nw)
	game.hud.note(name_of(old) + " → " + name_of(nw) + " — " + desc_of(nw))


## Two relics the hero doesn't hold yet, for the endless pick (fewer if the book runs out).
func offer(n := 2) -> Array:
	var pool: Array = R.keys().filter(func(k): return not own.has(k))
	pool.shuffle()
	return pool.slice(0, n)


func reroll_cost() -> Dictionary:
	return {"g": roundi(800 * pow(1.5, rerolls)), "es": 10 + 5 * rerolls}


## The relic a reroll replaces: the least upgraded, the oldest of those.
func reroll_target() -> String:
	var best := ""
	for id in own:
		if best == "" or int(lv.get(id, 0)) < int(lv.get(best, 0)):
			best = id
	return best


func can_reroll() -> bool:
	return not own.is_empty() and R.keys().any(func(k): return not own.has(k))


func reroll() -> String:
	var old := reroll_target()
	var pool: Array = R.keys().filter(func(k): return not own.has(k))
	if old == "" or pool.is_empty():
		return ""
	var nw: String = pool.pick_random()
	own[own.find(old)] = nw
	if lv.has(old):
		lv[nw] = lv[old]
		lv.erase(old)
	rerolls += 1
	if not Meta.rel.has(nw):
		Meta.rel[nw] = true
		Meta.save_meta()
	game.fx.burst(game.player.position, Color(R[nw]["col"]), 30)
	game.sfx.play("achieve")
	game.hud.note(name_of(old) + " → " + name_of(nw) + " — " + desc_of(nw))
	return nw


## Sum of the relics' stat bonuses for one ClassSys.pv key (plus the conditional ones).
func v(k: String) -> float:
	var s := 0.0
	for id in own:
		var st: Dictionary = R[id]["st"]
		if st.has(k):
			s += float(st[k]) * (_mul(id) if float(st[k]) > 0.0 else 1.0)
	var p: Player = game.player
	if k == "atk":
		if has("moon") and game.director.phase == "night":
			s += 0.25 * _mul("moon")
		if has("mask") and p.hp < p.pmax() * 0.4:
			s += 0.4 * _mul("mask")
	elif k == "aspd" and has("mask") and p.hp < p.pmax() * 0.4:
		s += 0.2 * _mul("mask")
	elif k == "def" and has("root") and _still > 0.5:
		s += 15.0 * _mul("root")
	return s


# ---------- drops ----------

## main.gd kill: a lord (fb) 10 %, a raid boss (Goblin Chief, awakened) 30 %.
func on_kill(e: Enemy) -> void:
	var boss: bool = (e.night_boss and not e.wild) or e.awak
	var p := P_BOSS if boss else P_LORD if e.fb != "" else 0.0
	if p > 0.0 and randf() < p:
		drop(e.position)
	var pl: Player = game.player
	if has("keg") and _keg_n < 4:
		_keg_n += 1
		game.cls.aoe(e.position, 1.4 * WorldMap.T, pl.attack_power() * 0.4 * _mul("keg"), {"col": "#ff8a3a"})
	if has("coin") and randf() < (0.1 if res("coin") else 0.06):
		game.estone += 1
		game.fx.float_text(e.position + Vector2(0, -34), "+1 " + Data.L3("강화석", "Stone", "强化石"), Color("#9fe8ff"))
	if has("lantern") and (boss or e.fb != ""):
		game.soul += 2 if res("lantern") else 1
		game.fx.float_text(e.position + Vector2(0, -60), "+%d " % (2 if res("lantern") else 1) + Data.L3("보스의 혼", "Boss Soul", "首领之魂"), Color("#c9a6ff"))


## Drops a random relic the hero doesn't have yet (none once 6 are held). Returns the id or "".
func drop(at: Vector2, id := "") -> String:
	if own.size() + ground.size() >= MAX:
		return ""
	if id == "":
		var pool: Array = R.keys().filter(func(k): return not own.has(k) and not ground.any(func(g): return g["id"] == k))
		if pool.is_empty():
			return ""
		id = pool.pick_random()
	ground.append({"p": at + Vector2(0, -20), "id": id, "t": 0.0})
	game.fx.ring(at, WorldMap.T * 1.2, Color(R[id]["col"]), 0.6)
	game.sfx.play("level")
	return id


func take(id: String) -> void:
	own.append(id)
	take_fx(id)
	game.hud.note(name_of(id) + " — " + desc_of(id) + (Data.L3(" · 도감에 새로 등록!", " · new in the codex!", " · 图鉴新登记！") if _was_new else ""))


var _was_new := false


## The pillar, burst, sound and banner of a new relic, and the codex entry.
func take_fx(id: String) -> void:
	var p: Player = game.player
	game.fx.pillar(p)
	game.fx.burst(p.position, Color(R[id]["col"]), 30)
	game.sfx.play("achieve")
	game.banner(Data.L3("유물", "Relic", "遗物"), name_of(id), false)
	_was_new = not Meta.rel.has(id)
	if _was_new:
		Meta.rel[id] = true
		Meta.save_meta()


# ---------- tricks ----------

## class_sys on_hit: Storm Core lightning.
func on_hit(e: Enemy, dm: float) -> void:
	if has("stormcore") and randf() < (0.25 if res("stormcore") else 0.15):
		var at := e.position
		var hit := [e]
		for k in 3:
			var best: Enemy = null
			var bd := 3.5 * WorldMap.T
			for o in game.live_enemies():
				if not hit.has(o) and o.position.distance_to(at) < bd:
					bd = o.position.distance_to(at)
					best = o
			if best == null:
				break
			hit.append(best)
			game.fx.line(PackedVector2Array([at + Vector2(0, -10), best.position + Vector2(0, -6)]), 0.2, true)
			var s0: String = game.dmg_src
			game.dmg_src = "relic"
			best.hit(dm * 0.7)
			game.dmg_src = s0
			at = best.position


## Player.hurt, after armour: Thorn Mail hits back.
func on_hurt(d: float) -> void:
	if has("thorn"):
		var p: Player = game.player
		for e in game.live_enemies():
			if e.position.distance_to(p.position) < 2.5 * WorldMap.T + e.r:
				var s0: String = game.dmg_src
				game.dmg_src = "relic"
				e.hit(d * 2.0 * _mul("thorn"))
				game.dmg_src = s0


## Player.hurt, at 0 HP: the Phoenix Feather, once a night. True when it saved the hero.
func save_me() -> bool:
	if not has("phoenix") or phoenix_day == game.director.day:
		return false
	phoenix_day = game.director.day
	var p: Player = game.player
	p.hp = roundf(p.pmax() * (0.8 if res("phoenix") else 0.5))
	game.fx.pillar(p)
	game.fx.burst(p.position, Color("#ff6a2a"), 30)
	game.sfx.play("upgrade")
	game.hud.note(name_of("phoenix") + "!")
	return true


## ClassSys.cast: Echo Ring.
func echo() -> bool:
	return has("ring") and randf() < (0.25 if res("ring") else 0.15)


func _process(dt: float) -> void:
	_keg_n = 0
	if game == null:
		return
	var p: Player = game.player
	_still = _still + dt if p.vel.length() < 8.0 else 0.0
	if p.dead <= 0.0:
		if has("root") and _still > 0.5:
			p.hp = minf(p.pmax(), p.hp + p.pmax() * 0.01 * _mul("root") * dt)
		if has("heart") and p.position.distance_to(game.core.position) < 5.0 * WorldMap.T:
			p.hp = minf(p.pmax(), p.hp + p.pmax() * 0.02 * _mul("heart") * dt)
	for g in ground.duplicate():
		g["t"] += dt
		if g["t"] > 0.7:
			var to := p.position + Vector2(0, -10)
			g["p"] = g["p"].move_toward(to, (200.0 + 500.0 * g["t"]) * dt)
			if g["p"].distance_to(to) < 12.0:
				ground.erase(g)
				take(g["id"])
	if not ground.is_empty():
		queue_redraw()


func _draw() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	for g in ground:
		var c := Color(R[g["id"]]["col"])
		var at: Vector2 = g["p"] + Vector2(0, sin(now * 5.0) * 3.0)
		draw_circle(at, 16.0, Color(c, 0.25))
		var ic := icon(g["id"])
		if ic != null:
			draw_texture_rect(ic, Rect2(at - Vector2(13, 13), Vector2(26, 26)), false)
		else:
			draw_circle(at, 9.0, c)
			draw_circle(at + Vector2(-3, -3), 3.0, Color(1, 1, 1, 0.8))


## A picture for menus: assets/relic/<id>.png, or null (callers draw a placeholder).
## Kept in a cache: a texture loaded inside _draw and dropped at its end is gone before the frame is drawn (white).
static var _icons := {}


static func icon(id: String) -> Texture2D:
	if not _icons.has(id):
		var path := "res://assets/relic/%s.png" % id
		_icons[id] = load(path) if ResourceLoader.exists(path) else null
	return _icons[id]


## A small control for lists: the picture, or a coloured disc with the first letter of the name.
static func icon_ctl(id: String, px := 28, seen := true) -> Control:
	var tex := icon(id) if seen else null
	if tex != null:
		var tr := TextureRect.new()
		tr.texture = tex
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(px, px)
		return tr
	var pc := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(R[id]["col"]) if seen else Color(0.3, 0.3, 0.35)
	sb.set_corner_radius_all(px / 2)
	pc.add_theme_stylebox_override("panel", sb)
	pc.custom_minimum_size = Vector2(px, px)
	pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var l := Label.new()
	l.text = name_of(id).left(1) if seen else "?"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", int(px * 0.5))
	l.add_theme_color_override("font_color", Color(0.1, 0.08, 0.06))
	pc.add_child(l)
	return pc


func clear() -> void:
	own.clear()
	lv.clear()
	ground.clear()
