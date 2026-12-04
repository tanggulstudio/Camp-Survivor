## EnemyTraits — elite traits and the region monsters' own moves.
## Elite traits (one each, two from round 51; a small icon next to the "Elite" tag says which):
##   shield  a blue shield that soaks 35 % of its HP first (comes back after 6 s without a hit, once)
##   blast   explodes 0.8 s after it dies (warning ring, hurts the hero and the campfire nearby)
##   fast    moves 50 % faster and hits 20 % more often
##   split   splits into two small copies when it dies
##   leech   heals half of the damage it deals
##   curse   every 5 s, a curse circle under the hero (1 s warning, hurts and chills)
## Region moves (raiders only):
##   toad (swamp lands)     leaves poison puddles where it walks
##   scorp (canyon lands)   aims (a red line), then charges in a straight line
##   magma (volcano lands)  breathes fire in a cone after a short warning
##   yeti (snowfields)      its blows freeze: the hero is slowed for 2 s
##   wisp (the Abyss)       blinks next to the hero every few seconds
class_name EnemyTraits
extends RefCounted

const ALL := ["shield", "blast", "fast", "split", "leech", "curse"]
const NAME := {
	"shield": ["보호막", "Shield", "护盾"], "blast": ["죽을 때 폭발", "Explodes", "死亡爆炸"], "fast": ["빠름", "Swift", "迅捷"],
	"split": ["분열", "Splits", "分裂"], "leech": ["흡혈", "Lifesteal", "吸血"], "curse": ["원거리 저주", "Ranged curse", "远程诅咒"],
}
const DESC := {
	"shield": ["보호막이 먼저 피해를 막아요", "a shield soaks damage first", "护盾先吸收伤害"],
	"blast": ["쓰러지면 잠시 뒤 터져요 — 주황 원에서 벗어나세요", "blows up after it falls — leave the orange ring", "倒下后会爆炸——离开橙色圆圈"],
	"fast": ["더 빨리 움직이고 자주 때려요", "moves and hits faster", "移动和攻击更快"],
	"split": ["쓰러지면 작은 둘로 나뉘어요", "splits in two when it falls", "倒下时分裂成两个"],
	"leech": ["때린 만큼 체력을 회복해요", "heals from the damage it deals", "造成伤害时回复生命"],
	"curse": ["보라 원이 생기면 피하세요 — 맞으면 느려져요", "dodge the violet circle — it slows you", "躲开紫色圆圈——被击中会减速"],
}
const COL := {"shield": Color("#6ab8ff"), "blast": Color("#ff9a3a"), "fast": Color("#ffe066"), "split": Color("#7fe08a"),
	"leech": Color("#ff5a6a"), "curse": Color("#b07aff")}
const BEH := {"toad": "pool", "scorp": "charge", "magma": "breath", "yeti": "freeze"}
const BEH_NAME := {
	"pool": ["독 웅덩이를 남겨요", "leaves poison puddles", "留下毒池"],
	"charge": ["빨간 선을 본 뒤 돌진해요", "charges after a red line", "红线之后冲锋"],
	"breath": ["불을 뿜어요 — 부채꼴에서 벗어나세요", "breathes fire — leave the cone", "喷火——离开扇形区域"],
	"freeze": ["맞으면 얼어서 느려져요", "its blows freeze and slow you", "被击中会冻结减速"],
	"blink": ["순간이동해서 다가와요", "blinks up close", "瞬移靠近"],
}


static func L(a: Array) -> String:
	return Data.L3(a[0], a[1], a[2])


## An elite gets n traits.
static func roll(e: Enemy, n: int) -> void:
	var pool := ALL.duplicate()
	pool.shuffle()
	for i in mini(n, pool.size()):
		give(e, pool[i])


static func give(e: Enemy, tr: String) -> void:
	if e.traits.has(tr):
		return
	e.traits.append(tr)
	match tr:
		"shield":
			e.shield = e.max_hp * 0.35
			e.shield_max = e.shield
		"fast":
			e.spd *= 1.5
		"curse":
			e.beh_cd = 2.5 + randf() * 2.0


## The region move of a raider of type t in region rid ("" for none).
static func beh_for(t: String, rid: String) -> String:
	if t == "wisp" and rid == "abyss":
		return "blink"
	return BEH.get(t, "")


