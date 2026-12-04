## Sfx — sound effects (combat.js sfx). The web synthesises each sound live with WebAudio; the port plays the
## same recipes rendered to assets/sfx/*.wav by tools/make_sfx.py. As on the web: each sound has a minimum gap
## (SFX_GAP), sounds with a position fade with distance from the hero and are skipped past 18 tiles
## (v = max(0.15, 1 − d/18)), most get a ±4 % random pitch, and the effects volume is 0.7.
class_name Sfx
extends Node

const GAP := {"hit": .05, "pickup": .06, "shoot": .05, "swing": .07, "kill": .04, "coin": .07, "heart": .8,
	"horn": 2.0, "tap": .03, "tab": .03, "open": .12, "close": .12, "err": .35, "arrow": .06, "thud": .22,
	"alarm": 3.0, "killBeast": .05, "killSlime": .05, "killShard": .05, "killPoof": .05, "crackle": .05}
## the sounds whose recipe uses the random pitch r
const RND := ["zap", "hit", "shoot", "magic", "kill", "arrow", "killBeast", "killSlime", "killShard", "killPoof",
	"thud", "pickup", "equip", "tap", "tab"]
## combat.js KILL_SND
const KILL := {"wolf": "killBeast", "boar": "killBeast", "snowwolf": "killBeast", "yeti": "killBeast",
	"scorp": "killBeast", "toad": "killSlime", "magma": "killSlime", "shard": "killShard", "golem": "killShard",
	"wisp": "killPoof", "leafkin": "killPoof", "cinder": "killPoof", "bee": "killPoof", "sporebat": "killPoof",
	"bat": "killPoof", "imp": "killPoof"}
const NAMES := ["zap", "heart", "horn", "swing", "hit", "shoot", "magic", "kill", "hurt", "build", "upgrade",
	"pickup", "coin", "level", "achieve", "boss", "night", "dawn", "explode", "freeze", "death", "tap", "tab",
	"open", "close", "err", "equip", "rare", "discover", "arrow", "killBeast", "killSlime", "killShard",
	"killPoof", "thud", "alarm", "crackle"]

var game: Node
var on := true
var vol := 0.7
var level := 1.0              # Settings → Effects volume, 0..1 (on top of vol)
var played := 0                # test counter
var _streams := {}
var _pool: Array[AudioStreamPlayer] = []
var _next := 0
var _last := {}


func _ready() -> void:
	for n in NAMES:
		var s = load("res://assets/sfx/%s.wav" % n)
		if s:
			_streams[n] = s
	for k in 16:
		var p := AudioStreamPlayer.new()
		add_child(p)
		_pool.append(p)


## at: where it happens in the world (fades with distance), or INF for sounds that are not placed.
func play(n: String, at := Vector2.INF) -> void:
	if not on or level <= 0.0 or not _streams.has(n):
		return
	var now := Time.get_ticks_msec() / 1000.0
	if now - float(_last.get(n, -99.0)) < float(GAP.get(n, 0.02)):
		return
	var v := 1.0
	if at != Vector2.INF and game:
		var d: float = at.distance_to(game.player.position) / WorldMap.T
		if d > 18.0:
			return
		v = maxf(0.15, 1.0 - d / 18.0)
	_last[n] = now
	# a free player, or the one that started longest ago
	var p: AudioStreamPlayer = null
	for k in _pool.size():
		var q := _pool[(_next + k) % _pool.size()]
		if not q.playing:
			p = q
			break
	if p == null:
		p = _pool[_next]
	_next = (_pool.find(p) + 1) % _pool.size()
	p.stream = _streams[n]
	p.volume_db = linear_to_db(maxf(0.0001, vol * v * level))
	p.pitch_scale = 1.0 + randf_range(-0.04, 0.04) if RND.has(n) else 1.0
	p.play()
	played += 1


func kill_sound(t: String) -> String:
	return KILL.get(t, "kill")
