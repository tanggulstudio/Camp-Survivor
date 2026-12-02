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

## Difficulty (net.js DIFF). Only "normal" until the difficulty screen is ported.
const DIFF := {"normal": {"hp": 1.0, "dmg": 1.0, "cnt": 1.0, "core": 0.0}}


static func attack_range_tiles(cls: String) -> float:
	return RANGE.get(cls, RANGE_DEFAULT)


static func attack_cooldown(cls: String) -> float:
	return COOLDOWN.get(cls, COOLDOWN_DEFAULT)


## makeEnemy (engine.js) × the Defense wrapper (defense.js).
static func enemy_hp_mul(day: int, diff_hp: float = 1.0) -> float:
	var base := (1.0 + (day - 1) * 0.15) * diff_hp
	return base * (1.0 + (day - 1) * 0.085) * pow(1.035, maxf(0.0, day - 18))


static func enemy_dmg_mul(day: int, diff_dmg: float = 1.0) -> float:
	return (1.0 + (day - 1) * 0.06) * diff_dmg


## killEnemy (net.js): GOLD[t] × (1 + day × 0.08), rounded. base = Data.kill_gold(t).
static func kill_gold(base: int, day: int) -> int:
	return roundi(base * (1.0 + day * 0.08))


## Camera zoom from the window size (data.js resize: scale).
static func view_zoom(size: Vector2) -> float:
	return clampf(minf(size.x, size.y) / (12.5 * WorldMap.T), 0.85, 1.7)
