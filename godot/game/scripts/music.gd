## Music — six tracks played as the game goes: title · day · night · boss · victory · defeat.
## A track is any file at res://assets/music/<name>.ogg (put the file in, open the editor once to import it, done);
## a missing one is simply silence. Changing track fades the old one out and the new one in over 1 s
## (two players, crossfade). Day, night, boss and title loop; victory and defeat play once.
## Volume: Settings → Music and Effects, 0–100 % in steps of 20 (settings.cfg); the sound switch (M) mutes both.
class_name Music
extends Node

const TRACKS := ["title", "day", "night", "boss", "victory", "defeat"]
const LOOP := ["title", "day", "night", "boss"]
const FADE := 1.0

var game: Node
var vol := 0.6             # music volume 0..1 (Settings)
var now := ""              # the track wanted now ("" before the first frame)
var _streams := {}
var _a := AudioStreamPlayer.new()
var _b := AudioStreamPlayer.new()
var _cur: AudioStreamPlayer   # the one fading in / playing
var _k := 1.0              # crossfade 0..1


func _ready() -> void:
	for n in TRACKS:
		var path := "res://assets/music/%s.ogg" % n
		if ResourceLoader.exists(path):
			var s = load(path)
			if s is AudioStreamOggVorbis:
				(s as AudioStreamOggVorbis).loop = LOOP.has(n)
			if s:
				_streams[n] = s
	for p in [_a, _b]:
		p.volume_db = -80.0
		add_child(p)
	_cur = _a


func has_track(n: String) -> bool:
	return _streams.has(n)


## Which track fits the moment (by night: any boss, a forest lord only up close).
func want() -> String:
	var h = game.hud
	if h.title.visible:
		return "title"
	var d = game.director
	if d.phase == "over" or (h.asking and h.over.visible):
		return "victory" if d.won else "defeat"
	if d.phase == "night":
		for e in game.enemies.get_children():
			# a night boss or an awakened one anywhere; a forest lord only once the hero is near it
			if e is Enemy and e.hp > 0.0 and (e.night_boss or e.awak or (e.fb != "" and e.position.distance_to(game.player.position) < 14.0 * WorldMap.T)):
				return "boss"
		return "night"
	return "day"


func _process(dt: float) -> void:
	if game == null or game.director == null:
		return
	var w := want()
	if w != now:
		now = w
		_switch(w)
	_k = minf(1.0, _k + dt / FADE)
	var on: bool = game.sfx.on
	var v := vol if on else 0.0
	var old := _b if _cur == _a else _a
	_cur.volume_db = linear_to_db(maxf(0.0001, v * _k))
	old.volume_db = linear_to_db(maxf(0.0001, v * (1.0 - _k)))
	if _k >= 1.0 and old.playing:
		old.stop()


func _switch(n: String) -> void:
	var old := _cur
	_cur = _b if _cur == _a else _a
	_cur.stop()
	_k = 0.0 if old.playing else 1.0
	if _streams.has(n):
		_cur.stream = _streams[n]
		_cur.play()
	else:
		_cur.stream = null
