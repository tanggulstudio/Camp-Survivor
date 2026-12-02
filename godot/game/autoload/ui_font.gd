## UiFont — sets the bundled Noto Sans KR (+ SC fallback) as the default font.
## Web builds cannot reach the player's system fonts, so Korean and Chinese need these.
## The files keep only the characters the game uses: re-run tools/subset_fonts.py after adding text.
extends Node

const KR := "res://fonts/NotoSansKR-Game.ttf"
const SC := "res://fonts/NotoSansSC-Game.ttf"


func _enter_tree() -> void:
	var kr: FontFile = load(KR)
	var sc: FontFile = load(SC)
	if kr == null or sc == null:
		push_error("[UiFont] bundled fonts missing")
		return
	kr.fallbacks = [sc]
	# the default theme already holds the engine font, so replace it there as well
	ThemeDB.get_default_theme().default_font = kr
	ThemeDB.fallback_font = kr