## Each frame for raiders with a move or the curse trait. True when it took over the movement this frame.
static func step(e: Enemy, dt: float) -> bool:
	var g: Node = e.game
	var p: Player = g.net.target_for(e.position)
	var T := WorldMap.T
	var dp := 1e9 if p.dead > 0.0 else e.position.distance_to(p.position)
	var hz: Hazards = g.hazards
	var dmg := float(e.st.get("dmg", 5)) * e.m
	if e.traits.has("shield") and e.shield <= 0.0 and e.shield_max > 0.0 and not e.shield_back:
		e.shield_t += dt
		if e.shield_t > 6.0:
			e.shield = e.shield_max
			e.shield_back = true
	if e.traits.has("curse"):
		e.beh_cd -= dt
		if e.beh_cd <= 0.0 and dp < 7.0 * T:
			e.beh_cd = 5.0
			hz.add_mark(p.position, 1.1 * T, 1.0, dmg * 1.3, "curse")
	match e.beh:
		"pool":
			e.beh_t -= dt
			if e.beh_t <= 0.0:
				e.beh_t = 2.6
				hz.add_pool(e.position, 0.9 * T, dmg * 0.5, 5.0)
		"breath":
			e.beh_t -= dt
			if e.cast_t > 0.0:
				e.cast_t -= dt
				return true
			if e.beh_t <= 0.0 and dp < 2.8 * T:
				e.beh_t = 5.0
				e.cast_t = 0.75
				e.face = (p.position - e.position).angle()
				hz.add_cone(e.position, e.face, 3.2 * T, 0.6, 0.75, dmg * 1.6)
				return true
		"charge":
			e.beh_t -= dt
			if e.cast_t > 0.0:
				e.cast_t -= dt
				if e.cast_t <= 0.0:
					e.dash_t = 0.5
				return true
			if e.dash_t > 0.0:
				e.dash_t -= dt
				var w: WorldMap = g.world
				var u := Vector2.from_angle(e.face)
				var nx: Vector2 = e.position + u * e.spd * 4.2 * dt
				if w.blocked_hard(nx):
					e.dash_t = 0.0
				else:
					e.position = nx
				if not e.dash_hit and p.dead <= 0.0 and e.position.distance_to(p.position) < e.r * e.sz + 18.0:
					e.dash_hit = true
					p.hurt(dmg * 1.5)
					g.shake(4)
				return true
			if e.beh_t <= 0.0 and dp < 5.5 * T and dp > 1.5 * T:
				e.beh_t = 6.0
				e.cast_t = 0.7
				e.dash_hit = false
				e.face = (p.position - e.position).angle()
				hz.add_line(e.position, e.position + Vector2.from_angle(e.face) * minf(dp + T, 6.0 * T), 0.7)
				return true
		"blink":
			e.beh_t -= dt
			if e.beh_t <= 0.0 and dp > 3.0 * T and dp < 14.0 * T:
				e.beh_t = 6.0 + randf() * 2.0
				var to: Vector2 = p.position + Vector2.from_angle(randf() * TAU) * 2.2 * T
				if not g.world.blocked_hard(to):
					g.fx.burst(e.position, Color("#b07aff"), 10)
					e.position = to
					g.fx.burst(to, Color("#b07aff"), 10)
					g.fx.ring(to, T * 0.8, Color("#c9a6ff"), 0.25)
					e.cd = maxf(e.cd, 0.6)
	return false


## A blow landed on the hero (Enemy._hurt_p) or the campfire.
static func on_blow(e: Enemy, d: float, hero: Player) -> void:
	if e.traits.has("leech"):
		e.hp = minf(e.max_hp, e.hp + d * 0.5)
		e.game.fx.float_text(e.position + Vector2(0, -26), "+" + str(roundi(d * 0.5)), Color("#ff7a8a"))
	if e.beh == "freeze" and hero != null:
		hero.chill = maxf(hero.chill, 2.0)


## Damage reaching an elite with a shield: what is left after the shield.
static func soak(e: Enemy, d: float) -> float:
	if e.shield <= 0.0:
		return d
	e.shield_t = 0.0
	var take := minf(e.shield, d)
	e.shield -= take
	if e.shield <= 0.0:
		e.game.fx.ring(e.position, e.r * e.sz + 10.0, Color("#9fd0ff"), 0.3)
	return d - take


## When it dies (host): the blast and the split.
static func on_death(e: Enemy) -> void:
	var g: Node = e.game
	if e.traits.has("blast"):
		g.hazards.add_mark(e.position, 1.6 * WorldMap.T, 0.8, float(e.st.get("dmg", 5)) * e.m * 2.0, "blast")
	if e.traits.has("split"):
		var at := e.position
		var t := e.t
		var mh := e.max_hp
		(func():
			for k in 2:
				var s: Enemy = g.make_enemy(t, at + Vector2(10.0 if k else -10.0, 0))
				s.small = true
				s.sz = 0.8
				s.set_max(mh * 0.3)
		).call_deferred()


## A one-time hint the first time a trait or a region move shows up this run.
static func hint(g: Node, key: String, txt: String) -> void:
	if g.seen_traits.has(key) or g._rounds > 0:
		return
	g.seen_traits[key] = true
	g.toast(txt, 3.6)


## The little icon of a trait (shape + colour, so it reads without colour too), centred on c, about s px.
static func draw_icon(ci: CanvasItem, tr: String, c: Vector2, s: float) -> void:
	var col: Color = COL.get(tr, Color.WHITE)
	var dark := Color(0, 0, 0, 0.7)
	ci.draw_circle(c, s * 0.62, dark)
	var h := s * 0.42
	match tr:
		"shield":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-h, -h), c + Vector2(h, -h), c + Vector2(h, 0.1 * h), c + Vector2(0, h), c + Vector2(-h, 0.1 * h)]), col)
		"blast":
			ci.draw_circle(c + Vector2(0, h * 0.2), h * 0.75, col)
			ci.draw_line(c + Vector2(h * 0.3, -h * 0.4), c + Vector2(h * 0.8, -h), Color.WHITE, 1.2)
		"fast":
			for dx in [-0.45, 0.25]:
				ci.draw_polyline(PackedVector2Array([c + Vector2((dx - 0.25) * h * 2.0, -h), c + Vector2(dx * h * 2.0 + h * 0.3, 0), c + Vector2((dx - 0.25) * h * 2.0, h)]), col, 1.6)
		"split":
			ci.draw_circle(c + Vector2(-h * 0.45, 0), h * 0.5, col)
			ci.draw_circle(c + Vector2(h * 0.45, 0), h * 0.5, col)
		"leech":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -h), c + Vector2(h * 0.7, h * 0.2), c + Vector2(0, h), c + Vector2(-h * 0.7, h * 0.2)]), col)
		"curse":
			ci.draw_set_transform(c, 0.0, Vector2(1.0, 0.6))
			ci.draw_circle(Vector2.ZERO, h, col)
			ci.draw_set_transform(Vector2.ZERO)
			ci.draw_circle(c, h * 0.35, Color.BLACK)
