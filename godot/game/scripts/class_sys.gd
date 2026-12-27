## ClassSys — the hero's class, following defense/js/classes.js (S.dc) and the base skills in combat.js castW.
## 13 base classes + 4 hidden. Actives open at Lv1 / Lv3 / 2nd job / 3rd job (ultimate); passives the same way,
## and every passive grows with the job tier. Promotions need level, boss souls, gold and the class's own token
## from its promotion quest. The class weapon line is upgraded with gold + stones (+5) and fused into the next one.
## Also draws the class's ground zones (mines, drones, sanctuaries, thorns, falling suns) under the hero.
class_name ClassSys
extends Node2D

const BASE_CLS := ["warrior", "archer", "engineer", "tamer", "merchant", "berserker", "shifter", "summoner",
	"priest", "frostmage", "stormcaller", "assassin", "bard"]
const HID_CLS := ["ember", "shadow", "goldking", "beast"]
const KEYS := ["R", "T", "C", "V"]
## sprites.js SKILL_FX: [picture, at the hero ("self") or the aimed spot ("tgt"), 1 = big]
const SKILL_SPR := {
	"charge": ["slash", "self"], "skewer": ["slash", "tgt"], "warcry": ["rune", "self", 1], "judgment": ["holy", "tgt", 1],
	"rain": ["arrows", "tgt", 1], "pierce": ["arrows", "tgt"], "snipe": ["arrows", "tgt"], "arrowstorm": ["arrows", "tgt", 1],
	"mine": ["fireball", "self"], "drone": ["bolt", "self"], "overclock": ["bolt", "self"], "orbital": ["fireball", "tgt", 1], "gobbomb": ["fireball", "tgt"],
	"coinshot": ["coins", "tgt"], "hire": ["coins", "self"], "bribe": ["coins", "self", 1], "goldrain": ["coins", "self", 1],
	"midas": ["coins", "self", 1], "treasury": ["coins", "self", 1],
	"rage": ["firering", "self"], "whirl": ["slash", "self", 1], "bloodlust": ["void", "self"], "ragnarok": ["firering", "self", 1],
	"wolfform": ["rune", "self"], "bearform": ["rune", "self"], "thornfield": ["poison", "tgt", 1], "dragonform": ["fireball", "self", 1],
	"summon": ["rune", "self"], "sgolem": ["rune", "self"], "sfairy": ["rune", "self"], "legion": ["void", "self", 1],
	"heal": ["holy", "self"], "holybolt": ["holy", "tgt"], "sanctuary": ["holy", "self", 1], "divine": ["holy", "self", 1],
	"iceshard": ["ice", "tgt"], "blizzard": ["frostring", "tgt", 1], "frostnova": ["frostring", "self", 1], "glacier": ["ice", "tgt", 1],
	"spark": ["bolt", "tgt"], "chainbolt": ["bolt", "tgt"], "thunder": ["bolt", "tgt", 1], "overload": ["bolt", "self", 1],
	"shadow": ["void", "self"], "venomblade": ["poison", "self"], "smokebomb": ["void", "self", 1], "execute": ["slash", "self", 1],
	"hymn": ["rune", "self"], "lullaby": ["rune", "self", 1], "march": ["rune", "self"], "encore": ["holy", "self", 1],
	"fireball": ["fireball", "tgt"], "inferno": ["firering", "self", 1], "emberwall": ["firering", "self", 1], "sunfall": ["fireball", "tgt", 1],
	"fan": ["slash", "self"], "clone": ["void", "self"], "eclipse": ["void", "self", 1], "packcall": ["rune", "self"],
	"roar": ["rune", "self", 1], "primal": ["void", "self", 1]}
const CODEX_M := [25, 100, 300]
## Summoner books: familiars by the book's material rank (combat.js updAllies, wTier / gearTier)
const BOOK_FAM := {"book_w": 1, "book_u": 1, "book_a": 2, "book_e": 2, "book_d": 3, "book_m": 3}
## Each skill's sound and screen shake, as in combat.js castW / classes.js dSk (skills without one sound like magic).
const SKILL_FX := {"frostnova": ["freeze", 5], "erupt": ["explode", 9], "inferno": ["explode", 0], "overload": ["zap", 0],
	"iceshard": ["freeze", 0], "glacier": ["freeze", 8], "whirl": ["swing", 0], "skyblade": ["swing", 4], "pierce": ["shoot", 0],
	"skewer": ["swing", 3], "shadow": ["swing", 0], "smash": ["explode", 10], "sgolem": ["magic", 4], "spark": ["zap", 0],
	"fireball": ["shoot", 0], "charge": ["swing", 0], "warcry": ["horn", 0], "judgment": ["explode", 8], "snipe": ["hit", 0],
	"mine": ["build", 0], "drone": ["build", 0], "overclock": ["zap", 0], "orbital": ["explode", 4], "gobbomb": ["shoot", 0],
	"gobking": ["magic", 6], "coinshot": ["coin", 0], "rage": ["horn", 0], "ragnarok": ["explode", 6], "legion": ["magic", 5],
	"eclipse": ["magic", 7], "treasury": ["coin", 0], "roar": ["horn", 0], "primal": ["zap", 0], "heal": ["level", 0],
	"divine": ["level", 6], "chainbolt": ["zap", 0], "execute": ["swing", 6], "hymn": ["horn", 0], "march": ["horn", 0],
	"encore": ["magic", 4], "thunder": ["zap", 0], "rain": ["shoot", 0], "arrowstorm": ["shoot", 0], "fan": ["shoot", 0]}
const AWAK_F := {"hydra": 1.0, "golem": 0.8, "flame": 0.55, "frost": 0.4, "abyss": 0.7}

var game: Node
var cls := ""                 # "" until the pick screen is done
var tier := 1
var wt := 0                   # index in the weapon line
var wid := ""                 # current class weapon id
var enh := {}                 # weapon id -> upgrade level
var crit_now := false         # this very blow is a crit (big gold number)
var sure_crit := false        # assassin shroud: the next hit crits
var bf := {}                  # buff -> seconds left
var form := {}                # {k, t} while transformed
var zones: Array[Dictionary] = []
var bless := 0
var pc := {}                  # hidden pieces found
var tok := {}                 # promotion tokens "ptok2_warrior" -> 1
var stt := {"k": {}, "lord": {}, "skill": 0, "form": 0, "summon": 0, "crit": 0, "nc": 0, "boss": 0}
var acd := {}                 # skill id -> cooldown left
var lv_seen := 1
var dark := 0.0
var skm := 1.0                # skills hit harder per tier while casting (SKM)
var _pas_on := false
var _pq_t := 0.0


static func L(ko: String, en: String, zh: String) -> String:
	return Data.L3(ko, en, zh)


# ---------- tables ----------

func C(c := "") -> Dictionary:
	return Data.get_table("classes").get(c if c != "" else cls, {})


func cname(c := "", t := 0) -> String:
	var n: Array = C(c).get("n", ["", "", ""])
	return n[clampi((t if t > 0 else tier) - 1, 0, 2)]


func tier_tag(t := 0, c := "") -> String:
	t = t if t > 0 else tier
	if C(c).get("hid", 0):
		return L("(히든 %d차)" % t, "(Hidden T%d)" % t, "(隐藏 %d转)" % t)
	return L("(%d차)" % t, "(T%d)" % t, "(%d转)" % t)


func col() -> Color:
	return Color(C().get("col", "#ffffff"))


func wline() -> Array:
	return Data.get_table("weaponLines").get(C().get("w", "sword"), [])


func item(id: String) -> Dictionary:
	return Data.get_table("items").get(id, {})


func weapon_cls() -> String:
	return item(wid).get("cls", "sword") if wid != "" else "sword"


func weapon_atk() -> float:
	return float(item(wid).get("atk", 0)) * (1.0 + 0.1 * enh.get(wid, 0)) if wid != "" else 0.0


func weapon_hp() -> float:
	return float(item(wid).get("hp", 0)) * (1.0 + 0.1 * enh.get(wid, 0)) if wid != "" else 0.0


func skill(id: String) -> Dictionary:
	return Data.get_table("skills").get(id, {"name": id, "cd": 10, "desc": ""})


# ---------- pick ----------

## classes.js applyClass (the start gold / stones live in main.gd).
func apply_class(c: String) -> void:
	cls = c
	tier = 1
	wt = 0
	wid = wline()[0]
	enh = {wid: 0}
	bf = {}
	form = {}
	zones.clear()
	lv_seen = game.player.lvl
	game.player.cls = c
	game.player.tier = 1
	game.player.hp = game.player.pmax()


