## RoundDirector — day (prepare) → night (raid) → dawn (rewards), following the web Defense build:
## defense.js (setupDay, dayLen, rollFoe, startNight / dawn wrappers), engine.js (startNight, dawn),
## rounds.js (planNight, sideSummary) and update.js (day / night ticks).
## Solo play: one random side per round. Every 5th round brings the Goblin Chief, from round 10 an awakened boss.
## Nights (nights.gd) adds tonight's rule to the queue and the upgrade pick after each dawn.
class_name RoundDirector
extends Node

signal phase_changed(phase: String)

const NIGHTEV := {
	"fog": [["🌫 안개 낀 밤", "🌫 Foggy night", "🌫 雾夜"],
		["짙은 안개가 깔렸어… 앞이 잘 안 보여. 대신 오늘 밤 경험치 +30%", "A thick fog rolls in... hard to see. +30% XP tonight", "浓雾弥漫……看不清楚。今晚经验 +30%"]],
	"elite": [["⚔ 정예의 밤", "⚔ Elite night", "⚔ 精英之夜"],
		["정예 몬스터가 섞여 와! 쓰러뜨리면 금화를 떨어뜨려", "Elite monsters are among them! They drop gold", "敌人中混有精英怪物！它们会掉落金币"]],
	"bats": [["🦇 박쥐 떼의 밤", "🦇 Bat swarm", "🦇 蝙蝠群"],
		["박쥐 떼가 벽을 넘어 날아와! 화톳불을 지키자", "A bat swarm flies over the walls! Guard the fire", "一群蝙蝠飞越城墙！守护篝火"]],
}

var game: Node
var day := 1
var phase := "day"            # day | night | over
var t := 0.0                  # seconds into the day
var night_t := 0.0
var sides: Array[int] = [0]
var plan := {}                # {day, q} rolled each morning so the preview tells the truth
var spawn_q: Array[Dictionary] = []
var surge := {}
var night_ev := ""
## Risky night (one button by day, off by default): tonight's monsters +40 % HP and +40 % count; the night's
## gold and the dawn's gold, stones and embers ×2 (×3 on boss rounds). Turns itself off at dawn.
var risky := false
var risky_on := false
const RISK := 1.4
var blood := false            # blood moon (×1.5 monsters)
var prog := 0
var warned := false
var boss_warn := false
var awak_k := 0
var core_n := 0.0             # campfire HP when the night began
var won := false
var _str_t := 0.0             # stragglers: seconds with ≤ 6 raiders left
var _str_pull := 0.0
var _str_msg := 0


static func L(a: Array) -> String:
	return Data.L3(a[0], a[1], a[2])


func day_len() -> float:
	return Rules.day_len(day, 4.0 * Meta.mlv("day"), Meta.has_mut("short"))


func time_left() -> float:
	return maxf(0.0, day_len() - t)


func begin() -> void:
	if not game.net.is_client():
		_setup_day()
	game.toast(Data.L3("밤이 오면 화톳불을 지키세요! 가까운 적은 저절로 공격해요. 준비가 되면 N(또는 밤 부르기)으로 바로 밤을 불러요",
		"When night falls, guard the campfire! You attack nearby foes on your own. Ready early? Press N (or Call night)",
		"夜幕降临时守护篝火！会自动攻击附近的敌人。准备好了就按 N（或呼唤夜晚）"), 4.2)


## A saved run: back to the morning of `day` (RunSave). The extra chapter pick is set again by main.gd.
func resume() -> void:
	_setup_day()


