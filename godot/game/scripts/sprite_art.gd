## SpriteArt — the illustrated monsters, lords, bosses, town buildings, campfire and shop icons of the web Defense
## build (defense/js/sprites.js), copied from defense/img/en, b and i to res://assets/en, b and i.
## Made by the developer with ChatGPT image generation (see terms.html, STEAM.md).
## tex() returns null when a picture is missing, so every caller keeps its old drawing as a fallback.
class_name SpriteArt
extends RefCounted

const EN := ["goblin", "wolf", "boar", "archer", "burrower", "toad", "bee", "leafkin", "sporebat", "bat", "mimic", "shard", "imp",
	"magma", "yeti", "wisp", "scorp", "cinder", "snowwolf", "chief", "hydra", "golem", "flame", "frost", "abyss"]
const LORD := {"boar": "lord_boar", "wolf": "lord_wolf", "toad": "lord_toad", "crystal": "lord_shard"}
## pictures drawn facing left; the rest face right or forward
const LEFT := {"scorp": 1, "thief": 1}
## height in px per unit of enemy radius (bosses are a little shorter per radius because their radius is large)
const H := {"hydra": 4.2, "golem": 4.2, "flame": 4.2, "frost": 4.4, "abyss": 4.6, "bee": 4.4, "bat": 4.4, "sporebat": 4.6, "wisp": 4.2}
const STYLE := {"bee": "fly", "bat": "fly", "sporebat": "fly", "wisp": "float", "cinder": "float", "abyss": "float", "frost": "float",
	"toad": "hop", "mimic": "hop", "leafkin": "hop", "wolf": "quad", "boar": "quad", "snowwolf": "quad", "burrower": "quad", "scorp": "quad",
	"golem": "heavy", "magma": "heavy", "yeti": "heavy", "hydra": "heavy", "flame": "heavy", "shard": "heavy"}
## combat.js ENEMY_BOSS_SCALE
const BOSS_SCALE := {"chief": 1.1, "hydra": 1.1, "golem": 1.1, "flame": 1.1, "frost": 1.1, "abyss": 1.1}
## town buildings behind the shop keepers, and their drawn height
const TOWN := {"shop": "b/store", "smith": "b/forge", "gem": "b/jeweler", "inn": "b/inn", "altar": "b/altar", "tower": "b/tower"}
const TOWN_H := {"shop": 54.0, "smith": 54.0, "gem": 54.0, "inn": 66.0, "altar": 62.0, "tower": 86.0}
## shop rows (shops.gd "k") → icon, as the web swaps 🧪 💰 💎 🔴 🔵 🟢 🟡 🔥 🛡️ 🧰 for img/i
const ICON := {"potion": "potion", "kit": "chest", "stone": "estone", "bless": "ember", "guard": "armor"}
const GEM_IC := {"🔴": "gem_r", "🔵": "gem_b", "🟢": "gem_g", "🟡": "gem_y"}

## days.js AUG_IMG: illustrated upgrade cards (upgrade pick, codex, draw results)
const AUG_IMG := ["atk", "hp", "aspd", "crit", "multi", "bounce", "splash", "leech", "cdr", "guard", "summ", "gold", "irate", "stones",
	"soul", "core", "coreregen", "ticket", "deal", "glass", "phoenix", "goldfire", "echo", "storm", "giant", "midas"]

static var _cache := {}


## A centred picture of an upgrade card (null when it has none).
static func aug_icon(id: String, px := 44.0) -> Control:
	if not AUG_IMG.has(id):
		return null
	var t := tex("aug/" + id)
	if t == null:
		return null
	var r := TextureRect.new()
	r.texture = t
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(px, px)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return r


static func tex(path: String) -> Texture2D:
	if _cache.has(path):
		return _cache[path]
	var t: Texture2D = null
	var p := "res://assets/" + path + ".png"
	if ResourceLoader.exists(p):
		t = load(p) as Texture2D
	_cache[path] = t
	return t


static func enemy_key(e: Enemy) -> String:
	if e.fb != "" and LORD.has(e.fb):
		return "en/" + LORD[e.fb]
	if e.totem:
		return "en/totem"
	if e.thief:
		return "en/thief"
	return "en/" + e.t if EN.has(e.t) else ""


static func style(e: Enemy) -> String:
	if e.totem:
		return "static"
	if e.fb == "crystal":
		return "heavy"
	return STYLE.get(e.t, "walk")


## Icon for a shop row, or null (bombs, rest, souls and the white gem keep plain text, like the web's emoji).
static func shop_icon(k: String) -> Texture2D:
	var n: String = ICON.get(k, "")
	if n == "" and k.begins_with("gem_"):
		var G: Dictionary = Data.get_table("gems")
		var g: Dictionary = G.get(k.trim_prefix("gem_"), {})
		n = GEM_IC.get(str(g.get("ic", "")), "")
	return tex("i/" + n) if n != "" else null
