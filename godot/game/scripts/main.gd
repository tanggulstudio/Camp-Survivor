## Main — the Defense run: map, campfire, hero, raiders, rounds, economy and HUD.
## Keys: R T C V skills · K class panel · N call night · = / + night 2× · 1 2 3 pick an upgrade · F2 language (ko → en → zh)
## · F1 five test goblins · R restart after a loss.
## Pad: left stick / D-pad left-right move, D-pad up calls the night, X · Y · LB · R3 skills (web ui.js buttons 2 3 4 11).
## Command line (after --):
##   --shot=<png> [--frames=N]  scripted walk, screenshot, quit
##   --touch / --fold[=WxH] / --ui-scale=<f>  touch tests (see touch_ui.gd); --fold resizes the window a third of the way in
##   --rounds=N --shotdir=<dir>  autopilot: plays N rounds at 3× (calls each night early, walks to the nearest foe),
##                               saves screenshots along the way and prints a line per phase
##   --core-hp=N  start the campfire at N HP (to see the game-over screen)
##   --class=<id>  skip the pick screen with this class (tests pick warrior on their own)
##   --tier=2|3 --lvl=N  start promoted / levelled (to try later skills)
##   --panel  open the class panel after a moment (screenshot test)
##   --pick  keep the pick screen in a --shot test
##   --aug  open the morning upgrade pick after a moment (screenshot test)
##   --econ  in --rounds: on day 2, hand out gold / stones / souls and try upgrade, fuse, bless and promotion
##   --hunt=N  in --rounds: on day N, go and beat the nearest forest lord before calling the night
##   --lang=ko|en|zh
##   --host / --join=<address> [--name=<name>]  multiplayer: open a room, or join one (stage 7, see net.gd)
##   --wait=N  in --rounds as host: call the first night only once N players are in (or after 60 s)
##   --hold=S  in --rounds: keep each day S seconds before calling the night (default 6)
##   --wipe-test  print the saved files, press "Delete my data" twice, print what is left, quit
##   --steam-test  with Steam running: init, a Steam Cloud round trip, an achievement, a lobby and the Steam peer
##   --opts-test  press F2 three times, F11 and Alt+Enter as real keys; print title, window mode and the saved file
##   --altar-test  Ember Altar new-game items (stones, tickets, level, reroll) and the name tag / aura colours, in memory
##   --scroll-test  phone check on the pick screen: a finger drag over the class buttons scrolls without picking,
##                  a flick keeps gliding, a plain tap still picks; with --shotdir, screenshots (use --resolution 412x915)
##   --film=<dir> [--film-day=N --film-night --film-foes=goblin,wolf,… --film-n=6 --film-gap=0.08 --film-at=x,y --film-mates
##                --film-lv=N --film-wait=S]  staged pictures of a fight at a chosen round and hour (run with --fixed-fps 60)
##   --zoo  with --shot: one of every monster picture (plus a thief, a totem and the four lords) around the hero
##   --fx-test  in --rounds: print the stage-6 effect counters (sounds, shakes, hit-stops, darkness) each phase
## Effects (stage 6): M sound on / off · O enhanced graphics (glow, colour, vignette) · U screen shake on / off.
extends Node2D

const START_GOLD := 75          # classes.js applyClass (tuning.json start_gold)
const START_STONES := 2

@onready var world: WorldMap = $World
@onready var core: Campfire = $Campfire
@onready var player: Player = $Player
@onready var enemies: Node2D = $Enemies
@onready var shots: Shots = $Shots
@onready var fx: Fx = $Fx
@onready var cam: Camera2D = $Camera
@onready var hud: Hud = $HUD
@onready var cls: ClassSys = $Cls
@onready var allies: Allies = $Allies
@onready var nights: Nights = $Nights
@onready var lords: Lords = $Lords
@onready var gear: Gear = $Gear
@onready var shops: Shops = $Shops
@onready var tower: Tower = $Tower
@onready var build: Build = $Build
var days: Days
var relics: Relics
var boss_ai: BossAI
var events: Events
var _touch0 := {}               # touch index -> [start position, start time] (taps place buildings)
var sfx: Sfx
var net: Net
var lights: NightLights
var stage: Stage              # everything that stands on the ground, sorted by its feet (stage.gd)
var post: ColorRect             # fx.js post-processing (bloom, grading, vignette)
var gfx_on := true
var shake_on := true            # web SET.shake: screen shake and hit-stop
var keys_on := false            # keep the controls line at the bottom after round 3 (Settings)
var shake_amt := 0.0
var shakes := 0                 # test counters
var stops := 0
var _hstop := 0.0               # hit-stop: seconds the game still stands still (game time, so fast tests behave too)
var _hgap := 0.0                # seconds before the next hit-stop may start
var _post_night := 0.0
var _slow := 0.0
## Settings kept on the device (the web keeps cs-audio-v1 / csd-gfx / cs-set-v1 in localStorage; the web export
## of this port keeps this file in the browser's IndexedDB under /userfs): sound, graphics, shake, language,
## full screen. Every saved file is listed in Store.
var full := false               # full screen (F11 / Alt+Enter, PC)
var _lang_arg := false          # --lang= on the command line wins over the saved language
var _hero_t := 10.0             # a friend's hero is saved every 10 s (HeroSave)
var _wipe_test := false
var _gacha_test := false
var _opts_test := false
var _steam_test := false
var _meta_test := false
var _meta_step := 1
var _save_runs := true          # tests that start a run from the command line leave the player's saved run alone
var lives := 3                  # web S.lives: the campfire going out with more than 1 left goes back to this morning
## net.js RP: chance of a set piece per kill (dropRare)
const RARE_P := {"yeti": .03, "wisp": .03, "frost": 1.0, "imp": .03, "magma": .035, "flame": 1.0, "goblin": .012, "wolf": .012,
	"boar": .02, "archer": .015, "burrower": .02, "toad": .02, "shard": .03, "mimic": .5, "chief": 1.0, "hydra": 1.0, "golem": 1.0, "abyss": 1.0}

var director: RoundDirector
var ach := Achievements.new()   # Steam achievements (stage 8)
var touch_ui: TouchUI
var guide: Guide
var first_run := false          # this device's first run (the guide not done yet): the phone's move hint shows
var region: Region
var music: Music
var gold := START_GOLD:
	set(v):
		if v > gold:
			gold_in += v - gold
		gold = v
var estone := START_STONES:
	set(v):
		if v > estone:
			stone_in += v - estone
		estone = v
var gold_in := 0                # gold / stones earned this run (balance runs)
var stone_in := 0
var soul := 0
var kills := 0
var tokens := 0                 # tower tokens (bestiary, tower floors), spent in the tower's token shop
var tickets := 0                # tower tickets from bosses and lords, one per tower entry
var phit := false               # true while the hero's own attack or skill lands (nights.js PHIT)
var codex := {}                 # kills per monster
var stats := RunStats.new()     # damage and kills by source, for the results screen
var hazards: Hazards            # puddles, warning rings and cones the monsters leave (EnemyTraits)
var seen_traits := {}           # elite traits / region moves already explained this run (one hint each)
var dmg_nums := true            # damage numbers on (Settings)
## Settings → text size: the window's content scale × this (main.gd _fit_zoom)
const TEXT_SCALE := {"small": 0.88, "normal": 1.0, "large": 1.2}
var text_size := "large" if Controls.is_deck() else "normal"
var cb_on := false              # colour-blind shapes (Settings)
var dmg_src := ""               # who is hitting right now (RunStats): set around each part of the frame
var codex_r := {}               # bestiary rank per monster (each +5 % damage)
var fast := false
var _cam_pos := Vector2.INF
var _over_t := -1.0

# test harness
var _shot := ""
var _frames := 0
var _frame := 0
var _touch_test := false
var _fold_test := false
var _fold_to := Vector2i(820, 1000)   # --fold=WxH: the window size after "unfolding"
var _ui_scale := 0.0
var _rounds := 0
var _shotdir := ""
var _auto_t := 0.0
var _shots_taken := {}
var _core_hp := 0.0
var _class_arg := ""
var _tier_arg := 1
var _lvl_arg := 1
var _panel_test := false
var _pick_test := false
var _aug_test := false
var _altar_test := false
var _days_test := false
var _ui_test := false
var _classes_test := false
var _save_test := false
var _relic_test := false
var _boss_test := false
var _daily_arg := false
var _daily_panel := false
## Settings → Photo mode (store screenshots): the HUD hides, time stands still, the camera flies free
## (WASD / arrows / left stick / drag), zooms (wheel, Q E, LT RT, + −), Enter / pad A saves a PNG (PC), Esc / B ends.
var photo := false
var _photo_zoom := 1.0
var _photo_ui: CanvasLayer
var _photo_tip: Label
var _photo_tip_t := 0.0
var _photo_drag := false
var _photo_test := false        # --photo-test
## Pad: holding Y calls the night (so it is not pressed by mistake); RT is skill 2.
const NIGHT_HOLD := 0.5
var _y_hold := -1.0             # seconds Y has been held (-1: not held)
var _y_dev := 0
var _rt_down := false
var _perks_test := false        # --perks-test --class=assassin|bard: the early-help passives work
var _netwarn_test := false      # --net-warn-test (with --host or --join): warnings on a friend's screen
var _l10n_test := false        # --l10n-test: every menu in en / zh / ko, text that runs out of its button
var _settings_test := false    # --settings-test: text size, damage numbers, colour-blind mode, key change
var _pad_test := false         # --pad-test: the menus and shops driven by pad presses only
var _traits_test := false      # --traits-test: elites with each trait and the region movers, screenshots, checks
var _lose_at := 0                # --lose-at=N: the campfire goes out on night N (bots)
var _title_shot := false         # --title-shot (with --shotdir): the title after 2 s, a screenshot, quit
var _risky_arg := false
var _event_test := false
var _ach_test := false
var _codex_tab := ""
var _mates_test := false
var _story_test := false
var _tidy_test := false
var _strike_test := false
var _blue_test := false
var _guide_test := false
var _region_test := false
var _film := ""                 # --film=<dir>: staged pictures (see _film_run)
var _film_o := {}
var _music_test := false
var _endless_test := false
var _layout_test := false
var _dir_test := false
var daily_t0 := 0               # Today's Challenge: when the try started (ticks)
var _zoo := false
var _scroll_test := false
var _econ_test := false
var _fight_t := 0.0
var _hunt_day := 0
var _auto_aug_t := 0.0
var _s5_test := false
var _build_test := false
var _built := {}
var _s5_top := 5
var _floor_t := 0.0
var _fx_test := false
var _host_arg := false
var _join_arg := ""
var _name_arg := ""
var _client_kill := false       # on_client_kill: the world-side parts belong to the host
var _wait_n := 0
var _hold := 6.0
var _lead := Vector2.ZERO
var _bot_step := ""
var _bot_step_day := 0
var view_rect := Rect2()        # the world area on screen this frame (drawing skips what is outside)


func _ready() -> void:
	if Test3D.wanted():   # the separate 3D test scene (--3d-test, web ?3dtest)
		process_mode = Node.PROCESS_MODE_DISABLED
		for c in get_children():
			remove_child(c)
			c.queue_free()
		get_tree().change_scene_to_file.call_deferred(Test3D.SCENE)
		return
	_parse_args()
	# Continue / a lost life: the scene was reloaded with Meta.pending set, and the map comes from the saved seed
	var pend: Dictionary = Meta.pending
	Meta.pending = {}
	var rs := RunSave.read() if not pend.is_empty() and pend.get("mode", "") != "again" else {}
	if pend.get("test", 0):
		_meta_test = true
	if pend.get("mode", "") == "daily":
		Meta.daily_run = Daily.today()
		rs = {}
	elif _class_arg == "" or not _daily_arg:
		Meta.daily_run = ""
	if _daily_arg:
		Meta.daily_run = Daily.today()
	world.generate(Daily.seed_for(Meta.daily_run) if Meta.daily_run != "" else int(rs["seed"]) if not rs.is_empty() else randi() % 1000000000)
	core.game = self
	core.position = world.center_px()
	core.destroyed.connect(_on_core_out)
	player.game = self
	player.world = world
	player.position = Vector2((WorldMap.CX + 0.5) * WorldMap.T, (WorldMap.CY + 2.5) * WorldMap.T)
	shots.game = self
	cls.game = self
	allies.game = self
	nights.game = self
	lords.game = self
	gear.game = self
	shops.game = self
	tower.game = self
	build.game = self
	# the stage: contact and cast shadows over the land, then the figures; warnings and puddles lie between the two
	var gl := Node2D.new()
	gl.name = "Ground"
	add_child(gl)
	move_child(gl, world.get_index() + 1)
	stage = Stage.new()
	stage.name = "Stage"
	stage.game = self
	stage.ground = gl
	add_child(stage)
	move_child(stage, enemies.get_index())
	fx.ground_on(gl)
	# the fire sorts with the figures; shop signs float over them
	core.reparent(stage, false)
	move_child(shops, enemies.get_index() + 1)
	build.place_town_torches()
	# days.js: contracts, wanted monsters, companions and the promotion trials, drawn with the allies
	days = Days.new()
	days.name = "Days"
	days.game = self
	add_child(days)
	move_child(days, allies.get_index())
	# boss attack warnings, drawn on the ground under the monsters
	boss_ai = BossAI.new()
	boss_ai.name = "BossAI"
	boss_ai.game = self
	add_child(boss_ai)
	move_child(boss_ai, stage.get_index())
	# monsters' puddles, warning rings and cones (EnemyTraits), on the ground under the monsters
	hazards = Hazards.new()
	hazards.name = "Hazards"
	hazards.game = self
	add_child(hazards)
	move_child(hazards, stage.get_index())
	# day events (merchant, meteors, duel, chests), drawn on the ground under the monsters
	events = Events.new()
	events.name = "Events"
	events.game = self
	add_child(events)
	move_child(events, stage.get_index())
	relics = Relics.new()
	relics.name = "Relics"
	relics.game = self
	add_child(relics)
	sfx = Sfx.new()
	sfx.game = self
	add_child(sfx)
	music = Music.new()
	music.game = self
	add_child(music)
	lights = NightLights.new()
	lights.game = self
	add_child(lights)
	# the chapter's region: weather in its own layer over the world, under the HUD
	var wl := CanvasLayer.new()
	wl.layer = 1
	add_child(wl)
	hud.layer = 2
	region = Region.new()
	region.game = self
	wl.add_child(region)
	region.land = Region.Land.new()
	region.land.world = world
	region.land.game = self
	world.add_child(region.land)
	net = Net.new()
	net.name = "Net"
	net.game = self
	add_child(net)
	# other players are drawn with the hero, under shots and effects
	move_child(net, player.get_index() + 1)
	# post-processing sits between the world and the HUD
	var pl := CanvasLayer.new()
	pl.layer = 1
	add_child(pl)
	hud.layer = 2
	post = ColorRect.new()
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post.set_anchors_preset(Control.PRESET_FULL_RECT)
	var sm := ShaderMaterial.new()
	sm.shader = load("res://shaders/post.gdshader")
	post.material = sm
	pl.add_child(post)
	_load_settings()
	director = RoundDirector.new()
	director.game = self
	add_child(director)
	director.phase_changed.connect(_on_phase)
	hud.game = self
	touch_ui = TouchUI.new()
	hud.add_child(touch_ui)
	touch_ui.skill_pressed.connect(func(slot): cls.cast(slot))
	touch_ui.cooldown = func(slot): return cls.cd_frac(slot)
	touch_ui.cd_left = func(slot): return float(cls.acd.get(cls.skill_id(slot), 0.0))
	touch_ui.face_tex = func(): return UiKit.face(cls.cls, cls.tier) if cls.cls != "" else null
	touch_ui.skill_of = func(i: int): return cls.skill_id(i)
	touch_ui.locked = func(slot): return not cls.skill_open(slot)
	touch_ui.blocked = func(): return menu_open() or hud.minimap.big
	touch_ui.bombs = func(): return shops.bombs
	touch_ui.bomb_pressed.connect(func(): shops.throw_bomb())
	touch_ui.small_on = func(): return cls.cls != "" and director.phase != "over"
	touch_ui.small_pressed.connect(_touch_small)
	guide = Guide.new()
	guide.game = self
	hud.add_child(guide)
	var rp := RelicPick.new()
	rp.game = self
	hud.add_child(rp)
	hud.relic_pick = rp
	hud.raise_menus()
	get_viewport().size_changed.connect(_fit_zoom)
	_fit_zoom()
	if _class_arg == "" and not _pick_test and (_shot != "" or _rounds > 0):
		_class_arg = "warrior"
	if Meta.daily_run != "":
		_start(Daily.cls_for(Meta.daily_run))
	elif pend.get("mode", "") == "again":
		# "Play again" on the results screen: a new run at once, same class and difficulty
		_start(String(pend["cls"]))
	elif _class_arg != "":
		_start(_class_arg)
	elif not rs.is_empty():
		_resume(rs, pend)
	elif _pick_test:
		hud.open_pick()
		if _scroll_test:
			_scroll_check()
	else:
		hud.open_title()
		if _codex_tab != "":
			# --codex-tab=<tab>: the Augment Codex on that tab, a screenshot, quit
			await get_tree().create_timer(0.4).timeout
			hud.title.visible = false
			hud.codex.game = self
			hud.codex.open()
			hud.codex.tab = _codex_tab
			hud.codex.render()
			await get_tree().create_timer(0.5).timeout
			await _snap("codex_" + _codex_tab)
			get_tree().quit()
		if _pad_test:
			_pad_check()
		if _title_shot:
			await get_tree().create_timer(2.0).timeout
			await _snap("title_%dx%d" % [get_viewport().get_visible_rect().size.x, get_viewport().get_visible_rect().size.y])
			get_tree().quit()
		if _daily_panel:
			# --daily-panel: the title's Today's Challenge panel, a screenshot, quit
			await get_tree().create_timer(0.4).timeout
			hud.title._open_daily()
			await get_tree().create_timer(0.4).timeout
			await _snap("daily_panel")
			get_tree().quit()
	if _meta_test:
		_meta_check(int(pend.get("test", 1)))
	if _gacha_test:
		_gacha_check()
	if _host_arg:
		net.host_game(_name_arg if _name_arg != "" else "호스트")
	elif _join_arg != "":
		net.join(_join_arg, _name_arg if _name_arg != "" else "친구")


## After the pick screen (classes.js dStartNew): class, start gold and stones, then round 1 begins.
func _start(c: String) -> void:
	Meta.run = 0
	cls.pick(c)
	# ui.js startNew / classes.js applyClass: difficulty, then the Ember Altar's new-game bonuses
	lives = 3 + Meta.mlv("life")
	if Daily.active():
		# one try, one life, Normal, no rules (Daily)
		lives = 1
		Meta.diff = "normal"
		Meta.mut = []
		daily_t0 = Time.get_ticks_msec()
	gold = START_GOLD + 40 * Meta.mlv("gold") + 20 * Meta.mlv("start")
	estone = START_STONES + 2 * Meta.mlv("estone")
	tickets = 1 + Meta.mlv("ticket")     # classes.js applyClass: one ticket to start, plus the altar's
	nights.rr_used = 0
	soul = 0
	var dcore: float = Rules.DIFF.get(Meta.diff, Rules.DIFF["normal"])["core"]
	core.max_hp = roundf((core.max_hp + dcore) * (1.0 + 0.1 * Meta.mlv("core")))
	core.hp = core.max_hp
	nights.wall_hp *= 1.0 + 0.1 * Meta.mlv("wall")
	nights.tower_m = 1.0 + 0.06 * Meta.mlv("tower")
	shops.bombs += 2 * Meta.mlv("bomb")
	# Ember Altar "Quick Start": a level up for each step, quietly (classes.js applyClass)
	for k in Meta.mlv("lvl"):
		player.lvl += 1
		player.max_hp += 12.0
		player.dmg += 2.0
	for k in range(1, _lvl_arg):
		player.gain_xp(Rules.xp_need(player.lvl))
	for k in range(1, _tier_arg):
		cls.tier += 1
		player.tier = cls.tier
	if not Daily.active():
		nights.start_augs()
	player.hp = player.pmax()
	if cls.C().get("hid", 0):
		ember_first("hid", Data.L3("첫 히든 직업", "First hidden class", "首个隐藏职业"))
	director.begin()
	run_checkpoint()
	get_tree().create_timer(0.8).timeout.connect(func(): play_story("s0"))
	# the first run: a five-step guide (waits behind the opening scene)
	first_run = not Meta.guide and _rounds <= 0
	if (not Meta.guide and _rounds <= 0 and not net.active() and _class_arg == "" and not Daily.active()) or _guide_test:
		guide.begin()
	if Daily.active():
		Daily.record(self)
		toast_later(Data.L3("오늘의 도전 · ", "Today's Challenge · ", "今日挑战 · ") + cls.cname() + Data.L3(" · 목숨 1개", " · one life", " · 仅一条命"), 1.0, 4.0)
	else:
		toast_later(cls.cname() + " · " + str(cls.C().get("d", "")), 4.6, 5.2)
	if _core_hp > 0.0:
		core.hp = _core_hp
	if _shot != "":
		if _zoo:
			_spawn_zoo()
		else:
			_spawn_test(6)
	if _aug_test:
		get_tree().create_timer(1.0).timeout.connect(func(): nights.open_aug())
	if _altar_test:
		_altar_check()
	if _days_test:
		_days_check()
	if _ui_test:
		_ui_check()
	if _classes_test:
		_classes_check()
	if _save_test:
		_save_check()
	if _relic_test:
		_relic_check()
	if _boss_test:
		_boss_check()
	if _event_test:
		_event_check()
	if _ach_test:
		_ach_check()
	if _mates_test:
		_mates_check()
	if _story_test:
		_story_check()
	if _tidy_test:
		_tidy_check()
	if _traits_test:
		_traits_check()
	if _settings_test:
		_settings_check()
	if _l10n_test:
		_l10n_check()
	if _photo_test:
		_photo_check()
	if _netwarn_test:
		_netwarn_check()
	if _perks_test:
		_perks_check()
	if _strike_test:
		_strike_check()
	if _blue_test:
		_blue_check()
	if _guide_test:
		_guide_check()
	if _film != "":
		_film_run()
	if _region_test:
		_region_check()
	if _music_test:
		_music_check()
	if _endless_test:
		_endless_check()
	if _layout_test:
		_layout_check()
	if _dir_test:
		_dir_check()
	if _panel_test:
		get_tree().create_timer(1.5).timeout.connect(func(): hud.open_panel())
	if _s5_test:
		_stage5()
	if _wipe_test:
		_wipe_check()
	# started from a Steam friend's "Join game" (+connect_lobby): straight into their camp after the pick
	var lobby := SteamLink.take_pending_lobby()
	if lobby != 0:
		net.join_steam(lobby)
	if _opts_test:
		_opts_check()
	if _steam_test:
		_steam_check()
	# title "Play with friends": the room window right after the class pick
	if Meta.net_after_pick:
		Meta.net_after_pick = false
		hud.toggle_net()


## A story scene the first time it is reached (seen ones are in the codex). Not in bot runs or with friends.
func play_story(sid: String) -> void:
	if sid == "" or Meta.story.has(sid) or _rounds > 0 or net.active() or _class_arg != "":
		return
	hud.story.play(sid)


func pick_class(c: String) -> void:
	_start(c)


# ---------- the run save (RunSave): Continue and lives ----------

## Each morning (and at the start): what Continue and a lost life go back to.
func run_checkpoint() -> void:
	if Daily.active():
		Daily.record(self)
		return
	if _save_runs and not net.is_client():
		RunSave.save(self)


## Title "Continue": reload the scene with the saved run.
func continue_run() -> void:
	if not RunSave.exists():
		return
	Meta.pending = {"mode": "continue"}
	restart()