func pick(c: String) -> void:
	if c == "random":
		c = HID_CLS[randi() % HID_CLS.size()] if randf() < 0.08 else BASE_CLS[randi() % BASE_CLS.size()]
	apply_class(c)
	if C().get("hid", 0):
		game.banner_later(L("히든 직업!", "Hidden class!", "隐藏职业！"), cname(), true, 0.8)


# ---------- passives ----------

## P1–P4 open with level and promotions; extra ones (P5+, BALANCE.md 2026-12-05 early help) are open from the start.
func pas_open(i: int) -> bool:
	return i >= 4 or i == 0 or (i == 1 and game.player.lvl >= 3) or (i == 2 and tier >= 2) or (i == 3 and tier >= 3)


func pv(k: String) -> float:
	if cls == "":
		return 0.0
	var v: float = game.shops.gem_v(k) + game.tower.pv_add(k)   # jeweler gems (classes.js pv), tower drills (polish.js)
	var list: Array = Data.get_table("passives").get(cls, [])
	for i in list.size():
		if list[i][0] == k and pas_open(i):
			v += float(list[i][1][tier - 1])
	# nights.js: round upgrades add to the same stats (multi-attack starts at 2 targets)
	var a: float = game.nights.aug_v(k)
	if game.relics != null:
		var rv: float = game.relics.v(k)
		if k == "multi":
			a += rv
		else:
			v += rv
	if a == 0.0:
		return v
	if k == "multi":
		return (v if v != 0.0 else 1.0) + a
	return v + a


func pas_text(i: int) -> String:
	var P: Array = Data.get_table("passives")[cls][i]
	var t := maxi(tier, 2 if i == 2 else 3 if i == 3 else 1)
	if i >= 4:
		t = tier
	return pk_text(P[0], P[1][t - 1])


func pas_next(i: int) -> String:
	var P: Array = Data.get_table("passives")[cls][i]
	if tier >= 3 or not pas_open(i):
		return ""
	return " → " + pk_text(P[0], P[1][tier])


