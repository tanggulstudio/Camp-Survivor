## Net — playing together, after the web Defense build (net.js + dmp.js):
## the host keeps the world (map, monsters, campfire, rounds, buildings, forest lords); each player keeps their
## own class, level, gold, gear, stones and round upgrades. Clients send where they are and the hits they land;
## the host sends the world ten times a second and tells each player about their kills and every round cleared,
## and each player works out their own rewards (dmp.js clientKill / clientDawn).
## With n players the night comes from n sides, each side bringing the whole solo wave (dmp.js dSplitWaves).
## Up to 4 players (net.js MP_MAX). Uses Godot's high-level multiplayer over ENet (port 24680), so it runs in
## the PC build; a page served over https cannot open game sockets, so the web build only explains that.
## With Steam running (SteamLink) the same messages go over SteamMultiplayerPeer through a friends-only Steam lobby
## instead: host_steam() / join_steam(), invites from the Steam overlay, no addresses typed or shown.
## A friend's hero is kept on their device (HeroSave) and comes back the next time they join.
class_name Net
extends Node2D

const PORT := 24680
const MAX := 4
## dmp.js WORLD_AUG: upgrades that change the shared world are the host's
const WORLD_AUG := ["wall", "spike", "core", "coreregen", "deal", "phoenix", "goldfire"]

var game: Node
var role := ""                  # "" · "host" · "client"
var my_name := ""
var my_id := 0
var host_name := ""
var status := ""
var ghosts := {}                # host: peer id -> {name, p, face, dead, hp, max, cls, tier, mv, rp}
var others := {}                # client: peer id -> same, from the host's snapshot
var remote_hitter := 0          # host: the peer whose hit is being applied
var hits_in := 0                # test counters
var kills_out := 0
var kills_in := 0
var snaps := 0
var _peer: MultiplayerPeer
var _eid := 0
var _snap_t := 0.0
var _st_t := 0.0
var _bld_t := 0.0
var _bsig := ""
var _qsig := -1
var _puppets := {}              # client: monster id -> Enemy
var _seq := 0                   # host: snapshot number; client: the newest one applied
var slam_fx := 0                # client: lord slams shown (tests)
var via_steam := false
var _bodies := {}               # host: peer id -> GhostBody (what the monsters chase)


func _ready() -> void:
	multiplayer.peer_connected.connect(_on_peer_in)
	multiplayer.peer_disconnected.connect(_on_peer_out)
	multiplayer.connected_to_server.connect(_on_joined)
	multiplayer.connection_failed.connect(func(): _fail(Data.L3("연결하지 못했어요. 주소와 방이 열려 있는지 확인해 주세요", "Could not connect. Check the address and that the room is open", "无法连接。请确认地址和房间是否开着")))
	multiplayer.server_disconnected.connect(_on_host_gone)
	SteamLink.lobby_ready.connect(_on_lobby_ready)
	SteamLink.lobby_entered.connect(_on_lobby_entered)
	SteamLink.lobby_failed.connect(func(why): _fail(Data.L3("Steam 방을 열지 못했어요 (%s)", "Could not use the Steam lobby (%s)", "无法使用Steam房间（%s）") % why))


static func supported() -> bool:
	return not OS.has_feature("web") and ClassDB.class_exists("ENetMultiplayerPeer")


## Steam lobbies instead of addresses: Steam is up and GodotSteam has its multiplayer peer.
static func steam_ready() -> bool:
	return SteamLink.on and SteamLink.has_peer()


func active() -> bool:
	return role != ""


func is_host() -> bool:
	return role == "host"


func is_client() -> bool:
	return role == "client"


## dPlayers: 1 + connected friends, at most 4 (host side).
func players() -> int:
	return clampi(1 + ghosts.size(), 1, MAX) if is_host() else 1


func names() -> Array[String]:
	var a: Array[String] = []
	if is_host():
		a.append(my_name + Data.L3(" (호스트)", " (host)", "（房主）"))
		for id in ghosts:
			a.append(ghosts[id]["name"])
	elif is_client():
		a.append(host_name + Data.L3(" (호스트)", " (host)", "（房主）"))
		for id in others:
			if id != 1:
				a.append(others[id]["name"])
		a.append(my_name)
	return a


# ---------- opening and closing ----------