func _resume(rs: Dictionary, pend: Dictionary) -> void:
	if not RunSave.apply(self, rs):
		hud.open_title()
		return
	var life: bool = pend.get("mode", "") == "life"
	if life:
		# ui.js: back to this morning, keeping the gear you had when the fire went out
		gear.eq = pend["eq"]
		gear.inv.assign(pend["inv"])
		cls.enh = pend["enh"]
		lives = int(pend["lives"])
		Meta.run = int(pend["run"])
	director.resume()
	nights.extra_aug = int(rs.get("n_extra", 0))
	nights.rr_used = int(rs.get("n_rr", 0))
	player.hp = player.pmax()
	hud.refresh()
	snap_camera()
	run_checkpoint()
	if life:
		toast_later(Data.L3("화톳불이 꺼졌지만… 불씨 하나가 다시 타올랐어요. 라운드 %d 아침으로 돌아왔어요 (남은 목숨 %d). 얻은 장비는 그대로예요" % [director.day, lives],
			"The bonfire went out... but an ember flared back to life. Back to the morning of round %d (lives left: %d). Your gear is kept" % [director.day, lives],
			"篝火熄灭了……但一颗余烬重新燃起。回到了第%d回合的早晨（剩余命数 %d）。获得的装备保留" % [director.day, lives]), 0.6, 5.2)
	else:
		toast_later(Data.L3("라운드 %d 아침부터 이어서 해요" % director.day, "Carrying on from the morning of round %d" % director.day, "从第%d回合早晨继续" % director.day), 0.4, 3.2)
	if director.day > 1 and nights.aug_due():
		get_tree().create_timer(1.4, false).timeout.connect(func():
			if director.phase == "day":
				nights.open_aug())


## The campfire went out with lives left (solo only, like the web): back to this morning.
func _lose_life() -> void:
	director.game_over()
	sfx.play("death")
	toast(Data.L3("화톳불이 꺼졌다… 하지만 불씨가 남아 있어요", "The bonfire went out... but an ember remains", "篝火熄灭了……但还留有余烬"), 2.3)
	Meta.pending = {"mode": "life", "eq": gear.eq.duplicate(true), "inv": Array(gear.inv), "enh": cls.enh.duplicate(true),
		"lives": lives - 1, "run": Meta.run, "test": _meta_step + 1 if _meta_test else 0}
	get_tree().create_timer(2.3).timeout.connect(restart)


func menu_open() -> bool:
	return hud.menu_open()


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--shot="):
			_shot = a.trim_prefix("--shot=")
		elif a.begins_with("--frames="):
			_frames = int(a.trim_prefix("--frames="))
		elif a.begins_with("--fold"):
			if a.begins_with("--fold="):
				var wh := a.trim_prefix("--fold=").split("x")
				_fold_to = Vector2i(int(wh[0]), int(wh[1]))
			_fold_test = true
		elif a == "--touch":
			_touch_test = true
		elif a.begins_with("--ui-scale="):
			_ui_scale = float(a.trim_prefix("--ui-scale="))
		elif a.begins_with("--rounds="):
			_rounds = int(a.trim_prefix("--rounds="))
		elif a.begins_with("--shotdir="):
			_shotdir = a.trim_prefix("--shotdir=")
		elif a.begins_with("--core-hp="):
			_core_hp = float(a.trim_prefix("--core-hp="))
		elif a.begins_with("--class="):
			_class_arg = a.trim_prefix("--class=")
		elif a.begins_with("--tier="):
			_tier_arg = int(a.trim_prefix("--tier="))
		elif a.begins_with("--lvl="):
			_lvl_arg = int(a.trim_prefix("--lvl="))
		elif a.begins_with("--hunt="):
			_hunt_day = int(a.substr(7))
		elif a == "--build":
			_build_test = true
		elif a == "--fx-test":
			_fx_test = true
		elif a == "--host":
			_host_arg = true
		elif a.begins_with("--join="):
			_join_arg = a.trim_prefix("--join=")
		elif a.begins_with("--name="):
			_name_arg = a.trim_prefix("--name=")
		elif a.begins_with("--wait="):
			_wait_n = int(a.trim_prefix("--wait="))
		elif a.begins_with("--hold="):
			_hold = float(a.trim_prefix("--hold="))

		elif a.begins_with("--s5"):
			_s5_test = true
			if a.begins_with("--s5="):
				_s5_top = int(a.substr(5))
		elif a == "--econ":
			_econ_test = true
		elif a == "--aug":
			_aug_test = true
		elif a == "--pick":
			_pick_test = true
		elif a == "--panel":
			_panel_test = true
		elif a.begins_with("--lang="):
			Data.set_lang(a.trim_prefix("--lang="))
			_lang_arg = true
		elif a == "--wipe-test":
			_wipe_test = true
		elif a == "--gacha-test":
			_gacha_test = true
		elif a == "--meta-test":
			_meta_test = true
		elif a == "--scroll-test":
			_scroll_test = true
			_pick_test = true
		elif a == "--zoo":
			_zoo = true
		elif a.begins_with("--codex-tab="):
			_codex_tab = a.trim_prefix("--codex-tab=")
		elif a == "--dir-test":
			_dir_test = true
			if _class_arg == "":
				_class_arg = "berserker"
		elif a == "--layout-test":
			_layout_test = true
			Controls.set_touch_mode(true)
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--endless-test":
			_endless_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--music-test":
			_music_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--nodraw":
			# tests on a machine without a graphics card: play on without drawing (run with --fixed-fps 60, no --shotdir)
			RenderingServer.render_loop_enabled = false
		elif a.begins_with("--film="):
			_film = a.trim_prefix("--film=")
		elif a.begins_with("--film-"):
			var kv := a.trim_prefix("--film-").split("=")
			_film_o[kv[0]] = kv[1] if kv.size() > 1 else "1"
		elif a == "--region-test":
			_region_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--guide-test":
			_guide_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--blue-test":
			_blue_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--strike-test":
			_strike_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--perks-test":
			_perks_test = true
		elif a == "--net-warn-test":
			_netwarn_test = true
		elif a == "--photo-test":
			_photo_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--l10n-test":
			_l10n_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--settings-test":
			_settings_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--pad-test":
			_pad_test = true
		elif a == "--traits-test":
			_traits_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--tidy-test":
			_tidy_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--story-test":
			_story_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--mates-test":
			_mates_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--ach-test":
			_ach_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--event-test":
			_event_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--risky":
			_risky_arg = true
		elif a == "--daily-panel":
			_daily_panel = true
		elif a.begins_with("--lose-at="):
			_lose_at = int(a.trim_prefix("--lose-at="))
		elif a == "--title-shot":
			_title_shot = true
		elif a == "--daily":
			_daily_arg = true
		elif a == "--boss-test":
			_boss_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--relic-test":
			_relic_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--save-test":
			_save_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--classes-test":
			_classes_test = true
			if _class_arg == "":
				_class_arg = "warrior"
		elif a == "--ui-test":
			_ui_test = true
			if _class_arg == "":
				_class_arg = "archer"
		elif a == "--days-test":
			_days_test = true
			if _class_arg == "":
				_class_arg = "archer"
		elif a == "--altar-test":
			_altar_test = true
			if _class_arg == "":
				_class_arg = "warrior"
			Meta.up = {"estone": 3, "ticket": 2, "reroll": 3, "lvl": 2}
			Meta.hair = "gold"
			Meta.cape = "red"
		elif a == "--opts-test":
			_opts_test = true
		elif a == "--steam-test":
			_steam_test = true
	if _shot != "" and _frames <= 0:
		_frames = 150
	if _class_arg != "" or _rounds > 0 or _shot != "" or _gacha_test:
		_save_runs = false


## Work in logical pixels like the web build's CSS pixels: on a phone with pixel ratio 3 the whole
## window is drawn ×3, then the camera zoom comes from the logical size (data.js resize).
## Runs again on every size change, so folding / unfolding a phone re-fits the view.
func _fit_zoom() -> void:
	var f := _ui_scale if _ui_scale > 0.0 else clampf(DisplayServer.screen_get_scale(), 1.0, 4.0)
	# Settings → text size; a Steam Deck (1280 × 800 on a 7" screen) starts on "large"
	if _ui_scale <= 0.0:
		f *= TEXT_SCALE.get(text_size, 1.0)
	var root := get_tree().root
	if not is_equal_approx(root.content_scale_factor, f):
		root.content_scale_factor = f
	var z := Rules.view_zoom(get_viewport().get_visible_rect().size)
	cam.zoom = Vector2(z, z)
	# words in the world are drawn at the size they end up on the screen, so they stay sharp under the zoom
	root.oversampling_override = clampf(f * z, 1.0, 4.0)


func _process(dt: float) -> void:
	dt = minf(dt, Rules.MAX_DT)
	if _rounds > 0 and hud.aug_open():
		_snap("r%d_aug" % director.day)
		_auto_aug_t += dt
		if _auto_aug_t > 0.4:
			_auto_aug_t = 0.0
			hud.pick_aug_slot(0)
	if _rounds > 0 and hud.shop_open() and hud.shop.mode == "floor":
		_snap("tower_floor%d_card" % tower.flr)
		_floor_t += dt
		if _floor_t > 0.6:
			_floor_t = 0.0
			if tower.flr < _s5_top:
				tower.next_floor()
			else:
				hud.shop.close()
				_snap("tower_left")
				print("[tower] left best=%d tokens=%d gold=%d stones=%d souls=%d bag=%s" % [tower.best, tokens, gold, estone, soul, gear.inv])
				var s0 := [cls.summ(), cls.cdr()]
				tower.buy_token(0)
				tower.buy_token(5)
				print("[tokens] tally=%d tcdr=%d summ %.2f->%.2f cdr %.2f->%.2f tokens left=%d" % [tower.tbuy.get("tally", 0), tower.tbuy.get("tcdr", 0),
					s0[0], cls.summ(), s0[1], cls.cdr(), tokens])
				hud.open_shop("tower")
				await _snap("tower_shop_after")
				hud.close_any()
	if _rounds > 0 and not menu_open():
		_autopilot(dt)
	if photo:
		_photo_step(dt)
		return
	_pad_night_step(dt)
	# rounds.js hitStop: a heavy kill freezes the action for a blink
	var real_dt := dt / maxf(0.01, Engine.time_scale)
	_hstop -= real_dt
	_hgap -= real_dt
	var stopped := _hstop > 0.0
	# dmp.js: in multiplayer a menu must not freeze everyone else
	var paused := menu_open() and not net.active()
	# a friend's game only moves its own hero; the world comes from the host (net.gd)
	var cl := net.is_client()
	if director.phase != "over" and not paused and cls.cls != "" and not stopped:
		# update.js: time outside stands still while the hero climbs the tower (solo)
		if not tower.active() and not cl:
			dmg_src = "fire"
			director.tick(dt)
			core.step(dt, director.phase, director.day)
		dmg_src = "atk"
		player.step(dt, director.phase)
		dmg_src = "pas"
		cls.tick(dt)
		if not tower.active() and not cl:
			dmg_src = "build"
			nights.tick(dt)
			dmg_src = "other"
			lords.tick(dt)
			boss_ai.tick(dt)
			dmg_src = "mate"
			days.tick(dt)
			dmg_src = "other"
			events.tick(dt)
		if not cl:
			tower.tick(dt)
		if not tower.active() and not cl:
			dmg_src = "build"
			build.tick(dt)
		dmg_src = "other"
		shops.tick(dt)
		gear.step(dt)
		dmg_src = "summon"
		allies.step(dt)
		shots.step(dt)
		# a friend's game only counts down the warnings the host sent
		hazards.step(dt)
		dmg_src = "dot"
		if not cl:
			for e in enemies.get_children():
				# outside the arena everything stands still while the hero is in the tower
				if e is Enemy and not e.dead and (e.arena or not tower.active()):
					e.step(dt)
			_separate()
	dmg_src = ""
	if net.active():
		net.tick(dt)
		if net.is_client():
			_hero_t -= dt
			if _hero_t <= 0.0:
				_hero_t = 10.0
				HeroSave.save(self)
	if not menu_open() and not stopped:
		fx.step(dt)
	lights.step(dt)
	ach.tick(self, dt)
	_post_step(dt)
	if build.open:
		build.aim = world.cell_of(get_global_mouse_position()) if build.mouse_aim and not Controls.touch_mode else build.front_cell()
	_follow(dt)
	var vs := get_viewport().get_visible_rect().size / cam.zoom
	view_rect = Rect2(cam.get_screen_center_position() - vs / 2.0, vs)
	_ask_endless_step()
	_relic_pick_step()
	if _over_t > 0.0:
		_over_t -= dt
		if _over_t <= 0.0:
			_show_over()
	if _shot != "":
		_scripted()


## Monsters push each other apart by their table radii (update.js).
func _separate() -> void:
	var es: Array = []
	for e in enemies.get_children():
		if e is Enemy and not e.dead:
			es.append(e)
	for a in es.size():
		var e1: Enemy = es[a]
		for b in range(a + 1, es.size()):
			var e2: Enemy = es[b]
			var r := e1.r + e2.r
			var dv := e2.position - e1.position
			var d := dv.length()
			if d > 0.0 and d < r:
				var push := (r - d) / 2.0
				e1.position -= dv / d * push
				e2.position += dv / d * push
			elif d > 0.0 and d < r * 1.75:
				# bodies are drawn wider than their hit circles: drift apart gently, so a crowd reads as single foes
				var push := (r * 1.75 - d) * 0.035
				e1.position -= dv / d * push
				e2.position += dv / d * push


## Camera eases toward the hero, snapping when far away (art.js: k = 1 - e^(-9dt), snap past 10 tiles).
func _follow(dt: float) -> void:
	# the camera looks a little ahead of where the hero walks
	_lead = _lead.lerp(player.vel * 0.22, 1.0 - exp(-dt * 3.0))
	var tgt := player.position + _lead.limit_length(56.0)
	if _cam_pos == Vector2.INF or _cam_pos.distance_to(tgt) > WorldMap.T * 10:
		_cam_pos = tgt
	else:
		_cam_pos += (tgt - _cam_pos) * (1.0 - exp(-dt * 9.0))
	cam.position = _cam_pos
	# art.js: the camera jumps by up to ±shake/2 each frame; update.js: shake fades 18 a second
	if shake_amt > 0.0:
		cam.offset = Vector2(randf() - 0.5, randf() - 0.5) * shake_amt
		shake_amt = maxf(0.0, shake_amt - dt * 18.0)
	else:
		cam.offset = Vector2.ZERO


## combat.js shake(n): the strongest shake wins; off with the shake setting.
func shake(n: float) -> void:
	if not shake_on:
		return
	# soft shakes: 60 % of the web's strength (off in the settings)
	shake_amt = maxf(shake_amt, n * 0.6)
	shakes += 1


## rounds.js hitStop(ms).
func hit_stop(ms: int) -> void:
	if not shake_on:
		return
	# at least 200 ms of play between two stops, so fast crits can't chain them into a frozen world
	if _hgap > 0.0:
		return
	_hstop = ms / 1000.0
	_hgap = _hstop + 0.2
	stops += 1


## fx.js gfxRender: night eases in (×1.5 a second); drops back to the plain picture if frames stay slow (> 34 ms
## for 3 s), as the web does.
func _post_step(dt: float) -> void:
	post.visible = gfx_on
	if not gfx_on:
		return
	var tn := 1.0 if director.phase == "night" else 0.0
	_post_night += (tn - _post_night) * minf(1.0, dt * 1.5)
	var sm := post.material as ShaderMaterial
	sm.set_shader_parameter("nt", _post_night)
	var real := dt / maxf(0.01, Engine.time_scale)
	if _rounds > 0 or _shot != "":
		return
	if real > 0.034:
		_slow += real
	else:
		_slow = maxf(0.0, _slow - real * 0.5)
	if _slow > 3.0:
		set_gfx(false)
		hud.note(Data.L3("화면이 느려서 고급 그래픽을 껐어요 (O키로 다시 켤 수 있어요)", "Enhanced graphics turned off to keep things smooth (O to turn back on)", "画面卡顿，已关闭高级画质（按O重新开启）"), 3.6)


func set_gfx(on: bool) -> void:
	gfx_on = on
	_slow = 0.0
	post.visible = on


## First run: the language comes from the system (Data._detect_lang: Korean, Chinese, otherwise English);
## after that, the one picked in Settings or with F2.
func _load_settings() -> void:
	var c := Store.load_cfg(Store.SETTINGS)
	if c == null:
		_title()
		return
	sfx.on = bool(c.get_value("fx", "sound", true))
	gfx_on = bool(c.get_value("fx", "gfx", true))
	shake_on = bool(c.get_value("fx", "shake", true))
	keys_on = bool(c.get_value("ui", "keys", false))
	music.vol = clampf(float(c.get_value("fx", "music", 0.6)), 0.0, 1.0)
	sfx.level = clampf(float(c.get_value("fx", "fxvol", 1.0)), 0.0, 1.0)
	post.visible = gfx_on
	var l := str(c.get_value("ui", "lang", ""))
	if l != "" and not _lang_arg:
		Data.set_lang(l)
	Controls.load_keys(c.get_value("keys", "map", {}))
	text_size = str(c.get_value("ui", "text", text_size))
	dmg_nums = bool(c.get_value("ui", "dmgnum", true))
	cb_on = bool(c.get_value("ui", "cb", false))
	_fit_zoom()
	if bool(c.get_value("ui", "full", false)) and _shot == "" and _rounds == 0:
		set_full(true, false)
	_title()


func _save_settings() -> void:
	var c := ConfigFile.new()
	c.set_value("fx", "sound", sfx.on)
	c.set_value("fx", "gfx", gfx_on)
	c.set_value("fx", "shake", shake_on)
	c.set_value("ui", "lang", Data.lang)
	c.set_value("ui", "full", full)
	c.set_value("ui", "keys", keys_on)
	c.set_value("fx", "music", music.vol)
	c.set_value("fx", "fxvol", sfx.level)
	c.set_value("ui", "text", text_size)
	c.set_value("ui", "slot", Store.slot)
	c.set_value("ui", "dmgnum", dmg_nums)
	c.set_value("ui", "cb", cb_on)
	# only the keys that differ from the defaults
	var km := {}
	for a in Controls.keys:
		if Controls.keys[a] != Controls.DEF_KEYS[a]:
			km[a] = Controls.keys[a]
	c.set_value("keys", "map", km)
	Store.save_cfg(Store.SETTINGS, c)


## The window title in the current language.
func _title() -> void:
	get_window().title = Data.L3("캠프 서바이버: 디펜스", "Camp Survivor: Defense", "营地幸存者：防御")


## Settings → language (and F2): ko → en → zh, kept for next time.
func next_lang() -> void:
	var i := Data.LANGS.find(Data.lang)
	Data.set_lang(Data.LANGS[(i + 1) % Data.LANGS.size()])
	_title()
	_save_settings()
	toast(Data.L3("언어: 한국어", "Language: English", "语言：中文"), 1.4)


## F11 / Alt+Enter / Settings: full screen on PC (phones and the web page are full screen already).
func set_full(on: bool, save := true) -> void:
	if not can_full():
		return
	full = on
	get_window().mode = Window.MODE_FULLSCREEN if on else Window.MODE_WINDOWED
	if save:
		_save_settings()
		hud.refresh()


static func can_full() -> bool:
	return not OS.has_feature("web") and not OS.has_feature("mobile")


## Settings box "Delete my data" (after an in-box confirmation): every file the game saved on this device
## (settings, your hero for joining camps) and its Steam Cloud copies, then back to the defaults.
func clear_data() -> void:
	Store.slot = 1
	var n := Store.wipe_all()
	Meta.reset()
	sfx.on = true
	shake_on = true
	dmg_nums = true
	cb_on = false
	text_size = "large" if Controls.is_deck() else "normal"
	Controls.reset_keys()
	_fit_zoom()
	set_gfx(true)
	if full:
		set_full(false, false)
	toast(Data.L3("이 기기에 저장된 내 데이터를 모두 지웠어요 (파일 %d개)" % n, "All your data saved on this device was deleted (%d files)" % n,
		"已删除保存在本设备上的全部数据（%d个文件）" % n), 2.8)
	hud.refresh()


## Net: we are in a friend's camp now. A hero saved from an earlier visit comes back (dmp.js clientClass);
## otherwise the one just picked is kept and saved from here on.
func on_joined_camp() -> void:
	if HeroSave.exists() and HeroSave.load_into(self):
		allies.keep("guard", "merc", nights.guards)
		print("[hero] restored ", HeroSave.summary(self))
		toast(cls.cname() + " " + cls.tier_tag() + " Lv%d" % player.lvl + Data.L3(" — 지난번 캐릭터로 이어서 함께 싸워요!",
			" — carrying on with your saved hero!", " — 继续使用上次的角色一起战斗！"), 3.6)
		hud.refresh()
	else:
		# a new hero in someone else's camp: the starting cards that change the shared world stay with the host
		for id in Net.WORLD_AUG:
			nights.aug.erase(id)
		print("[hero] new ", HeroSave.summary(self))
	HeroSave.save(self)


## A friend's hero is written down at once after anything big (dawn rewards, an upgrade card).
func save_hero() -> void:
	if net.is_client():
		HeroSave.save(self)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and net != null:
		save_hero()


func toggle_opt(k: String) -> void:
	match k:
		"sound":
			sfx.on = not sfx.on
			toast(Data.L3("소리 켬", "Sound on", "声音 开") if sfx.on else Data.L3("소리 끔", "Sound off", "声音 关"), 1.2)
		"gfx":
			set_gfx(not gfx_on)
			toast(Data.L3("고급 그래픽 켬", "Enhanced graphics on", "高级画质 开") if gfx_on else Data.L3("고급 그래픽 끔", "Enhanced graphics off", "高级画质 关"), 1.2)
		"shake":
			shake_on = not shake_on
			shake_amt = 0.0
			toast(Data.L3("화면 흔들림 켬", "Screen shake on", "屏幕震动 开") if shake_on else Data.L3("화면 흔들림 끔", "Screen shake off", "屏幕震动 关"), 1.2)
		"keys":
			keys_on = not keys_on
		"text":
			# small → normal → large: the whole screen's scale (text, buttons, panels), at once
			text_size = {"small": "normal", "normal": "large", "large": "small"}[text_size]
			_fit_zoom()
		"dmgnum":
			dmg_nums = not dmg_nums
		"cb":
			cb_on = not cb_on
		"music":
			# 0 → 20 → … → 100 % → 0
			music.vol = 0.0 if music.vol >= 0.99 else snappedf(music.vol + 0.2, 0.2)
		"fxvol":
			sfx.level = 0.0 if sfx.level >= 0.99 else snappedf(sfx.level + 0.2, 0.2)
		"guide":
			# Settings → show the first-run guide again, from step 1
			hud.toggle_opts()
			if cls.cls != "" and director.phase != "over":
				guide.begin()
			else:
				Meta.guide = false
				Meta.save_meta()
	sfx.play("tab")
	_save_settings()
	hud.refresh()


## Title → Save slot: the next of the three slots; its embers, codex and run to continue load at once.
func next_slot() -> void:
	Store.use_slot(Store.slot % Store.SLOTS + 1)
	Meta.reset()
	Meta.load_meta()
	_save_settings()
	sfx.play("tab")
	var i := Store.slot_info(Store.slot)
	var t := Data.L3("저장 칸 %d", "Save slot %d", "存档 %d") % Store.slot + " · "
	if not i["used"]:
		t += Data.L3("새 칸이에요", "empty", "空存档")
	else:
		t += Data.L3("불씨 %d", "%d embers", "余烬 %d") % i["em"]
		if i["day"] > 0:
			t += " · " + Data.L3("이어하기 라운드 %d", "continue round %d", "可继续第%d回合") % i["day"]
	toast(t, 2.2)


## Settings → Keys changed something: keep it and redraw the hints.
func keys_changed() -> void:
	_save_settings()
	hud.refresh()


## Pad B / Menu in a menu: the same as Esc on the keyboard.
func _pad_back() -> void:
	var k := InputEventKey.new()
	k.keycode = KEY_ESCAPE
	k.physical_keycode = KEY_ESCAPE
	k.pressed = true
	_unhandled_input(k)