func _setup_day() -> void:
	phase = "day"
	t = 0.0
	warned = false
	boss_warn = false
	var before := Rules.prog_for(day - 1)
	prog = maxi(prog, Rules.prog_for(day))
	blood = day >= 6 and day % 5 != 0 and randf() < 0.15
	# defense.js setupDay: as many sides as players (1–4), all different
	sides.clear()
	var pool := [0, 1, 2, 3]
	for k in game.net.players():
		sides.append(pool.pop_at(randi() % pool.size()))
	if Rules.prog_for(day) > before:
		game.toast_later(Data.L3("더 강한 종족이 몰려오기 시작해요!", "Tougher monsters are joining the raids!", "更强的怪物开始来袭！"), 4.2, 3.4)
	if day % 5 == 0:
		game.toast_later(Data.L3("⚠ 보스 라운드! 장비와 벽을 정비하고 체력을 채워 두세요", "⚠ Boss round! Gear up, fix walls and top up HP", "⚠ 首领回合！整顿装备和墙，补满生命"), 1.2, 4.2)
	if day > 1 and day % 10 == 1 and day <= 91:
		var c := Rules.chapter_of(day)
		var ch: Array = Data.get_table("chapters")[c]
		game.banner_later(Data.L3("제%d장" % (c + 1), "Chapter %d" % (c + 1), "第%d章" % (c + 1)), ch[0], true, 2.2)
	game.nights.on_setup_day(day)
	_plan_night()
	game.net.on_setup_day()
	phase_changed.emit(phase)


## A friend came or went during the day: tonight comes from as many sides as there are players, keeping the sides
## already shown (defense.js setupDay). At night nothing changes until the next round's setupDay.
func sync_sides() -> void:
	if phase != "day" or game.net.is_client():
		return
	var n: int = game.net.players()
	while sides.size() > maxi(1, n):
		sides.pop_back()
	var pool := [0, 1, 2, 3].filter(func(x): return not sides.has(x))
	while sides.size() < n and not pool.is_empty():
		sides.append(pool.pop_at(randi() % pool.size()))
	print("[net] sides now %s for %d players (day %d)" % [sides, n, day])
	game.net.send_all({"sides": sides})


## BALANCE.md (2026-12-05): the first Goblin Chief night (round 5) was where most runs ended, so for everyone
## the chief has 20 % less HP and the pack is 15 % smaller that night.
const FIRST_CHIEF_HP := 0.8
const FIRST_CHIEF_PACK := 0.85


func _night_n(d: int) -> int:
	var n := Rules.night_count(d, blood, Meta.dif()["cnt"], game.nights.mods_enemy)
	return roundi(n * FIRST_CHIEF_PACK) if d == 5 else n


func _plan_night() -> void:
	var howl := day % 7 == 0
	var n := _night_n(day)
	var q: Array[String] = []
	for k in n:
		q.append(game.region.roll(day, howl))
	plan = {"day": day, "q": q}


func _plan_queue(n: int) -> Array[String]:
	if plan.is_empty() or plan["day"] != day:
		_plan_night()
	var q: Array[String] = []
	q.assign((plan["q"] as Array).slice(0, n))
	while q.size() < n:
		q.append(game.region.roll(day, day % 7 == 0))
	plan = {}
	return q


## What is still to come from each side: the morning plan by day, the spawn queue by night (rounds.js).
func side_summary() -> Array[Dictionary]:
	var m := {}
	var add := func(sd: int, tp: String, boss: bool) -> void:
		if not m.has(sd):
			m[sd] = {"sd": sd, "c": {}, "n": 0, "boss": false}
		m[sd]["c"][tp] = m[sd]["c"].get(tp, 0) + 1
		m[sd]["n"] += 1
		if boss:
			m[sd]["boss"] = true
	if phase == "day":
		if plan.is_empty() or plan["day"] != day:
			_plan_night()
		var q: Array = plan["q"]
		for k in q.size():
			if sides.size() >= 2:
				# defense.js planNight: with friends every side brings the whole wave
				for sd in sides:
					add.call(sd, q[k], false)
			else:
				add.call(sides[k % sides.size()], q[k], false)
		if day % 5 == 0:
			add.call(sides[0], "chief", true)
	elif phase == "night":
		for s in spawn_q:
			add.call(s["side"], s["t"], s.get("boss", false) or s.get("awak", false))
	var out: Array[Dictionary] = []
	for k in m:
		out.append(m[k])
	return out