func host_game(nm: String) -> void:
	if active() or not supported():
		return
	my_name = _clean_name(nm)
	var p: MultiplayerPeer = ClassDB.instantiate("ENetMultiplayerPeer")
	var err: int = p.call("create_server", PORT, MAX - 1)
	if err != OK:
		status = Data.L3("방을 열지 못했어요 (포트 %d가 쓰이는 중일 수 있어요)", "Could not open a room (port %d may be in use)", "无法开房（端口 %d 可能被占用）") % PORT
		return
	_peer = p
	multiplayer.multiplayer_peer = p
	role = "host"
	my_id = 1
	status = Data.L3("방을 열었어요. 친구가 이 PC의 주소로 참가하면 돼요 (최대 %d명)", "Room open. Friends join with this PC's address (up to %d players)", "房间已开。朋友用这台电脑的地址加入即可（最多 %d 人）") % MAX
	if game.fast:
		game.toggle_fast()
	game.toast(status, 3.0)


## Steam: a friends-only lobby, then the invite overlay. The game itself runs over SteamMultiplayerPeer.
func host_steam() -> void:
	if active() or not steam_ready():
		return
	my_name = _clean_name(SteamLink.persona)
	role = "opening"
	status = Data.L3("Steam 방을 여는 중…", "Opening a Steam lobby...", "正在创建Steam房间……")
	SteamLink.host_lobby()


func _on_lobby_ready(_lobby: int) -> void:
	if role != "opening":
		return
	var p: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: int = p.call("create_host", 0)
	if err != OK:
		_fail(Data.L3("Steam 방을 열지 못했어요", "Could not open a Steam room", "无法创建Steam房间"))
		SteamLink.leave_lobby()
		return
	_peer = p
	multiplayer.multiplayer_peer = p
	role = "host"
	via_steam = true
	my_id = 1
	status = Data.L3("Steam 방을 열었어요. 친구를 초대해 주세요 (최대 %d명)", "Steam lobby open. Invite your friends (up to %d players)", "Steam房间已开。请邀请好友（最多 %d 人）") % MAX
	if game.fast:
		game.toggle_fast()
	game.toast(status, 3.0)
	SteamLink.invite_overlay()


## An invite accepted, "Join game" in the friends list, or +connect_lobby at start.
func join_steam(lobby: int) -> void:
	if active() or not steam_ready():
		return
	my_name = _clean_name(SteamLink.persona)
	role = "joining"
	status = Data.L3("Steam 방에 들어가는 중…", "Joining the Steam lobby...", "正在加入Steam房间……")
	SteamLink.join_lobby(lobby)


func _on_lobby_entered(_lobby: int, owner: int) -> void:
	if is_host() or is_client() or not steam_ready():
		return
	my_name = _clean_name(SteamLink.persona)
	var p: MultiplayerPeer = ClassDB.instantiate("SteamMultiplayerPeer")
	var err: int = p.call("create_client", owner, 0)
	if err != OK:
		_fail(Data.L3("Steam 방에 들어가지 못했어요", "Could not join the Steam room", "无法加入Steam房间"))
		SteamLink.leave_lobby()
		return
	_peer = p
	multiplayer.multiplayer_peer = p
	role = "joining"
	via_steam = true


func join(addr: String, nm: String) -> void:
	if active() or not supported():
		return
	my_name = _clean_name(nm)
	var p: MultiplayerPeer = ClassDB.instantiate("ENetMultiplayerPeer")
	var err: int = p.call("create_client", addr.strip_edges() if addr.strip_edges() != "" else "127.0.0.1", PORT)
	if err != OK:
		status = Data.L3("참가하지 못했어요", "Could not join", "无法加入")
		return
	_peer = p
	multiplayer.multiplayer_peer = p
	role = "joining"
	status = Data.L3("연결하는 중…", "Connecting...", "正在连接……")


func leave(silent := false) -> void:
	var was_client := is_client() or role == "joining"
	if is_client():
		game.save_hero()
	if via_steam:
		SteamLink.leave_lobby()
		via_steam = false
	if _peer:
		_peer.close()
	multiplayer.multiplayer_peer = null
	_peer = null
	role = ""
	ghosts.clear()
	for b in _bodies.values():
		b.free()
	_bodies.clear()
	others.clear()
	status = Data.L3("함께하기를 끝냈어요", "Left the shared game", "已结束联机") if not silent else status
	queue_redraw()
	if was_client:
		# net.js netLeave: a client's run was the host's world, so it ends
		game.restart()