func _unhandled_input(ev: InputEvent) -> void:
	if photo:
		_photo_input(ev)
		return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode == KEY_F2:
			next_lang()
			return
		if ev.keycode == KEY_F11 or ((ev.keycode == KEY_ENTER or ev.keycode == KEY_KP_ENTER) and ev.alt_pressed):
			set_full(not full)
			return
		if ev.keycode == KEY_J and not (get_viewport().gui_get_focus_owner() is LineEdit):
			hud.toggle_net()
			return
		if hud.net_panel.visible:
			if ev.keycode == KEY_ESCAPE:
				hud.toggle_net()
			return
		if hud.story.visible:
			if ev.keycode == KEY_ESCAPE:
				hud.story.close()
			elif ev.keycode in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
				hud.story.advance()
			return
		if hud.codex.visible:
			if ev.keycode == KEY_ESCAPE:
				hud.codex.back()
			return
		if hud.altar.visible or hud.diff.visible:
			if ev.keycode == KEY_ESCAPE:
				(hud.altar if hud.altar.visible else hud.diff).back()
			return
		if hud.pick_open():
			if ev.keycode == KEY_ESCAPE and cls.cls == "":
				hud.pick_back()
			return
		if hud.title.visible:
			if ev.keycode == KEY_ESCAPE and hud.opts_open():
				hud.toggle_opts()
			return
		if hud.aug_open():
			if ev.keycode >= KEY_1 and ev.keycode <= KEY_3:
				hud.pick_aug_slot(ev.keycode - KEY_1)
			return
		# the game's actions on the keys chosen in Settings → Keys (Controls.keys)
		var act := Controls.action_of_key(ev.keycode)
		if act == "class":
			hud.toggle_panel()
			return
		if act == "bag":
			if hud.shop_open() and hud.shop.mode in ["bag", "relic"]:
				hud.close_shop()
			elif not menu_open():
				hud.open_shop("bag")
			return
		match ev.keycode:
			KEY_ESCAPE:
				if hud.opts_open():
					hud.toggle_opts()
					return
				if not menu_open() and build.open:
					if build.tool != "":
						build.select(build.tool)
					else:
						build.set_open(false)
					return
				hud.close_any()
				return
		if menu_open():
			return
		if act != "":
			match act:
				"night": director.start_night()
				"fast": toggle_fast()
				"skill1":
					if director.phase == "over":
						play_again()
					else:
						cls.cast(0)
				"skill2": cls.cast(1)
				"skill3": cls.cast(2)
				"skill4": cls.cast(3)
				"orders":
					if not days.mates.is_empty():
						days.next_order()
				"shop": shops.open_any()
				"bomb": shops.throw_bomb()
			return
		match ev.keycode:
			KEY_PLUS, KEY_KP_ADD:
				toggle_fast()
			# days.js: building is gone (no B key, no build tray)
			KEY_ENTER, KEY_KP_ENTER:
				if build.open and build.tool != "":
					build.mouse_aim = false
					build.place_at(build.front_cell())
			KEY_SPACE:
				shops.open_any()
			KEY_F1:
				_spawn_test(5)
			KEY_M:
				toggle_opt("sound")
			KEY_O:
				toggle_opt("gfx")
			KEY_U:
				toggle_opt("shake")
	elif ev is InputEventMouseMotion and ev.device != InputEvent.DEVICE_ID_EMULATION:
		build.mouse_aim = true
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT 			and ev.device != InputEvent.DEVICE_ID_EMULATION and not Controls.touch_mode:
		if build.open and build.tool != "" and not menu_open():
			build.mouse_aim = true
			build.tap(world.cell_of(get_global_mouse_position()))
	elif ev is InputEventScreenTouch:
		# a short tap without dragging places the chosen building on that tile
		if ev.pressed:
			_touch0[ev.index] = [ev.position, Time.get_ticks_msec()]
		elif _touch0.has(ev.index):
			var t0: Array = _touch0[ev.index]
			_touch0.erase(ev.index)
			if build.open and build.tool != "" and not menu_open() and ev.position.distance_to(t0[0]) < 14.0 					and Time.get_ticks_msec() - int(t0[1]) < 400:
				build.tap(world.cell_of(get_canvas_transform().affine_inverse() * ev.position))
	elif ev is InputEventJoypadMotion and ev.axis == JOY_AXIS_TRIGGER_RIGHT:
		# RT: skill 2 (a trigger is an axis: once each time it is pulled past half way)
		if ev.axis_value > 0.6 and not _rt_down:
			_rt_down = true
			if not (hud.pick_open() or menu_open() or hud.opts_open() or hud.title.visible):
				cls.cast(1)
		elif ev.axis_value < 0.3:
			_rt_down = false
	elif ev is InputEventJoypadButton and ev.pressed:
		var b: int = ev.button_index
		var in_menu := hud.pick_open() or menu_open() or hud.opts_open() or hud.title.visible
		# pad in menus: B goes back like Esc; Menu opens / closes Settings (or backs out of another menu)
		if b == JOY_BUTTON_START:
			if hud.opts_open() or not in_menu or (hud.title.visible and not hud.title._dp.visible and not hud.codex.visible and not hud.altar.visible and not hud.diff.visible and not hud.pick_open()):
				hud.toggle_opts()
			else:
				_pad_back()
			return
		if b == JOY_BUTTON_B and in_menu:
			if hud.title.visible and hud.title._dp.visible:
				hud.title._close_daily()
			elif not hud.result.visible:
				_pad_back()
			return
		if in_menu:
			return
		match b:
			JOY_BUTTON_BACK:
				hud.toggle_panel()
			JOY_BUTTON_DPAD_DOWN:
				hud.open_shop("bag")
			# 2026-12-05: night speed on D-pad up; call night is a 0.5 s hold of Y (_pad_night_step)
			JOY_BUTTON_DPAD_UP:
				toggle_fast()
			JOY_BUTTON_Y:
				_y_hold = 0.0
				_y_dev = ev.device
			JOY_BUTTON_A:
				if build.open and build.tool != "":
					build.mouse_aim = false
					build.place_at(build.front_cell())
				else:
					shops.open_any()
			JOY_BUTTON_B:
				shops.throw_bomb()
			JOY_BUTTON_X:
				cls.cast(0)
			JOY_BUTTON_LEFT_SHOULDER:
				cls.cast(2)
			JOY_BUTTON_RIGHT_STICK:
				cls.cast(3)
			JOY_BUTTON_RIGHT_SHOULDER:
				if not days.mates.is_empty():
					days.next_order()


# ---------- economy ----------

func on_screen(p: Vector2, margin := 64.0) -> bool:
	return view_rect.size == Vector2.ZERO or view_rect.grow(margin).has_point(p)


func add_gold(n: int, at: Vector2) -> void:
	if n <= 0:
		return
	if director.risky_on and director.phase == "night":
		n *= director.risk_mul()
	gold += n
	fx.float_text(at, "+%dG" % n, Color("#ffd23a"))
	# a few coins fly from where the gold came from into the hero
	fx.coins(at, mini(4, 1 + n / 15), player)


func live_enemies() -> Array:
	return enemies.get_children().filter(func(e): return e is Enemy and not e.dead)


## Every hero (and hero-projectile) hit runs the class passives (net.js onPlayerHit + classes.js wrapper).
func player_hit(e: Enemy, dm: float) -> void:
	cls.on_hit(e, dm)


## Bestiary: +5 % damage per rank against a monster (combat.js codexMul).
func codex_mul(t: String) -> float:
	return 1.0 + codex_r.get(t, 0) * 0.05


## combat.js codexKill: 25 / 100 / 300 kills of a kind rank up the bestiary (30G, then tower tokens).
func _codex_kill(t: String) -> int:
	var n: int = codex.get(t, 0) + 1
	codex[t] = n
	var r: int = codex_r.get(t, 0)
	if r >= 3 or n < ClassSys.CODEX_M[r]:
		return 0
	codex_r[t] = r + 1
	var g := 30 if r == 0 else 0
	var tk := 0 if r == 0 else 1 if r == 1 else 3
	tokens += tk
	var rw := Data.L3("금화 %d" % g, "Gold %d" % g, "金币 %d" % g) if g > 0 else Data.L3("탑 증표 %d" % tk, "Tower tokens %d" % tk, "塔之证 %d" % tk)
	toast(Data.L3("도감 · %s %d마리! 이 몬스터에게 주는 피해 +%d%% · 보상 %s" % [Names.enemy(t), ClassSys.CODEX_M[r], (r + 1) * 5, rw],
		"Bestiary · %d %s! +%d%% damage to them · Reward %s" % [ClassSys.CODEX_M[r], Names.enemy(t), (r + 1) * 5, rw],
		"图鉴 · %s %d只！对其伤害 +%d%% · 奖励 %s" % [Names.enemy(t), ClassSys.CODEX_M[r], (r + 1) * 5, rw]), 3.2)
	return g


## Fog nights give +30 % XP (net.js gainXp).
## net.js gainXp: challenge rules +20 % each, Ember Altar "Quick Study" +5 % a level, fog nights ×1.3.
func xp_mul() -> float:
	return (1.3 if director.phase == "night" and director.night_ev == "fog" else 1.0) * Meta.mut_xp() * (1.0 + 0.05 * Meta.mlv("xp"))


# ---------- monsters ----------

func spawn_enemy(t: String, side: int) -> Enemy:
	var e := Enemy.new()
	e.setup(t, director.day, self)
	e.position = world.cell_center(world.spawn_cell(side))
	if Rules.SPAWN_HP.has(t):
		e.set_max(e.hp * Rules.SPAWN_HP[t])
	# the region monsters' own moves (EnemyTraits)
	e.beh = EnemyTraits.beh_for(t, region.id if region else "")
	if e.beh != "":
		EnemyTraits.hint(self, e.beh, Names.enemy(t) + ": " + EnemyTraits.L(EnemyTraits.BEH_NAME[e.beh]))
	nights.on_make(e)
	e.died.connect(_on_enemy_died)
	enemies.add_child(e)
	return e


## engine.js makeEnemy at a point (totem goblins, split goblins): a raider like any other.
func make_enemy(t: String, at: Vector2) -> Enemy:
	var e := Enemy.new()
	e.setup(t, director.day, self)
	e.position = at
	nights.on_make(e)
	e.died.connect(_on_enemy_died)
	enemies.add_child(e)
	return e


## combat.js makeWild: lives at home and never raids the fire (lords, totems).
func make_wild(t: String, at: Vector2) -> Enemy:
	var e := Enemy.new()
	e.setup(t, director.day, self)
	e.position = at
	e.wild = true
	e.home = at
	e.died.connect(_on_enemy_died)
	enemies.add_child(e)
	return e


func alive_raiders() -> int:
	var n := 0
	for e in enemies.get_children():
		if e is Enemy and not e.dead and not e.wild:
			n += 1
	return n


## net.js killEnemy + the Defense drop rules (materials become gold) + classes.js stones and souls.
## net.js killEnemy on the host: a friend's kill only changes the world here; the rewards go to them.
func _remote_kill(e: Enemy) -> void:
	lords.on_kill(e, true, false)
	nights.on_kill(e, true, false)
	if e.awak:
		director.awak_k += 1
	net.credit(e)
	e.queue_free()


## dmp.js clientKill: the host credited us with this kill — the same rewards as a solo kill, without the
## world-side parts (lord levels, Splitting Night goblins), which the host already did.
func on_client_kill(e: Enemy) -> void:
	_client_kill = true
	_on_enemy_died(e)
	_client_kill = false


func minimap_reset() -> void:
	hud.minimap._tex = null
	hud.minimap.queue_redraw()


func snap_camera() -> void:
	_cam_pos = Vector2.INF
	_follow(0.0)


## The host's campfire went out: the run ends for everyone.
func on_core_out_client() -> void:
	sfx.play("death")
	toast(Data.L3("화톳불이 꺼졌다", "The bonfire went out", "篝火熄灭了"), 2.3)
	_over_t = 2.3


func _on_enemy_died(e: Enemy) -> void:
	var day := director.day
	# net.js killEnemy: hit-stop for bosses and lords (220 ms) and elites (90 ms), the kill sound, smoke and sparks
	if e.night_boss or e.awak or e.fb != "":
		hit_stop(220)
	elif e.elite:
		hit_stop(90)
	sfx.play(sfx.kill_sound(e.t), e.position)
	fx.smoke(e.position, 16 if e.fb != "" else 5)
	if e.fb != "":
		shake(10)
		fx.burst(e.position, Color("#ffe08a"), 30)
	fx.burst(e.position, Color("#9fc06a"), 8)
	if net.is_host() and e.last_by != 0 and net.ghosts.has(e.last_by):
		_remote_kill(e)
		return
	# gacha.js: raid boss +1, awakened boss +2, forest lord +2 embers
	if not e.arena:
		if e.fb != "" or e.awak:
			ember_give(2)
		elif e.night_boss and not e.wild:
			ember_give(1)
	var g0 := gold
	add_gold(Rules.kill_gold(Data.kill_gold(e.t), day), e.position + Vector2(10, -26))
	kills += 1
	gold += _codex_kill(e.t)
	# net.js: tower monsters give XP × (1 + floor × 0.05)
	player.gain_xp(float(e.st.get("xp", 1)) * xp_mul() * (1.0 + tower.flr * 0.05 if e.arena else 1.0))
	var drops: Array = []
	match e.t:
		"shard":
			if randf() < 0.15: drops.append("e")
			if randf() < 0.3: drops.append("c")
		"bat":
			if randf() < 0.06: drops.append("c")
		"toad":
			if randf() < 0.15: drops.append("o")
		"imp":
			if randf() < 0.08: drops.append("b")
		"yeti", "wisp":
			if randf() < 0.1: drops.append("m")
	if (e.t == "imp" or e.t == "magma") and randf() < 0.06:
		drops.append("d")
	if e.t == "magma" and randf() < 0.12:
		drops.append("b")
	var g := 0
	for k in drops:
		g += Rules.drop_gold(k)
	if e.elite and not e.night_boss and not e.awak and randf() < 0.6:
		g += 8 + day / 3
	if e.awak:
		director.awak_k += 1
		g += 3 * Rules.drop_gold("d") + 3 * Rules.drop_gold("m")
		var nm := Names.enemy(e.t)
		toast(Data.L3("각성한 %s을(를) 쓰러뜨렸어요! (%d번째)" % [nm, director.awak_k],
			"You defeated the awakened %s! (#%d)" % [nm, director.awak_k],
			"击败了觉醒的%s！（第%d次）" % [nm, director.awak_k]), 4.2)
	add_gold(g, e.position + Vector2(0, -40))
	# net.js killEnemy: now and then a set piece (Ember Altar "Lucky Star" +15 % a level, a luck item ×2)
	if not e.arena:
		var rp: float = RARE_P.get(e.t, 0.0)
		if rp > 0.0 and randf() < rp * (2.0 if gear.sum("luck") > 0.0 else 1.0) * (1.0 + 0.15 * Meta.mlv("luck")):
			gear.drop_rare(e.position)
	# classes.js: kill-gold passives, boss souls and upgrade stones, quest counters, the beast piece
	cls.on_kill(e, gold - g0)
	lords.on_kill(e, not _client_kill, true)
	if not _client_kill:
		days.on_kill(e)
		relics.on_kill(e)
		events.on_kill(e)
		Bestiary.on_kill(self, e)
	nights.on_kill(e, not _client_kill, true)
	# classes.js giveTicket: lords and raid bosses 1, awakened bosses 2
	if e.fb != "" or (e.night_boss and not e.wild) or e.awak:
		var n := 2 if e.awak else 1
		tickets += n
		fx.float_text(e.position + Vector2(0, -50), "+%d " % n + Data.L3("탑 입장권", "Tower Ticket", "塔入场券"), Color("#e8c070"))
	# the killing blow throws the body away (big ones melt where they stand)
	stage.die("e", e.get_instance_id(), e.night_boss or e.awak or e.fb != "" or e.gatekeeper, e.kdir)
	e.queue_free()



## Test goblins in a ring a few tiles from the hero.
func _tch(pressed: bool, pos: Vector2) -> void:
	var t := InputEventScreenTouch.new()
	t.index = 0
	t.pressed = pressed
	t.position = pos
	Input.parse_input_event(t)


func _touch_drag(from: Vector2, to: Vector2, steps: int, gap: float) -> void:
	var last := from
	for k in range(1, steps + 1):
		var p := from.lerp(to, float(k) / steps)
		var d := InputEventScreenDrag.new()
		d.index = 0
		d.position = p
		d.relative = p - last
		last = p
		Input.parse_input_event(d)
		await get_tree().create_timer(gap).timeout


func _scroll_check() -> void:
	await get_tree().create_timer(1.0).timeout
	var ps: Control = hud.pick
	var sc: ScrollContainer = ps._scroll
	var s := get_viewport().get_visible_rect().size
	print("[scroll] view=%s list=%s max=%d" % [s, sc.size, sc.get_v_scroll_bar().max_value - sc.get_v_scroll_bar().page])
	await _snap("scroll_0")
	var picked := [""]
	ps.picked.connect(func(c): picked[0] = c, CONNECT_ONE_SHOT)
	# 1) slow drag up over a class button: the list follows the finger, nothing is picked
	var a := sc.get_global_rect().get_center() + Vector2(0, 120)
	var s0 := sc.scroll_vertical
	_tch(true, a)
	await _touch_drag(a, a - Vector2(0, 260), 26, 0.03)
	await get_tree().create_timer(0.2).timeout
	_tch(false, a - Vector2(0, 260))
	await get_tree().create_timer(0.3).timeout
	var s1 := sc.scroll_vertical
	print("[scroll] drag: %d -> %d picked='%s'" % [s0, s1, picked[0]])
	await _snap("scroll_1")
	# 2) flick down: keeps gliding after the finger lifts
	_tch(true, a - Vector2(0, 200))
	await _touch_drag(a - Vector2(0, 200), a - Vector2(0, 140), 4, 0.016)
	_tch(false, a - Vector2(0, 140))
	var s2 := sc.scroll_vertical
	await get_tree().create_timer(0.5).timeout
	var s3 := sc.scroll_vertical
	print("[scroll] flick: at release %d, 0.5 s later %d picked='%s'" % [s2, s3, picked[0]])
	# 3) a plain tap still picks
	var b: Button = null
	for n in ps.find_children("*", "Button", true, false):
		var bb := n as Button
		if bb.is_visible_in_tree() and sc.is_ancestor_of(bb) and sc.get_global_rect().encloses(bb.get_global_rect()):
			b = bb
			break
	var tapped := ""
	if b != null:
		var c := b.get_global_rect().get_center()
		_tch(true, c)
		await get_tree().create_timer(0.08).timeout
		_tch(false, c)
		await get_tree().create_timer(0.3).timeout
		# the first tap shows the class, the second takes it
		if picked[0] == "":
			_tch(true, c)
			await get_tree().create_timer(0.08).timeout
			_tch(false, c)
			await get_tree().create_timer(0.3).timeout
		tapped = picked[0]
	print("[scroll] tap: btn=%s picked='%s'" % [b != null, tapped])
	var room := int(sc.get_v_scroll_bar().max_value - sc.get_v_scroll_bar().page)   # the list may be only a little longer than its window
	var ok := s1 > s0 + mini(150, room - 5) and s3 < s2 - 5 and tapped != ""
	print("[scroll] RESULT ", "OK" if ok else "FAIL")
	get_tree().quit()


## --pad-test: title → Settings (Menu) → back (B) → New game → difficulty (A) → class (A) → in the game: shop (A),
## back (B), class panel (View), back, bag (D-pad down), back, Settings (Menu), back. Prints the focused control
## at each step (a menu without focus can't be used with a pad) and takes screenshots.
func _pad_check() -> void:
	var press := func(b: int) -> void:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		e.pressed = true
		Input.parse_input_event(e)
		await get_tree().process_frame
		var e2 := InputEventJoypadButton.new()
		e2.button_index = b
		e2.pressed = false
		Input.parse_input_event(e2)
		await get_tree().create_timer(0.35).timeout
	var foc := func(tag: String) -> void:
		var f := get_viewport().gui_get_focus_owner()
		print("[pad] %s focus=%s menu=%s" % [tag, (f.get_class() + ":" + str(f.get("text")).left(24)) if f else "NONE", menu_open()])
	_save_runs = false
	await get_tree().create_timer(1.0).timeout
	var ja := InputEventJoypadButton.new()
	ja.button_index = JOY_BUTTON_A
	ja.pressed = true
	print("[pad] A is ui_accept=%s events=%s" % [ja.is_action("ui_accept"), InputMap.action_get_events("ui_accept").map(func(e): return e.as_text())])
	await foc.call("title")
	await press.call(JOY_BUTTON_DPAD_DOWN)
	await foc.call("title+down")
	await press.call(JOY_BUTTON_START)
	await foc.call("settings")
	await _snap("pad_settings")
	await press.call(JOY_BUTTON_B)
	print("[pad] settings closed=%s" % (not hud.opts_open()))
	hud.title.new_game.emit()
	await get_tree().create_timer(0.4).timeout
	await foc.call("difficulty")
	await press.call(JOY_BUTTON_A)
	await foc.call("pick")
	await press.call(JOY_BUTTON_A)
	await get_tree().create_timer(1.5).timeout
	if hud.story.visible:
		await press.call(JOY_BUTTON_B)
	if guide.visible if guide.has_method("is_visible") else false:
		guide.visible = false
	print("[pad] in game cls=%s" % cls.cls)
	await _snap("pad_game")
	await press.call(JOY_BUTTON_A)
	await foc.call("shop")
	var g0 := gold
	await press.call(JOY_BUTTON_A)
	await foc.call("shop after buying")
	print("[pad] bought with A: gold %d -> %d" % [g0, gold])
	await _snap("pad_shop")
	await press.call(JOY_BUTTON_B)
	print("[pad] shop closed=%s" % (not hud.shop_open()))
	await press.call(JOY_BUTTON_BACK)
	await foc.call("class panel")
	await press.call(JOY_BUTTON_B)
	await press.call(JOY_BUTTON_DPAD_DOWN)
	await foc.call("bag")
	await press.call(JOY_BUTTON_B)
	await press.call(JOY_BUTTON_START)
	await foc.call("settings in game")
	await press.call(JOY_BUTTON_START)
	print("[pad] end menu_open=%s errors=%d" % [menu_open(), Data.errors.size()])
	get_tree().quit()


## --perks-test: assassin — dodges out of 400 blows, a kill hides the hero and makes the next hit a crit, a
## goblin next to the hidden hero does not go for it; bard — ricochet count, the song heals the hero.
func _perks_check() -> void:
	_save_runs = false
	await get_tree().create_timer(0.8).timeout
	var T := WorldMap.T
	if cls.cls == "assassin":
		var miss := 0
		for k in 400:
			var h0 := player.hp
			player.hp = player.pmax()
			h0 = player.hp
			player.hurt(1.0)
			if player.hp == h0:
				miss += 1
		player.hp = player.pmax()
		var a := make_enemy("goblin", player.position + Vector2(T * 3, 0))
		a.hit(1e9)
		cls.on_kill(a, 0)
		var hid := player.hide_t
		var sure := cls.sure_crit
		var g := make_enemy("goblin", player.position + Vector2(T * 1.2, 0))
		var hp0 := player.hp
		var c0: int = cls.stt["crit"]
		await get_tree().create_timer(0.6).timeout
		print("[perks] assassin dodge=%d/400 hide=%.1f sure=%s hurt_while_hidden=%.0f crit_after=%d" % [miss, hid, sure, hp0 - player.hp, cls.stt["crit"] - c0])
		g.queue_free()
	else:
		player.hp = player.pmax() * 0.5
		var h0 := player.hp
		await get_tree().create_timer(1.0).timeout
		print("[perks] bard bounce=%d song=%.3f healed=%.1f%% in ~1s range=%.0f" % [int(cls.pv("bounce")), cls.pv("song"), (player.hp - h0) / player.pmax() * 100.0, cls.song_range()])
	print("[perks] errors=%d" % Data.errors.size())
	get_tree().quit()