## Text like "북쪽 · 고블린 ×9, 늑대 ×3".
func plan_line() -> String:
	var parts: Array[String] = []
	for s in side_summary():
		var list: Array = []
		for tp in s["c"]:
			list.append([tp, s["c"][tp]])
		list.sort_custom(func(a, b): return (a[0] == "chief") if (a[0] == "chief") != (b[0] == "chief") else a[1] > b[1])
		var names: Array[String] = []
		for it in list:
			names.append("%s ×%d" % [Names.enemy(it[0]), it[1]])
		parts.append(Data.L3("%s쪽 · " % Names.side(s["sd"]), "%s · " % Names.side(s["sd"]), "%s方 · " % Names.side(s["sd"])) + ", ".join(names))
	return " / ".join(parts)


## N key, pad D-pad up or the Call night button; also when the day timer runs out.
func start_night() -> void:
	if phase != "day":
		return
	if game.net.is_client():
		# only the host can call the night; a friend asks
		game.net.send_host({"night": 1})
		return
	var left := time_left()
	core_n = game.core.hp
	phase = "night"
	night_t = 0.0
	var d := day
	var howl := d % 7 == 0
	var n := _night_n(d)
	risky_on = risky
	if risky_on:
		n = roundi(n * RISK)
		game.hud.note(Data.L3("위험한 밤! 적이 더 많고 세지만 보상 ×%d", "Risky night! More, tougher foes; rewards ×%d", "危险之夜！敌人更多更强，奖励×%d") % risk_mul())
	var q := _plan_queue(n)
	var win := Rules.spawn_window(n)
	spawn_q.clear()
	for k in q.size():
		spawn_q.append({"t": q[k], "at": float(k) / q.size() * win, "side": sides[k % sides.size()]})
	if d % 5 == 0:
		spawn_q.append({"t": "chief", "at": win * 0.5, "side": sides[0], "boss": true})
		if d >= 10:
			spawn_q.append({"t": "wolf", "at": win * 0.5 + 0.6, "side": sides[0], "el": true})
			spawn_q.append({"t": "wolf", "at": win * 0.5 + 1.2, "side": sides[0], "el": true})
		if d >= 20:
			spawn_q.append({"t": "boar", "at": win * 0.5 + 1.8, "side": sides[0], "el": true})
		_sort_q()
		game.toast(Data.L3("땅이 쿵쿵 울려… 고블린 족장이 오고 있어!", "The ground shakes... the Goblin Chief is coming!", "大地在震动……哥布林酋长要来了！"), 3.2)
	elif blood:
		game.toast(Data.L3("달이 핏빛으로 물들었어… 오늘 밤은 길겠는데", "The moon turned blood red... it'll be a long night", "月亮变成了血红色……今晚会很漫长"), 3.2)
	elif howl:
		game.toast(Data.L3("늑대 울음소리가 사방에서 들려… 늑대 떼가 몰려와!", "Wolves howl all around... a pack is coming!", "四面八方传来狼嚎……狼群来了！"), 3.2)
	else:
		# web text after dRoundTxt: "N일째 밤이 왔어" → "라운드 N이 왔어"
		game.toast(Data.L3("라운드 %d이 왔어. 불을 지키자!" % d, "Round %d has come. Protect the fire!" % d, "第%d回合降临了。守护篝火！" % d), 3.0)
	surge = {"at": win * 0.62, "side": sides[randi() % sides.size()], "n": roundi(n * 0.35), "st": 0} if d >= 3 else {}
	night_ev = ""
	if d >= 4 and d % 5 != 0 and not blood and randf() < 0.4:
		night_ev = ["fog", "elite", "bats"][randi() % 3]
	if night_ev == "elite":
		for s in spawn_q:
			if not s.get("boss", false) and randf() < 0.22:
				s["el"] = true
	if night_ev == "bats":
		for k in roundi(n * 0.6):
			spawn_q.append({"t": "bat", "at": randf() * win, "side": randi() % 4})
		_sort_q()
	if night_ev != "":
		var ev: Array = NIGHTEV[night_ev]
		game.toast_later(L(ev[0]) + " · " + L(ev[1]), 1.8, 3.8)
	_str_t = 0.0
	_str_pull = 0.0
	_str_msg = 0
	spawn_q = game.nights.on_start_night(spawn_q)
	if sides.size() >= 2:
		_split_waves()
	if game._rounds > 0 and game.net.active():
		print("[net] night %d sides=%s queue=%d" % [day, sides, spawn_q.size()])
	var sub := Data.L3("보스의 밤", "Boss night", "首领之夜") if d % 5 == 0 else L(NIGHTEV[night_ev][0]) if night_ev != "" else plan_line()
	game.banner(Data.L3("라운드 %d" % d, "Round %d" % d, "第%d回合" % d), sub, d % 5 == 0)
	# Defense: calling the night early pays 0.6 G per second left (not on round 1)
	if d > 1 and left > 4.0:
		var b := roundi(left * 0.6)
		game.add_gold(b, game.player.position + Vector2(0, -40))
		game.toast_later(Data.L3("빨리 부른 보너스 +%dG" % b, "Early call bonus +%dG" % b, "提前开战奖励 +%dG" % b), 0.4, 2.2)
	# Defense: an awakened boss joins every boss round from round 10
	if d % 5 == 0 and d >= 10:
		var i := d / 5 - 2
		var tp: String = "abyss" if d >= Rules.DWIN else Rules.AWAK[i % Rules.AWAK.size()]
		var last: float = spawn_q[spawn_q.size() - 1]["at"] if not spawn_q.is_empty() else 10.0
		spawn_q.append({"t": tp, "at": last * 0.6, "side": sides[0], "awak": true})
		_sort_q()
		var nm := Names.enemy(tp)
		game.toast_later(Data.L3("⚠ 각성한 %s이(가) 온다!" % nm, "⚠ The awakened %s is coming!" % nm, "⚠ 觉醒的%s来了！" % nm), 3.0, 4.2)
	phase_changed.emit(phase)