func _fail(msg: String) -> void:
	status = msg
	game.toast(msg, 3.0)
	if _peer:
		_peer.close()
	multiplayer.multiplayer_peer = null
	_peer = null
	role = ""


func _clean_name(nm: String) -> String:
	nm = nm.strip_edges().replace("\n", " ")
	if nm == "":
		nm = Data.L3("친구", "Friend", "朋友")
	return nm.left(10)


func _on_peer_in(_id: int) -> void:
	pass


func _on_peer_out(id: int) -> void:
	if is_host() and ghosts.has(id):
		game.toast(ghosts[id]["name"] + Data.L3(" 님이 나갔어요", " left", " 离开了"), 2.2)
		ghosts.erase(id)
		if _bodies.has(id):
			_bodies[id].free()
			_bodies.erase(id)
		game.director.sync_sides()
		queue_redraw()


func _on_joined() -> void:
	my_id = multiplayer.get_unique_id()
	_send(1, {"hello": my_name})


func _on_host_gone() -> void:
	game.toast(Data.L3("호스트와 연결이 끊어졌어요", "Lost the connection to the host", "与房主的连接断开了"), 3.0)
	leave(true)


# ---------- messages ----------

@rpc("any_peer", "call_remote", "reliable")
func _m(d: Dictionary) -> void:
	_recv(multiplayer.get_remote_sender_id(), d)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _u(d: Dictionary) -> void:
	_recv(multiplayer.get_remote_sender_id(), d)


func _send(id: int, d: Dictionary, fast := false) -> void:
	if multiplayer.multiplayer_peer == null:
		return
	if fast:
		_u.rpc_id(id, d)
	else:
		_m.rpc_id(id, d)


func send_all(d: Dictionary, fast := false) -> void:
	for id in ghosts:
		_send(id, d, fast)


func send_host(d: Dictionary) -> void:
	if is_client():
		_send(1, d)


func _recv(from: int, d: Dictionary) -> void:
	if is_host():
		_host_msg(from, d)
	elif is_client() or role == "joining":
		_client_msg(d)


# ---------- host ----------

func _host_msg(from: int, d: Dictionary) -> void:
	if d.has("hello"):
		if ghosts.size() >= MAX - 1:
			_send(from, {"full": 1})
			return
		var nm := _clean_name(str(d["hello"]))
		var at: Vector2 = game.world.cell_center(game.world.free_cell_near(game.world.ci())) + Vector2(0, WorldMap.T)
		ghosts[from] = {"name": nm, "p": at, "rp": at, "face": 0.0, "dead": 0, "hp": 100.0, "max": 100.0, "cls": "", "tier": 1, "mv": 0}
		_send(from, {"init": _world_state(), "you": from, "host": my_name})
		game.toast(nm + Data.L3(" 님이 들어왔어요!", " joined!", " 加入了！"), 2.6)
		print("[net] %s joined during %s %d" % [nm, game.director.phase, game.director.day])
		# joined by day: tonight already comes from one more side; by night: from the next round (setupDay)
		game.director.sync_sides()
		game.sfx.play("discover")
		return
	if not ghosts.has(from):
		return
	var g: Dictionary = ghosts[from]
	if d.has("st"):
		var s: Array = d["st"]
		g["p"] = Vector2(s[0], s[1])
		g["face"] = s[2]
		g["dead"] = s[3]
		g["hp"] = s[4]
		g["max"] = s[5]
		g["cls"] = s[6]
		g["tier"] = s[7]
		g["mv"] = s[8]
	elif d.has("hit"):
		var e := _find(int(d["hit"]))
		if e and not e.dead:
			hits_in += 1
			remote_hitter = from
			e.hit(float(d["d"]))
			remote_hitter = 0
	elif d.has("build"):
		# input.js: the host places it for the friend; the friend has already paid from their own gold
		var bs: Build = game.build
		var keep := bs.tool
		bs.tool = str(d["build"])
		var ok := bs.remote_place(int(d["i"]), g["p"])
		bs.tool = keep
		if not ok:
			_send(from, {"bfail": int(d.get("g", 0))})
	elif d.has("mv"):
		var mv: Array = d["mv"]
		if not game.build.remote_move(int(mv[0]), int(mv[1]), g["p"]):
			_send(from, {"toast": Data.L3("여기에는 옮길 수 없어요", "It cannot be moved there", "无法移到这里")})
	elif d.has("night"):
		game.director.start_night()


