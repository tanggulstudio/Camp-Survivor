## Rules — formulas copied from the web Defense build. Keep them in step with the JS.
class_name Rules
extends RefCounted

## Longest game step per frame (ui.js loop: dt = min(.05, …)); slow frames slow the game instead of skipping.
const MAX_DT := 0.05

## Player base stats (world.js newState: p).
const P_HP := 100.0
const P_DMG := 10.0
const P_SPD := 125.0
const P_RADIUS := 10.0          # update.js: hitsP(nx, y, 10)
const RESPAWN := 6.0            # net.js hurtPlayer: p.dead = 6

## Campfire (world.js: core {hp:300,max:300}).
const CORE_HP := 300.0

## Attack range in tiles by weapon class (update.js); anything else (sword) = 1.6.
const RANGE := {"book": 5.0, "bow": 6.5, "staff": 5.5, "star": 5.0, "boom": 5.5, "lance": 2.4, "hammer": 1.8}
const RANGE_DEFAULT := 1.6
## Attack cooldown by weapon class (combat.js playerAttack); sword = 0.42.
const COOLDOWN := {"bow": 0.6, "book": 0.8, "staff": 0.85, "star": 0.45, "boom": 1.1, "lance": 0.6, "hammer": 1.0}
const COOLDOWN_DEFAULT := 0.42
## Beyond 9 tiles the web skips the line-of-sight test when picking a target.
const LOS_FREE_TILES := 9.0

## Difficulty (net.js DIFF; picked on the difficulty screen, Meta.diff). Names and text: Meta.diffs().
const DIFF := {"easy": {"hp": 0.7, "dmg": 0.7, "cnt": 0.75, "core": 150.0}, "normal": {"hp": 1.0, "dmg": 1.0, "cnt": 1.0, "core": 0.0},
	"hard": {"hp": 1.35, "dmg": 1.25, "cnt": 1.3, "core": 0.0}}

## Rounds (defense.js).
const DWIN := 100
const SIDE_D := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0)]   # N E S W
const AWAK := ["hydra", "golem", "flame", "frost", "abyss"]                            # data.js
## Spawn HP cut for tougher kinds (engine.js spawnEnemy: RG).
const SPAWN_HP := {"toad": 0.7, "shard": 0.55, "imp": 0.45, "magma": 0.4, "yeti": 0.3, "wisp": 0.35}
## Defense turns every material drop into gold: round(DGV[k] × n × 0.5) (defense.js drop + DGV).
const DGV := {"g": 1, "w": 1, "s": 1.5, "u": 3, "i": 4, "a": 6, "c": 10, "o": 8, "e": 12, "d": 16, "b": 20, "m": 24}


static func attack_range_tiles(cls: String) -> float:
	return RANGE.get(cls, RANGE_DEFAULT)


static func attack_cooldown(cls: String) -> float:
	return COOLDOWN.get(cls, COOLDOWN_DEFAULT)


## makeEnemy (engine.js) × the Defense wrapper (defense.js).
static func enemy_hp_mul(day: int, diff_hp: float = 1.0) -> float:
	var base := (1.0 + (day - 1) * 0.15) * diff_hp
	# BALANCE.md: bots cruised from round 20 on (full campfire, 6 companions), so +1.5 % a round after 20
	# endless (past 100): the crowd stops growing at round 110, so each round past 100 adds +2 % HP on top
	return base * (1.0 + (day - 1) * 0.085) * pow(1.035, maxf(0.0, day - 18)) * (1.0 + 0.015 * maxf(0.0, day - 20)) 		* pow(1.02, maxf(0.0, day - DWIN))


static func enemy_dmg_mul(day: int, diff_dmg: float = 1.0) -> float:
	# endless: +1.5 % damage a round past 100
	return (1.0 + (day - 1) * 0.06) * diff_dmg * (1.0 + 0.015 * maxf(0.0, day - DWIN))


## killEnemy (net.js): GOLD[t] × (1 + day × 0.08), rounded. base = Data.kill_gold(t).
static func kill_gold(base: int, day: int) -> int:
	return roundi(base * (1.0 + day * 0.08))