## defense.js dSplitWaves: every side gets the whole solo wave over min(38, 12 + n·1.1) s, a little staggered,
## and the boss and elites come from every side too.
func _split_waves() -> void:
	# the solo wave as tonight's rule and event left it (kinds, elites, fog), and the boss group apart
	var extra: Array = spawn_q.filter(func(x): return x.get("boss", false) or x.get("el", false))
	var solo: Array = spawn_q.filter(func(x): return not (x.get("boss", false) or x.get("el", false)))
	var n := solo.size()
	var win := minf(38.0, 12.0 + n * 1.1)
	var out: Array[Dictionary] = []
	for si in sides.size():
		var sd: int = sides[si]
		for k in n:
			var c: Dictionary = solo[k].duplicate()
			c["at"] = float(k) / maxf(1.0, n) * win + si * 0.2
			c["side"] = sd
			out.append(c)
		for x in extra:
			var c: Dictionary = x.duplicate()
			c["side"] = sd
			c["at"] = float(x["at"]) + si * 0.3
			out.append(c)
	spawn_q = out
	_sort_q()


## dmp.js clientDawn: a friend's own rewards when the host clears a round (the world moved on at the host).
func client_dawn(r: int, held: bool) -> void:
	var g0: int = game.gold
	game.cls.on_dawn(r, -INF if held else INF)
	var rew := Rules.round_reward(r)
	var intr := 0 if game.nights.aug_n("midas") > 0 else Rules.interest(game.gold, r, game.cls.interest_mul())
	var es := Rules.dawn_stones(r)
	game.gold += rew + intr
	game.estone += es
	game.player.gain_xp(Rules.dawn_xp(r) * game.xp_mul())
	# gacha.js: a friend earns +1 ember for every round held (and their own "first chapter" bonus)
	game.ember_give(1, true)
	game.ember_chapter(r)
	game.toast(Data.L3("라운드 %d 방어 성공! 보상 +%dG · 이자 +%dG · 강화석 +%d" % [r, rew, intr, es],
		"Round %d cleared! Reward +%dG · Interest +%dG · Upgrade stones +%d" % [r, rew, intr, es],
		"第%d回合防守成功！奖励 +%dG · 利息 +%dG · 强化石 +%d" % [r, rew, intr, es]), 4.2)
	game.cls.after_dawn()
	var extra := 0 if game.nights.aug_n("midas") > 0 else roundi(g0 * game.nights.irate)
	if extra > 0:
		game.gold += extra
	if day > 1 and day % 10 == 1 and day <= 91:
		game.nights.extra_aug += 1
	game.ach.coop_dawns += 1
	game.save_hero()
	if game.nights.aug_due():
		game.get_tree().create_timer(1.4, false, false, true).timeout.connect(func():
			if phase == "day" and game.net.is_client():
				game.nights.open_aug())