## Everything a joining friend needs to see the same world.
func _world_state() -> Dictionary:
	var d: RoundDirector = game.director
	return {"seed": game.world.seed_v, "day": d.day, "ph": d.phase, "t": d.t, "prog": d.prog,
		"core": [game.core.hp, game.core.max_hp, game.core.core_lv], "b": _bld_state(), "sides": d.sides,
		"plan": d.plan.get("q", []) if d.plan.get("day", -1) == d.day else [], "aff": game.nights.aff}


func _bld_state() -> Dictionary:
	var o := {}
	var bs: Build = game.build
	for i in bs.bld:
		var b: Dictionary = bs.bld[i]
		o[i] = [b["t"], roundi(b["hp"]), roundi(b["max"]), b["lv"]]
	return o


func _find(id: int) -> Enemy:
	for e in game.enemies.get_children():
		if e is Enemy and e.nid == id:
			return e
	return null


## net.js netCredit: a friend's kill — tell them, so they get its gold, XP and drops.
func credit(e: Enemy) -> void:
	kills_out += 1
	_send(e.last_by, {"k": [e.nid, e.t, e.position.x, e.position.y, e.fb, e.fb_lv, 1 if e.night_boss else 0,
		1 if e.awak else 0, 1 if e.thief else 0, 1 if e.elite else 0, 1 if e.wild else 0]})


## dmp.js dawn wrapper: every friend gets the round's rewards on their own.
func on_dawn(r: int, held: bool) -> void:
	if is_host():
		send_all({"dawn": r, "nc": 1 if held else 0})


## dmp.js setupDay wrapper: tonight's rule, the sides and the plan.
func on_setup_day() -> void:
	if is_host():
		var d: RoundDirector = game.director
		send_all({"day": [d.day, d.sides, d.plan.get("q", []), game.nights.aff, d.prog]})


## Enemy arrows that land next to a friend hurt them (update.js shots near ghosts).
func arrow_at(at: Vector2, dmg: float) -> void:
	if not is_host():
		return
	for id in ghosts:
		var g: Dictionary = ghosts[id]
		if g["dead"] == 0 and (g["p"] as Vector2).distance_to(at) < 18.0:
			send_hurt(id, dmg)


func send_hurt(id: int, dmg: float) -> void:
	_send(id, {"hurt": dmg})


## A friend is slowed (a curse circle, a yeti's blow): their own game slows their hero.
func send_chill(id: int, secs: float) -> void:
	_send(id, {"chill": snappedf(secs, 0.1)})


## A boss attack warning (BossAI.start), drawn on the friends' screens for the same time.
func tel(x: Dictionary) -> void:
	if not is_host():
		return
	var at: Vector2 = x["at"]
	var e: Enemy = x["e"]
	send_all({"tel": [x["k"], roundi(at.x), roundi(at.y), snappedf(x.get("a", 0.0), 0.01), roundi(x["r"]), roundi(x.get("len", 0.0)),
		snappedf(x["t"], 0.01), e.nid if is_instance_valid(e) else 0]})


## Something on the ground (Hazards: poison puddle, curse circle, death blast, fire breath, charge line).
func hazard(h: Dictionary) -> void:
	if not is_host():
		return
	var p: Vector2 = h["p"]
	var to: Vector2 = h.get("to", p)
	send_all({"hz": [h["k"], roundi(p.x), roundi(p.y), roundi(h.get("r", 0.0)), snappedf(h["life"], 0.01), snappedf(h.get("a", 0.0), 0.01),
		snappedf(h.get("half", 0.0), 0.01), roundi(to.x), roundi(to.y), str(h.get("kind", ""))]})


## Every hero in the camp as the host sees them: its own and a body for each friend (forest lord slams).
func heroes() -> Array[Player]:
	var a: Array[Player] = [game.player]
	if is_host():
		for id in ghosts:
			a.append(_body(id))
	return a