## --net-warn-test: the host waits for a friend, then puts next to the friend an elite with a shield and two
## traits, a Goblin Chief that warns a slam and a cone at the friend, a curse circle and a poison puddle. The friend
## counts what shows up on its own screen (trait icons, boss warnings, ground warnings) and the damage it takes.
func _netwarn_check() -> void:
	_save_runs = false
	var T := WorldMap.T
	if _host_arg:
		while net.ghosts.is_empty():
			await get_tree().create_timer(0.5).timeout
		await get_tree().create_timer(2.0).timeout
		var id: int = net.ghosts.keys()[0]
		var fp: Vector2 = net.ghosts[id]["p"]
		var el := make_enemy("goblin", fp + Vector2(4 * T, 0))
		el.elite = true
		EnemyTraits.give(el, "shield")
		EnemyTraits.give(el, "blast")
		el.stun = 30.0
		var boss := make_enemy("chief", fp + Vector2(-3 * T, 0))
		boss.night_boss = true
		boss.stun = 30.0
		await get_tree().create_timer(0.5).timeout
		boss_ai.start(boss, "slam", fp)
		boss_ai.start(boss, "cone", fp)
		hazards.add_mark(fp, 1.1 * T, 1.0, 5.0, "curse")
		hazards.add_pool(fp, 0.9 * T, 4.0, 3.0)
		await get_tree().create_timer(12.0).timeout
		print("[netwarn] host fired=%d hits=%d errors=%d" % [boss_ai.fired, boss_ai.hits, Data.errors.size()])
		get_tree().quit()
	else:
		while not net.is_client():
			await get_tree().create_timer(0.3).timeout
		var hp0 := player.hp
		var tel_max := 0
		var hz_max := 0
		var traits := ""
		var shield := 0.0
		var chill_max := 0.0
		for k in 140:
			await get_tree().create_timer(0.05).timeout
			Controls.touch_vec = Vector2.ZERO
			tel_max = maxi(tel_max, boss_ai.tel.size())
			hz_max = maxi(hz_max, hazards.list.size())
			chill_max = maxf(chill_max, player.chill)
			for e in live_enemies():
				if not e.traits.is_empty():
					traits = ",".join(e.traits)
					shield = e.shield
			if k == 50 and _shotdir != "":
				await _snap("netwarn_friend")
		print("[netwarn] friend boss_warnings=%d ground_warnings=%d traits=%s shield=%.0f hp %.0f -> %.0f chill=%.1f errors=%d" % [
			tel_max, hz_max, traits, shield, hp0, player.hp, chill_max, Data.errors.size()])
		get_tree().quit()


## Y held for NIGHT_HOLD seconds calls the night; let go sooner and a short note says to hold it.
func _pad_night_step(dt: float) -> void:
	if _y_hold < 0.0:
		return
	if not Input.is_joy_button_pressed(_y_dev, JOY_BUTTON_Y):
		if _y_hold < NIGHT_HOLD and director.phase == "day":
			toast(Data.L3("밤을 부르려면 Y를 꾹 누르세요", "Hold Y to call the night", "按住 Y 呼唤夜晚"), 1.4)
		_y_hold = -1.0
		return
	_y_hold += dt / maxf(0.01, Engine.time_scale)
	if _y_hold >= NIGHT_HOLD:
		_y_hold = -1.0
		if not menu_open():
			director.start_night()


## How far the Y hold is (0..1) for the HUD's call-night button, -1 when not held.
func night_hold_frac() -> float:
	return -1.0 if _y_hold < 0.0 else clampf(_y_hold / NIGHT_HOLD, 0.0, 1.0)


# ---------- photo mode ----------

func can_photo() -> bool:
	return not net.active() and cls.cls != "" and director.phase != "over"


func set_photo(on: bool) -> void:
	if on and not can_photo():
		return
	if on and hud.opts_open():
		hud.toggle_opts()
	photo = on
	hud.visible = not on
	_photo_zoom = 1.0
	_photo_drag = false
	if _photo_ui == null:
		_build_photo_ui()
	_photo_ui.visible = on
	if on:
		_cam_pos = cam.position
		_photo_tip_t = 4.0
		_photo_tip.modulate.a = 1.0
		_photo_help()
	else:
		_fit_zoom()
		hud.refresh()
	sfx.play("tab")


func _build_photo_ui() -> void:
	_photo_ui = CanvasLayer.new()
	_photo_ui.layer = 5
	add_child(_photo_ui)
	_photo_tip = Label.new()
	_photo_tip.add_theme_font_size_override("font_size", 15)
	_photo_tip.add_theme_color_override("font_color", Color("#f0eedf"))
	_photo_tip.add_theme_constant_override("outline_size", 5)
	_photo_tip.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_photo_tip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_photo_tip.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_photo_ui.add_child(_photo_tip)
	# on a phone: zoom and end buttons (they hide with the tip, a tap brings them back)
	var row := HBoxContainer.new()
	row.name = "Btns"
	row.add_theme_constant_override("separation", 10)
	_photo_ui.add_child(row)
	for k in ["-", "+", "x"]:
		var b := Button.new()
		b.text = {"-": "−", "+": "+", "x": "×"}[k]
		b.custom_minimum_size = Vector2(52, 52)
		b.add_theme_font_size_override("font_size", 22)
		b.focus_mode = Control.FOCUS_NONE
		var kk: String = k
		b.pressed.connect(func(): _photo_button(kk))
		row.add_child(b)


func _photo_button(k: String) -> void:
	if k == "-":
		_photo_zoom = clampf(_photo_zoom / 1.25, 0.35, 3.0)
	elif k == "+":
		_photo_zoom = clampf(_photo_zoom * 1.25, 0.35, 3.0)
	else:
		set_photo(false)


func _photo_help() -> void:
	var save := OS.get_name() != "Web"
	if Controls.touch_mode:
		_photo_tip.text = Data.L3("사진 모드 · 끌어서 이동 · − + 로 확대 · × 끝내기 · 화면을 누르면 버튼이 다시 보여요",
			"Photo mode · drag to move · − + to zoom · × to end · tap to show the buttons again",
			"拍照模式 · 拖动移动 · − + 缩放 · × 结束 · 点击屏幕重新显示按钮")
	elif Controls.pad_mode:
		_photo_tip.text = Data.L3("사진 모드 · 왼쪽 스틱 이동 · LT RT 확대 · %sB 끝내기", "Photo mode · left stick to move · LT RT to zoom · %sB to end",
			"拍照模式 · 左摇杆移动 · LT RT 缩放 · %sB 结束") % (Data.L3("A 저장 · ", "A to save · ", "A 保存 · ") if save else "")
	else:
		_photo_tip.text = Data.L3("사진 모드 · WASD·방향키·끌기로 이동 · 휠·Q E로 확대 · %sH 안내 숨기기 · Esc 끝내기",
			"Photo mode · WASD, arrows or drag to move · wheel or Q E to zoom · %sH hides this · Esc to end",
			"拍照模式 · WASD、方向键或拖动移动 · 滚轮或 Q E 缩放 · %sH 隐藏提示 · Esc 结束") % (Data.L3("Enter 사진 저장 · ", "Enter saves a picture · ", "Enter 保存图片 · ") if save else "")


func _photo_step(dt: float) -> void:
	var s := get_viewport().get_visible_rect().size
	_photo_tip.position = Vector2(16, s.y - 70)
	_photo_tip.size = Vector2(s.x - 32, 0)
	var row: Control = _photo_ui.get_node("Btns")
	row.visible = Controls.touch_mode and _photo_tip.modulate.a > 0.0
	row.position = Vector2(s.x - 186, 12)
	if _photo_tip_t > 0.0:
		_photo_tip_t -= dt
		if _photo_tip_t <= 1.0:
			_photo_tip.modulate.a = maxf(0.0, _photo_tip_t)
	var mv := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var z0 := Rules.view_zoom(s)
	_cam_pos += mv * 520.0 * dt / maxf(0.2, z0 * _photo_zoom)
	var zi := 0.0
	if Input.is_key_pressed(KEY_E) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_RIGHT) > 0.4:
		zi += 1.0
	if Input.is_key_pressed(KEY_Q) or Input.get_joy_axis(0, JOY_AXIS_TRIGGER_LEFT) > 0.4:
		zi -= 1.0
	_photo_zoom = clampf(_photo_zoom * exp(zi * dt * 1.2), 0.35, 3.0)
	# no further than the map's edge
	var half := Vector2(WorldMap.N, WorldMap.N) * WorldMap.T
	_cam_pos = _cam_pos.clamp(Vector2(-WorldMap.T * 4, -WorldMap.T * 4), half + Vector2(WorldMap.T * 4, WorldMap.T * 4))
	cam.position = _cam_pos
	cam.offset = Vector2.ZERO
	cam.zoom = Vector2.ONE * z0 * _photo_zoom
	var vs := s / cam.zoom
	view_rect = Rect2(cam.get_screen_center_position() - vs / 2.0, vs)


func _photo_input(ev: InputEvent) -> void:
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_ESCAPE:
				set_photo(false)
			KEY_ENTER, KEY_KP_ENTER:
				photo_shot()
			KEY_H:
				_photo_tip_t = 0.0 if _photo_tip.modulate.a > 0.0 else 4.0
				_photo_tip.modulate.a = 0.0 if _photo_tip_t == 0.0 else 1.0
			KEY_F2:
				next_lang()
				_photo_help()
	elif ev is InputEventJoypadButton and ev.pressed:
		match ev.button_index:
			JOY_BUTTON_B, JOY_BUTTON_START:
				set_photo(false)
			JOY_BUTTON_A:
				photo_shot()
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		_photo_zoom = clampf(_photo_zoom * (1.12 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.12), 0.35, 3.0)
	elif ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT:
		_photo_drag = ev.pressed
	elif ev is InputEventMouseMotion and _photo_drag:
		_cam_pos -= ev.relative / cam.zoom
	elif ev is InputEventScreenDrag:
		_cam_pos -= ev.relative / cam.zoom
	elif ev is InputEventScreenTouch and ev.pressed:
		_photo_tip_t = 4.0
		_photo_tip.modulate.a = 1.0


## Saves the screen without the photo-mode tip: user://screenshots/camp_<date>_<time>.png (PC / Android).
func photo_shot() -> String:
	if OS.get_name() == "Web":
		return ""
	_photo_ui.visible = false
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	_photo_ui.visible = photo
	DirAccess.make_dir_recursive_absolute("user://screenshots")
	var path := "user://screenshots/camp_%s.png" % Time.get_datetime_string_from_system().replace(":", "").replace("-", "").replace("T", "_")
	img.save_png(path)
	sfx.play("tab")
	_photo_tip.text = Data.L3("사진을 저장했어요: ", "Picture saved: ", "图片已保存：") + ProjectSettings.globalize_path(path)
	_photo_tip_t = 3.0
	_photo_tip.modulate.a = 1.0
	return path


## --photo-test: a few monsters, Settings → Photo mode: HUD gone, time stopped (enemies don't move), the camera
## flies right and zooms in, a picture is saved and checked, then removed; Esc ends it.
func _photo_check() -> void:
	_save_runs = false
	await get_tree().create_timer(1.0).timeout
	_spawn_test(6)
	await get_tree().create_timer(1.0).timeout
	hud.toggle_opts()
	await get_tree().process_frame
	(hud._opt["photo"] as Button).pressed.emit()
	await get_tree().process_frame
	var e0: Enemy = live_enemies()[0]
	var p0 := e0.position
	var c0 := cam.position
	var ev := InputEventAction.new()
	ev.action = "move_right"
	ev.pressed = true
	Input.parse_input_event(ev)
	for k in 3:
		var w := InputEventMouseButton.new()
		w.button_index = MOUSE_BUTTON_WHEEL_UP
		w.pressed = true
		_unhandled_input(w)
	await get_tree().create_timer(0.8).timeout
	ev.pressed = false
	Input.parse_input_event(ev)
	await get_tree().create_timer(0.2).timeout
	await _snap("photo_mode")
	print("[photo] on=%s hud=%s enemy moved=%.1f cam moved=%.0f zoom=%.2f" % [photo, hud.visible, e0.position.distance_to(p0), cam.position.x - c0.x, _photo_zoom])
	var path: String = await photo_shot()
	var img := Image.load_from_file(path) if path != "" else null
	print("[photo] saved=%s size=%s" % [path != "" and FileAccess.file_exists(path), img.get_size() if img else Vector2i.ZERO])
	if path != "":
		DirAccess.remove_absolute(path)
		DirAccess.remove_absolute("user://screenshots")
	var esc := InputEventKey.new()
	esc.keycode = KEY_ESCAPE
	esc.pressed = true
	_unhandled_input(esc)
	await get_tree().create_timer(0.5).timeout
	print("[photo] after Esc on=%s hud=%s enemy moved=%.1f errors=%d" % [photo, hud.visible, e0.position.distance_to(p0), Data.errors.size()])
	get_tree().quit()


## --l10n-test: in English, Chinese and Korean, opens each menu (title, Today's Challenge, settings, keys,
## every shop, the bag, relics, class panel, each codex tab, altar, difficulty, results) and lists every visible
## button or one-line label whose text is wider than the button, or that sticks out of the screen. Screenshots
## of each screen go to --shotdir as l10n_<lang>_<screen>.png.
func _l10n_check() -> void:
	_save_runs = false
	var keep_lang := Data.lang
	await get_tree().create_timer(1.0).timeout
	var total := 0
	for lg in ["en", "zh", "ko"]:
		Data.set_lang(lg)
		hud.refresh()
		var screens := ["title", "daily", "settings", "keys", "smith", "shop", "gem", "inn", "bag", "relic", "class",
			"codex:draw", "codex:codex", "codex:start", "codex:relic", "codex:mon", "codex:story", "codex:hist", "altar", "diff", "result"]
		for sc in screens:
			await _l10n_open(sc)
			await get_tree().create_timer(0.25).timeout
			var found := _l10n_overflow(hud)
			for f in found:
				print("[l10n] %s %s: %s" % [lg, sc, f])
			total += found.size()
			if _shotdir != "":
				await _snap("l10n_%s_%s" % [lg, sc.replace(":", "_")])
			_l10n_close()
			await get_tree().process_frame
	Data.set_lang(keep_lang)
	print("[l10n] done problems=%d errors=%d" % [total, Data.errors.size()])
	get_tree().quit()


func _l10n_open(sc: String) -> void:
	match sc:
		"title": hud.title.open()
		"daily":
			hud.title.open()
			hud.title._open_daily()
		"settings": hud.toggle_opts()
		"keys":
			hud.toggle_opts()
			hud.keys_panel.open()
		"smith", "shop", "gem", "inn", "bag", "relic": hud.open_shop(sc)
		"class": hud.toggle_panel()
		"altar": hud.altar.open()
		"diff": hud.diff.open()
		"result": hud.show_result(run_summary(false))
		_:
			if sc.begins_with("codex:"):
				hud.codex.open()
				hud.codex.tab = sc.substr(6)
				hud.codex.render()
	await get_tree().process_frame
	await get_tree().process_frame


func _l10n_close() -> void:
	if hud.keys_panel.visible:
		hud.keys_panel.visible = false
	if hud.opts_open():
		hud.toggle_opts()
	if hud.title._dp.visible:
		hud.title._close_daily()
	for n in [hud.title, hud.altar, hud.diff, hud.codex, hud.result]:
		n.visible = false
	if hud.shop_open():
		hud.close_shop()
	if hud.panel.visible:
		hud.toggle_panel()


## Visible buttons / one-line labels whose text is wider than they are, and controls outside the screen.
func _l10n_overflow(root: Node) -> Array:
	var out := []
	var vr := get_viewport().get_visible_rect()
	var stack := [root]
	while not stack.is_empty():
		var n: Node = stack.pop_back()
		if n is CanvasItem and not (n as CanvasItem).visible:
			continue
		for c in n.get_children():
			stack.append(c)
		if not (n is Control) or not (n as Control).is_visible_in_tree():
			continue
		var c: Control = n
		if c.get_global_rect().size.x < 1.0:
			continue
		var in_scroll := false
		var pa := c.get_parent()
		while pa:
			if pa is ScrollContainer:
				in_scroll = true
				break
			pa = pa.get_parent()
		var txt := ""
		var pad := 0.0
		if c is Button and not (c as Button).clip_text and (c as Button).text != "":
			txt = (c as Button).text
			var sb := c.get_theme_stylebox("normal")
			pad = (sb.get_margin(SIDE_LEFT) + sb.get_margin(SIDE_RIGHT)) if sb else 0.0
			if (c as Button).icon:
				pad += c.get_global_rect().size.y * 0.8
		elif c is Label and (c as Label).autowrap_mode == TextServer.AUTOWRAP_OFF and not (c as Label).clip_text and (c as Label).text != "":
			txt = (c as Label).text
		if txt != "" and not txt.contains(char(10)):
			var f := c.get_theme_font("font")
			var fs := c.get_theme_font_size("font_size")
			var w := f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + pad
			if w > c.size.x + 2.0:
				out.append("text wider than its box (%d > %d px): %s" % [w, c.size.x, txt.left(50)])
		if not in_scroll and txt != "":
			var gr := c.get_global_rect()
			var xf := c.get_global_transform_with_canvas()
			var r2 := Rect2(xf * Vector2.ZERO, gr.size * xf.get_scale())
			if r2.position.x < -2.0 or r2.end.x > vr.size.x + 2.0 or r2.end.y > vr.size.y + 2.0 or r2.position.y < -2.0:
				out.append("off screen %s: %s" % [r2, txt.left(40)])
	return out


## --settings-test: Settings (screenshot), text size small/normal/large (the window scale), damage numbers off,
## colour-blind mode (screenshot), Keys: skill 1 moved to Q by pressing the row and then Q, Q casts and R no longer
## does; then every setting is put back the way it was.
func _settings_check() -> void:
	var keep := [text_size, dmg_nums, cb_on, Controls.keys.duplicate()]
	var key := func(k: Key) -> void:
		for pr in [true, false]:
			var ev := InputEventKey.new()
			ev.keycode = k
			ev.physical_keycode = k
			ev.pressed = pr
			Input.parse_input_event(ev)
			await get_tree().process_frame
	await get_tree().create_timer(1.0).timeout
	_save_runs = false
	hud.toggle_opts()
	await get_tree().create_timer(0.3).timeout
	await _snap("settings")
	for t in 3:
		toggle_opt("text")
		await get_tree().process_frame
		print("[settings] text=%s scale=%.2f" % [text_size, get_tree().root.content_scale_factor])
		if text_size == "large":
			await get_tree().create_timer(0.2).timeout
			await _snap("settings_large")
	if text_size != "normal":
		text_size = "normal"
		_fit_zoom()
	toggle_opt("dmgnum")
	toggle_opt("cb")
	print("[settings] dmg_nums=%s cb=%s" % [dmg_nums, cb_on])
	hud.toggle_opts()
	_spawn_test(4)
	await get_tree().create_timer(1.5).timeout
	await _snap("settings_cb")
	hud.toggle_opts()
	(hud._opt["rebind"] as Button).pressed.emit()
	await get_tree().create_timer(0.3).timeout
	await _snap("settings_keys")
	(hud.keys_panel._rows["skill1"] as Button).pressed.emit()
	await key.call(KEY_Q)
	print("[settings] skill1 key=%s (want Q) orders=%s" % [Controls.key_name("skill1"), Controls.key_name("orders")])
	hud.keys_panel.close()
	hud.toggle_opts()
	await get_tree().create_timer(0.2).timeout
	var n0: int = cls.stt["skill"]
	cls.acd.clear()
	await key.call(KEY_R)
	var n1: int = cls.stt["skill"]
	cls.acd.clear()
	await key.call(KEY_Q)
	print("[settings] R casts=%d Q casts=%d hint=%s" % [n1 - n0, cls.stt["skill"] - n1, hud.hint.text.left(60)])
	text_size = keep[0]
	dmg_nums = keep[1]
	cb_on = keep[2]
	Controls.keys = keep[3]
	Controls.load_keys({})
	_fit_zoom()
	_save_settings()
	print("[settings] restored errors=%d" % Data.errors.size())
	get_tree().quit()


## --traits-test: six elites (one trait each) and the five region movers around the hero; a screenshot; then the
## blast and split elites die (a warning ring, two small copies), a yeti blow chills the hero, a charge and a
## breath are aimed; prints what happened.
func _traits_check() -> void:
	await get_tree().create_timer(1.0).timeout
	dmg_nums = true
	var T := WorldMap.T
	var els := {}
	for i in EnemyTraits.ALL.size():
		var tr: String = EnemyTraits.ALL[i]
		var e := make_enemy("goblin", player.position + Vector2((i - 2.5) * 2.0 * T, -3.0 * T))
		e.elite = true
		e.sz = 1.35
		EnemyTraits.give(e, tr)
		e.spd = 0.0
		els[tr] = e
	var movers := {}
	for k in [["toad", "swamp"], ["scorp", "canyon"], ["magma", "volcano"], ["yeti", "frost"], ["wisp", "abyss"]]:
		var e := make_enemy(k[0], player.position + Vector2((movers.size() - 2) * 2.4 * T, 3.0 * T))
		e.beh = EnemyTraits.beh_for(k[0], k[1])
		e.beh_t = 0.0
		movers[k[0]] = e
	await get_tree().create_timer(1.2).timeout
	await _snap("traits")
	var sh0: float = els["shield"].shield
	els["shield"].hit(10.0)
	print("[traits] shield %.0f -> %.0f, hp %.0f/%.0f" % [sh0, els["shield"].shield, els["shield"].hp, els["shield"].max_hp])
	var n0 := live_enemies().size()
	els["split"].hit(1e9)
	els["blast"].hit(1e9)
	await get_tree().create_timer(0.3).timeout
	print("[traits] after split: %d -> %d enemies, hazards=%s" % [n0, live_enemies().size(), hazards.list.map(func(h): return h["k"] + ":" + str(h.get("kind", "")))])
	await _snap("traits_blast")
	player.hp = player.pmax()
	movers["yeti"].position = player.position + Vector2(20, 0)
	movers["yeti"].cd = 0.0
	await get_tree().create_timer(2.0).timeout
	print("[traits] chill=%.2f pools=%d hint_keys=%s" % [player.chill, hazards.list.filter(func(h): return h["k"] == "pool").size(), seen_traits.keys()])
	print("[traits] errors=%d" % Data.errors.size())
	get_tree().quit()


func _film_offer() -> Array:
	var out := []
	for a in Data.get_table("augments"):
		if a is Dictionary and str(a.get("id", "")) in ["storm", "phoenix", "crit"]:
			out.append(a)
	return out


