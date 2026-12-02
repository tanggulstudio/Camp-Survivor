## Data — loads the game tables exported from the web Defense build (res://data/*.json).
## Source of truth is godot/data/; game/data/ is a copy so the project can ship it (re-copy after re-exporting).
## Tables with "ko"/"en"/"zh" at the top are localized: get_table() returns the current language,
## falling back to Korean like the web build does for missing strings.
extends Node

signal lang_changed(lang: String)

const DIR := "res://data/"
const LANGS := ["ko", "en", "zh"]

var lang := "ko"
var _raw := {}       # file name (no extension) -> parsed JSON
var errors: Array[String] = []


func _ready() -> void:
	lang = _detect_lang()
	_load_all()


## First run (no saved language yet): the system's language — on the web the browser's — Korean or Chinese
## (simplified or traditional), otherwise English. main.gd then applies the one saved in settings.cfg.
func _detect_lang() -> String:
	return lang_for(OS.get_locale())


static func lang_for(locale: String) -> String:
	var l := locale.to_lower().replace("-", "_").get_slice("_", 0)
	if l == "ko" or l == "zh":
		return l
	return "en"


func _load_all() -> void:
	var dir := DirAccess.open(DIR)
	if dir == null:
		_fail("data folder missing: " + DIR)
		return
	for f in dir.get_files():
		if f.get_extension() != "json":
			continue
		var text := FileAccess.get_file_as_string(DIR + f)
		var v = JSON.parse_string(text)
		if v == null:
			_fail("bad JSON: " + f)
			continue
		_raw[f.get_basename()] = v
	print("[Data] loaded %d tables, lang=%s" % [_raw.size(), lang])


func _fail(msg: String) -> void:
	errors.append(msg)
	push_error("[Data] " + msg)


func has_table(name: String) -> bool:
	return _raw.has(name)


func is_localized(name: String) -> bool:
	var v = _raw.get(name)
	return v is Dictionary and v.has("ko") and v.has("en")


## A table in the current language (or the language-neutral table as is).
func get_table(name: String, in_lang: String = ""):
	var v = _raw.get(name)
	if v == null:
		_fail("unknown table: " + name)
		return null
	if not is_localized(name):
		return v
	var l := in_lang if in_lang != "" else lang
	return v.get(l, v["ko"])


func set_lang(l: String) -> void:
	if l in LANGS and l != lang:
		lang = l
		lang_changed.emit(l)


## Same as the web build's L3(ko, en, zh).
func L3(ko: String, en: String, zh: String) -> String:
	match lang:
		"en": return en
		"zh": return zh
	return ko


## Enemy stats (language-neutral numbers live in every language copy; use Korean).
func enemy(t: String) -> Dictionary:
	return get_table("enemies", "ko").get(t, {})


## Kill gold before the round multiplier (already includes the Defense ×1.25 and boss overrides).
func kill_gold(t: String) -> int:
	return int(get_table("gold").get(t, 1))