## A forest lord's slam, seen by friends too: the warning ring (hit = false), then the blow.
func slam(at: Vector2, hit: bool) -> void:
	if is_host():
		send_all({"slam": [roundi(at.x), roundi(at.y), 1 if hit else 0]})


func _slam_fx(at: Vector2, hit: bool) -> void:
	slam_fx += 1
	var T := WorldMap.T
	if hit:
		game.fx.ring(at, 2.2 * T, Color("#ff8a5a"), 0.3)
		game.fx.burst(at, Color("#ff8a5a"), 18)
		if game.player.position.distance_to(at) < 8.0 * T:
			game.shake(4)
	else:
		game.fx.ring(at, 2.2 * T, Color("#ff6a4a"), 0.9, true)


## Where the other players stand (night lights): [position, down?] for everyone but us.
func other_spots() -> Array:
	var a := []
	for d in [ghosts, others]:
		for id in d:
			var o: Dictionary = d[id]
			a.append([o["rp"], o["dead"] == 1 or (o["dead"] is bool and o["dead"])])
	return a


## The hero a monster at `at` goes for: the host's own, or the nearest living friend.
func target_for(at: Vector2) -> Player:
	var p: Player = game.player
	if not is_host() or ghosts.is_empty():
		return p
	var best: Player = p
	var bd := 1e9 if p.dead > 0.0 else at.distance_to(p.position)
	for id in ghosts:
		var b: GhostBody = _body(id)
		if b.dead <= 0.0 and at.distance_to(b.position) < bd:
			bd = at.distance_to(b.position)
			best = b
	return best


func _body(id: int) -> GhostBody:
	var b: GhostBody = _bodies.get(id)
	if b == null:
		b = GhostBody.new()
		b.net = self
		b.peer = id
		b.game = game
		_bodies[id] = b
	var g: Dictionary = ghosts[id]
	b.position = g["p"]
	b.dead = 1.0 if g["dead"] == 1 else 0.0
	return b


func _host_tick(dt: float) -> void:
	_snap_t -= dt
	_bld_t -= dt
	if _snap_t <= 0.0:
		_snap_t = 0.1
		var d: RoundDirector = game.director
		var en := []
		for e in game.enemies.get_children():
			if not (e is Enemy) or e.dead:
				continue
			if e.nid == 0:
				_eid += 1
				e.nid = _eid
			en.append([e.nid, e.t, roundi(e.position.x), roundi(e.position.y), roundi(e.hp), roundi(e.max_hp), snappedf(e.face, 0.01),
				1 if e.dig else 0, e.fb, e.fb_lv, snappedf(e.sz, 0.01), 1 if e.hurt_t > 0.0 else 0, 1 if e.elite else 0,
				1 if e.night_boss else 0, 1 if e.awak else 0, 1 if e.thief else 0, 1 if e.totem else 0, 1 if e.wild else 0,
				",".join(e.traits), roundi(e.shield), roundi(e.shield_max)])
		var p: Player = game.player
		var pl := [[1, my_name, roundi(p.position.x), roundi(p.position.y), snappedf(p.face, 0.01), 1 if p.dead > 0.0 else 0,
			roundi(p.hp), roundi(p.pmax()), game.cls.cls, game.cls.tier, 1 if p.moving else 0]]
		for id in ghosts:
			var g: Dictionary = ghosts[id]
			pl.append([id, g["name"], roundi(g["p"].x), roundi(g["p"].y), g["face"], g["dead"], g["hp"], g["max"], g["cls"], g["tier"], g["mv"]])
		_seq += 1
		var s := {"s": [snappedf(d.t, 0.1), d.phase, d.day, snappedf(d.night_t, 0.1), roundi(game.core.hp), roundi(game.core.max_hp), game.core.core_lv],
			"en": en, "pl": pl, "n": _seq}
		if d.spawn_q.size() != _qsig:
			_qsig = d.spawn_q.size()
			var q := []
			for x in d.spawn_q:
				q.append([x["t"], x["side"], 1 if x.get("boss", false) or x.get("awak", false) else 0])
			s["q"] = q
		# a crowded night no longer fits one packet (MTU about 1400 bytes): then it goes reliable, in pieces;
		# the numbers keep an older snapshot from overwriting a newer one
		send_all(s, var_to_bytes(s).size() <= 1200)
		snaps += 1
	if _bld_t <= 0.0:
		_bld_t = 0.3
		var b := _bld_state()
		var sig := str(b)
		if sig != _bsig:
			_bsig = sig
			send_all({"b": b})