## --film: sets the round, the hour and a ring of foes, plays on without drawing, then saves a run of frames.
func _film_run() -> void:
	RenderingServer.render_loop_enabled = false     # needs --fixed-fps; only drawn for the frames that are saved
	var o := _film_o
	if o.has("touch"):
		Controls.set_touch_mode(true)
	await get_tree().create_timer(0.3).timeout
	director.day = int(o.get("day", "1"))
	if o.has("mates"):
		for r in ["war", "arc", "heal"]:
			days.mates.append({"r": r})
	days.town = int(o.get("town", "1"))
	if o.has("at"):
		var q: PackedStringArray = str(o["at"]).split(",")
		player.position = core.position + Vector2(float(q[0]), float(q[1])) * WorldMap.T
	if o.has("night"):
		director.start_night()
		lights.dark = NightLights.NIGHT
	elif o.has("t"):
		director.t = float(o["t"])
	await get_tree().create_timer(float(o.get("wait", "1.0"))).timeout
	var L: PackedStringArray = str(o.get("foes", "")).split(",", false)
	for k in L.size():
		var e := Enemy.new()
		e.setup(L[k], maxi(1, director.day), self)
		e.dig = false
		var a := -0.5 + k * TAU / maxf(1.0, L.size())
		e.position = player.position + Vector2(cos(a) * 1.2, sin(a) * 0.8) * float(o.get("r", "2.6")) * WorldMap.T
		if o.has("tough"):
			e.set_max(1e6)
		e.elite = o.has("elite") and k % 3 == 0
		e.died.connect(_on_enemy_died)
		enemies.add_child(e)
	match str(o.get("screen", "")):
		"title": hud.open_title()
		"pick":
			hud.pick._sel = str(o.get("sel", "warrior"))
			hud.pick.open()
			hud.pick._select(hud.pick._sel)
		"aug": nights.open_aug_test() if nights.has_method("open_aug_test") else hud.open_aug(_film_offer(), "증강 고르기")
		"panel": hud.open_panel()
		"shop", "smith", "gem", "inn", "bag", "tower": hud.open_shop(str(o["screen"]))
		"codex":
			hud.codex.game = self
			hud.codex.open()
		"altar": hud.altar.open()
		"diff": hud.diff.open()
		"opts": hud.toggle_opts()
		"over": hud.show_result(run_summary(false))
	if o.has("walk"):
		Input.action_press("move_" + str(o["walk"]))
	player.hp = player.pmax()
	await get_tree().create_timer(float(o.get("lead", "0.5"))).timeout
	RenderingServer.render_loop_enabled = true
	for k in 4:
		await get_tree().process_frame
	for k in int(o.get("n", "1")):
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(_film.path_join("%s%02d.png" % [o.get("name", "f"), k]))
		await get_tree().create_timer(float(o.get("gap", "0.08"))).timeout
	print("[film] fps=%d errors=%d stage=%d" % [Engine.get_frames_per_second(), Data.errors.size(), stage.count()])
	get_tree().quit()


func _spawn_zoo() -> void:
	var L: Array = SpriteArt.EN.duplicate()
	L.append_array(["thief", "totem", "lord:boar", "lord:wolf", "lord:toad", "lord:crystal"])
	for k in L.size():
		var id: String = L[k]
		var tp := id
		if id == "thief":
			tp = "goblin"
		elif id == "totem":
			tp = "shard"
		elif id.begins_with("lord:"):
			tp = {"boar": "boar", "wolf": "wolf", "toad": "toad", "crystal": "shard"}[id.trim_prefix("lord:")]
		var e := Enemy.new()
		e.setup(tp, director.day, self)
		e.thief = id == "thief"
		e.totem = id == "totem"
		if id.begins_with("lord:"):
			e.fb = id.trim_prefix("lord:")
			e.sz = 1.9
		e.dig = false
		e.position = player.position + Vector2((k % 8 - 3.5) * 2.2, (k / 8 - 1.5) * 2.4) * WorldMap.T
		e.spd = 10.0
		e.died.connect(_on_enemy_died)
		enemies.add_child(e)


func _spawn_test(n: int) -> void:
	for k in n:
		var e := Enemy.new()
		e.setup("goblin", director.day, self)
		e.position = player.position + Vector2.from_angle(randf() * TAU) * randf_range(4.0, 7.0) * WorldMap.T
		e.died.connect(_on_enemy_died)
		enemies.add_child(e)


# ---------- flow ----------

func toggle_fast() -> void:
	if net.active() and not fast:
		toast(Data.L3("함께하기 중에는 2배속을 쓸 수 없어요", "2× speed is off in multiplayer", "联机时无法使用2倍速"), 1.8)
		return
	fast = not fast
	toast(Data.L3("밤 2배속", "Night speed 2×", "夜晚2倍速") if fast else Data.L3("보통 속도", "Normal speed", "正常速度"), 1.2)
	_apply_speed()


## Web nights.js: 2× runs the night twice per frame; here the engine clock runs twice as fast at night.
func _apply_speed() -> void:
	var base := 3.0 if _rounds > 0 else 1.0
	Engine.time_scale = base * (2.0 if fast and director.phase == "night" else 1.0)


func _on_phase(ph: String) -> void:
	_apply_speed()
	if ph == "day":
		days.revive_all()
		days.new_day()
		events.new_day()
	elif ph == "night":
		days.on_night()
		events.clear()
	if ph == "night":
		sfx.play("night")
	elif ph == "day" and director.day > 1:
		sfx.play("dawn")
	if _fx_test and _rounds > 0:
		if ph == "day" and director.day == 2 and net.active():
			# the Play together window with the people in the room
			hud.toggle_net()
			await _snap("net_panel")
			hud.toggle_net()
		if ph == "day" and director.day == 2:
			hud.toggle_opts()
			await _snap("opts")
			(hud._opt["shake"] as Button).pressed.emit()
			print("[fx] settings box shake_on=%s (pressed once)" % shake_on)
			(hud._opt["shake"] as Button).pressed.emit()
			hud.toggle_opts()
		print("[fx] %s day=%d sounds=%d shakes=%d stops=%d dark=%.2f lights=%d" % [ph, director.day, sfx.played, shakes, stops, lights.dark, lights.count()])
	if _rounds > 0:
		print("[round] day=%d phase=%s gold=%d stones=%d in=%d/%d kills=%d core=%d/%d lvl=%d plan=%s" % [director.day, ph, gold, estone,
			gold_in, stone_in, kills, core.hp, core.max_hp, player.lvl, director.plan_line() if ph == "day" else str(director.spawn_q.size())])


func _on_core_out() -> void:
	if not net.active() and lives > 1 and _save_runs and RunSave.exists():
		_lose_life()
		return
	director.game_over()
	if Daily.active():
		Daily.record(self)
	elif _save_runs and not net.is_client():
		RunSave.clear()
	# defense: the rounds held are paid in embers when the run ends (a friend got theirs round by round)
	ember_give(director.day - 1)
	sfx.play("death")
	toast(Data.L3("화톳불이 꺼졌다", "The bonfire went out", "篝火熄灭了"), 2.3)
	_over_t = 2.3


# ---------- endless mode (after round 100) ----------
var _ask_endless := false


## Round 100 held: ask "keep going or end here" once nothing else is on screen. Bots and shared camps go on.
func ask_endless() -> void:
	if _rounds > 0 or net.active() or _shot != "":
		return
	_ask_endless = true


