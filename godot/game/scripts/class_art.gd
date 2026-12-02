## ClassArt — class sprites from the web Defense build (defense/img/cls/<class>_<tier>.png, tier 1–3),
## copied to res://assets/cls/. Made by the developer with ChatGPT image generation (see terms.html).
## tex() returns null when a picture is missing or unreadable, so callers fall back to the old shapes.
class_name ClassArt
extends RefCounted

const DIR := "res://assets/cls/"
## The web scales every sprite by 68 / 210, so a 210 px tall body is drawn 68 px tall (classes.js clsSpriteDraw).
const SCALE := 68.0 / 210.0

static var _cache := {}


static func tex(cls: String, tier: int) -> Texture2D:
	var k := "%s_%d" % [cls, clampi(tier, 1, 3)]
	if _cache.has(k):
		return _cache[k]
	var t: Texture2D = null
	var path := DIR + k + ".png"
	if ResourceLoader.exists(path):
		t = load(path) as Texture2D
	_cache[k] = t
	return t