func _sort_q() -> void:
	spawn_q.sort_custom(func(a, b): return a["at"] < b["at"])


func tick(dt: float) -> void:
	if phase == "day":
		t += dt
		if day % 5 == 0 and not boss_warn and t > day_len() - 35.0:
			boss_warn = true
			game.sfx.play("horn")
			game.shake(3)
			game.toast(Data.L3("⚠ 보스의 밤이 다가와요! 캠프로 돌아와 벽과 탑을 정비하고 체력을 채워 두세요",
				"⚠ The boss night is coming! Return to camp, repair walls and towers, and heal up",
				"⚠ 首领之夜即将到来！回到营地，修好墙壁和炮塔，恢复生命"), 5.0)
		if not warned and t > day_len() - 15.0:
			warned = true
			var ns: Array[String] = []
			for s in sides:
				ns.append(Names.side(s))
			game.toast(Data.L3("해가 지고 있어! %s쪽에서 발소리가 들려" % "·".join(ns),
				"The sun is setting! Footsteps from the %s" % "·".join(ns),
				"太阳快落山了！%s — 那边传来了脚步声" % "·".join(ns)), 3.2)
		if t >= day_len():
			start_night()
	elif phase == "night":
		night_t += dt
		if not surge.is_empty():
			if surge["st"] == 0 and night_t >= surge["at"] - 5.0:
				surge["st"] = 1
				game.sfx.play("horn")
				game.shake(3)
				var sn := Names.side(surge["side"])
				game.toast(Data.L3("%s쪽에서 뿔피리 소리가… 큰 무리가 몰려와요! 대비해요!" % sn,
					"A war horn from the %s... a big pack is coming! Get ready!" % sn,
					"%s — 战争号角响起……一大群怪物来了！准备好！" % sn), 3.6)
			if surge["st"] == 1 and night_t >= surge["at"]:
				surge["st"] = 2
				var pool: Array = []
				for s in spawn_q:
					pool.append(s["t"])
				if pool.is_empty():
					pool = ["goblin", "wolf"]
				for k in surge["n"]:
					spawn_q.append({"t": pool[randi() % pool.size()], "at": night_t + k * 0.18, "side": surge["side"]})
				_sort_q()
		while not spawn_q.is_empty() and spawn_q[0]["at"] <= night_t:
			_spawn(spawn_q.pop_front())
		if spawn_q.is_empty() and game.alive_raiders() == 0 and night_t > 15.0:
			_dawn()
			return
		if spawn_q.is_empty() and night_t > 15.0:
			_stragglers(dt)
		if night_t > 100.0:
			for e in game.live_enemies():
				if not e.wild:
					game.fx.ring(e.position, 14.0, Color("#ffa047"), 0.3)
					e.dead = true
					e.queue_free()
			spawn_q.clear()
			game.toast(Data.L3("해가 뜨자 남은 괴물들이 연기처럼 사라졌어", "As the sun rose, the remaining monsters vanished like smoke", "太阳升起，剩下的怪物像烟一样消失了"), 3.0)