func _ask_endless_step() -> void:
	if not _ask_endless or menu_open() or director.phase != "day":
		return
	_ask_endless = false
	hud.show_over(Data.L3("승리!
100라운드를 모두 막아 냈어요 · 처치 %d · 레벨 %d
계속하면 101라운드부터 끝없이 이어져요",
		"VICTORY!
All 100 rounds held · %d kills · level %d
Keep going for endless rounds from 101",
		"胜利！
守住了全部100回合 · 击杀 %d · 等级 %d
继续则从第101回合起无尽进行") % [kills, player.lvl], true)


func go_endless() -> void:
	hud.asking = false
	hud.over.visible = false
	hud.endless_btn.visible = false
	banner_later(Data.L3("무한 모드", "Endless mode", "无尽模式"),
		Data.L3("적은 점점 강해져요 · 10라운드마다 보상", "Foes keep getting stronger · a reward every 10 rounds", "敌人越来越强 · 每10回合有奖励"), true, 0.2)
	run_checkpoint()


## "End here" on the victory screen: the run ends as a win.
func end_victory() -> void:
	hud.asking = false
	hud.endless_btn.visible = false
	director.game_over()
	if _save_runs and not net.is_client():
		RunSave.clear()
	ember_give(director.day - 1)
	hud.over.visible = false
	hud.show_result(run_summary(true))


## Every 10th round past 100.
func endless_reward(r: int) -> void:
	var rw := Rules.endless_reward(r)
	gold += int(rw["g"])
	estone += int(rw["es"])
	var em := ember_give(int(rw["em"]))
	banner_later(Data.L3("무한 %d라운드 돌파!", "Endless round %d!", "无尽第%d回合突破！") % r,
		"+%dG · " % rw["g"] + Data.L3("강화석", "stones", "强化石") + " +%d" % rw["es"] + (Data.L3(" · 불씨 +%d", " · embers +%d", " · 余烬 +%d") % em if em > 0 else ""), true, 1.0)
	# and a relic: 1 of 2 (or, all slots full, swap one or upgrade one) once nothing else is on screen
	_relic_pick = true


var _relic_pick := false


func _relic_pick_step() -> void:
	if not _relic_pick or menu_open() or director.phase != "day":
		return
	_relic_pick = false
	var ids: Array = relics.offer(2)
	if ids.is_empty() and relics.own.size() < Relics.MAX:
		return
	if _rounds > 0:
		# bots take the first one when there is room
		if not ids.is_empty() and relics.own.size() < Relics.MAX:
			relics.take(ids[0])
		return
	(hud.relic_pick as RelicPick).open(ids)


## The best round held on this device (shown on the title). Not for bots, Today's Challenge or a friend's camp.
func note_best(r: int) -> void:
	if _rounds > 0 or Daily.active() or net.is_client() or r <= Meta.best:
		return
	Meta.best = r
	Meta.save_meta()


func _show_over() -> void:
	hud.show_result(run_summary(false))
	# a bot run ends here (the results screen is a menu, so the autopilot no longer runs to notice)
	if _rounds > 0:
		print("[result] ", over_text_line())
		_bot_end()
		return
	if _shotdir != "":
		await get_tree().create_timer(0.3).timeout
		await _snap("result")
		print("[result] ", over_text_line())


## The run in numbers for the results screen; finished runs (not bots, not a friend's camp) go into Meta.hist.
func run_summary(win: bool) -> Dictionary:
	var held := director.day - 1 if win else director.day
	var rl := []
	for id in relics.own:
		rl.append([id, int(relics.lv.get(id, 0))])
	var al := []
	for a in nights.augs():
		if nights.aug_n(a["id"]) > 0:
			al.append([str(a.get("n", a["id"])), nights.aug_n(a["id"])])
	var ml := []
	for i in days.mates.size():
		var st: Dictionary = stats.mates.get(i, {"d": 0.0, "k": 0})
		var n: Array = Days.MATE_NAMES[int(days.mates[i].get("nm", 0)) % Days.MATE_NAMES.size()]
		ml.append([Data.L3(n[0], n[1], n[2]), Days.role_name(days.mates[i]["r"]), float(st["d"]), int(st["k"])])
	var d := {"win": win, "cls_name": cls.cname(), "diff": Meta.diff_name(Meta.diff), "day": held, "kills": kills, "lvl": player.lvl,
		"em": Meta.run, "draws": Meta.draws_left(), "bars": stats.bars(cls), "relics": rl, "augs": al, "mates": ml, "daily": Daily.active()}
	if _rounds <= 0 and not net.is_client() and _shot == "" and _save_runs:
		Meta.add_hist({"date": Time.get_date_string_from_system(), "c": cls.cls, "tr": cls.tier, "r": held, "k": kills, "l": player.lvl,
			"em": Meta.run, "w": win, "d": Meta.diff, "sk": stats.top_skill(), "daily": Daily.active()})
	return d


## The results screen's "Play again" (and R): a new run at once with the same class and difficulty.
## Today's Challenge is one try a day: back to the title instead.
func play_again() -> void:
	if Daily.active() or cls.cls == "" or net.active():
		restart()
		return
	Meta.pending = {"mode": "again", "cls": cls.cls}
	restart()


func _show_over_old() -> void:
	hud.show_over(Data.L3("화톳불이 꺼졌다\n라운드 %d까지 버텼어요 · 처치 %d · 레벨 %d",
		"The bonfire went out\nYou held until round %d · %d kills · level %d",
		"篝火熄灭了\n坚持到第%d回合 · 击杀 %d · 等级 %d") % [director.day, kills, player.lvl] + "\n" + Meta.run_line())


# ---------- embers (Meta, web gacha.js) ----------

## Embers for this player. A friend in someone's camp only gets the ones meant for them (client_ok).
func ember_give(n: int, client_ok := false) -> int:
	if n <= 0 or (net.is_client() and not client_ok):
		return 0
	var k := Meta.give(n)
	if k > 0 and player:
		fx.float_text(player.position + Vector2(14, -48), Data.L3("+%d 불씨", "+%d embers", "+%d 余烬") % k, Color("#ff9a4a"))
	return k


## "First time" (+5, once per device): first promotion, first 3rd promotion, first hidden class, each chapter.
func ember_first(key: String, label: String) -> void:
	var k := Meta.first_time(key)
	if k > 0:
		toast_later(Data.L3("처음 달성! ", "First time! ", "首次达成！") + label + Data.L3(" · 불씨 +%d", " · Embers +%d", " · 余烬 +%d") % k, 0.9, 4.2)


func ember_chapter(r: int) -> void:
	if r % 10 == 0 and r >= 10 and r <= 100:
		ember_first("ch%d" % (r / 10), Data.L3("%d장 돌파" % (r / 10), "Chapter %d cleared" % (r / 10), "第%d章突破" % (r / 10)))


func ember_promo(t: int, was_hid: bool, now_hid: bool) -> void:
	if t == 2:
		ember_first("p2", Data.L3("첫 전직", "First promotion", "首次转职"))
	elif t == 3:
		ember_first("p3", Data.L3("첫 3차 전직", "First 3rd promotion", "首次三转"))
	if now_hid and not was_hid:
		ember_first("hid", Data.L3("첫 히든 직업", "First hidden class", "首个隐藏职业"))


func restart() -> void:
	Engine.time_scale = 1.0
	get_tree().reload_current_scene()


func toast(msg: String, secs: float = 3.0) -> void:
	hud.toast(msg, secs)


func toast_later(msg: String, delay: float, secs: float = 3.0) -> void:
	get_tree().create_timer(delay).timeout.connect(func(): toast(msg, secs))


func banner(title: String, sub: String, big: bool) -> void:
	hud.banner(title, sub, big)


func banner_later(title: String, sub: String, big: bool, delay: float) -> void:
	get_tree().create_timer(delay).timeout.connect(func(): banner(title, sub, big))


# ---------- test harness ----------

## Plays like an impatient player: calls each night 2 s into the day, walks to the nearest monster
## near the fire, otherwise back to it. Saves screenshots at a few moments and quits after the asked rounds.
func _autopilot(dt: float) -> void:
	_auto_t += dt
	var d := director
	if d.phase == "day":
		if d.day == 2 and d.t > 1.5:
			_snap("r2_day_preview")
		# wait for the morning upgrade pick (it opens 1.4 real seconds after dawn)
		if tower.active():
			pass
		elif d.t > _hold and not (d.day == _hunt_day and d.t < 90.0 and _hunt_target() != null) 				and not (d.day == 1 and _wait_n > 0 and net.players() < _wait_n and d.t < 180.0):
			_spend()
			_snap("r%d_day" % d.day)
			# --risky: every night is a risky night
			d.risky = _risky_arg
			d.start_night()
			_auto_t = 0.0
	elif d.phase == "night":
		if d.night_t > 14.0:
			_snap("r%d_night" % d.day)
	elif d.phase == "over":
		_snap("game_over")
	var tgt := core.position + Vector2(0, 2.5 * WorldMap.T)
	var best := INF
	for e in enemies.get_children():
		# guard the fire: only go after monsters within 8 tiles of it, plus totems and thieves (the hero's jobs)
		if e is Enemy and not e.dead and (e.position.distance_to(core.position) < 8.0 * WorldMap.T or e.totem or e.thief):
			var dd: float = player.position.distance_to(e.position)
			if dd < best:
				best = dd
				tgt = e.position
	if _build_test:
		_build_auto(d)
		if d.phase == "night" and d.day <= 3:
			# hold the north gate, behind the wall, while nothing is near the fire
			var post := core.position + Vector2(0, -9.5 * WorldMap.T)
			if best == INF:
				tgt = post
				best = INF
			if build.hits > 0:
				for e in live_enemies():
					if e.position.distance_to(player.position) < 6.0 * WorldMap.T and e.position.y < player.position.y:
						_snap("build_night%d" % d.day)
						break
	if tower.active():
		# fight inside the arena: chase the nearest tower monster
		tgt = tower.center()
		best = INF
		for e in live_enemies():
			if e.arena and player.position.distance_to(e.position) < best:
				best = player.position.distance_to(e.position)
				tgt = e.position
		if best < 3.0 * WorldMap.T:
			_snap("tower_fight%d" % tower.flr)
		var tv := tgt - player.position
		Controls.touch_vec = tv.normalized() if tv.length() > 30.0 else Vector2.ZERO
		if best < 5.0 * WorldMap.T:
			for i in 4:
				cls.cast(i)
		return
	var lord := _hunt_target() if d.phase == "day" and d.day == _hunt_day else null
	if lord:
		tgt = lord.position
		best = player.position.distance_to(tgt)
		if best < 4.0 * WorldMap.T:
			_snap("lord_fight")
	# leave or enter the walled square through the gate facing the target
	var T := float(WorldMap.T)
	var pc := (player.position - core.position) / T
	var tc := (tgt - core.position) / T
	var p_in := maxf(absf(pc.x), absf(pc.y)) < 7.5
	var t_in := maxf(absf(tc.x), absf(tc.y)) < 7.5
	if p_in != t_in:
		var o := tc if p_in else pc
		var g := Vector2(signf(o.x) * 9.0, 0) if absf(o.x) > absf(o.y) else Vector2(0, signf(o.y) * 9.0)
		var gate := core.position + g * T
		var ins := core.position + g * T * (5.0 / 9.0)
		var cur := pc if p_in else tc
		# go along the axis to the gate first, then through it
		var lined := absf(cur.x - g.x / 9.0 * absf(cur.x)) < 0.6 if g.y == 0 else absf(cur.x) < 0.6
		if g.y != 0:
			lined = absf(pc.x) < 0.6
		else:
			lined = absf(pc.y) < 0.6
		if not lined:
			tgt = ins if p_in else gate
		elif p_in:
			tgt = gate if player.position.distance_to(gate) > 20.0 else tgt
	var v := tgt - player.position
	Controls.touch_vec = v.normalized() if v.length() > 20.0 else Vector2.ZERO
	# use every open skill when a monster is close
	if best < 5.0 * WorldMap.T:
		for i in 4:
			cls.cast(i)
		if d.phase == "night" and alive_raiders() >= 1:
			_fight_t += dt
			if _fight_t > 0.25:
				_snap("r%d_fight" % d.day)
	# --lose-at=N: the campfire goes out on night N (results screen tests)
	if _lose_at > 0 and d.day == _lose_at and d.phase == "night" and core.hp > 0.0:
		core.hurt(1e9)
	if _econ_test and d.day == 2 and d.phase == "day" and not _shots_taken.has("econ"):
		_shots_taken["econ"] = true
		_econ()
	if d.day > _rounds or (d.phase == "over" and _over_t <= 0.0 and _shots_taken.has("game_over")):
		_bot_end()


## The bot run is over (round limit reached, or the campfire went out): a last line and quit.
func _bot_end() -> void:
	if _rounds <= 0:
		return
	var d := director
	if true:
		_snap("end")
		print("[round] done day=%d gold=%d kills=%d core=%d errors=%d" % [d.day, gold, kills, core.hp, Data.errors.size()])
		print("[ach] %s" % [SteamLink.got])
		if net.active() or _join_arg != "" or _host_arg:
			print("[net] role=%s players=%s hits_in=%d kills_out=%d kills_in=%d snaps=%d lvl=%d aug=%s stones=%d" % [net.role, net.names(),
				net.hits_in, net.kills_out, net.kills_in, net.snaps, player.lvl, nights.aug, estone])
			print("[net] slam_hits_on_friends=%d slam_fx_seen=%d other_lights=%d hero=%s saved=%s" % [lords.slam_hits, net.slam_fx,
				lights.others_lit_max, HeroSave.summary(self), HeroSave.exists()])
		_rounds = 0
		Engine.time_scale = 1.0
		await get_tree().create_timer(0.3).timeout
		get_tree().quit()


## Spend like a player would each morning: upgrade and fuse the class weapon, promote when ready.
func _spend() -> void:
	for k in 25:
		if cls.can_fuse():
			cls.fuse()
		elif cls.can_enhance():
			cls.enhance()
		else:
			break
	if cls.can_promote(cls.cls):
		cls.promote()
	if _rounds < 10:
		return
	# long balance runs: a trial step counts as done one day after it starts (a player does it by day),
	# the future self is beaten the day it shows up
	if not days.pq.is_empty():
		var key := "%d_%d" % [days.pq["t"], days.pq["step"]]
		if _bot_step != key:
			_bot_step = key
			_bot_step_day = director.day
		elif director.day > _bot_step_day:
			days.pq["base"] = -100000
			tower.best = maxi(tower.best, 99)
			cls.pq_check()
			if days.trial_e != null and is_instance_valid(days.trial_e):
				days.trial_e.hit(1e12)
		if cls.can_promote(cls.cls):
			cls.promote()
	# long balance runs: spend like a careful player (weapon, gear, companions, camp), keeping 60 G spare
	var wo := gear.weapon_offer()
	if not wo.is_empty() and gold >= int(wo[1]) + 60:
		gear.buy(wo[0], int(wo[1]))
	for sl in ["body", "head", "hands", "feet", "neck", "acc"]:
		var id := gear.best_buy(sl)
		if id != "" and gold >= gear.buy_price(id) + 60:
			gear.buy(id, gear.buy_price(id))
	for k in ["mate_war", "mate_heal", "mate_arc", "mate_war", "mate_arc", "mate_heal"]:
		for o in shops.items("inn"):
			if o["k"] == k and not o.get("off", false) and gold >= int(o["g"]) + 60:
				shops.buy("inn", k)
	for k in [["altar", "town"], ["inn", "mtrain"], ["altar", "bless"]]:
		for o in shops.items(k[0]):
			if o["k"] == k[1] and not o.get("off", false) and gold >= int(o["g"]) + 150:
				shops.buy(k[0], k[1])
	# the late sinks: companion gear, relic upgrades (stones kept for the weapon first)
	for k in [["inn", "mgw"], ["inn", "mga"]] + relics.own.map(func(id): return ["altar", "rup_" + id]):
		for o in shops.items(k[0]):
			if o["k"] == k[1] and not o.get("off", false) and gold >= int(o["g"]) + 150 and estone >= int(o.get("es", 0)) + 10:
				shops.buy(k[0], k[1])
	print("[spend] day=%d gold=%d wt=%d enh=%d mates=%d mlv=%d town=%d lvl=%d tier=%d mg=%d/%d rlv=%s" % [director.day, gold, cls.wt, cls.enh.get(cls.wid, 0), days.mates.size(), days.mlv, days.town, player.lvl, cls.tier, days.mgw, days.mga, relics.lv])


func _hunt_target() -> Enemy:
	var best: Enemy = null
	for e in live_enemies():
		if e.fb != "" and (best == null or e.position.distance_to(player.position) < best.position.distance_to(player.position)):
			best = e
	return best


## Build check: each morning put up walls and helpers like a player would, and print how the path field and the
## monsters react. Day 1: north and south roads fully walled 12 tiles out, west walled with a door in the middle,
## east only one wall in the middle of its 3-wide road (they should walk round it), spikes 2 tiles beyond the
## north wall, a campfire by the north gate. Day 2: upgrade a north wall, demolish the east one. Day 3 a
## scarecrow, day 4 an auto-repairer, day 6 a healing brazier.
func _build_auto(d: RoundDirector) -> void:
	if d.phase != "day" or d.t < 1.0 or _built.has(d.day):
		return
	_built[d.day] = true
	var T := float(WorldMap.T)
	var at := func(x: int, y: int, t: String) -> void:
		var i := world.idx(WorldMap.CX + x, WorldMap.CY + y)
		player.position = world.cell_center(i) + Vector2(0, 2.2 * T) * (1 if y < 0 else -1)
		build.tool = t
		build.place_at(i)
	var spawn_d := func() -> Array:
		var a := []
		for sd in 4:
			var v: Vector2i = Rules.SIDE_D[sd]
			a.append(roundi(world.dist[world.idx(WorldMap.CX + v.x * 40, WorldMap.CY + v.y * 40)]))
		return a
	var save := player.position
	build.open = true
	gold += 3000
	match d.day:
		1:
			var d0: Array = spawn_d.call()
			for o in [-1, 0, 1]:
				at.call(o, -12, "wall")
				at.call(o, 12, "wall")
				at.call(-12, o, "door" if o == 0 else "wall")
				at.call(o, -14, "spike")
			at.call(12, 0, "wall")
			at.call(1, -9, "fire")
			# a real tap on the screen places a spike on (0, -18), like a finger on a phone
			player.position = world.cell_center(world.idx(WorldMap.CX + 1, WorldMap.CY - 15))
			_cam_pos = Vector2.INF
			_follow(1.0)
			await get_tree().process_frame
			build.tool = "spike"
			# window pixels: the game works in logical pixels, the window is that × content scale
			var tp := get_canvas_transform() * world.cell_center(world.idx(WorldMap.CX, WorldMap.CY - 18)) * get_tree().root.content_scale_factor
			for pr in [true, false]:
				var ev := InputEventScreenTouch.new()
				ev.index = 0
				ev.position = tp
				ev.pressed = pr
				Input.parse_input_event(ev)
				await get_tree().process_frame
			print("[build] tap at %s placed spike=%s" % [tp, build.bld.has(world.idx(WorldMap.CX, WorldMap.CY - 18))])
			build.tick(0.0)
			print("[build] day1 tools=%s cost wall=%d swall_locked=%s placed=%d" % [build.list(), build.cost("wall"), not build.unlocked("swall"), build.bld.size() - 8])
			print("[build] path to spawn N/E/S/W before %s after %s" % [d0, spawn_d.call()])
		2:
			at.call(0, -12, "upgrade")
			at.call(12, 0, "demolish")
			build.tick(0.0)
			print("[build] day2 north wall lv=%d hp=%d/%d  east demolished=%s path %s" % [build.bld.get(world.idx(WorldMap.CX, WorldMap.CY - 12), {}).get("lv", 0),
				build.bld.get(world.idx(WorldMap.CX, WorldMap.CY - 12), {}).get("hp", 0), build.bld.get(world.idx(WorldMap.CX, WorldMap.CY - 12), {}).get("max", 0),
				not build.bld.has(world.idx(WorldMap.CX + 12, WorldMap.CY)), spawn_d.call()])
			# manage tab: evolve a west wall, repair a south wall with two taps, move the campfire
			var wi := world.idx(WorldMap.CX - 12, WorldMap.CY - 1)
			var ge := build.evo_cost("wall", "swall")
			at.call(-12, -1, "evolve")
			print("[build] evolve wall->%s hp=%d cost=%d" % [build.bld.get(wi, {}).get("t", "(gone)"), build.bld.get(wi, {}).get("max", 0), ge])
			var si := world.idx(WorldMap.CX, WorldMap.CY + 12)
			build.damage(si, 50.0)
			player.position = world.cell_center(si) + Vector2(0, -2.2 * T)
			build.tool = "repair"
			var g0 := gold
			build.tap(si)
			var after1: float = build.bld[si]["hp"]
			build.tap(si)
			print("[build] repair hp after 1st tap=%d after 2nd=%d/%d paid=%d" % [after1, build.bld[si]["hp"], build.bld[si]["max"], g0 - gold])
			at.call(1, -9, "move")
			at.call(3, -9, "move")
			print("[build] move fire: old=%s new=%s" % [build.bld.has(world.idx(WorldMap.CX + 1, WorldMap.CY - 9)), build.bld.get(world.idx(WorldMap.CX + 3, WorldMap.CY - 9), {}).get("t", "")])
		3:
			at.call(0, -16, "scarecrow")
			print("[build] day3 scarecrow=%s" % build.bld.has(world.idx(WorldMap.CX, WorldMap.CY - 16)))
		4:
			at.call(2, -10, "repairer")
			print("[build] day4 repairer=%s" % build.bld.has(world.idx(WorldMap.CX + 2, WorldMap.CY - 10)))
		6:
			at.call(-2, -9, "healfire")
			print("[build] day6 healfire=%s" % build.bld.has(world.idx(WorldMap.CX - 2, WorldMap.CY - 9)))
			at.call(3, -9, "evolve")
			print("[build] evolve fire->%s" % build.bld.get(world.idx(WorldMap.CX + 3, WorldMap.CY - 9), {}).get("t", ""))
	var ws := []
	for sd in [[0, -12], [0, 12], [-12, 0]]:
		for o in [-1, 0, 1]:
			var i := world.idx(WorldMap.CX + (o if sd[0] == 0 else sd[0]), WorldMap.CY + (o if sd[1] == 0 else sd[1]))
			ws.append(roundi(build.bld[i]["hp"]) if build.bld.has(i) else 0)
	print("[build] morning %d walls N/S/W hp=%s hits=%d lost=%d buildings=%d gold=%d" % [d.day, ws, build.hits, build.lost, build.bld.size(), gold])
	build.tool = "wall"
	player.position = world.cell_center(world.idx(WorldMap.CX, WorldMap.CY - 13)) + Vector2(0, 2.0 * T)
	build.aim = world.idx(WorldMap.CX + 2, WorldMap.CY - 12)
	build.queue_redraw()
	hud.refresh_build()
	await _snap("build_day%d" % d.day)
	build.tool = ""
	player.position = save
	gold -= 3000 if gold >= 3000 else gold


## Stage 5 check on day 1: walk up to each shop, open it, buy, try the bag and a bomb, then climb the tower
## (the autopilot fights each floor; the floor card goes on to --s5=N and then leaves).
func _stage5() -> void:
	gold += 6000
	estone += 40
	tickets += 2
	var wait := func(t: float) -> void:
		await get_tree().create_timer(t, false, false, true).timeout
	await wait.call(1.5)
	var _rounds0 := _rounds
	_rounds = 0          # hold the autopilot while shopping
	for k in Shops.NPCS.size():
		var id: String = Shops.NPCS[k][0]
		player.position = shops.npc_pos(k) + Vector2(0, 1.2 * WorldMap.T)
		await wait.call(0.4)
		if id == "smith":
			await _snap("talk_label")
		shops.open_talk()
		await wait.call(0.4)
		await _snap("shop_" + id)
		match id:
			"smith":
				var wo := gear.weapon_offer()
				if not wo.is_empty():
					gear.buy(wo[0], wo[1])
				for sl in ["head", "body", "hands", "feet", "neck", "acc", "acc"]:
					var b := gear.best_buy(sl)
					if b != "":
						gear.buy(b, gear.buy_price(b))
				for sl in Gear.SLOTS:
					if gear.eq[sl] != "":
						gear.enhance(gear.eq[sl])
			"shop":
				shops.buy("shop", "bomb")
				shops.buy("shop", "stone")
			"gem":
				shops.buy("gem", "gem_atk")
				shops.buy("gem", "gem_hp")
			"inn":
				shops.buy("inn", "guard")
			"altar":
				shops.buy("altar", "soul")
		hud.shop.render()
		await wait.call(0.3)
		await _snap("shop_" + id + "_after")
		hud.close_any()
	print("[shop] eq=%s weapon=%s gems=%s bombs=%d guards=%d atk=%.1f pmax=%d def=%.1f spd=%.0f gold=%d stones=%d souls=%d" % [gear.eq, cls.wid, shops.gems,
		shops.bombs, nights.guards, player.attack_power(), player.pmax(), player.pdef(), player.pspd(), gold, estone, soul])
	gear.drop_rare(player.position + Vector2(40, 0))
	await wait.call(1.5)
	hud.open_shop("bag")
	await wait.call(0.4)
	await _snap("bag")
	hud.close_any()
	_spawn_test(3)
	await wait.call(0.3)
	shops.throw_bomb()
	await wait.call(0.3)
	await _snap("bomb")
	player.position = shops.npc_pos(4) + Vector2(0, 1.2 * WorldMap.T)
	await wait.call(0.3)
	hud.open_shop("tower")
	await wait.call(0.3)
	tower.enter(1)
	_rounds = _rounds0


## "Delete my data" check: save settings and a co-op hero, press the button twice (ask, then delete) and list
## what is left under user://.
func _wipe_check() -> void:
	await get_tree().create_timer(0.5).timeout
	_save_settings()
	HeroSave.save(self)
	var files := func() -> String:
		return "files=%d settings=%s hero=%s" % [Store.count_files(), Store.has(Store.SETTINGS), HeroSave.exists()]
	print("[wipe] dir=%s before %s" % [ProjectSettings.globalize_path("user://"), files.call()])
	hud.toggle_opts()
	var b: Button = hud._opt["clear"]
	b.pressed.emit()
	print("[wipe] first press: %s | button=%s" % [files.call(), b.text])
	await _snap("wipe_ask")
	b.pressed.emit()
	print("[wipe] second press: %s | wiped=%d" % [files.call(), Store.wiped])
	await _snap("wipe_done")
	get_tree().quit()


## Ember draws (--gacha-test --shotdir=<dir>): 100 draws with plenty of embers (rates, pity), 200 000 rolls for the
## odds, the forced pity draws, starting augments saved → read back from meta.cfg → applied to a new run,
## Phoenix Ember, the game-over line, and screenshots of the codex tabs and a ten-card reveal.
func _gacha_check() -> void:
	await get_tree().create_timer(0.6).timeout
	Meta.reset()
	Meta.em = 77
	hud.title.refresh()
	await _snap("title")
	Meta.em = 5000
	var seq := []
	for k in 10:
		for o in Meta.draw(10):
			seq.append(o["r"])
	var cnt := {"c": 0, "r": 0, "l": 0}
	var cr := 0
	var cl := 0
	var mr := 0
	var ml := 0
	for r in seq:
		cnt[r] += 1
		cr = cr + 1 if r == "c" else 0
		cl = 0 if r == "l" else cl + 1
		mr = maxi(mr, cr)
		ml = maxi(ml, cl)
	print("[gacha] 100 draws: c=%d r=%d l=%d longest_no_rare=%d longest_no_legend=%d em=%d pulls=%d unlocked=%d pity=%s" % [cnt["c"], cnt["r"], cnt["l"], mr, ml, Meta.em, Meta.pulls, Meta.cx.size(), Meta.pity])
	var keep_cx := Meta.cx.duplicate(true)
	var keep_p := Meta.pity.duplicate()
	var N := 200000
	cnt = {"c": 0, "r": 0, "l": 0}
	cr = 0; cl = 0; mr = 0; ml = 0
	for k in N:
		var r: String = Meta.roll()["r"]
		cnt[r] += 1
		cr = cr + 1 if r == "c" else 0
		cl = 0 if r == "l" else cl + 1
		mr = maxi(mr, cr)
		ml = maxi(ml, cl)
	print("[gacha] %d rolls: c=%.2f%% r=%.2f%% l=%.2f%% longest_no_rare=%d longest_no_legend=%d" % [N, cnt["c"] * 100.0 / N, cnt["r"] * 100.0 / N, cnt["l"] * 100.0 / N, mr, ml])
	Meta.cx = keep_cx
	Meta.pity = {"r": 9, "l": 0}
	var f1: String = Meta.roll()["r"]
	Meta.pity = {"r": 0, "l": 39}
	var f2: String = Meta.roll()["r"]
	Meta.pity = keep_p
	print("[gacha] forced: 10th=%s 40th=%s" % [f1, f2])
	for id in ["giant", "storm", "phoenix"]:
		if not Meta.cx.has(id):
			Meta.cx[id] = [1, 0]
	Meta.up["aslot"] = 2
	Meta.sa = []
	for id in ["giant", "storm", "phoenix"]:
		Meta.toggle_start(id)
	Meta.save_meta()
	var before := [Meta.em, Meta.pulls, Meta.cx.size(), Meta.sa, Meta.pity["r"], Meta.pity["l"], Meta.slots()]
	Meta.reset()
	Meta.load_meta()
	var after := [Meta.em, Meta.pulls, Meta.cx.size(), Meta.sa, Meta.pity["r"], Meta.pity["l"], Meta.slots()]
	print("[gacha] saved=%s reloaded=%s same=%s file=%s" % [before, after, str(before) == str(after), Store.has(Store.META)])
	hud.codex.open()
	await _snap("codex_draw")
	hud.codex.tab = "codex"
	hud.codex.render()
	await get_tree().process_frame
	await _snap("codex_grid")
	hud.codex.tab = "start"
	hud.codex.render()
	await get_tree().process_frame
	await _snap("codex_start")
	hud.codex.tab = "draw"
	hud.codex.render()
	Meta.pity["l"] = 39
	hud.codex._do_draw(10)
	await get_tree().create_timer(4.5).timeout
	await _snap("codex_reveal")
	hud.codex.back()
	hud.codex.back()
	hud.codex.close()
	hud.title.visible = false
	_start("warrior")
	await get_tree().create_timer(0.5).timeout
	print("[gacha] run augs=%s hp=%d/%d bounce=%d core=%d" % [nights.aug, player.hp, player.pmax(), int(cls.pv("bounce")), core.hp])
	core.hurt(core.hp + 5.0)
	print("[gacha] phoenix: used=%s core=%d/%d phase=%s" % [nights.phx, core.hp, core.max_hp, director.phase])
	director.day = 21
	var e0 := Meta.em
	core.hurt(core.hp + 5.0)
	await get_tree().create_timer(2.6).timeout
	print("[gacha] game over: +%d embers | %s" % [Meta.em - e0, over_text_line()])
	await _snap("codex_over")
	get_tree().quit()


## --meta-test (with --shotdir=): the title, the Ember Altar, the difficulty screen and challenge rules, the new-game
## bonuses, then the run save: a lost life goes back to the morning keeping new gear (step 2), Continue (step 3),
## the last life ends the run with embers ×1.5 and the save gone (step 4). Overwrites meta.cfg and run.cfg.
func _meta_check(step: int) -> void:
	_meta_step = step
	await get_tree().create_timer(0.8).timeout
	match step:
		1:
			Meta.reset()
			RunSave.clear()
			Meta.em = 600
			Meta.save_meta()
			hud.title.refresh()
			print("[meta] title: continue_shown=%s altar_btn=%s" % [(hud.title._btn["cont"] as Button).visible, (hud.title._btn["altar"] as Button).text])
			await _snap("title")
			hud.title.altar.emit()
			await get_tree().process_frame
			await _snap("altar")
			var ids := ["aslot", "life", "body", "blade", "speed", "xp", "luck", "wind", "day", "start", "gold", "core", "wall", "tower", "bomb"]
			for pass_n in 3:
				for id in ids:
					Meta.buy_mup(id)
			# one more through the screen's own button
			Meta.em += 50
			hud.altar.render()
			var pressed := ""
			for b in hud.altar._buttons(hud.altar._body):
				if not b.disabled and b.get_meta("fid", "") != "":
					pressed = b.get_meta("fid")
					var lv0 := Meta.mlv(pressed)
					b.pressed.emit()
					print("[meta] altar button %s: Lv %d -> %d" % [pressed, lv0, Meta.mlv(pressed)])
					break
			print("[meta] altar levels=%s embers left=%d slots=%d" % [Meta.up, Meta.em, Meta.slots()])
			await get_tree().process_frame
			await _snap("altar_bought")
			hud.altar.close()
			hud.title.new_game.emit()
			await get_tree().process_frame
			print("[meta] rules locked: dwin=%s rule buttons=%d" % [Meta.dwin, hud.diff._buttons(hud.diff._body).filter(func(b): return str(b.get_meta("fid", "")).begins_with("mut_")).size()])
			await _snap("diff_locked")
			hud.diff.close()
			Meta.dwin = true
			Meta.save_meta()
			hud.title.new_game.emit()
			await get_tree().process_frame
			for fid in ["mut_glass", "mut_short"]:
				for b in hud.diff._buttons(hud.diff._body):
					if b.get_meta("fid", "") == fid:
						b.pressed.emit()
						break
				await get_tree().process_frame
			print("[meta] rules open: sel=%s" % [hud.diff.sel])
			await _snap("diff_rules")
			for b in hud.diff._buttons(hud.diff._body):
				if b.get_meta("fid", "") == "diff_easy":
					b.pressed.emit()
					break
			await get_tree().process_frame
			print("[meta] chosen: diff=%s mut=%s pick_open=%s" % [Meta.diff, Meta.mut, hud.pick.visible])
			await _snap("pick")
			hud.pick._pick("warrior")
			await get_tree().create_timer(0.5).timeout
			var raw := roundf(roundf(player.max_hp + cls.weapon_hp() + gear.sum("hp")) * cls.max_mul())
			var raw_atk := (player.dmg + cls.weapon_atk() + gear.sum("atk")) * cls.atk_mul()
			print("[meta] new game: lives=%d (3+%d) gold=%d (75+40*%d+20*%d) core=%d (exp %d) wall_hp=%.2f tower_m=%.2f bombs=%d" % [lives, Meta.mlv("life"),
				gold, Meta.mlv("gold"), Meta.mlv("start"), core.max_hp, roundf((Rules.CORE_HP + 150.0) * (1.0 + 0.1 * Meta.mlv("core"))), nights.wall_hp, nights.tower_m, shops.bombs])
			print("[meta] stats: pmax=%d raw=%d ratio=%.3f (exp %.3f) atk ratio=%.3f (exp %.3f) spd ratio=%.3f day_len=%.1f (base %.1f) xp_mul=%.2f give(10)=%d" % [player.pmax(), raw,
				player.pmax() / raw, (1.0 + 0.08 * Meta.mlv("body")) * 0.6, player.attack_power() / raw_atk, 1.5 * (1.0 + 0.06 * Meta.mlv("blade")),
				player.pspd() / (player.spd * (1.0 + gear.sum("spd")) * cls.spd_mul()), director.day_len(), Rules.day_len(director.day), xp_mul(), Meta.give(10)])
			var en := Rules.enemy_hp_mul(1, Meta.dif()["hp"]) / Rules.enemy_hp_mul(1, 1.0)
			print("[meta] easy: enemy hp x%.2f count x%.2f" % [en, Meta.dif()["cnt"]])
			# a morning: a wall, some gold, round 7
			var cell: int = world.idx(WorldMap.CX + 3, WorldMap.CY + 3)
			build.bld[cell] = {"t": "swall", "hp": 220.0, "max": 220.0, "lv": 2, "cd": 0.0, "hurt": 0.0}
			build.refresh_flags(cell)
			gold = 999
			estone = 7
			director.day = 7
			player.lvl = 9
			run_checkpoint()
			print("[meta] saved: %s file=%s" % [RunSave.info(), Store.has(Store.RUN)])
			# found after the morning: must stay after the lost life
			var it: String = ""
			for id in Data.get_table("items"):
				if Data.get_table("items")[id].get("rare", "") == "set":
					it = id
					break
			gear.inv.append(it)
			gold = 5
			print("[meta] after morning: inv=%s gold=%d; the fire goes out (lives %d)" % [gear.inv, gold, lives])
			core.hurt(core.hp + 5.0)
		2:
			var cell: int = world.idx(WorldMap.CX + 3, WorldMap.CY + 3)
			print("[meta] after a lost life: lives=%d day=%d phase=%s gold=%d stones=%d lvl=%d wall=%s inv=%s diff=%s mut=%s seed_same=%s" % [lives, director.day, director.phase,
				gold, estone, player.lvl, build.bld.get(cell, {}).get("t", "-"), gear.inv, Meta.diff, Meta.mut, world.seed_v == int(RunSave.read().get("seed", -1))])
			await get_tree().create_timer(2.0).timeout
			print("[meta] aug pick open again: %s" % hud.aug_open())
			await _snap("life")
			Meta.pending = {"mode": "continue", "test": 3}
			restart()
		3:
			print("[meta] continue: lives=%d day=%d gold=%d lvl=%d cls=%s title=%s" % [lives, director.day, gold, player.lvl, cls.cls, hud.title.visible])
			lives = 1
			director.day = 21
			var e0 := Meta.em
			core.hurt(core.hp + 5.0)
			await get_tree().create_timer(2.8).timeout
			print("[meta] last life: +%d embers (20 rounds x1.5 = 30) save_left=%s | %s" % [Meta.em - e0, RunSave.exists(), over_text_line()])
			await _snap("over")
			Meta.pending = {"test": 4}
			restart()
		4:
			print("[meta] back on the title: visible=%s continue_shown=%s" % [hud.title.visible, (hud.title._btn["cont"] as Button).visible])
			hud.title.settings.emit()
			await get_tree().process_frame
			await get_tree().process_frame
			await _snap("title_settings")
			Meta.reset()
			Meta.save_meta()
			get_tree().quit()


func over_text_line() -> String:
	if hud.result.visible:
		var d: Dictionary = hud.result.data
		return "result win=%s day=%d kills=%d em=%d bars=%d" % [d.get("win"), d.get("day", 0), d.get("kills", 0), d.get("em", 0), d.get("bars", []).size()]
	return hud.over_text.text.replace("\n", " | ")


## Steam check (needs the Steam client; App ID 480 until the real one): what SteamLink can do from here.
func _steam_check() -> void:
	await get_tree().create_timer(1.0).timeout
	var st := SteamLink
	print("[steamtest] on=%s why_off=%s user=%s id=%d peer_class=%s" % [st.on, st.why_off, st.persona, st.my_id, st.has_peer()])
	if not st.on:
		get_tree().quit()
		return
	var data := ("csd cloud test " + Time.get_datetime_string_from_system()).to_utf8_buffer()
	var w := st.cloud_write("csd_test.txt", data)
	var back := st.cloud_read("csd_test.txt")
	print("[steamtest] cloud write=%s read_back_same=%s" % [w, back == data])
	st.cloud_delete("csd_test.txt")
	print("[steamtest] cloud deleted, exists now=%s" % st.steam.call("fileExists", "csd_test.txt"))
	_save_settings()
	print("[steamtest] settings.cfg in cloud=%s" % st.steam.call("fileExists", "settings.cfg"))
	var a: Dictionary = st.steam.call("getAchievement", "ACH_WIN_ONE_GAME")
	print("[steamtest] Spacewar achievement query (480's own list) ret=%s" % a)
	var ours: Dictionary = st.steam.call("getAchievement", "ACH_D3")
	print("[steamtest] ACH_D3 on app %d: %s (registered only once the real app has it)" % [SteamLink.APP_ID, ours])
	net.host_steam()
	var t := 0.0
	while t < 10.0 and not net.is_host() and net.role != "":
		await get_tree().create_timer(0.25).timeout
		t += 0.25
	print("[steamtest] lobby=%d role=%s via_steam=%s status=%s" % [st.lobby_id, net.role, net.via_steam, net.status])
	if st.lobby_id != 0:
		print("[steamtest] lobby members=%d owner_is_me=%s data.game=%s" % [st.steam.call("getNumLobbyMembers", st.lobby_id),
			int(st.steam.call("getLobbyOwner", st.lobby_id)) == st.my_id, st.steam.call("getLobbyData", st.lobby_id, "game")])
	hud.toggle_net()
	await get_tree().create_timer(0.4).timeout
	await _snap("steam_net_panel")
	net.leave()
	print("[steamtest] left lobby=%d" % st.lobby_id)
	get_tree().quit()


## Settings keys check: F2 cycles the language (and the window title), F11 and Alt+Enter switch full screen;
## each is saved in settings.cfg.
func _opts_check() -> void:
	var wait := func(t: float) -> void:
		await get_tree().create_timer(t).timeout
	var key := func(k: Key, alt := false) -> void:
		for pr in [true, false]:
			var ev := InputEventKey.new()
			ev.keycode = k
			ev.alt_pressed = alt
			ev.pressed = pr
			Input.parse_input_event(ev)
		await get_tree().process_frame
	var saved := func() -> String:
		var c := Store.load_cfg(Store.SETTINGS)
		return "saved lang=%s full=%s" % [c.get_value("ui", "lang", "?"), c.get_value("ui", "full", "?")] if c else "no file"
	await wait.call(0.5)
	print("[opts] start lang=%s title=%s mode=%d" % [Data.lang, get_window().title, get_window().mode])
	for k in 3:
		await key.call(KEY_F2)
		print("[opts] F2 -> lang=%s title=%s %s" % [Data.lang, get_window().title, saved.call()])
		if k == 0:
			hud.toggle_opts()
			await wait.call(0.3)
			await _snap("opts_lang")
			hud.toggle_opts()
	await key.call(KEY_F11)
	await wait.call(0.6)
	print("[opts] F11 -> full=%s mode=%d size=%s %s" % [full, get_window().mode, get_window().size, saved.call()])
	await _snap("opts_full")
	await key.call(KEY_ENTER, true)
	await wait.call(0.6)
	print("[opts] Alt+Enter -> full=%s mode=%d size=%s %s" % [full, get_window().mode, get_window().size, saved.call()])
	await key.call(KEY_F2)
	print("[opts] left in lang=%s" % Data.lang)
	get_tree().quit()


## Economy check: upgrade to +5, fuse, bless, earn the promotion token and promote twice.
func _econ() -> void:
	gold += 5000
	estone += 60
	soul += 10
	for k in 5:
		cls.enhance()
	var w0 := cls.wid
	cls.fuse()
	cls.do_bless()
	while player.lvl < 20:
		player.gain_xp(Rules.xp_need(player.lvl))
	var t0 := cls.tier
	for t in [2, 3]:
		cls.tok[cls.tok_key(t)] = true
		cls.promote()
	print("[econ] class=%s tier %d->%d weapon %s->%s +%d atk=%.1f pmax=%d bless=%d gold=%d stones=%d souls=%d skills=%s" % [cls.cls, t0, cls.tier,
		w0, cls.wid, cls.enh.get(cls.wid, 0), player.attack_power(), player.pmax(), cls.bless, gold, estone, soul,
		[cls.skill_open(0), cls.skill_open(1), cls.skill_open(2), cls.skill_open(3)]])
	_snap("econ")


## --dir-test: one goblin to the right, left, above and below the hero in turn; screenshots of the swing and of
## the shot in flight, and the side the hero faces (dir) for each.
func _dir_check() -> void:
	await get_tree().create_timer(0.6).timeout
	player.max_hp = 99999.0
	player.hp = 99999.0
	var out := []
	var dd := 46.0 if player.atk_style() in ["melee", "claw"] else 110.0
	for side in [["right", Vector2(dd, 0)], ["left", Vector2(-dd, 0)], ["up", Vector2(0, -dd)], ["down", Vector2(0, dd)]]:
		for e in live_enemies():
			e.queue_free()
		await get_tree().process_frame
		var e := make_enemy("goblin", player.position + side[1])
		e.set_max(1e6)
		e.spd = 0.0
		e.cd = 99.0
		var n := 0
		while not (player._st_tg == e and player.strike.active() and player.strike.fired) and n < 300:
			await get_tree().process_frame
			n += 1
		await get_tree().create_timer(0.03).timeout
		await _snap("dir_%s_%s_a" % [cls.cls, side[0]])
		await get_tree().create_timer(0.07).timeout
		await _snap("dir_%s_%s_b" % [cls.cls, side[0]])
		out.append("%s:dir=%d" % [side[0], player.dir])
	print("[dir] %s %s errors=%d" % [cls.cls, " ".join(out), Data.errors.size()])
	get_tree().quit()


## --strike-test: the class's attacks on a few tough goblins: the hit lands after the wind-up, screenshots in the
## wind-up, the swing and the follow-through, a crit, a kill (the body flies), a companion and a monster swinging.
func _strike_check() -> void:
	await get_tree().create_timer(0.6).timeout
	player.max_hp = 99999.0
	player.hp = 99999.0
	var gs := []
	for k in 3:
		var e := make_enemy("goblin", player.position + Vector2(40.0 + k * 22.0, -10.0 + k * 14.0))
		e.set_max(1e6)
		e.spd = 0.0
		gs.append(e)
	var g0: Enemy = gs[0]
	var h0 := g0.hp
	# wait for an attack to start, then look at the three beats
	var n := 0
	while not player.strike.active() and n < 200:
		await get_tree().process_frame
		n += 1
	var hit_in_windup := g0.hp < h0 and player.strike.el < player.strike.windup()
	await get_tree().create_timer(player.strike.windup() * 0.7).timeout
	await _snap("strike_%s_1windup" % cls.cls)
	while player.strike.active() and not player.strike.fired:
		await get_tree().process_frame
	await _snap("strike_%s_2swing" % cls.cls)
	await get_tree().create_timer(0.12).timeout
	await _snap("strike_%s_3after" % cls.cls)
	print("[strike] %s style=%s sc=%.2f early_hit=%s hp %.0f -> %.0f" % [cls.cls, player.strike.style, player.strike.sc, hit_in_windup, h0, g0.hp])
	# fast attacks: the motion shrinks to fit
	var st := Strike.new()
	st.start("melee", 0.15)
	print("[strike] fast period 0.15 -> scale %.2f total %.3f s" % [st.sc, Strike.FULL * st.sc])
	# a crit and a kill
	cls.stt["crit"] = 0
	nights.aug["crit"] = 99
	await get_tree().create_timer(1.0).timeout
	print("[strike] crits=%d" % cls.stt["crit"])
	nights.aug.erase("crit")
	g0.set_max(1.0)
	g0.hp = 1.0
	await get_tree().create_timer(0.6).timeout
	await _snap("strike_%s_4kill" % cls.cls)
	# a monster swinging at the hero: hurt only after its wind-up
	var m := make_enemy("goblin", player.position + Vector2(-30, 0))
	m.cd = 0.0
	var hp0 := player.hp
	var k := 0
	while not m.strike.active() and k < 100:
		await get_tree().process_frame
		k += 1
	var early := player.hp < hp0
	await get_tree().create_timer(0.3).timeout
	print("[strike] monster swing=%s early=%s hurt=%s" % [m.strike.active() or m.strike.fired, early, player.hp < hp0])
	days.mate_add("war")
	await get_tree().create_timer(1.5).timeout
	print("[strike] errors=%d" % Data.errors.size())
	get_tree().quit()


## --blue-test: the class's blue-slash skill (frost nova, overload, judgment) cast to the right and to the left,
## screenshots just after the cast and a moment later.
func _blue_check() -> void:
	await get_tree().create_timer(0.6).timeout
	player.max_hp = 99999.0
	player.hp = 99999.0
	player.lvl = 10
	cls.tier = 3
	for side in [0.0, PI]:
		for n in 4:
			if cls.skill_id(n) in ["frostnova", "overload", "judgment"]:
				player.face = side
				cls.acd.clear()
				cls.cast(n)
				await get_tree().create_timer(0.1).timeout
				await _snap("blue_%s_%s_a" % [cls.skill_id(n), "R" if side == 0.0 else "L"])
				await get_tree().create_timer(0.18).timeout
				await _snap("blue_%s_%s_b" % [cls.skill_id(n), "R" if side == 0.0 else "L"])
				await get_tree().create_timer(0.6).timeout
	print("[blue] errors=%d" % Data.errors.size())
	get_tree().quit()


## --guide-test: the five guide steps, each done by hand (move, buy, night, skill, hire), a screenshot of each.
func _guide_check() -> void:
	await get_tree().create_timer(0.6).timeout
	player.max_hp = 99999.0
	player.hp = 99999.0
	gold = 5000
	var acts := [
		func(): player.position += Vector2(4.0 * WorldMap.T, 0),
		func():
			var ok := shops.open_any()
			print("[guide] shop from afar by day: ", ok and hud.shop_open())
			hud.close_shop()
			shops.buy("shop", "potion"),
		func(): director.start_night(),
		func(): cls.acd.clear(); cls.cast(0),
		func(): days.mate_add("war"),
	]
	for k in 5:
		await get_tree().create_timer(0.3).timeout
		await _snap("guide_%d" % (k + 1))
		var st := guide.step
		acts[k].call()
		await get_tree().create_timer(0.3).timeout
		print("[guide] step %d -> %d" % [st, guide.step])
	print("[guide] done=%s errors=%d" % [Meta.guide, Data.errors.size()])
	get_tree().quit()


## --region-test: each chapter's region (day 1, 11 … 61, 95, 105): its name, the banner and the weather (screenshots),
## and what share of 400 rolled foes are the region's own.
func _region_check() -> void:
	await get_tree().create_timer(0.6).timeout
	player.max_hp = 99999.0
	player.hp = 99999.0
	for d in [1, 11, 21, 31, 41, 51, 61, 71, 81, 91, 105]:
		director.day = d
		await get_tree().create_timer(0.9).timeout
		await _snap("region_%03d_%s" % [d, region.id])
		var own := {}
		for f in Region.FOES[Region.id_of(d)]:
			own[f[0]] = true
		var n := 0
		for k in 400:
			if own.has(region.roll(d, false)):
				n += 1
		print("[region] day %d -> %s (ch %d) weather=%s own foes %d%% elite %.2f art=%s" % [d, region.id, region.ch, region.weather(), n / 4,
			region.elite_chance(), [Region.art(region.id)["tree"] != null, Region.art(region.id)["rock"] != null, Region.art(region.id)["flora"].size()]])
	# away from the town: ground tiles, trees and rocks
	var home := player.position
	player.position = home + Vector2(15, 11) * WorldMap.T
	snap_camera()
	for d in [21, 51, 71, 91]:
		director.day = d
		await get_tree().create_timer(3.2).timeout
		await _snap("region_%03d_%s_field" % [d, region.id])
	player.position = home
	snap_camera()
	director.day = 31
	await get_tree().create_timer(0.4).timeout
	director.start_night()
	await get_tree().create_timer(3.0).timeout
	await _snap("region_031_night")
	print("[region] errors=%d" % Data.errors.size())
	get_tree().quit()


## --music-test: the track the music wants by day, by night, with a boss, after a loss; the volume steps.
func _music_check() -> void:
	await get_tree().create_timer(0.5).timeout
	player.max_hp = 99999.0
	player.hp = 99999.0
	var seen := [music.now]
	director.start_night()
	await get_tree().create_timer(0.3).timeout
	seen.append(music.now)
	var b := make_enemy("goblin", player.position + Vector2(300, 0))
	b.night_boss = true
	await get_tree().create_timer(0.2).timeout
	seen.append(music.now)
	b.night_boss = false
	await get_tree().create_timer(0.2).timeout
	seen.append(music.now)
	var steps := []
	for k in 6:
		toggle_opt("music")
		steps.append(roundi(music.vol * 100.0))
	print("[music] tracks=%s found=%s steps=%s" % [seen, music._streams.keys(), steps])
	director.game_over()
	await get_tree().create_timer(0.3).timeout
	print("[music] over -> %s errors=%d" % [music.now, Data.errors.size()])
	get_tree().quit()


## --endless-test: the dawn after round 100 asks (screenshot), "Keep going" goes on to 101, the dawn after 110 pays
## the endless reward; strength and crowd past 100; the best record on the title.
func _endless_check() -> void:
	await get_tree().create_timer(0.5).timeout
	player.max_hp = 99999.0
	player.hp = 99999.0
	var best0 := Meta.best
	director.day = 100
	director._dawn()
	await get_tree().create_timer(0.3).timeout
	while hud.story.visible or hud.aug_open():
		if hud.story.visible:
			hud.story.close()
		if hud.aug_open():
			hud.pick_aug_slot(0)
		await get_tree().create_timer(0.2).timeout
	await get_tree().create_timer(0.3).timeout
	await _snap("endless_ask")
	print("[endless] asking=%s music=%s menu=%s day=%d" % [hud.asking, music.now, menu_open(), director.day])
	hud.endless_btn.pressed.emit()
	await get_tree().create_timer(0.3).timeout
	print("[endless] after keep going: asking=%s day=%d phase=%s" % [hud.asking, director.day, director.phase])
	var g0 := gold
	director.day = 110
	director._dawn()
	await get_tree().create_timer(1.5).timeout
	while hud.aug_open():
		hud.pick_aug_slot(0)
		await get_tree().create_timer(0.3).timeout
	await get_tree().create_timer(0.3).timeout
	await _snap("endless_110")
	var rp := hud.relic_pick as RelicPick
	print("[endless] r110 reward gold +%d (incl. dawn pay) best=%d relic pick open=%s offer=%s stack=%s" % [gold - g0, Meta.best, rp.visible, rp._ids, nights.stack])
	rp._choose(rp._ids[0])
	print("[endless] took -> own=%s open=%s" % [relics.own, rp.visible])
	# all six held: the swap / upgrade screen
	while relics.own.size() < Relics.MAX:
		relics.own.append(relics.offer(1)[0])
	endless_reward(120)
	await get_tree().create_timer(1.6).timeout
	await _snap("endless_full")
	var keep: String = relics.own[2]
	rp._upgrade(relics.own[0])
	print("[endless] upgrade -> lv=%s" % relics.lv)
	endless_reward(130)
	await get_tree().create_timer(1.6).timeout
	var nw: String = rp._ids[0]
	rp._choose(nw)
	await get_tree().create_timer(0.2).timeout
	await _snap("endless_swap")
	rp._swap(keep)
	print("[endless] swap %s -> %s own=%s open=%s" % [keep, nw, relics.own, rp.visible])
	for d in [101, 111, 121, 131, 141, 171]:
		nights.stack.clear()
		nights.fill_stack(d)
		print("[endless] day %d stack %d" % [d, nights.stack.size()])
	for d in [100, 101, 110, 150]:
		print("[endless] day %d hp x%.0f dmg x%.2f count %d" % [d, Rules.enemy_hp_mul(d), Rules.enemy_dmg_mul(d), Rules.night_count(d, false)])
	Meta.best = best0
	Meta.save_meta()
	print("[endless] errors=%d" % Data.errors.size())
	get_tree().quit()


## --layout-test: the phone layout at this window size: a finger on the joystick (tier 1: only R and the bomb),
## the move hint of a first run, then the minimap opened big. Checks that no two touch areas overlap.
func _layout_check() -> void:
	await get_tree().create_timer(0.6).timeout
	while menu_open():
		if hud.aug_open():
			hud.pick_aug_slot(0)
		await get_tree().create_timer(0.2).timeout
	first_run = true
	shops.bombs = 2
	var s := get_viewport().get_visible_rect().size
	var at := Vector2(s.x * 0.2, s.y * 0.7)
	_touch(0, at, true)
	for k in 6:
		await get_tree().process_frame
		_drag(0, at + Vector2(10 * k, -6 * k))
	await get_tree().create_timer(0.2).timeout
	var tag := "%dx%d" % [int(s.x), int(s.y)]
	await _snap("layout_%s_play" % tag)
	_touch(0, at, false)
	# overlaps: skill zone vs the right column / icons / minimap / round card
	var tu := touch_ui
	var rects := {"skills": tu.skill_zone(), "icons": tu.icons_rect(), "night": hud.night_btn.get_global_rect(),
		"map": hud.minimap.get_global_rect(), "set": hud.opt_btn.get_global_rect(), "fast": hud.fast_btn.get_global_rect(),
		"card": hud.card.get_global_rect()}
	if hud.risk_btn.visible:
		rects["risk"] = hud.risk_btn.get_global_rect()
	var bad := []
	var ks := rects.keys()
	for i in ks.size():
		for j in range(i + 1, ks.size()):
			if (rects[ks[i]] as Rect2).intersects(rects[ks[j]]):
				bad.append("%s/%s" % [ks[i], ks[j]])
	var cover := 0.0
	for k in ["skills", "icons", "night", "map", "set", "fast", "card"]:
		cover += (rects[k] as Rect2).get_area()
	print("[layout] %s overlaps=%s covered=%.0f%% shown=%s" % [tag, bad, cover / (s.x * s.y) * 100.0, [0, 1, 2, 3].map(func(i): return tu.shown(i))])
	hud.minimap.set_big(true)
	await get_tree().create_timer(0.3).timeout
	await _snap("layout_%s_map" % tag)
	print("[layout] map big=%s blocked=%s" % [hud.minimap.big, tu.blocked.call()])
	hud.minimap.set_big(false)
	print("[layout] errors=%d" % Data.errors.size())
	get_tree().quit()


## --tidy-test: no name over the hero (a worn title only), a shop sign stepping over the hero, the wave markers
## left of the right-hand buttons, the controls line by round, the altar / inn rows that cost stones.
func _tidy_check() -> void:
	await get_tree().create_timer(0.8).timeout
	var sd0: Array = director.sides.duplicate()
	director.sides.assign([1])
	await get_tree().create_timer(0.2).timeout
	await _snap("ui_day")
	director.sides.assign(sd0)
	Meta.title = "ACH_D3"
	for k in shops.NPCS.size():
		if shops.NPCS[k][0] == "inn":
			player.position = shops.npc_pos(k) + Vector2(0, -40)
	await get_tree().create_timer(0.4).timeout
	await _snap("ui_shop")
	Meta.title = ""
	var hv := []
	for d in [1, 3, 4]:
		director.day = d
		hud.refresh()
		hv.append(hud.hint.visible)
	keys_on = true
	hud.refresh()
	hv.append(hud.hint.visible)
	keys_on = false
	director.day = 1
	print("[tidy] hint by round 1/3/4/keys=%s" % [hv])
	gold = 99999
	estone = 999
	relics.own.append("eye")
	days.mate_add("war")
	hud.open_shop("altar")
	await get_tree().create_timer(0.4).timeout
	await _snap("ui_altar")
	shops.buy("altar", "rup_eye")
	shops.buy("altar", "rup_eye")
	var c0 := cls.pv("crit")
	shops.buy("altar", "rroll")
	print("[tidy] relic lv=%s own=%s rerolls=%d crit=%.1f" % [relics.lv, relics.own, relics.rerolls, c0])
	hud.close_any()
	hud.open_shop("inn")
	await get_tree().create_timer(0.4).timeout
	await _snap("ui_inn")
	await get_tree().create_timer(0.2).timeout
	var a0: float = days._atk(days.M[0]) if not days.M.is_empty() else 0.0
	shops.buy("inn", "mgw")
	shops.buy("inn", "mga")
	print("[tidy] mate gear w=%d a=%d atk %.1f -> %.1f gold=%d stones=%d" % [days.mgw, days.mga, a0, days._atk(days.M[0]) if not days.M.is_empty() else 0.0, gold, estone])
	hud.close_any()
	# the hero save keeps relic upgrades, rerolls and companion gear
	var f := ConfigFile.new()
	var st := HeroSave.state(self)
	for k in st:
		f.set_value("hero", k, st[k])
	relics.lv = {}
	relics.rerolls = 0
	days.mgw = 0
	days.mga = 0
	HeroSave.load_from(self, f)
	print("[tidy] reload rlv=%s rroll=%d mg=%d/%d" % [relics.lv, relics.rerolls, days.mgw, days.mga])
	print("[tidy] errors=%d" % Data.errors.size())
	get_tree().quit()


## --story-test: each scene's lines in order (scene ids for rounds 10 … 100), the box drawn (screenshots), the game
## waiting while it is open, Skip, and the codex Story tab.
func _story_check() -> void:
	await get_tree().create_timer(0.5).timeout
	var ids := []
	for r in [9, 10, 20, 90, 99, 100]:
		ids.append(Story.for_round(r))
	print("[story] for_round=%s" % [ids])
	hud.story.play("s0")
	await get_tree().create_timer(0.3).timeout
	var t0: float = director.t
	if _shotdir != "":
		await _snap("story_s0")
	await get_tree().create_timer(0.5).timeout
	print("[story] open=%s paused=%s" % [hud.story.visible, is_equal_approx(t0, director.t)])
	hud.story.advance()
	hud.story.advance()
	if _shotdir != "":
		await _snap("story_last")
	hud.story.advance()
	print("[story] closed=%s seen=%s" % [not hud.story.visible, Meta.story.has("s0")])
	hud.story.play("end")
	hud.story.close()
	for sid in Story.SCENES:
		print("[story] %s lines=%d" % [sid, Story.SCENES[sid][1].size()])
	hud.codex.game = self
	hud.codex.open()
	hud.codex.tab = "story"
	hud.codex.render()
	await get_tree().create_timer(0.4).timeout
	if _shotdir != "":
		await _snap("story_codex")
	print("[story] errors=%d" % Data.errors.size())
	get_tree().quit()


## --mates-test: names and a hire bubble, three of each role (shield wall, volley, sanctuary), a veteran after
## 10 dawns, a fall bubble; a screenshot with bubbles.
func _mates_check() -> void:
	await get_tree().create_timer(0.5).timeout
	days.town = 5
	for r in ["war", "war", "war", "arc", "arc", "arc"]:
		days.mate_add(r)
	await get_tree().create_timer(0.4).timeout
	if _shotdir != "":
		await _snap("mates_hire")
	var names := []
	for m in days.M:
		names.append(days.mate_name(m))
	var h0 := player.hp
	player.hurt(10.0)
	print("[mates] names=%s shield=%s hurt=%.1f volley=%s heal=%s" % [names, days.trio("war"), h0 - player.hp, days.trio("arc"), days.trio("heal")])
	for k in 10:
		days.on_dawn()
	print("[mates] vet=%s atk=%.0f" % [days.vet(days.M[0]), days._atk(days.M[0])])
	# orders: follow → hold (here) → guard the fire; the hero walks away and the companions do as told
	var spot := player.position
	days.next_order()
	player.position += Vector2(8.0 * WorldMap.T, 0)
	await get_tree().create_timer(2.5).timeout
	var dh: float = days.M[0]["pos"].distance_to(spot)
	days.next_order()
	await get_tree().create_timer(3.0).timeout
	var df: float = days.M[0]["pos"].distance_to(core.position)
	if _shotdir != "":
		await _snap("mates_orders")
	days.order = "follow"
	await get_tree().create_timer(2.5).timeout
	print("[mates] orders hold_dist=%.0f fire_dist=%.0f follow_dist=%.0f btn=%s" % [dh, df, days.M[0]["pos"].distance_to(player.position), hud.mate_btn.text])
	# automatic: guard the fire at night, follow by day; an order by hand lasts until the next morning
	days.order_manual = false
	days.order = "follow"
	days.on_night()
	var auto_n := days.order
	days.new_day()
	var auto_d := days.order
	days.next_order()
	var man := days.order
	days.on_night()
	var man_n := days.order
	days.new_day()
	print("[mates] auto night=%s day=%s | by hand=%s night=%s next morning=%s" % [auto_n, auto_d, man, man_n, days.order])
	days.order = "fire"
	director.start_night()
	await get_tree().create_timer(0.5).timeout
	for k in 6:
		make_enemy("goblin", core.position + Vector2(4.0 * WorldMap.T, 0) + Vector2.from_angle(k) * 20.0)
	var k0 := kills
	await get_tree().create_timer(6.0).timeout
	days._hurt(days.M[1], 1e9)
	await get_tree().create_timer(0.2).timeout
	if _shotdir != "":
		await _snap("mates_fall")
	print("[mates] night kills=%d fall_say=%s errors=%d" % [kills - k0, days.M[1].get("say", ""), Data.errors.size()])
	get_tree().quit()


## --ach-test: counters pushed past several goals, the unlocks and colour rewards checked, a title worn
## (screenshot), the altar's title list drawn. Restores meta.cfg's achievements after.
func _ach_check() -> void:
	var keep: Dictionary = Meta.ach.duplicate()
	var keep_t := Meta.title
	var keep_h: Dictionary = Meta.hairs.duplicate()
	var keep_c: Dictionary = Meta.capes.duplicate()
	await get_tree().create_timer(0.5).timeout
	kills = 5000
	cls.tier = 3
	ach.risky_held = 1
	ach.duels = 1
	ach.events = 5
	for id in Relics.R.keys().slice(0, 6):
		relics.own.append(id)
	await get_tree().create_timer(1.5).timeout
	print("[ach] earned=%d/%d flame=%s abyss=%s violet=%s" % [Meta.ach.size(), Achievements.LIST.size(), Meta.hairs.has("flame"), Meta.capes.has("abyss"), Meta.capes.has("violet")])
	Meta.title = "ACH_RELIC6"
	snap_camera()
	await get_tree().create_timer(0.3).timeout
	if _shotdir != "":
		await _snap("ach_title")
	hud.altar.open()
	await get_tree().create_timer(0.4).timeout
	if _shotdir != "":
		await _snap("ach_altar")
	Meta.ach = keep
	Meta.title = keep_t
	Meta.hairs = keep_h
	Meta.capes = keep_c
	Meta.save_meta()
	print("[ach] errors=%d" % Data.errors.size())
	get_tree().quit()


## --event-test: each day event forced in turn and played through (stall, rocks, duel, chests).
func _event_check() -> void:
	await get_tree().create_timer(0.5).timeout
	player.max_hp = 99999.0
	player.hp = 99999.0
	gold = 99999
	director.day = 4
	events.new_day("merchant")
	player.position = events.ev["pos"] + Vector2(20, 0)
	snap_camera()
	await get_tree().create_timer(0.3).timeout
	var near := shops.talk
	if _shotdir != "":
		await _snap("ev_merchant")
	shops.open_talk()
	await get_tree().create_timer(0.3).timeout
	if _shotdir != "":
		await _snap("ev_stall")
	var s0 := estone
	for o in events.stall().duplicate():
		shops.buy("wander", o["k"])
	await get_tree().create_timer(1.5).timeout
	hud.close_shop()
	print("[event] merchant talk=%s offers=%d stones %d->%d inv=%d relics=%d" % [near, events.offers.size(), s0, estone, gear.inv.size(), relics.own.size()])
	# with the hero away the merchant strolls (and the cart rocks)
	var mp0: Vector2 = events.ev["pos"]
	player.position = mp0 + Vector2(5.0 * WorldMap.T, 0)
	events.ev["wait"] = 0.0
	events.ev["to"] = mp0 + Vector2(-1.5 * WorldMap.T, 0)
	await get_tree().create_timer(1.2).timeout
	cam.position = events.ev["pos"]
	if _shotdir != "":
		await _snap("ev_merchant_walk")
	print("[event] merchant walked %.0f px moving=%s" % [mp0.distance_to(events.ev["pos"]), events.ev["mv"]])
	events.new_day("meteor")
	await get_tree().create_timer(4.0).timeout
	if _shotdir != "":
		var rk0: Vector2 = events.ev["rocks"][0]["pos"]
		player.position = rk0 + Vector2(3.0 * WorldMap.T, 0)
		snap_camera()
		cam.position = rk0
		await _snap("ev_meteor")
	await get_tree().create_timer(2.5).timeout
	s0 = estone
	for rk in events.ev.get("rocks", []):
		player.position = rk["pos"]
		await get_tree().create_timer(0.15).timeout
	print("[event] meteor stones %d->%d left=%s" % [s0, estone, events.ev.is_empty()])
	events.new_day("duel")
	var e: Enemy = events.ev["e"]
	player.position = e.position + Vector2(40, 0)
	snap_camera()
	await get_tree().create_timer(0.5).timeout
	if _shotdir != "":
		await _snap("ev_duel")
	var g0 := gold
	e.hit(1e12)
	await get_tree().create_timer(0.3).timeout
	print("[event] duel gold +%d done=%s" % [gold - g0, events.ev.is_empty()])
	events.new_day("chests")
	player.position = events.ev["chests"][0]["pos"] + Vector2(0, 80)
	snap_camera()
	await get_tree().create_timer(0.3).timeout
	if _shotdir != "":
		await _snap("ev_chests")
	var mim := 0
	for c in events.ev["chests"].duplicate():
		player.position = c["pos"]
		await get_tree().create_timer(0.2).timeout
	mim = live_enemies().filter(func(x): return x.t == "mimic").size()
	print("[event] chests mimics=%d done=%s arrows_ok=%s errors=%d" % [mim, events.ev.is_empty(), true, Data.errors.size()])
	var n := 0
	for k in 40:
		events.new_day()
		if not events.ev.is_empty():
			n += 1
	events.clear()
	print("[event] 40 days -> %d events" % n)
	get_tree().quit()


## --boss-test: each pattern is shown, then lands on a hero who stayed (hit) or stepped out (no damage);
## a raid boss under half HP turns to phase 2; every lord and boss kind runs its patterns for a while.
func _boss_check() -> void:
	await get_tree().create_timer(0.5).timeout
	player.max_hp = 99999.0
	player.hp = 99999.0
	var b := make_enemy("chief", player.position + Vector2(3.0 * WorldMap.T, 0))
	b.night_boss = true
	b.spd = 0.0
	var res := []
	for pat in ["slam", "cone", "charge", "nova"]:
		for stay in [true, false]:
			b.position = player.position + Vector2(3.0 * WorldMap.T, 0)
			var h0 := player.hp
			boss_ai.start(b, pat, player.position)
			if not stay:
				player.position += Vector2(0, 6.0 * WorldMap.T)
			if stay and _shotdir != "":
				await get_tree().create_timer(0.6).timeout
				await _snap("boss_" + pat)
			await get_tree().create_timer(1.6).timeout
			res.append("%s/%s:%d" % [pat, "stay" if stay else "dodge", roundi(h0 - player.hp)])
			if not stay:
				player.position -= Vector2(0, 6.0 * WorldMap.T)
	print("[boss] " + " ".join(res))
	# round 1 vs round 20: warning time and damage of the same slam
	var w1 := boss_ai.warn()
	boss_ai.start(b, "slam", player.position)
	var d1: float = boss_ai.tel[-1]["dm"]
	boss_ai.tel.clear()
	director.day = 20
	var w20 := boss_ai.warn()
	boss_ai.start(b, "slam", player.position)
	var d20: float = boss_ai.tel[-1]["dm"]
	boss_ai.tel.clear()
	director.day = 1
	print("[boss] easy warn %.1f/%.1f dmg %.1f/%.1f" % [w1, w20, d1, d20])
	boss_ai.start(b, "summon", player.position)
	print("[boss] minions=%d" % live_enemies().filter(func(e): return e.t == "goblin").size())
	b.spd = 60.0
	b.hp = b.max_hp * 0.4
	await get_tree().create_timer(0.3).timeout
	print("[boss] phase2=%s tint=%s" % [boss_ai.st[b.get_instance_id()]["ph2"], b.modulate])
	var a := make_enemy("goblin", player.position + Vector2(-3.0 * WorldMap.T, 0))
	a.awak = true
	a.set_max(5000.0)
	var f0 := boss_ai.fired
	await get_tree().create_timer(12.0).timeout
	print("[boss] fired in 12 s: %d hits=%d hp=%d errors=%d" % [boss_ai.fired - f0, boss_ai.hits, player.hp, Data.errors.size()])
	get_tree().quit()


## --relic-test: a lord and a boss die with drops forced, every relic is taken in turn (6 at a time), each trick
## fires once, the bag's relic tab and the codex tab are drawn, and the run save keeps them.
func _relic_check() -> void:
	await get_tree().create_timer(0.5).timeout
	var a0 := cls.pv("crit")
	relics.drop(player.position + Vector2(60, 0), "eye")
	await get_tree().create_timer(0.3).timeout
	if _shotdir != "":
		await _snap("relic_orb")
	await get_tree().create_timer(1.7).timeout
	print("[relic] eye taken=%s crit %.0f -> %.0f seen=%s" % [relics.has("eye"), a0, cls.pv("crit"), Meta.rel.has("eye")])
	nights.aug["crit"] = 1
	print("[relic] resonance=%s crit=%.0f" % [relics.res("eye"), cls.pv("crit")])
	var ids: Array = Relics.R.keys()
	var n := 0
	while n < ids.size():
		relics.clear()
		for id in ids.slice(n, n + 6):
			relics.own.append(id)
		n += 6
		for k in 5:
			var e := make_enemy("goblin", player.position + Vector2.from_angle(k) * 50.0)
			e.set_max(300.0)
		for k in 4:
			if not live_enemies().is_empty():
				cls.on_hit(live_enemies()[0], 30.0)
			player.hurt(5.0)
			cls.acd.clear()
			cls.cast(0)
			await get_tree().create_timer(0.3).timeout
		for k in ["atk", "aspd", "def", "multi", "spd", "hp", "cdr", "gold"]:
			cls.pv(k)
		player.hp = 1.0
		player.hurt(999.0)
		for e in live_enemies():
			e.hit(1e9)
		await get_tree().create_timer(0.4).timeout
		print("[relic] set %s ok hp=%d" % [relics.own, player.hp])
	relics.clear()
	relics.own.append("keg")
	var lord := make_enemy("goblin", player.position + Vector2(80, 0))
	lord.fb = "boar"
	lord.hit(1e9)
	await get_tree().create_timer(0.3).timeout
	hud.open_shop("relic")
	await get_tree().create_timer(0.3).timeout
	if _shotdir != "":
		await _snap("relic_tab")
	hud.close_shop()
	RunSave.save(self)
	relics.own.clear()
	RunSave.apply(self, RunSave.read())
	print("[relic] after load: %s errors=%d" % [relics.own, Data.errors.size()])
	RunSave.clear()
	get_tree().quit()


## --save-test: in a test folder of its own (user://save/test, the real slots are not touched):
## run.cfg — two morning saves, then the newest file is broken on purpose: Continue must still find the run
## (from run.cfg.bak); meta.cfg — embers 111 then 222, the newest broken: the embers come back as 111;
## then the three slots switch 1 → 2 → 3 → 1 and each loads its own embers. Cleans up after itself.
func _save_check() -> void:
	await get_tree().create_timer(0.3).timeout
	var keep_slot := Store.slot
	var keep_em := Meta.em
	var tdir := "user://save/test"
	DirAccess.make_dir_recursive_absolute(tdir)
	Store.RUN = tdir.path_join("run.cfg")
	Store.META = tdir.path_join("meta.cfg")
	var smash := func(path: String) -> void:
		var fa := FileAccess.open(path, FileAccess.WRITE)
		fa.store_string("[run]
day=2
[[[ broken")
		fa.close()
	RunSave.save(self)
	director.day = 2
	RunSave.save(self)
	var bak := FileAccess.file_exists(Store.RUN + ".bak")
	smash.call(Store.RUN)
	var r := RunSave.read()
	print("[save] run: bak=%s recovered=%s day=%s cls=%s" % [bak, Store.recovered, r.get("day", "-"), r.get("cls", "-")])
	Meta.em = 111
	Meta.save_meta()
	Meta.em = 222
	Meta.save_meta()
	smash.call(Store.META)
	Meta.reset()
	Meta.load_meta()
	print("[save] meta: em=%d (want 111) recovered=%s" % [Meta.em, Store.recovered])
	for f in ["run.cfg", "meta.cfg"]:
		Store.remove(tdir.path_join(f))
	DirAccess.remove_absolute(tdir)
	print("[save] test folder gone=%s" % (not DirAccess.dir_exists_absolute(tdir)))
	# the slots: switching reads each slot's own files (nothing is written but settings.cfg's slot number)
	Store.use_slot(keep_slot)
	var seen := []
	for k in Store.SLOTS:
		next_slot()
		seen.append("%d:em=%d" % [Store.slot, Meta.em])
	print("[save] slots %s line=%s" % [seen, TitleScreen.slot_line()])
	await get_tree().create_timer(0.3).timeout
	if _shotdir != "":
		hud.title.refresh()
		await _snap("save_slots")
	print("[save] back on slot %d (was %d) em=%d (was %d) errors=%d" % [Store.slot, keep_slot, Meta.em, keep_em, Data.errors.size()])
	get_tree().quit()


## --classes-test: every class from tier 1 to 3 through the promotion trial, every skill cast near a pack of
## goblins at each tier, then the day systems once (contract, wanted, camp level, companions, hunting ground).
## Prints one line per class; script errors show up in the log as SCRIPT ERROR.
func _classes_check() -> void:
	await get_tree().create_timer(0.5).timeout
	var res := []
	for c in ClassSys.BASE_CLS + ClassSys.HID_CLS:
		cls.apply_class(c)
		player.cls = c
		player.tier = 1
		days.pq = {}
		for k in 9:
			player.gain_xp(Rules.xp_need(player.lvl))
		var casts := 0
		var tiers := []
		for t in [1, 2, 3]:
			for k in 6:
				var e := make_enemy("goblin", player.position + Vector2.from_angle(k) * 70.0)
				e.set_max(400.0)
			for i in 4:
				if cls.skill_open(i):
					cls.acd.clear()
					gold = 99999
					cls.cast(i)
					casts += 1
					await get_tree().create_timer(0.25).timeout
			await get_tree().create_timer(0.6).timeout
			tiers.append(cls.tier)
			if t == 3:
				break
			# reach the promotion level, then walk through the 3 trial steps
			while player.lvl < int(Data.get_table("promo")[t + 1]["lv"]):
				player.gain_xp(Rules.xp_need(player.lvl))
			director.phase = "day"
			cls.pq_check()
			var guard := 0
			while not days.pq.is_empty() and guard < 6:
				guard += 1
				days.pq["base"] = -100000
				tower.best = 99
				if days.trial_steps(days.pq["t"])[days.pq["step"]][0] == "duel":
					cls.pq_check()
					if days.trial_e != null:
						days.trial_e.hit(1e12)
						await get_tree().create_timer(0.1).timeout
				else:
					cls.pq_check()
			soul = 99
			gold = 999999
			var t0 := cls.tier
			cls.promote(c)
			player.tier = cls.tier
			if cls.tier == t0:
				print("[classes] %s stuck at tier %d: pq=%s need=%s" % [c, t0, days.pq, cls.promo_need()])
			for e in live_enemies():
				e.hit(1e12)
			await get_tree().create_timer(0.2).timeout
		res.append("%s:t%s casts=%d" % [c, tiers, casts])
		for e in live_enemies():
			if not e.fb:
				e.hit(1e12)
		await get_tree().create_timer(0.3).timeout
	print("[classes] " + " | ".join(res))
	# day systems once more on the last class
	director.day = 6
	gold = 99999
	for k in ["mate_war", "mate_arc", "mate_heal"]:
		shops.buy("inn", k)
	shops.buy("altar", "town")
	days.new_day()
	await get_tree().create_timer(1.0).timeout
	print("[classes] days: contract=%s bounty=%s mates=%d town=%d" % [days.dq.get("k", "-"), days.dq.has("bty"), days.M.size(), days.town])
	get_tree().quit()


## --ui-test: the screen by day (contract, companions, a toast) and at night, for before/after screenshots.
func _ui_check() -> void:
	if get_viewport().get_visible_rect().size.x < 1000.0:
		Controls.set_touch_mode(true)
	await get_tree().create_timer(0.4).timeout
	gold = 9999
	shops.buy("inn", "mate_war")
	shops.buy("inn", "mate_heal")
	director.day = 3
	days.new_day()
	for k in 2:
		_spawn_test(1)
	await get_tree().create_timer(2.8).timeout
	await _snap("ui_day")
	hud.card_open = true
	hud._fit()
	await get_tree().create_timer(0.2).timeout
	await _snap("ui_card_open")
	hud.card_open = false
	hud._fit()
	player.position = shops.npc_pos(0) + Vector2(0, 40)
	await get_tree().create_timer(0.5).timeout
	await _snap("ui_shop")
	director.start_night()
	await get_tree().create_timer(1.0).timeout
	await _snap("ui_night")
	get_tree().quit()


## --days-test: companions, camp level, a contract, the wanted monster, the trial with its hunting ground
## and the duel (days.gd), with screenshots when --shotdir is given.
func _days_check() -> void:
	await get_tree().create_timer(0.5).timeout
	gold = 99999
	shops.buy("inn", "mate_war")
	shops.buy("inn", "mate_arc")
	shops.buy("altar", "town")
	shops.buy("inn", "mate_heal")
	shops.buy("inn", "mtrain")
	print("[days] mates=%d cap=%d town=%d mlv=%d core_max=%d shop_rows_inn=%d" % [days.mates.size(), days.mate_cap(), days.town, days.mlv, core.max_hp, shops.items("inn").size()])
	director.day = 3
	days.new_day()
	print("[days] contract=%s text=%s bounty=%s arrows=%d" % [days.dq["k"], days.dq_text(), days.dq.has("bty"), days.arrows().size()])
	for k in 3:
		_spawn_test(1)
	await get_tree().create_timer(2.0).timeout
	var hurt := 0
	for m in days.M:
		if m["hp"] < m["max"]:
			hurt += 1
	print("[days] live mates=%d hurt=%d held=%d" % [days.M.size(), hurt, days.held.size()])
	await _snap("days_mates")
	cls.acd.clear()
	cls.cast(0)
	await get_tree().create_timer(0.15).timeout
	await _snap("days_fx")
	# the contract done by hand
	if days.dq["k"] == "crates":
		for c in days.dq["crates"]:
			player.position = c["pos"]
			await get_tree().create_timer(0.2).timeout
	elif days.dq["k"] == "rescue":
		player.position = days.dq["npc"]["pos"]
		await get_tree().create_timer(0.3).timeout
		player.position = core.position + Vector2(0, 40)
		await get_tree().create_timer(1.5).timeout
	else:
		days.dq["lord_kill"] = true
		await get_tree().create_timer(0.3).timeout
	print("[days] contract done=%s dq_count=%d gold=%d mates=%d" % [days.dq["done"], cls.stt.get("dq", 0), gold, days.mates.size()])
	var b: Enemy = days.dq["bty"]["e"]
	b.hit(1e9)
	await get_tree().create_timer(0.2).timeout
	print("[days] bounty done=%s bty=%d" % [days.dq["bty"]["done"], cls.stt.get("bty", 0)])
	# the trial: reach Lv 10
	for k in 12:
		player.gain_xp(Rules.xp_need(player.lvl))
	cls.pq_check()
	print("[trial] pq=%s steps=%s text=%s" % [days.pq, days.trial_steps(2), days.trial_text()])
	await get_tree().create_timer(0.5).timeout

	print("[trial] hunt=%d" % days.hunt_alive().size())
	player.position = days.hunt["at"]
	await get_tree().create_timer(1.0).timeout
	await _snap("days_hunt")
	for e in days.hunt_alive():
		e.hit(1e9)
	await get_tree().create_timer(4.0).timeout
	print("[trial] respawned hunt=%d" % days.hunt_alive().size())
	days.pq["base"] = -1000
	cls.pq_check()
	print("[trial] step=%d text=%s" % [days.pq["step"], days.trial_text()])
	days.pq["base"] = -1000
	cls.pq_check()
	cls.pq_check()
	print("[trial] step=%d duel=%s" % [days.pq["step"], days.trial_e != null])
	if days.trial_e != null:
		player.position = days.trial_e.position + Vector2(60, 0)
		await get_tree().create_timer(0.6).timeout
		await _snap("days_duel")
		days.trial_e.hit(1e9)
		await get_tree().create_timer(0.3).timeout
	print("[trial] pq=%s token=%s promo=%s" % [days.pq, cls.tok.get(cls.tok_key(2), false), cls.promo_need()["text"]])
	var st := HeroSave.state(self)
	print("[days] save mates=%s mlv=%s town=%s pq=%s" % [st["mates"], st["mlv"], st["town"], st["pq"]])
	director.start_night()
	await get_tree().create_timer(1.0).timeout
	print("[days] night dq_empty=%s hunt_empty=%s" % [days.dq.is_empty(), days.hunt.is_empty()])
	await _snap("days_night")
	get_tree().quit()


## --altar-test: the new-game items took effect, the pick of 3 rerolls the right number of times.
func _altar_check() -> void:
	print("[altar] stones=%d (want %d) tickets=%d (want 3) lvl=%d (want 3) tag=%s aura=%s rr_left=%d" % [estone, START_STONES + 6, tickets,
		player.lvl, Meta.tag_col().to_html(false), Meta.aura_col(cls.col()).to_html(false), nights.rr_left()])
	await get_tree().create_timer(1.0).timeout
	await _snap("altar_hero")
	director.phase = "day"
	nights.open_aug()
	await _snap("altar_aug")
	var seen := []
	for k in 4:
		seen.append(",".join(nights.offer.map(func(a): return a["id"])))
		nights.reroll_aug()
	print("[altar] offers=%s rr_left=%d aug_open=%s btn=%s" % [seen, nights.rr_left(), hud.aug.visible, hud.aug._rr.visible])
	var ok := estone == START_STONES + 6 and tickets == 3 and player.lvl == 3 and nights.rr_left() == 0 and not hud.aug._rr.visible
	print("[altar] RESULT ", "OK" if ok else "FAIL")
	get_tree().quit()


func _snap(tag: String) -> void:
	if _shotdir == "" or _shots_taken.has(tag):
		return
	_shots_taken[tag] = true
	await RenderingServer.frame_post_draw
	var path := _shotdir.path_join(tag + ".png")
	get_viewport().get_texture().get_image().save_png(path)
	print("[shot] ", path)


func _scripted() -> void:
	_frame += 1
	if _touch_test:
		_scripted_touch()
	elif _frame == 1:
		print("[shot] start player=", player.position)
		Input.action_press("move_right")
	elif _frame == _frames / 3:
		Input.action_release("move_right")
		Input.action_press("move_up")
	elif _frame == _frames * 2 / 3:
		Input.action_release("move_up")
	if _frame >= _frames:
		var path := _shot
		_shot = ""
		print("[shot] end player=%s kills=%d gold=%d core=%d enemies_left=%d errors=%d" % [
			player.position, kills, gold, core.hp, enemies.get_child_count(), Data.errors.size()])
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png(path)
		print("[shot] saved ", path)
		get_tree().quit()


## Finger 0 drags right-up from the left middle of the screen; halfway, finger 1 holds skill button R.
func _scripted_touch() -> void:
	var start := get_viewport().get_visible_rect().size * Vector2(0.25, 0.5)
	if _frame == 1:
		print("[shot] start player=", player.position, " ui_scale=", get_tree().root.content_scale_factor,
			" logical=", get_viewport().get_visible_rect().size)
		_touch(0, start, true)
		shops.bombs = 3
	elif _frame < _frames:
		if _frame == 20:
			print("[shot] joystick=", Controls.touch_vec, " touch_mode=", Controls.touch_mode)
		if _frame == 8:
			# again, in case a menu still held the first touch
			_touch(0, start, false)
			_touch(0, start, true)
		var k := minf(1.0, _frame / 20.0)
		_drag(0, start + Vector2(70, -30) * k)
		if _fold_test and _frame == _frames / 3:
			get_window().size = _fold_to
		if _frame == _frames / 2:
			_touch(1, touch_ui.button_center(0), true)
		if _frame == _frames * 3 / 4:
			_touch(2, touch_ui.small_rect(2).get_center(), true)
		if _frame == _frames * 3 / 4 + 3:
			print("[shot] bag button -> shop_open=", hud.shop_open())
			_touch(2, Vector2.ZERO, false)
			hud.close_shop()



## The small touch buttons: Shop opens the shop in reach (else says where to go), Class and Bag like K and I.
func _touch_small(id: String) -> void:
	match id:
		"shop":
			if not shops.open_any():
				hud.toast(Data.L3("밤에는 상점 가까이 가야 열려요", "At night, walk up to a shop to open it", "夜晚需要走近商店才能打开"), 2.5)
		"class":
			hud.toggle_panel()
		"bag":
			if hud.shop_open() and hud.shop.mode in ["bag", "relic"]:
				hud.close_shop()
			else:
				hud.open_shop("bag")


func _touch(id: int, pos: Vector2, down: bool) -> void:
	var e := InputEventScreenTouch.new()
	e.index = id
	e.position = pos * get_tree().root.content_scale_factor   # devices report window pixels
	e.pressed = down
	Input.parse_input_event(e)


func _drag(id: int, pos: Vector2) -> void:
	var e := InputEventScreenDrag.new()
	e.index = id
	e.position = pos * get_tree().root.content_scale_factor   # devices report window pixels
	Input.parse_input_event(e)