static func _n(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else str(snappedf(v, 0.01))


## classes.js PK texts.
static func pk_text(k: String, v: float) -> String:
	var p := str(roundi(v * 100.0))
	var p1 := "%.1f" % (v * 100.0)
	var n := _n(v)
	match k:
		"multi": return L("다중 공격: 한 번에 %s명" % n, "Multi-attack: %s targets" % n, "多重攻击：%s个目标" % n)
		"bounce": return L("튕기는 공격: %s번 튕겨요" % n, "Ricochet: bounces %s times" % n, "弹射攻击：弹射%s次" % n)
		"crit": return L("치명타 확률 %s%% (2배 피해)" % n, "Crit chance %s%% (2× damage)" % n, "暴击率%s%%（2倍伤害）" % n)
		"splash": return L("광역 타격: 맞은 적 주변 %s칸에 40%% 피해" % n, "Splash: 40%% damage within %s tiles" % n, "溅射：命中周围%s格造成40%%伤害" % n)
		"aspd": return L("공격 속도 +%s%%" % p, "Attack speed +%s%%" % p, "攻速+%s%%" % p)
		"leech": return L("흡혈: 준 피해의 %s%%" % p, "Lifesteal %s%%" % p, "吸血%s%%" % p)
		"burn": return L("화상: 맞은 적이 %s초 동안 타요" % n, "Burn: hits burn for %ss" % n, "灼烧：命中后燃烧%s秒" % n)
		"chill": return L("냉기: 맞은 적이 %s초 느려져요" % n, "Chill: hits slow for %ss" % n, "寒气：命中后减速%s秒" % n)
		"stunhit": return L("%s%% 확률로 0.6초 기절" % n, "Stun 0.6s on %s%% of hits" % n, "%s%%概率击晕0.6秒" % n)
		"execute": return L("처형: 체력 30%% 이하인 적에게 +%s%% 피해" % p, "Execute: +%s%% vs foes under 30%% HP" % p, "处决：对生命低于30%%的敌人+%s%%伤害" % p)
		"hp": return L("최대 체력 +%s%%" % p, "Max HP +%s%%" % p, "最大生命+%s%%" % p)
		"def": return L("방어력 +%s" % n, "Defense +%s" % n, "防御+%s" % n)
		"atk": return L("공격력 +%s%%" % p, "ATK +%s%%" % p, "攻击+%s%%" % p)
		"spd": return L("이동 속도 +%s%%" % p, "Move speed +%s%%" % p, "移速+%s%%" % p)
		"regen": return L("초당 체력 %s%% 회복" % p1, "Regenerate %s%% HP/s" % p1, "每秒回复%s%%生命" % p1)
		"coreregen": return L("밤마다 화톳불이 초당 %s%% 회복" % p1, "Campfire heals %s%%/s at night" % p1, "夜间篝火每秒回复%s%%" % p1)
		"towerp": return L("내 장치(지뢰·드론·포격) 피해 +%s%%" % p, "My devices (mines, drones, strikes) +%s%% damage" % p, "我的装置（地雷·无人机·炮击）伤害+%s%%" % p)
		"cheap": return L("건물 값 -%s%%" % p, "Buildings −%s%% cost" % p, "建筑费用-%s%%" % p)
		"summ": return L("소환수 피해 +%s%%" % p, "Summon damage +%s%%" % p, "召唤物伤害+%s%%" % p)
		"fam": return L("따라다니는 정령 +%s" % n, "Familiars +%s" % n, "随身灵体+%s" % n)
		"cdr": return L("재사용 대기 -%s%%" % p, "Cooldowns −%s%%" % p, "冷却-%s%%" % p)
		"dodge": return L("회피: %s%% 확률로 공격을 피해요" % n, "Dodge %s%% of blows" % n, "闪避：%s%%概率躲开攻击" % n)
		"shroud": return L("처치하면 %s초 은신(적이 노리지 않음), 다음 공격 치명타" % n, "A kill hides you %ss (foes ignore you); the next hit crits" % n, "击杀后隐身%s秒（敌人不攻击），下一击必定暴击" % n)
		"song": return L("연주: 공격 범위 안의 나와 동료가 초당 최대 체력 %s%% 회복" % p1, "Song: you and companions in your attack range heal %s%% max HP/s" % p1, "演奏：攻击范围内的自己和同伴每秒回复%s%%最大生命" % p1)
		"gold": return L("처치 금화 +%s%%" % p, "Kill gold +%s%%" % p, "击杀金币+%s%%" % p)
		"interest": return L("이자 한도 ×%s" % n, "Interest cap ×%s" % n, "利息上限×%s" % n)
		"greed": return L("금화 400G마다 공격력 +100%% (최대 +%s%%)" % p, "+100%% ATK per 400G held (max +%s%%)" % p, "每持有400G攻击+100%%（最多+%s%%）" % p)
		"greed2": return L("금화 300G마다 공격력 +100%% (최대 +%s%%)" % p, "+100%% ATK per 300G held (max +%s%%)" % p, "每持有300G攻击+100%%（最多+%s%%）" % p)
		"fury": return L("잃은 체력만큼 공격력 증가 (최대 +%s%%)" % p, "ATK rises with missing HP (max +%s%%)" % p, "随损失生命提升攻击（最多+%s%%）" % p)
		"pack": return L("늘 곁에 있는 동료 %s마리" % n, "Permanent companions: %s" % n, "常驻伙伴%s只" % n)
		"formregen": return L("변신 중 초당 체력 %s%% 회복" % p1, "Regenerate %s%% HP/s while transformed" % p1, "变身时每秒回复%s%%生命" % p1)
	return k


# ---------- stats (pAtk / pDef / pMax / pSpd wrappers) ----------

func buf(k: String) -> bool:
	return bf.get(k, 0.0) > 0.0


func in_form(k := "") -> bool:
	return not form.is_empty() and form["t"] > 0.0 and (k == "" or form["k"] == k)


func atk_mul() -> float:
	if cls == "":
		return skm
	var p: Player = game.player
	var v := 1.0 + 0.08 * (tier - 1) + pv("atk") + 0.03 * bless
	var g1 := pv("greed")
	var g2 := pv("greed2")
	var fu := pv("fury")
	if g1 > 0.0: v *= 1.0 + minf(game.gold / 400.0, g1)
	if g2 > 0.0: v *= 1.0 + minf(game.gold / 300.0, g2)
	if fu > 0.0: v *= 1.0 + (1.0 - maxf(0.0, p.hp) / maxf(1.0, p.pmax())) * fu
	if buf("rage"): v *= 1.5
	if buf("march"): v *= 1.3
	if buf("hymn"): v *= 1.25
	if buf("rag"): v *= 2.0
	if buf("roar"): v *= 1.2
	if buf("gold"): v *= 1.5
	if buf("orb"): v *= 1.4
	if in_form("wolf"): v *= 1.4
	elif in_form("bear"): v *= 1.2
	elif in_form("dragon"): v *= 1.8
	elif in_form("primal"): v *= 2.0
	return v * skm


func def_add() -> float:
	var v := pv("def")
	if buf("guard"): v += 8.0 * tier
	if in_form("bear"): v += 10.0
	return v


func max_mul() -> float:
	var v := 1.0 + pv("hp")
	if in_form("bear"): v *= 1.5
	elif in_form("primal"): v *= 1.3
	return v


func spd_mul() -> float:
	var v := 1.0 + pv("spd")
	if buf("march"): v *= 1.2
	if buf("rage"): v *= 1.25
	if in_form("wolf"): v *= 1.45
	elif in_form("primal"): v *= 1.3
	elif in_form("dragon"): v *= 1.1
	return v


func hurt_mul() -> float:
	var v := 1.0
	if buf("rag"): v *= 0.35
	if buf("evade"): v *= 0.3
	if in_form("bear"): v *= 0.8
	return v


func cdr() -> float:
	return pv("cdr")


func summ() -> float:
	return pv("summ") + (0.25 if buf("hymn") else 0.0)


func fam() -> int:
	return int(pv("fam")) + BOOK_FAM.get(wid, 0)


# ---------- on hit / after attack ----------

## classes.js onPlayerHit wrapper: crit, execute, splash, burn / chill / stun, venom, lifesteal.
func on_hit(e: Enemy, dm: float) -> void:
	e.angry = 5.0
	if cls == "" or _pas_on:
		return
	_pas_on = true
	var p: Player = game.player
	var h := 0.0
	var cr := pv("crit")
	# assassin: the first blow out of the shroud is always a crit
	var sure := sure_crit
	sure_crit = false
	if (sure or cr > 0.0) and not e.dead and (sure or randf() * 100.0 < cr):
		stt["crit"] += 1
		crit_now = true
		e.hit(dm)
		crit_now = false
		# a crit freezes the action for a blink (2–3 frames)
		game.hit_stop(40)
		# a bigger burst, a small shake and a heavier sound
		game.fx.pop(e.position + Vector2(0, -12), "crit_burst", 50.0, 0.3, randf() * TAU)
		game.fx.burst(e.position + Vector2(0, -10), Color("#ffc86a"), 8)
		game.shake(3)
		game.sfx.play("thud", e.position)
	var ex := pv("execute")
	if ex > 0.0 and not e.dead and e.hp < e.max_hp * 0.3:
		e.hit(dm * ex)
	var sp := pv("splash")
	if sp > 0.0:
		for o in game.live_enemies():
			if o != e and o.position.distance_to(e.position) < sp * WorldMap.T + o.r:
				o.hit(dm * 0.4)
	if not e.dead:
		var bu := pv("burn")
		var ch := pv("chill")
		var stn := pv("stunhit")
		if bu > 0.0: e.poison = maxf(e.poison, bu)
		if ch > 0.0: e.slow = maxf(e.slow, ch)
		if stn > 0.0 and randf() * 100.0 < stn: e.stun = maxf(e.stun, 0.6)
		if buf("venom"):
			e.poison = maxf(e.poison, 3.0)
			e.slow = maxf(e.slow, 1.5)
	if game.relics != null:
		game.relics.on_hit(e, dm)
	h += dm * pv("leech")
	if buf("leech"):
		h += dm * 0.25
	if h > 0.0 and p.dead <= 0.0:
		p.hp = minf(p.pmax(), p.hp + h)
	_pas_on = false


## classes.js playerAttack wrapper: attack speed, extra targets (multi), ricochets (bounce).
func after_attack(tgt: Enemy, wc: String) -> void:
	if cls == "":
		return
	var p: Player = game.player
	var T := WorldMap.T
	var asp := pv("aspd") + (0.3 if buf("oc") else 0.0)
	if asp > 0.0:
		p.cd *= 1.0 - minf(0.7, asp)
	var mu := int(pv("multi"))
	if mu > 1:
		var rng: float = ({"book": 5.0, "bow": 6.5, "staff": 5.5, "star": 5.0, "boom": 5.5, "lance": 2.4, "hammer": 1.8} as Dictionary).get(wc, 1.6) + 0.5
		var os := near(p.position, rng * T, mu).filter(func(o): return o != tgt).slice(0, mu - 1)
		for o in os:
			var dm := p.attack_power() * 0.6
			var from := p.position + Vector2(0, -6)
			match wc:
				"bow": game.shots.shoot(from, o, dm, "parrow")
				"star": game.shots.shoot(from, o, dm, "star", {"sp": 560.0})
				"staff", "book": game.shots.shoot(p.position + Vector2(0, -8), o, dm, "pbolt")
				"boom": game.shots.shoot(from, o, dm, "boom", {"left": 2, "sp": 380.0})
				_:
					o.hit(dm)
					on_hit(o, dm)
					game.fx.slash(o.position, (o.position - p.position).angle(), 16, 0.14)
	var bo := int(pv("bounce"))
	if bo > 0 and is_instance_valid(tgt):
		var at := tgt.position
		var dm := p.attack_power() * 0.6
		var hit: Array = [tgt]
		for k in bo:
			var best: Enemy = null
			var bd := 3.2 * T
			for o in game.live_enemies():
				if hit.has(o):
					continue
				var d: float = o.position.distance_to(at)
				if d < bd:
					bd = d
					best = o
			if best == null:
				break
			hit.append(best)
			game.fx.line(PackedVector2Array([at + Vector2(0, -6), best.position + Vector2(0, -6)]), 0.18)
			best.hit(dm)
			on_hit(best, dm)
			at = best.position
			dm *= 0.85


# ---------- skills ----------

func skill_open(i: int) -> bool:
	return cls != "" and (i == 0 or (i == 1 and game.player.lvl >= 3) or (i == 2 and tier >= 2) or (i == 3 and tier >= 3))


func skill_id(i: int) -> String:
	var sk: Array = C().get("sk", [])
	return sk[i] if i < sk.size() else ""


## 0..1 of the cooldown left for slot i (for the buttons).
func cd_frac(i: int) -> float:
	var id := skill_id(i)
	if id == "" or acd.get(id, 0.0) <= 0.0:
		return 0.0
	return clampf(acd[id] / maxf(0.1, float(skill(id)["cd"]) * (1.0 - cdr()) * (1.0 - 0.1 * (tier - 1))), 0.0, 1.0)


func near(at: Vector2, R: float, n := 99) -> Array:
	var es: Array = game.live_enemies().filter(func(e): return e.position.distance_to(at) < R)
	es.sort_custom(func(a, b): return a.position.distance_to(at) < b.position.distance_to(at))
	return es.slice(0, n)


## dAoe: hits everything within r (+ body), applies stun / slow / poison, shows a ring. Returns how many were hit.
func aoe(at: Vector2, r: float, dm: float, o := {}) -> int:
	var n := 0
	for e in game.live_enemies():
		if e.position.distance_to(at) < r + e.r:
			e.hit(dm)
			on_hit(e, dm)
			n += 1
			if not e.dead:
				if o.has("stun"): e.stun = maxf(e.stun, o["stun"])
				if o.has("slow"): e.slow = maxf(e.slow, o["slow"])
				if o.has("poison"): e.poison = maxf(e.poison, o["poison"])
	game.fx.ring(at, r, Color(o.get("col", "#ffe08a")), 0.4)
	return n


## The nearest foe within 9 tiles, else 4 tiles ahead.
func tgt_pt() -> Vector2:
	var p: Player = game.player
	var t := near(p.position, 9.0 * WorldMap.T, 1)
	return t[0].position if not t.is_empty() else p.position + Vector2.from_angle(p.face) * 4.0 * WorldMap.T


func _zone(o: Dictionary) -> void:
	o.merge({"t": 0.0, "tick": 0.0})
	zones.append(o)


func _form0(k: String, t: float) -> void:
	form = {"k": k, "t": t}
	stt["form"] += 1
	game.player.hp = minf(game.player.pmax(), game.player.hp)


func _ally(dk: String, n: int, life: float, extra := {}) -> void:
	if extra.is_empty():
		n += tier - 1
	stt["summon"] += n
	game.allies.add(dk, n, life, extra)


func core_heal(f: float) -> void:
	var c: Campfire = game.core
	c.hp = minf(c.max_hp, c.hp + c.max_hp * f)
	game.fx.float_text(c.position + Vector2(0, -30), "+%d" % roundi(c.max_hp * f), Color("#a8ff9a"))


func _no_gold() -> void:
	game.toast(L("금화가 모자라요", "Not enough gold", "金币不足"), 1.2)


## castW: R T C V. Cooldown = base × (1 − cdr) × (1 − 10 % per promotion); skills hit +30 % per promotion.
var echoes := 0               # Echo resets this run (tests)


func cast(n: int) -> void:
	if cls == "" or not skill_open(n) or game.director.phase == "over" or game.menu_open():
		return
	var sk := skill_id(n)
	var p: Player = game.player
	if sk == "" or p.dead > 0.0 or acd.get(sk, 0.0) > 0.0:
		return
	skm = 1.0 + 0.3 * (tier - 1)
	stt["skill"] += 1
	acd[sk] = float(skill(sk)["cd"]) * (1.0 - cdr()) * (1.0 - 0.1 * (tier - 1))
	var fxs: Array = SKILL_SPR.get(sk, [])
	var fx_at := p.position + Vector2(0, -8)
	if not fxs.is_empty() and fxs[1] == "tgt":
		fx_at = tgt_pt()
	game.phit = true
	var src0: String = game.dmg_src
	game.dmg_src = "sk:" + sk
	var nz := zones.size()
	var left = _cast(sk, p)
	# the zones this skill left behind keep counting as this skill (run results)
	for i in range(nz, zones.size()):
		zones[i]["src"] = "sk:" + sk
	game.dmg_src = src0
	game.phit = false
	if left == null and not fxs.is_empty():
		game.fx.spr(fx_at, fxs[0], fxs.size() > 2)
	if left != null:
		acd[sk] = left
	# Echo: the cooldown may reset at once (the upgrade card, or the Echo Ring relic)
	if acd.get(sk, 0.0) > 0.0 and ((game.nights.aug_n("echo") > 0 and randf() < game.nights.echo_chance()) or game.relics.echo()):
		acd[sk] = 0.0
		game.fx.float_text(p.position + Vector2(0, -56), Data.L3("메아리!", "Echo!", "回响！"), Color("#ffe08a"))
		game.sfx.play("level")
		echoes += 1
	if left == null:
		var sf: Array = SKILL_FX.get(sk, ["magic", 0])
		game.sfx.play(sf[0])
		if sf[1] > 0:
			game.shake(sf[1])
	skm = 1.0


## One skill. Returns a new cooldown when the cast fizzled (no target, no gold), else null.
func _cast(sk: String, p: Player):
	var T := WorldMap.T
	var pa := p.attack_power()
	var pos := p.position
	match sk:
		# --- base weapon skills (combat.js castW) ---
		"charge":
			var ang := p.face
			var to := pos
			for k in range(1, 17):
				var np := pos + Vector2.from_angle(ang) * k * T * 0.25
				if game.world.hits(np.x, np.y, 10):
					break
				to = np
			var L2 := pos.distance_to(to)
			for e in game.live_enemies():
				var dv: Vector2 = e.position - pos
				var al := dv.dot(Vector2.from_angle(ang))
				var pp := absf(dv.cross(Vector2.from_angle(ang)))
				if al > -10.0 and al < L2 + 20.0 and pp < 0.9 * T + e.r:
					e.hit(pa * 3.0)
					on_hit(e, 0.0)
					e.position += Vector2.from_angle(ang) * 20.0
			p.position = to
			game.fx.thrust(pos, ang, L2, 0.3)
		"skewer":
			_line(p, 5.0 * T, 0.8 * T, pa * 4.5, 1.0)
		"pierce":
			_line(p, 9.0 * T, 0.6 * T, pa * 3.5, 0.0)
		"rain":
			var t := near(pos, 8.0 * T, 1)
			var c: Vector2 = t[0].position if not t.is_empty() else pos + Vector2.from_angle(p.face) * 3.0 * T
			for k in 14:
				var x := c + Vector2.from_angle(randf() * TAU) * randf() * 2.2 * T
				for e in game.live_enemies():
					if e.position.distance_to(x) < 0.9 * T:
						e.hit(pa * 0.9)
			game.fx.ring(c, 2.2 * T, Color("#6fb8ff"), 0.5, true)
		"whirl":
			var R := 2.4 * T
			for e in game.live_enemies():
				if e.position.distance_to(pos) < R + e.r:
					e.hit(pa * 2.6)
					on_hit(e, 0.0)
			game.fx.ring(pos, R, Color("#f0eedf"), 0.35)
			for k in 3:
				game.fx.slash(pos, k * 2.1, R * 0.8, 0.25)
			# hand axes spin out all round
			for k in 4:
				game.fx.toss(pos + Vector2(0, -10), pos + Vector2.from_angle(k * PI / 2.0 + 0.4) * R, "axe", 0.3)
		"summon":
			game.allies.add("", 3, 20.0, {"spirit": true})
		"sgolem":
			game.allies.add("", 1, 25.0, {"kind": "golem"})
		"sfairy":
			game.allies.add("", 2, 18.0, {"kind": "fairy"})
		"iceshard":
			var es := near(pos, 7.0 * T, 5)
			if es.is_empty():
				return 0.5
			for e in es:
				game.shots.shoot(pos + Vector2(0, -6), e, pa * 2.0, "star", {"sp": 620.0})
				e.slow = maxf(e.slow, 3.0)
		"blizzard":
			var R := 3.2 * T
			for e in game.live_enemies():
				if e.position.distance_to(pos) < R:
					e.hit(pa * 2.0)
					e.slow = 5.0
					on_hit(e, 0.0)
			game.fx.ring(pos, R, Color("#bfeeff"), 0.8, true)
		"glacier":
			var R := 5.0 * T
			for e in game.live_enemies():
				if e.position.distance_to(pos) < R + e.r:
					e.hit(pa * 3.0)
					e.slow = 6.0
					e.stun = 2.5
			game.fx.ring(pos, R, Color("#e8fbff"), 0.7)
		"spark":
			var tg: Enemy = null
			var td := 7.0 * T
			for e in game.live_enemies():
				var d: float = e.position.distance_to(pos)
				if d < td:
					td = d
					tg = e
			if tg == null:
				game.toast(L("번개를 떨어뜨릴 적이 근처에 없어요", "No foe nearby for the lightning", "附近没有可以落雷的敌人"), 1.2)
				return 0.5
			var pts := PackedVector2Array([tg.position + Vector2(0, -260)])
			var hs: Array = []
			var cur: Enemy = tg
			for k in 5:
				if cur == null:
					break
				hs.append(cur)
				pts.append(cur.position)
				cur.hit(pa * 2.0 * (1.0 - k * 0.1))
				cur.stun = maxf(cur.stun, 0.4)
				var nx: Enemy = null
				var nd := 3.2 * T
				for e in game.live_enemies():
					if hs.has(e):
						continue
					var d: float = e.position.distance_to(cur.position)
					if d < nd:
						nd = d
						nx = e
				cur = nx
			game.fx.line(pts, 0.35, true)
		"thunder":
			var c := tgt_pt()
			zones.append({"k": "storm", "x": c, "r": 2.6 * T, "t": 0.0, "life": 2.0, "tick": 0.0, "dm": pa * 1.6})
			game.fx.ring(c, 2.6 * T, Color("#9fd8ff"), 2.0, true)
		"overload":
			# blue sweeps clear the ground round the caster
			for k in 3:
				game.fx.arc(pos + Vector2(0, -8), p.face + k * TAU / 3.0, 1.6 * T, "slash_blue", 0.3)
			zones.append({"k": "zap", "follow": true, "x": pos, "r": 3.5 * T, "t": 0.0, "life": 6.0, "tick": 0.0, "dm": pa * 1.1})
		"inferno":
			zones.append({"k": "fire", "follow": true, "x": pos, "r": 2.8 * T, "t": 0.0, "life": 5.0, "tick": 0.0, "dm": pa * 0.9})
		"fireball":
			var t := near(pos, 8.0 * T, 1)
			var to: Vector2 = t[0].position if not t.is_empty() else pos + Vector2.from_angle(p.face) * 4.0 * T
			game.shots.fire_bomb(pos + Vector2(0, -10), to)
		"fan":
			var es: Array = game.live_enemies().filter(func(e): return e.position.distance_to(pos) < 5.5 * T).slice(0, 12)
			for e in es:
				game.shots.shoot(pos + Vector2(0, -6), e, pa * 1.2, "star", {"sp": 560.0})
		"shadow":
			var es := near(pos, 6.0 * T, 4)
			if es.is_empty():
				return 0.5
			for e in es:
				e.hit(pa * 2.5)
				on_hit(e, 0.0)
				game.fx.slash(e.position, randf() * 6.0, 20, 0.2)
			var l: Enemy = es[es.size() - 1]
			p.position = l.position - Vector2.from_angle(p.face) * 20.0
			if game.world.hits(p.position.x, p.position.y, 10):
				p.position = l.position
		# --- class skills (classes.js dSk) ---
		"warcry":
			aoe(pos, 3.0 * T, pa * 1.5, {"stun": 1.5, "col": "#ffb070"})
			bf["guard"] = 6.0
		"judgment":
			aoe(pos, 5.0 * T, pa * 6.0, {"stun": 2.0, "col": "#fff2a0"})
			# a big blue sword wave (1.8× a slash) runs forward from the blade
			game.fx.wave(pos + Vector2(0, -12), p.face, 5.0 * T, "slash_blue", 30.0 * 2.0 * 1.8, 0.5)
			for k in 6:
				var q := pos + Vector2.from_angle(k / 6.0 * TAU) * 3.0 * T
				game.fx.line(PackedVector2Array([q + Vector2(0, -240), q]), 0.4, true)
			p.hp = minf(p.pmax(), p.hp + p.pmax() * 0.4)
			core_heal(0.1)
		"snipe":
			var es: Array = game.live_enemies().filter(func(e): return e.position.distance_to(pos) < 14.0 * T)
			es.sort_custom(func(a, b): return a.hp > b.hp)
			if es.is_empty():
				return null
			var e: Enemy = es[0]
			e.hit(pa * 7.0)
			on_hit(e, pa * 7.0)
			game.fx.thrust(pos, (e.position - pos).angle(), pos.distance_to(e.position), 0.35)
		"arrowstorm":
			var c := tgt_pt()
			_zone({"k": "rain", "x": c, "r": 3.6 * T, "life": 5.0, "iv": 0.1, "dm": pa * 0.9})
			game.fx.ring(c, 3.6 * T, Color("#c8f0a0"), 5.0, true)
		# Engineer (no turrets in Defense): mines, a repair drone, an overload device, an orbital strike.
		# Device damage: ATK × (1 + passive "towerp") × Ember Altar "Sharpshooter Devices".
		"mine":
			var dv: float = (1.0 + pv("towerp")) * game.nights.tower_m
			var ms := zones.filter(func(z): return z["k"] == "mine")
			for i in range(ms.size() + 3 - 9):
				ms[i]["t"] = ms[i]["life"]
			for i in 3:
				var at := pos + Vector2.from_angle(p.face + (i - 1) * 0.9) * (0.9 * T) + Vector2(0, 6)
				_zone({"k": "mine", "x": at, "life": 40.0, "iv": 0.1, "r": 1.7 * T, "dm": pa * (2.2 + 0.4 * tier) * dv})
		"drone":
			var dv: float = (1.0 + pv("towerp")) * game.nights.tower_m
			_zone({"k": "drone", "x": pos, "follow": true, "life": 12.0, "iv": 0.5, "rng": 5.0 * T, "dm": pa * 0.55 * dv})
		"overclock":
			bf["oc"] = 8.0
			var dv: float = (1.0 + pv("towerp")) * game.nights.tower_m
			_zone({"k": "zap", "x": pos, "r": 4.0 * T, "life": 8.0, "dm": pa * 0.6 * dv})
		"orbital":
			var dv: float = (1.0 + pv("towerp")) * game.nights.tower_m
			var c := tgt_pt()
			for k in 8:
				var at := c + Vector2.from_angle(randf() * TAU) * randf() * 2.6 * T
				_zone({"k": "fall", "x": at, "r": 1.6 * T, "life": 0.6 + k * 0.32, "dm": pa * 3.0 * dv})
		"gobsum":
			_ally("gob", 2, 18.0)
		"gobbomb":
			for e in near(pos, 7.0 * T, 4):
				game.shots.shoot(pos + Vector2(0, -8), e, pa * 1.6, "blast")
		"gobhorde":
			_ally("gob", 5, 20.0)
		"gobking":
			_ally("gobking", 1, 30.0, {"kind": "golem"})
			_ally("gob", 3, 30.0)
		"coinshot":
			if game.gold < 3:
				_no_gold()
				return 0.0
			game.gold -= 3
			for e in near(pos, 7.0 * T, 3):
				game.shots.shoot(pos + Vector2(0, -8), e, pa * 1.3, "star", {"sp": 560.0})
		"hire":
			if game.gold < 25:
				_no_gold()
				return 0.0
			game.gold -= 25
			_ally("merc", 2, 25.0)
		"bribe":
			var n := aoe(pos, 3.5 * T, pa * 0.8, {"stun": 3.0, "col": "#ffd23a"})
			if n > 0:
				game.add_gold(2 * n, pos + Vector2(0, -40))
		"goldrain":
			var spg := maxi(10, int(game.gold * 0.1))
			if game.gold < spg:
				_no_gold()
				return 0.0
			game.gold -= spg
			var c := tgt_pt()
			_zone({"k": "coins", "x": c, "r": 3.4 * T, "life": 4.0, "iv": 0.12, "dm": pa * (1.2 + spg / 200.0) * 0.5})
			game.fx.ring(c, 3.4 * T, Color("#ffd23a"), 4.0, true)
		"rage":
			p.hp = maxf(1.0, p.hp - p.pmax() * 0.1)
			bf["rage"] = 7.0
		"bloodlust":
			bf["leech"] = 8.0
		"ragnarok":
			bf["rag"] = 8.0
			zones.append({"k": "fire", "follow": true, "x": pos, "r": 2.6 * T, "t": 0.0, "life": 8.0, "tick": 0.0, "dm": pa * 0.8})
		"wolfform":
			_form0("wolf", 10.0 + 2.0 * tier)
		"bearform":
			_form0("bear", 10.0 + 2.0 * tier)
		"thornfield":
			_zone({"k": "thorn", "x": tgt_pt(), "r": 3.0 * T, "life": 6.0, "iv": 0.5, "dm": pa * 0.6})
		"dragonform":
			_form0("dragon", 12.0)
			zones.append({"k": "fire", "follow": true, "x": pos, "r": 2.8 * T, "t": 0.0, "life": 12.0, "tick": 0.0, "dm": pa * 0.9})
		"legion":
			_ally("", 4, 30.0)
			game.allies.add("", 1, 30.0, {"kind": "golem"})
			game.allies.add("", 1, 30.0, {"kind": "fairy"})
		"emberwall":
			aoe(pos, 4.0 * T, pa * 2.0, {"poison": 3.0, "col": "#ff8a3a"})
			core_heal(0.06)
		"sunfall":
			var c := tgt_pt()
			for k in 5:
				var at := c + Vector2.from_angle(randf() * TAU) * randf() * 2.2 * T
				_zone({"k": "fall", "x": at, "r": 1.8 * T, "life": 0.5 + k * 0.3, "dm": pa * 3.5})
		"clone":
			_ally("shade", 3, 15.0)
		"eclipse":
			aoe(pos, 8.0 * T, pa * 4.0, {"slow": 3.0, "col": "#8a6aff"})
			dark = 1.2
		"midas":
			var g := 0
			for e in near(pos, 3.0 * T):
				if not e.night_boss and not e.awak and e.hp < e.max_hp * 0.3:
					e.hit(e.hp + 1.0)
					g += 5
			if g > 0:
				game.add_gold(g, pos + Vector2(0, -40))
			aoe(pos, 3.0 * T, pa * 2.0, {"col": "#ffd23a"})
		"treasury":
			bf["gold"] = 10.0
		"packcall":
			_ally("wolf", 3, 20.0)
		"roar":
			aoe(pos, 3.5 * T, pa * 1.6, {"stun": 2.0, "col": "#e8b070"})
			bf["roar"] = 6.0
		"primal":
			_form0("primal", 12.0)
			_ally("wolf", 3, 20.0)
		"heal":
			p.hp = minf(p.pmax(), p.hp + p.pmax() * 0.35)
			core_heal(0.05)
		"holybolt":
			var t := near(pos, 8.0 * T, 1)
			if t.is_empty():
				return null
			var e: Enemy = t[0]
			e.hit(pa * 4.0)
			on_hit(e, pa * 4.0)
			if not e.dead:
				e.stun = maxf(e.stun, 1.0)
			game.fx.line(PackedVector2Array([e.position + Vector2(0, -240), e.position]), 0.3, true)
		"sanctuary":
			_zone({"k": "sanct", "x": pos, "r": 3.2 * T, "life": 6.0, "iv": 0.5, "dm": pa * 0.7})
		"divine":
			core_heal(0.25)
			p.hp = p.pmax()
			aoe(pos, 6.0 * T, pa * 3.0, {"stun": 1.5, "col": "#fff2a0"})
			bf["guard"] = 6.0
		"frostnova":
			aoe(pos, 3.5 * T, pa * 2.0, {"stun": 1.0, "slow": 4.0, "col": "#bfe8ff"})
			# four blue sweeps all round, sweeping the close foes away
			for k in 4:
				game.fx.arc(pos + Vector2(0, -8), p.face + k * PI / 2.0, 1.6 * T, "slash_blue", 0.3)
		"chainbolt":
			var at := pos + Vector2(0, -10)
			var dm := pa * 2.5
			var hit: Array = []
			for k in 6:
				var best: Enemy = null
				var bd := (4.0 if k > 0 else 8.0) * T
				for e in game.live_enemies():
					if hit.has(e):
						continue
					var d: float = e.position.distance_to(at)
					if d < bd:
						bd = d
						best = e
				if best == null:
					break
				hit.append(best)
				game.fx.line(PackedVector2Array([at, best.position]), 0.25, true)
				best.hit(dm)
				on_hit(best, dm)
				at = best.position
				dm *= 0.85
		"venomblade":
			bf["venom"] = 8.0
		"smokebomb":
			aoe(pos, 3.0 * T, pa * 0.8, {"stun": 2.0, "col": "#aaaaaa"})
			bf["evade"] = 4.0
		"execute":
			for e in near(pos, 5.0 * T):
				if not e.night_boss and not e.awak and e.hp < e.max_hp * 0.4:
					e.hit(e.hp + 1.0)
				else:
					e.hit(pa * 5.0)
					on_hit(e, pa * 5.0)
			game.fx.ring(pos, 5.0 * T, Color("#c02a2a"), 0.4)
		"hymn":
			bf["hymn"] = 10.0
		"lullaby":
			aoe(pos, 4.5 * T, pa * 0.5, {"stun": 3.5, "col": "#e8b0ff"})
		"march":
			bf["march"] = 8.0
		"encore":
			for k in acd:
				if k != "encore":
					acd[k] = 0.0
			bf["hymn"] = 15.0
			p.hp = minf(p.pmax(), p.hp + p.pmax() * 0.3)
	return null


## Straight-line skill (combat.js castW line): everything within len ahead and w to the side.
func _line(p: Player, len: float, w: float, dm: float, stun: float) -> void:
	var ang := p.face
	var dir := Vector2.from_angle(ang)
	for e in game.live_enemies():
		var dv: Vector2 = e.position - p.position
		var al := dv.dot(dir)
		var pp := absf(dv.cross(dir))
		if al > 0.0 and al < len + e.r and pp < w + e.r:
			e.hit(dm)
			on_hit(e, dm)
			if stun > 0.0:
				e.stun = maxf(e.stun, stun)
	game.fx.thrust(p.position, ang, len, 0.3)


# ---------- per frame ----------

func tick(dt: float) -> void:
	if cls == "":
		return
	var p: Player = game.player
	var T := WorldMap.T
	for k in bf:
		if bf[k] > 0.0:
			bf[k] -= dt
	for k in acd:
		if acd[k] > 0.0:
			acd[k] = maxf(0.0, acd[k] - dt)
	var rg := pv("regen")
	if rg > 0.0 and p.dead <= 0.0:
		p.hp = minf(p.pmax(), p.hp + p.pmax() * rg * dt)
	# bard: everyone inside the song (the hero's attack range) heals a share of their max HP each second
	var sg := pv("song")
	if sg > 0.0 and p.dead <= 0.0:
		p.hp = minf(p.pmax(), p.hp + p.pmax() * sg * dt)
		game.days.heal_near(p.position, song_range(), sg * dt)
	if in_form():
		form["t"] -= dt
		if p.dead <= 0.0:
			var fr := pv("formregen")
			p.hp = minf(p.pmax(), p.hp + p.pmax() * (fr if fr > 0.0 else 0.006) * dt)
		if form["t"] <= 0.0:
			form = {}
	if p.hp > p.pmax():
		p.hp = p.pmax()
	dark = maxf(0.0, dark - dt)
	var cr := pv("coreregen")
	var core: Campfire = game.core
	if cr > 0.0 and game.director.phase == "night" and core.hp > 0.0:
		core.hp = minf(core.max_hp, core.hp + core.max_hp * cr * dt)
	# permanent companions (pack) and familiars (book weapon + fam)
	var pk := int(pv("pack"))
	game.allies.keep("perm", "wolf" if cls == "beast" else "gob", pk)
	game.allies.keep("fam", "", fam())
	_zones(dt)
	if game.kills >= 500:
		give_piece("shadow")
	_pq_t -= dt
	if _pq_t <= 0.0:
		_pq_t = 1.0
		pq_check()
	if lv_seen != p.lvl:
		var was := lv_seen
		lv_seen = p.lvl
		if was < 3 and p.lvl >= 3:
			game.toast(L("새 스킬 해금: ", "New skill: ", "新技能：") + skill(skill_id(1))["name"] + " (T)", 3.6)
		if (was < 10 and p.lvl >= 10) or (was < 20 and p.lvl >= 20):
			game.toast_later(L("전직할 수 있는 레벨이에요! 직업 창(%s)을 열어 보세요", "You can promote! Open the class panel (%s)", "可以转职了！打开职业面板 (%s)") % Controls.key_name("class"), 1.6, 4.2)
	queue_redraw()


## Ground zones: the class ones (mine, drone, rain, coins, sanct, thorn, fall) tick on their own interval;
## the weapon-skill ones (S.zones: fire, storm, zap) every 0.45 / 0.25 / 0.4 s and may follow the hero.
func _zones(dt: float) -> void:
	var p: Player = game.player
	var T := WorldMap.T
	for z in zones:
		game.dmg_src = z.get("src", "pas")
		z["t"] += dt
		z["tick"] -= dt
		if z.get("follow", false):
			z["x"] = p.position
		if z["tick"] > 0.0:
			continue
		var k: String = z["k"]
		var at: Vector2 = z["x"]
		match k:
			"storm", "zap", "fire":
				z["tick"] = 0.25 if k == "storm" else 0.4 if k == "zap" else 0.45
			_:
				z["tick"] = float(z.get("iv", 9.0)) * (0.5 if buf("oc") and k == "drone" else 1.0)
		match k:
			"mine":
				for e in game.live_enemies():
					if e.position.distance_to(at) < 0.7 * T + e.r:
						z["t"] = z["life"]
						aoe(at, z["r"], z["dm"], {"col": "#ffb04a"})
						game.sfx.play("explode", at)
						break
			"drone":
				# the drone mends the hero (1.5 % max HP) and, near the campfire, the fire; zaps the nearest foe
				if p.dead <= 0.0:
					p.hp = minf(p.pmax(), p.hp + p.pmax() * 0.015)
				if p.position.distance_to(game.core.position) < 6.0 * T:
					core_heal(0.004)
				var e := near(at, z["rng"], 1)
				if not e.is_empty():
					e[0].hit(z["dm"])
					game.fx.line(PackedVector2Array([at + Vector2(14, -40), e[0].position]), 0.15)
			"rain", "coins":
				var x: Vector2 = at + Vector2.from_angle(randf() * TAU) * randf() * z["r"]
				game.fx.thrust(x + Vector2(0, -60), PI / 2.0, 60, 0.18)
				for e in game.live_enemies():
					if e.position.distance_to(x) < 0.9 * T + e.r:
						e.hit(z["dm"])
			"sanct":
				if p.position.distance_to(at) < z["r"] and p.dead <= 0.0:
					p.hp = minf(p.pmax(), p.hp + p.pmax() * 0.03)
				for e in game.live_enemies():
					if e.position.distance_to(at) < z["r"] + e.r:
						e.hit(z["dm"])
			"thorn":
				for e in game.live_enemies():
					if e.position.distance_to(at) < z["r"] + e.r:
						e.hit(z["dm"])
						if not e.dead:
							e.slow = maxf(e.slow, 1.2)
							e.poison = maxf(e.poison, 2.0)
			"storm":
				var x: Vector2 = at + Vector2.from_angle(randf() * TAU) * randf() * z["r"]
				game.fx.line(PackedVector2Array([x + Vector2(20, -240), x + Vector2(-10, -120), x]), 0.25, true)
				for e in game.live_enemies():
					if e.position.distance_to(x) < 0.95 * T + e.r:
						e.hit(z["dm"])
			"zap":
				var es: Array = game.live_enemies().filter(func(e): return e.position.distance_to(at) < z["r"]).slice(0, 2)
				for e in es:
					e.hit(z["dm"])
					game.fx.line(PackedVector2Array([at + Vector2(0, -10), e.position]), 0.18, true)
			"fire":
				for e in game.live_enemies():
					if e.position.distance_to(at) < z["r"] + e.r:
						e.hit(z["dm"])
						e.poison = maxf(e.poison, 2.0)
	for z in zones:
		if z["k"] == "fall" and z["t"] >= z["life"] and not z.get("done", false):
			z["done"] = true
			aoe(z["x"], z["r"], z["dm"], {"col": "#ff9a3a", "poison": 2.0})
	zones.assign(zones.filter(func(z): return z["t"] < z["life"]))


func clear_zones() -> void:
	zones.clear()


# ---------- kills, dawn, pieces, quests ----------

## classes.js killEnemy wrapper: stats, the kill-gold passive / Open the Vault, souls, stones, the beast piece.
## gained = gold the base kill already paid (kill gold + drops).
## The bard's song reaches as far as the hero's attacks.
func song_range() -> float:
	return Rules.attack_range_tiles(weapon_cls()) * WorldMap.T


func on_kill(e: Enemy, gained: int) -> void:
	if cls == "":
		return
	stt["k"][e.t] = stt["k"].get(e.t, 0) + 1
	# assassin: a kill hides the hero for a moment; the next blow is a sure crit
	var sh := pv("shroud")
	if sh > 0.0 and game.player.dead <= 0.0:
		if game.player.hide_t <= 0.0:
			game.fx.smoke(game.player.position, 3)
		game.player.hide_t = maxf(game.player.hide_t, sh)
		sure_crit = true
	if e.night_boss:
		stt["boss"] += 1
	var gm := (1.0 + pv("gold")) * (3.0 if buf("gold") else 1.0)
	if gained > 0 and gm > 1.0:
		game.gold += roundi(gained * (gm - 1.0))
	if e.awak:
		game.soul += 2
		game.estone += 5
		game.fx.float_text(e.position + Vector2(0, -44), "+2 " + L("보스의 혼", "Boss Soul", "首领之魂"), Color("#c9a6ff"))
	elif e.night_boss:
		game.soul += 1
		game.estone += 3
		game.fx.float_text(e.position + Vector2(0, -44), "+1 " + L("보스의 혼", "Boss Soul", "首领之魂"), Color("#c9a6ff"))
	elif randf() < (0.6 if e.elite else 0.03):
		game.estone += 1
		game.fx.float_text(e.position + Vector2(0, -34), "+1 " + L("강화석", "Upgrade Stone", "强化石"), Color("#9fe8ff"))
	if e.t == "wolf" and randf() < 0.004:
		give_piece("beast")


## defense.js setupDay / dTick: raid bosses are 30 % softer up to round 10, awakened ones by their own factor.
func adjust_boss(e: Enemy, day: int) -> void:
	if e.awak:
		var f: float = AWAK_F.get(e.t, 0.8)
		e.hp *= f
		e.max_hp *= f
		e.m *= 0.75
	elif e.night_boss and day <= 10:
		e.hp *= 0.7
		e.max_hp *= 0.7


func interest_mul() -> float:
	return maxf(1.0, pv("interest"))


## defense.js dawn: a round where the fire took no damage counts for quests (and boss rounds give the ember piece).
func on_dawn(r: int, core_n: float) -> void:
	if cls == "":
		return
	if game.core.hp >= core_n - 0.5:
		stt["nc"] += 1
		if r % 5 == 0:
			give_piece("ember")
	bf.erase("oc")


func after_dawn() -> void:
	if game.gold >= 2000:
		give_piece("gold")


func piece(k: String) -> Dictionary:
	return Data.get_table("pieces").get(k, {})


func give_piece(k: String) -> void:
	if cls == "" or pc.get(k, false):
		return
	if HID_CLS.has(cls) and piece(k).get("cls", "") == cls:
		return
	pc[k] = true
	game.banner(L("히든 피스 발견!", "Hidden piece found!", "发现隐藏碎片！"), piece(k).get("n", k), true)
	var c: String = piece(k).get("cls", "")
	game.toast_later(L("2차 전직 때 히든 직업 「%s」을(를) 고를 수 있어요" % cname(c, 2),
		"At your 2nd promotion you can choose the hidden class \"%s\"" % cname(c, 2),
		"第二次转职时可选择隐藏职业「%s」" % cname(c, 2)), 2.4, 5.2)


func tok_key(t: int, c := "") -> String:
	return "ptok%d_%s" % [t, c if c != "" else cls]


func tok_name(t: int, c := "") -> String:
	return cname(c, t - 1) + L("의 증표" if t == 2 else "의 인장", "'s Token" if t == 2 else "'s Seal", "之证" if t == 2 else "之印")


func pq(t: int) -> Array:
	return Data.get_table("quests")[cls][t - 2]


## [progress, need] for a promotion quest (classes.js pqProg). Lords and the tower arrive in stages 4–5.
func pq_prog(q: Array) -> Array:
	var k: String = q[0]
	var n: int = q[1]
	var ab := k.split(":")
	var a := ab[0]
	var v := 0
	match a:
		"kill":
			for t in ab[1].split(","):
				v += stt["k"].get(t, 0)
		"kills": v = game.kills
		"lord":
			if ab[1] == "any":
				for x in stt["lord"].values():
					v += x
			else:
				v = stt["lord"].get(ab[1], 0)
		"gold": v = game.gold
		"floor": v = 0
		"nocore": v = stt["nc"]
		_: v = stt.get(a, 0)
	return [mini(v, n), n]


func pq_text(q: Array) -> String:
	var k: String = q[0]
	var n: int = q[1]
	var ab := k.split(":")
	var a := ab[0]
	var b := ab[1] if ab.size() > 1 else ""
	match a:
		"kill":
			var wolf := b.contains("wolf")
			return L("%s %d마리 처치" % ["늑대" if wolf else "고블린" if b == "goblin" else b, n],
				"Defeat %d %s" % [n, "wolves" if wolf else "goblins" if b == "goblin" else b],
				"击败%d只%s" % [n, "狼" if wolf else "哥布林" if b == "goblin" else b])
		"kills": return L("몬스터 %d마리 처치" % n, "Defeat %d monsters" % n, "击败%d只怪物" % n)
		"lord":
			var nm := _lord_name(b)
			return L("%s %d번 처치" % [nm, n], "Defeat %s %d×" % [nm, n], "击败%s %d次" % [nm, n])
		"gold": return L("금화 %dG 모으기" % n, "Hold %dG" % n, "持有%dG" % n)
		"floor": return L("도전의 탑 %d층 돌파" % n, "Clear tower floor %d" % n, "突破挑战之塔%d层" % n)
		"nocore": return L("화톳불이 한 번도 안 맞은 라운드 %d번" % n, "Clear %d rounds with no campfire damage" % n, "篝火未受伤的回合%d次" % n)
		"boss": return L("습격 보스 %d번 처치" % n, "Defeat %d raid bosses" % n, "击败%d次来袭首领" % n)
		"skill": return L("스킬 %d번 쓰기" % n, "Use skills %d times" % n, "使用技能%d次" % n)
		"form": return L("변신 %d번" % n, "Transform %d times" % n, "变身%d次" % n)
		"summon": return L("소환수 %d마리 부르기" % n, "Summon %d allies" % n, "召唤%d个召唤物" % n)
		"crit": return L("치명타 %d번" % n, "Land %d crits" % n, "暴击%d次" % n)
	return k


func _lord_name(id: String) -> String:
	if id == "any":
		return L("아무 고정 보스", "any lord", "任意固定首领")
	var lords = Data.get_table("lords")
	if lords is Array:
		for f in lords:
			if f.get("id", "") == id:
				return f.get("n", id)
	elif lords is Dictionary and lords.has(id):
		return lords[id].get("n", id)
	return id


## The plain counter behind a quest (trials.js pqRaw): no cap, the tower floor is the best floor reached.
func pq_raw(q: Array) -> int:
	var ab := str(q[0]).split(":")
	if ab[0] == "floor":
		return game.tower.best
	return pq_prog([q[0], 1 << 30])[0]


## trials.js: the promotion level opens a 3-step trial (Days); the token comes from clearing it.
func pq_check() -> void:
	game.days.trial_check()


func _pq_check_old() -> void:
	if cls == "" or tier >= 3:
		return
	var t := tier + 1
	var key := tok_key(t)
	if tok.get(key, false):
		return
	var pr := pq_prog(pq(t))
	if pr[0] >= pr[1]:
		tok[key] = true
		game.banner(L("전직 아이템 획득!", "Promotion item!", "获得转职道具！"), tok_name(t), true)
		game.toast(L("「%s」 획득! 레벨과 재료가 모이면 전직할 수 있어요" % tok_name(t),
			"\"%s\" obtained! Promote once level and materials are ready" % tok_name(t),
			"「%s」到手！等级和材料齐了就能转职" % tok_name(t)), 5.0)


## classes.js promoNeed: {r, base (level+soul+gold), tk (token), text}. Null at the last tier.
func promo_need():
	if cls == "" or tier >= 3:
		return null
	var r: Dictionary = Data.get_table("promo")[tier + 1]
	var p: Player = game.player
	var t := tier + 1
	var tk: bool = tok.get(tok_key(t), false)
	var q := pq(t)
	var pr := pq_prog(q)
	var base: bool = p.lvl >= r["lv"] and game.soul >= r["soul"] and game.gold >= r["g"]
	var txt := "Lv %d/%d · %s %d/%d · %d/%dG · " % [p.lvl, r["lv"], L("보스의 혼", "Boss Soul", "首领之魂"), game.soul, r["soul"], game.gold, r["g"]]
	var dy: Days = game.days
	if tk:
		txt += tok_name(t) + " ✓"
	elif dy.pq.is_empty() or int(dy.pq["t"]) != t:
		txt += L("Lv %d이 되면 전직의 시련이 열려요" % r["lv"], "The promotion trial opens at Lv %d" % r["lv"], "Lv %d时开启转职试炼" % r["lv"])
	else:
		txt += dy.trial_text()
	return {"r": r, "base": base, "tk": tk, "text": txt}


## Hidden classes this promotion could switch to (2nd job, holding their piece).
func promo_options() -> Array:
	var opts := [cls]
	if tier == 1 and not C().get("hid", 0):
		for k in pc:
			if pc[k]:
				opts.append(piece(k).get("cls", ""))
	return opts


func can_promote(to: String) -> bool:
	var n = promo_need()
	if n == null or not n["base"]:
		return false
	if to != cls:
		return promo_options().has(to)
	return n["tk"]


func promote(to := "") -> void:
	if to == "":
		to = cls
	if not can_promote(to):
		return
	var n: Dictionary = promo_need()
	var was_hid: bool = C().get("hid", 0) != 0
	game.soul -= n["r"]["soul"]
	game.gold -= n["r"]["g"]
	if to == cls:
		tok.erase(tok_key(tier + 1))
	else:
		var old := wid
		cls = to
		var nl := wline()
		wt = mini(wt, nl.size() - 1)
		wid = nl[wt]
		enh[wid] = enh.get(old, 0)
	game.allies.drop_perm()
	tier += 1
	game.ember_promo(tier, was_hid, C().get("hid", 0) != 0)
	var p: Player = game.player
	p.cls = cls
	p.tier = tier
	p.hp = p.pmax()
	game.banner(L("전직!", "Promotion!", "转职！"), cname() + " " + tier_tag(), true)
	var si := 2 if tier == 2 else 3
	game.toast(L("새 스킬 해금: ", "New skill: ", "新技能：") + skill(skill_id(si))["name"] + " (" + Controls.key_name("skill%d" % (si + 1)) + ")", 4.2)


# ---------- class weapon ----------

## The last weapon of the line goes to +30 (was +20); +21 … +30 cost double gold and stones (BALANCE.md).
func enh_max() -> int:
	return 30 if wt >= wline().size() - 1 else 5


func enh_cost() -> Dictionary:
	var lv: int = enh.get(wid, 0)
	var k := 2 if lv >= 20 else 1
	return {"g": roundi(12 * (wt + 1) * (lv + 1)) * k, "es": (1 + lv / 2) * k}


func fuse_cost() -> Dictionary:
	return {"g": roundi(50 * pow(wt + 1, 1.5)), "es": 2 + wt * 2, "soul": 1 if wt + 1 >= 4 else 0}


func can_enhance() -> bool:
	var c := enh_cost()
	return enh.get(wid, 0) < enh_max() and game.gold >= c["g"] and game.estone >= c["es"]


func enhance() -> void:
	if not can_enhance():
		return
	var c := enh_cost()
	game.gold -= c["g"]
	game.estone -= c["es"]
	enh[wid] = enh.get(wid, 0) + 1


func can_fuse() -> bool:
	var c := fuse_cost()
	return enh.get(wid, 0) >= 5 and wt < wline().size() - 1 and game.gold >= c["g"] and game.estone >= c["es"] and game.soul >= c["soul"]


func fuse() -> void:
	if not can_fuse():
		return
	var c := fuse_cost()
	game.gold -= c["g"]
	game.estone -= c["es"]
	game.soul -= c["soul"]
	enh.erase(wid)
	wt += 1
	wid = wline()[wt]
	enh[wid] = 0
	game.toast(L("합성 성공! ", "Fused! ", "合成成功！") + item(wid).get("n", wid), 3.2)


func bless_cost() -> int:
	return roundi(150 * pow(1.3, bless))


## Campfire blessing: +12 % fire max HP (and full heal), +3 % attack, no limit.
func do_bless() -> void:
	var c := bless_cost()
	if game.gold < c:
		return
	game.gold -= c
	bless += 1
	var core: Campfire = game.core
	core.max_hp = roundf(core.max_hp * 1.12)
	core.hp = core.max_hp


# ---------- drawing ----------

func _draw() -> void:
	var now := Time.get_ticks_msec()
	for z in zones:
		var at: Vector2 = z["x"]
		match z["k"]:
			"mine":
				var bl := 0.5 + 0.5 * sin(now / 160.0 + at.x)
				draw_circle(at, 6.0, Color("#4a4a50"))
				draw_circle(at, 2.2, Color(1.0, 0.3, 0.2, 0.4 + 0.6 * bl))
			"drone":
				var dp := at + Vector2(14, -40 + sin(now / 200.0) * 3.0)
				draw_circle(dp + Vector2(0, 46), 5.0, Color(0, 0, 0, 0.2))
				draw_rect(Rect2(dp - Vector2(7, 3), Vector2(14, 6)), Color("#7a6a52"))
				draw_line(dp + Vector2(-10, -4), dp + Vector2(10, -4), Color(0.85, 0.9, 1.0, 0.7), 1.5)
				draw_circle(dp, 2.0, Color("#9fe8ff"))
			"sanct":
				draw_circle(at, z["r"], Color(Color("#fff2a0"), 0.22 + 0.08 * sin(now / 250.0)))
				draw_arc(at, z["r"], 0, TAU, 48, Color(Color("#ffe08a"), 0.8), 2.0)
			"thorn":
				draw_circle(at, z["r"], Color(Color("#3a7a3a"), 0.35))
				for k in 14:
					var a := k / 14.0 * TAU + now / 2000.0
					var r: float = z["r"] * (0.3 + 0.6 * ((k * 37) % 10) / 10.0)
					var q := at + Vector2.from_angle(a) * r
					draw_line(q, q + Vector2(0, -8), Color(Color("#6aba4a"), 0.9), 2.0)
			"fall":
				var f := minf(1.0, z["t"] / z["life"])
				draw_circle(at, z["r"] * f, Color(Color("#ff7a2a"), 0.2 + 0.4 * f))
				draw_circle(at + Vector2(0, -(1.0 - f) * 260.0), 10 + f * 6, Color("#ffb04a"))
			"fire":
				draw_circle(at, z["r"], Color(1.0, 0.45, 0.15, 0.13 + 0.05 * sin(now / 90.0)))
			"zap":
				draw_arc(at, z["r"], 0, TAU, 48, Color(0.6, 0.8, 1.0, 0.25), 2.0)