## update.js: with ≤ 6 raiders left, say where they are after 6 s; after 14 s pull the far ones
## (over 12 tiles out) to 10–12 tiles from the fire every 5 s.
func _stragglers(dt: float) -> void:
	var rem: Array = game.live_enemies().filter(func(e): return not e.wild)
	if rem.is_empty() or rem.size() > 6:
		_str_t = 0.0
		return
	_str_t += dt
	_str_pull -= dt
	if _str_t > 6.0 and _str_msg == 0:
		_str_msg = 1
		game.toast(Data.L3("남은 괴물 %d마리! 화면 가장자리 빨간 화살표랑 지도의 빨간 점 쪽에 있어요. 조금 있으면 불빛을 보고 몰려올 거예요" % rem.size(),
			"%d monsters left! Follow the red arrows at the screen edge and the red dots on the map. Soon they'll come for the light" % rem.size(),
			"还剩%d只怪物！跟着屏幕边缘的红色箭头和地图上的红点找。它们很快会被火光吸引过来" % rem.size()), 3.8)
	if _str_t > 14.0 and _str_pull <= 0.0:
		_str_pull = 5.0
		var kp: Vector2 = game.core.position
		var w: WorldMap = game.world
		var n := 0
		for e in rem:
			if e.position.distance_to(kp) > 12.0 * WorldMap.T:
				var a := randf() * TAU
				var D := 10.0 + randf() * 2.0
				var c := w.free_cell_near(w.idx(roundi(WorldMap.CX + cos(a) * D), roundi(WorldMap.CY + sin(a) * D)))
				game.fx.ring(e.position, 16.0, Color(0.6, 0.6, 0.6), 0.3)
				e.position = w.cell_center(c)
				e.angry = 5.0
				game.fx.ring(e.position, 16.0, Color("#ff5a4a"), 0.3)
				n += 1
		if n > 0 and _str_msg < 2:
			_str_msg = 2
			game.toast(Data.L3("숨어 있던 괴물들이 모닥불 불빛을 보고 캠프 앞으로 몰려왔어요!", "Hidden monsters saw the campfire light and rushed to the camp!", "躲藏的怪物看到篝火的光，冲到了营地前！"), 3.0)


func _spawn(q: Dictionary) -> void:
	var e: Enemy = game.spawn_enemy(q["t"], q["side"])
	if q.get("awak", false):
		var k := awak_k
		e.awak = true
		e.night_boss = true
		e.set_max(float(e.st.get("hp", 1000)) * (0.5 + 0.12 * k) * (1.0 + day * 0.02))
		# BALANCE.md: the first one (round 10) hit a little softer; later ones catch up (×1.3 at the 2nd)
		e.m = 1.15 + 0.15 * k
		e.sz = 1.12
	if q.get("boss", false):
		e.set_max(e.hp * (1.0 + (day / 10) * 0.6) * (FIRST_CHIEF_HP if day == 5 else 1.0))
		e.night_boss = true
	elif q.get("el", false):
		e.elite = true
		e.sz = 1.35
		e.set_max(e.hp * 3.0)
		e.m *= 1.4
		# one trait, two in the dark lands (round 51+)
		EnemyTraits.roll(e, 2 if day > 50 else 1)
		for tr in e.traits:
			EnemyTraits.hint(game, tr, Data.L3("정예 특성 · ", "Elite trait · ", "精英特性 · ") + EnemyTraits.L(EnemyTraits.NAME[tr]) + ": " + EnemyTraits.L(EnemyTraits.DESC[tr]))
	game.cls.adjust_boss(e, day)
	if risky_on:
		e.set_max(e.max_hp * RISK)


func risk_mul() -> int:
	return 3 if day % 5 == 0 else 2