# ---------- client ----------

func _client_msg(d: Dictionary) -> void:
	if d.has("full"):
		_fail(Data.L3("방이 가득 찼어요 (최대 %d명)", "The room is full (up to %d players)", "房间已满（最多 %d 人）") % MAX)
		return
	if d.has("init"):
		role = "client"
		host_name = str(d.get("host", ""))
		_load_world(d["init"])
		status = host_name + Data.L3(" 님의 캠프에 들어왔어요", "'s camp — joined", " 的营地 — 已加入")
		game.on_joined_camp()
		game.toast(host_name + Data.L3(" 님의 캠프에 들어왔어요! 세계와 건물은 함께 쓰고, 금화·장비·강화는 각자 관리해요",
			"'s camp — you're in! The world and buildings are shared; gold, gear and upgrades are your own",
			" 的营地 — 加入成功！世界和建筑共用，金币、装备和强化各自管理"), 4.2)
		return
	if not is_client():
		return
	if d.has("s"):
		_apply_snap(d)
	elif d.has("b"):
		_apply_bld(d["b"])
	elif d.has("k"):
		_client_kill(d["k"])
	elif d.has("dawn"):
		game.director.client_dawn(int(d["dawn"]), int(d["nc"]) == 1)
	elif d.has("day"):
		var a: Array = d["day"]
		var dr: RoundDirector = game.director
		dr.day = int(a[0])
		dr.sides.assign(a[1])
		dr.plan = {"day": int(a[0]), "q": a[2]}
		dr.prog = int(a[4])
		game.nights.aff = str(a[3])
		if game.nights.aff != "":
			game.toast(Data.L3("오늘 밤: ", "Tonight: ", "今晚：") + game.nights.aff_name() + " — " + game.nights.aff_desc(), 4.6)
	elif d.has("hurt"):
		game.player.hurt(float(d["hurt"]))
	elif d.has("chill"):
		game.player.chill = maxf(game.player.chill, float(d["chill"]))
	elif d.has("tel"):
		var a: Array = d["tel"]
		game.boss_ai.show_remote(a, _puppets.get(int(a[7])))
	elif d.has("hz"):
		game.hazards.show_remote(d["hz"])
	elif d.has("sides"):
		game.director.sides.assign(d["sides"])
	elif d.has("slam"):
		var a: Array = d["slam"]
		_slam_fx(Vector2(a[0], a[1]), int(a[2]) == 1)
	elif d.has("bfail"):
		game.gold += int(d["bfail"])
		game.toast(Data.L3("거기에는 지을 수 없었어요 (금화를 돌려받았어요)", "Could not build there (gold refunded)", "无法在那里建造（已退还金币）"), 1.8)
	elif d.has("toast"):
		game.toast(str(d["toast"]), 2.0)


func _load_world(s: Dictionary) -> void:
	var w: WorldMap = game.world
	for e in game.enemies.get_children():
		e.queue_free()
	_puppets.clear()
	if w.layer:
		w.layer.free()
	w.generate(int(s["seed"]))
	game.minimap_reset()
	var dr: RoundDirector = game.director
	dr.day = int(s["day"])
	dr.t = float(s["t"])
	dr.prog = int(s["prog"])
	dr.sides.assign(s["sides"])
	dr.plan = {"day": dr.day, "q": s["plan"]}
	dr.spawn_q.clear()
	game.nights.aff = str(s["aff"])
	var c: Array = s["core"]
	game.core.max_hp = float(c[1])
	game.core.hp = float(c[0])
	game.core.core_lv = int(c[2])
	game.build.bld.clear()
	_apply_bld(s["b"])
	game.player.position = w.cell_center(w.free_cell_near(w.ci())) + Vector2(0, WorldMap.T)
	game.snap_camera()
	if dr.phase != str(s["ph"]):
		dr.phase = str(s["ph"])
		dr.phase_changed.emit(dr.phase)


