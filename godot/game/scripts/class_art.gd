## ClassArt — class sprites from the web Defense build (defense/img/cls/<class>_<tier>.png, tier 1–3),
## copied to res://assets/cls/. Made by the developer with ChatGPT image generation (see terms.html).
## tex() returns null when a picture is missing or unreadable, so callers fall back to the old shapes.
class_name ClassArt
extends RefCounted

const DIR := "res://assets/cls/"
## The web scales every sprite by 68 / 210, so a 210 px tall body is drawn 68 px tall (classes.js clsSpriteDraw).
const SCALE := 68.0 / 210.0

## Heroes are sized by the height of their neck, so a crown or a halo does not shrink the hero under it.
const NECK := 39.0


static func rig(cls: String, tier: int) -> Puppet.Rig:
	return Puppet.rig_of(key(cls, tier))


static func key(cls: String, tier: int) -> String:
	return "cls/%s_%d" % [cls, clampi(tier, 1, 3)]


static func size(r: Puppet.Rig, neck := NECK) -> float:
	return neck / maxf(10.0, -r.neck.y)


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