## A material drop as gold in Defense; 0 for things Defense throws away (leather, eggs …).
static func drop_gold(kind: String, n: int = 1) -> int:
	if kind == "g":
		return n
	if not DGV.has(kind):
		return 0
	return maxi(1, roundi(DGV[kind] * n * 0.5))


## Camera zoom from the window size (data.js resize: scale).
static func view_zoom(size: Vector2) -> float:
	return clampf(minf(size.x, size.y) / (12.5 * WorldMap.T), 0.85, 1.7)


## Tougher kinds join the raids from these rounds (defense.js progFor).
static func prog_for(r: int) -> int:
	return 4 if r >= 23 else 3 if r >= 17 else 2 if r >= 12 else 1 if r >= 5 else 0


## Day (preparation) length in seconds (defense.js dayLen).
## Ember Altar "Long Days" +4 s a level, challenge rule "Short Days" −30 % (engine.js dayLen).
static func day_len(day: int, extra := 0.0, short := false) -> float:
	return ((45.0 if day == 1 else 40.0 if day % 5 == 0 else 30.0) + extra) * (0.7 if short else 1.0)


## Monsters tonight (rounds.js nightCount; blood moon ×1.5).
static func night_count(day: int, blood: bool, cnt: float = 1.0, mods_enemy: float = 1.0) -> int:
	# endless: no more foes after round 110 (they grow stronger instead), so the frame rate holds
	return roundi((5.0 + mini(day, DWIN + 10) * 2.6) * cnt * mods_enemy * (1.5 if blood else 1.0))


## Seconds over which tonight's queue arrives (engine.js startNight).
static func spawn_window(n: int) -> float:
	return minf(38.0, 12.0 + n * 1.1)


## One monster for round d (defense.js rollFoe; howl = every 7th round).
static func roll_foe(d: int, howl: bool) -> String:
	var r := randf()
	var t := "goblin"
	if d >= 2 and r < (0.6 if howl else 0.25):
		t = "wolf"
	elif d >= 3 and r > 0.82:
		t = "boar"
	elif d >= 4 and r > 0.68:
		t = "archer"
	elif d >= 7 and r > 0.6:
		t = "burrower"
	var r2 := randf()
	var pg := prog_for(d)
	if pg >= 4 and r2 < 0.16:
		t = "yeti" if r2 < 0.08 else "wisp"
	elif pg >= 3 and r2 < 0.24:
		t = "magma" if r2 < 0.14 else "imp"
	elif pg >= 2 and r2 < 0.3:
		t = "shard"
	elif pg >= 1 and r2 < 0.3:
		t = "toad"
	return t


## Dawn (defense.js dawn).
## Endless mode: every 10th round past 100 (k = 1 at 110, 2 at 120 …) pays gold, stones and embers.
static func endless_reward(r: int) -> Dictionary:
	var k := (r - DWIN) / 10
	return {"g": 2000 + 1000 * k, "es": 15 + 5 * k, "em": 10}


static func round_reward(r: int) -> int:
	return 20 + 6 * r


static func interest(gold: int, r: int, cap_mul: float = 1.0, rate: float = 0.05) -> int:
	return mini(floori(gold * rate), roundi((10 + r * 2) * maxf(1.0, cap_mul)))


static func dawn_stones(r: int) -> int:
	return 1 + r / 4


static func dawn_xp(r: int) -> float:
	return 10.0 + r * 4.0


## XP needed for the next level (net.js gainXp).
static func xp_need(lvl: int) -> int:
	return roundi(8.0 * pow(lvl, 1.5))


## Campfire bolt damage (nights.js coreDmg).
static func core_dmg(day: int, core_lv: int = 1, bless: int = 0) -> float:
	return (6.0 + day * 2.2) * (1.0 + 0.12 * bless) * (1.0 + 0.15 * (core_lv - 1))


## Chapter index 0..9 for a round (polish.js chapterOf).
static func chapter_of(d: int) -> int:
	return mini(9, (d - 1) / 10)