func _apply_bld(b: Dictionary) -> void:
	var bs: Build = game.build
	for i in bs.bld.keys():
		if not b.has(i):
			bs.bld.erase(i)
			bs.flags_at(i)
	for i in b:
		var a: Array = b[i]
		var cur: Dictionary = bs.bld.get(i, {})
		if cur.is_empty() or cur["t"] != a[0]:
			bs.bld[i] = {"t": a[0], "hp": float(a[1]), "max": float(a[2]), "lv": int(a[3]), "cd": 0.0, "hurt": 0.0}
			bs.flags_at(i)
		else:
			if float(a[1]) < cur["hp"]:
				cur["hurt"] = 0.12
			cur["hp"] = float(a[1])
			cur["max"] = float(a[2])
			cur["lv"] = int(a[3])
	bs.queue_redraw()


func _apply_snap(d: Dictionary) -> void:
	var n := int(d.get("n", 0))
	if n != 0 and n <= _seq:
		return
	_seq = n
	snaps += 1
	var s: Array = d["s"]
	var dr: RoundDirector = game.director
	dr.t = s[0]
	dr.day = s[2]
	dr.night_t = s[3]
	game.core.hp = s[4]
	game.core.max_hp = s[5]
	game.core.core_lv = s[6]
	if d.has("q"):
		dr.spawn_q.clear()
		for x in d["q"]:
			dr.spawn_q.append({"t": x[0], "side": x[1], "boss": x[2] == 1, "at": 0.0})
	if dr.phase != s[1]:
		if s[1] == "over":
			dr.game_over()
			game.on_core_out_client()
		else:
			dr.phase = s[1]
			dr.phase_changed.emit(dr.phase)
	# monsters: puppets that follow the host
	var seen := {}
	for a in d["en"]:
		var id: int = a[0]
		seen[id] = true
		var e: Enemy = _puppets.get(id)
		if e == null or not is_instance_valid(e):
			e = Enemy.new()
			e.setup(a[1], dr.day, game)
			e.puppet = true
			e.nid = id
			e.position = Vector2(a[2], a[3])
			game.enemies.add_child(e)
			_puppets[id] = e
		e.tp = Vector2(a[2], a[3])
		e.hp = a[4]
		e.max_hp = a[5]
		e.face = a[6]
		e.dig = a[7] == 1
		e.fb = a[8]
		e.fb_lv = a[9]
		e.sz = a[10]
		if a[11] == 1:
			e.hurt_t = 0.12
		e.elite = a[12] == 1
		e.night_boss = a[13] == 1
		e.awak = a[14] == 1
		e.thief = a[15] == 1
		e.totem = a[16] == 1
		e.wild = a[17] == 1
		# elite traits (icons next to the Elite tag) and the shield bar, as the host has them
		if a.size() > 20:
			var tr := str(a[18])
			if tr != ",".join(e.traits):
				e.traits.assign(tr.split(",", false))
			e.shield = float(a[19])
			e.shield_max = float(a[20])
	for id in _puppets.keys():
		if not seen.has(id):
			var e: Enemy = _puppets[id]
			if is_instance_valid(e):
				if not e.dead:
					game.fx.smoke(e.position, 4)
				e.queue_free()
			_puppets.erase(id)
	# the other players
	var keep := {}
	for a in d["pl"]:
		var id: int = a[0]
		if id == my_id:
			continue
		var o: Dictionary = others.get(id, {})
		var at := Vector2(a[2], a[3])
		if o.is_empty():
			o["rp"] = at
		o["name"] = a[1]
		o["p"] = at
		o["face"] = a[4]
		o["dead"] = a[5]
		o["hp"] = a[6]
		o["max"] = a[7]
		o["cls"] = a[8]
		o["tier"] = a[9]
		o["mv"] = a[10]
		keep[id] = o
	others = keep


## The host says this kill was ours: our gold, XP, bestiary, drops and class rewards, as in solo.
func _client_kill(k: Array) -> void:
	kills_in += 1
	var e: Enemy = _puppets.get(int(k[0]))
	if e == null or not is_instance_valid(e):
		e = Enemy.new()
		e.setup(k[1], game.director.day, game)
		e.puppet = true
		game.enemies.add_child(e)
	_puppets.erase(int(k[0]))
	e.position = Vector2(k[2], k[3])
	e.fb = k[4]
	# gacha.js clientKill: lords and awakened bosses +2 embers, raid bosses +1, for the friend who killed them
	game.ember_give(2 if (str(k[4]) != "" or int(k[7]) == 1) else (1 if int(k[6]) == 1 else 0), true)
	e.fb_lv = k[5]
	e.night_boss = k[6] == 1
	e.awak = k[7] == 1
	e.thief = k[8] == 1
	e.elite = k[9] == 1
	e.wild = k[10] == 1
	e.dead = true
	game.on_client_kill(e)