func _dawn() -> void:
	var r := day
	var g0: int = game.gold
	game.cls.on_dawn(r, core_n)
	game.days.on_dawn()
	var rew := Rules.round_reward(r)
	# Midas Deal: no interest at all
	var intr := 0 if game.nights.aug_n("midas") > 0 else Rules.interest(game.gold, r, game.cls.interest_mul())
	var es := Rules.dawn_stones(r)
	if risky_on:
		game.ach.risky_held += 1
		# a risky night held: the dawn's gold and stones ×2 (×3 after a boss round), and bonus embers
		rew *= risk_mul()
		es *= risk_mul()
		var em: int = game.ember_give(2 if r % 5 != 0 else 5)
		game.hud.note(Data.L3("위험한 밤을 버텼어요! 보상 ×%d", "Risky night held! Rewards ×%d", "撑过了危险之夜！奖励×%d") % risk_mul() + (Data.L3(" · 불씨 +%d", " · +%d embers", " · 余烬+%d") % em if em > 0 else ""))
	risky_on = false
	risky = false
	game.gold += rew + intr
	game.estone += es
	game.player.gain_xp(Rules.dawn_xp(r) * game.xp_mul())
	game.ember_chapter(r)
	# a story scene after every 10th round, the ending after the 100th
	var sid := Story.for_round(r)
	if sid != "":
		game.get_tree().create_timer(1.2).timeout.connect(func(): game.play_story(sid))
	day += 1
	night_ev = ""
	_setup_day()
	game.toast(Data.L3("휴, 살아남았어! 라운드 %d 아침." % day, "Phew, we survived! Round %d morning." % day, "呼，我们活下来了！第%d回合早晨。" % day), 4.0)
	game.core.dawn_grow()
	game.toast_later(Data.L3("라운드 %d 방어 성공! 보상 +%dG · 이자 +%dG · 강화석 +%d" % [r, rew, intr, es],
		"Round %d cleared! Reward +%dG · Interest +%dG · Upgrade stones +%d" % [r, rew, intr, es],
		"第%d回合防守成功！奖励 +%dG · 利息 +%dG · 强化石 +%d" % [r, rew, intr, es]), 0.3, 4.2)
	game.cls.after_dawn()
	game.net.on_dawn(r, game.core.hp >= core_n - 0.5)
	if game.net.active() and game.net.players() > 1:
		game.ach.coop_dawns += 1
	# nights.js: Compound Interest pays on the gold held before the dawn, then the upgrade pick
	var extra := 0 if game.nights.aug_n("midas") > 0 else roundi(g0 * game.nights.irate)
	if extra > 0:
		game.gold += extra
	if game.nights.aug_due():
		game.get_tree().create_timer(1.4, false, false, true).timeout.connect(func():
			if phase == "day":
				game.nights.open_aug())
	else:
		game.nights.aug_wait_toast()

	if r == Rules.DWIN and not won:
		won = true
		# defense.js: +40 embers for the full clear, then the result line
		game.ember_give(40)
		game.toast_later(Meta.run_line(), 6.4, 7.0)
		# defense.js: the first full clear unlocks the challenge rules
		if not Meta.dwin:
			Meta.dwin = true
			Meta.save_meta()
			game.toast_later(Data.L3("도전 규칙이 해금됐어요! 다음 판부터 난이도 화면에서 켤 수 있어요", "Challenge rules unlocked! Turn them on from the difficulty screen next run", "挑战规则已解锁！下一局起可在难度画面开启"), 8.0, 5.0)
		game.banner_later(Data.L3("승리!", "VICTORY!", "胜利！"),
			Data.L3("100라운드를 모두 막아 냈어요!", "All 100 rounds held!", "守住了全部100回合！"), true, 1.2)
		# keep going (endless mode) or end here — asked once the ending scene is closed
		game.ask_endless()
	elif r > Rules.DWIN and r % 10 == 0:
		game.endless_reward(r)
	game.note_best(r)
	# web ui.js: the morning save (Continue, and where a lost life goes back to)
	game.run_checkpoint()


func game_over() -> void:
	phase = "over"
	spawn_q.clear()
	phase_changed.emit(phase)