func send_hit(e: Enemy, dmg: float) -> void:
	_send(1, {"hit": e.nid, "d": dmg})


func _client_tick(dt: float) -> void:
	_st_t -= dt
	if _st_t <= 0.0:
		_st_t = 0.066
		var p: Player = game.player
		_send(1, {"st": [roundi(p.position.x), roundi(p.position.y), snappedf(p.face, 0.01), 1 if p.dead > 0.0 else 0,
			roundi(p.hp), roundi(p.pmax()), game.cls.cls, game.cls.tier, 1 if p.moving else 0]}, true)
	# net.js netClientTick: monsters glide to where the host has them
	var k := minf(1.0, dt * 12.0)
	for id in _puppets:
		var e: Enemy = _puppets[id]
		if is_instance_valid(e) and e.tp != Vector2.INF:
			e.position += (e.tp - e.position) * k
			e.hurt_t = maxf(0.0, e.hurt_t - dt)
			e.queue_redraw()


func tick(dt: float) -> void:
	if is_host():
		_host_tick(dt)
	elif is_client():
		_client_tick(dt)
	var k := minf(1.0, dt * 12.0)
	for d in [ghosts, others]:
		for id in d:
			var o: Dictionary = d[id]
			o["rp"] = (o["rp"] as Vector2) + ((o["p"] as Vector2) - (o["rp"] as Vector2)) * k
	queue_redraw()


# ---------- drawing the other players (art.js drawOthers): sprite, name tag and HP bar ----------

func _draw() -> void:
	game.stage.begin("net")
	if active():
		_draw_others()
	game.stage.end("net")


func _draw_others() -> void:
	var f := ThemeDB.fallback_font
	var now := Time.get_ticks_msec()
	for d in [ghosts, others]:
		for id in d:
			var o: Dictionary = d[id]
			var at: Vector2 = o["rp"]
			var dead: bool = o["dead"] == 1 or (o["dead"] is bool and o["dead"])
			var dir := -1.0 if cos(float(o["face"])) < 0.0 else 1.0
			var h := 52.0
			var p: Puppet = game.stage.put("net", id, ClassArt.key(o["cls"], o["tier"])) if o["cls"] != "" else null
			if p:
				if not (o.get("mo") is Motion):
					o["mo"] = Motion.new()
					o["stk"] = Strike.new()
				var mo: Motion = o["mo"]
				var stk: Strike = o["stk"]
				var dt := get_process_delta_time()
				mo.step(at, dt, dir, Rules.P_SPD)
				stk.step(dt)
				# the swing is not sent over: play it when a monster stands in front of him
				if not stk.active() and not dead and game.live_enemies().any(func(e): return e.position.distance_to(at) < 96.0):
					o["gap"] = float(o.get("gap", 0.0)) - dt
					if o["gap"] <= 0.0:
						o["gap"] = 0.25
						stk.start(Strike.style_of(o["cls"]), 0.6)
				p.pos = at + Vector2(0, 13)
				p.size = ClassArt.size(p.rig)
				mo.apply(p, stk, float(o["face"]))
				p.tint = Color(1, 1, 1, 0.35 if dead else 1.0)
				game.stage.pose(p)
				h = p.rig.body * p.size
			else:
				draw_circle(at, 10.0, Color("#8ab0d0", 0.35 if dead else 1.0))
			var y := at.y + 13.0 - minf(h, 64.0) - 6.0
			var nm: String = o["name"]
			var tw := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			draw_string_outline(f, Vector2(at.x - tw / 2.0, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, 3, Color(0, 0, 0, 0.7))
			draw_string(f, Vector2(at.x - tw / 2.0, y), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#9fe0ff"))
			var fr := clampf(float(o["hp"]) / maxf(1.0, float(o["max"])), 0.0, 1.0)
			draw_rect(Rect2(at.x - 14, y + 3, 28, 3), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(at.x - 14, y + 3, 28 * fr, 3), Color("#e05a4a"))
