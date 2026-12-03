## Achievements — 31 achievements for Defense. Read once a second from counters the game already keeps, so no
## rule code has to know about them. Each unlock:
## - is kept on this device (Meta.ach, meta.cfg) and sent to Steam under its API name (SteamLink.unlock; STEAM.md
##   "업적 (Godot판)" lists every name and condition — register them in Steamworks under those names),
## - gives a title (the achievement's name) that can be worn above the name tag (Ember Altar → Titles; Meta.title),
## - and a few give a name tag / aura colour as well (two of them only come from achievements).
## A short note shows on unlock; nothing opens.
class_name Achievements
extends RefCounted

## [api name, kind, value, [ko, en, zh] name = title, reward ("" | "hair:<id>" | "cape:<id>")]
const LIST := [
	["ACH_D3", "day", 3, ["첫 고비", "First Hurdle", "第一道坎"], ""],
	["ACH_D7", "day", 7, ["일주일 생존", "One Week Survived", "生存一周"], ""],
	["ACH_D15", "day", 15, ["버티는 자", "Endurer", "坚守者"], ""],
	["ACH_D30", "day", 30, ["불을 지키는 자", "Keeper of the Fire", "守火人"], "hair:red"],
	["ACH_D50", "day", 50, ["꺼지지 않는 화톳불", "Undying Bonfire", "不灭篝火"], "cape:white"],
	["ACH_D100", "day", 100, ["백 일의 불꽃", "Hundred-Day Flame", "百日之焰"], "cape:gold"],
	["ACH_K100", "kills", 100, ["사냥꾼", "Hunter", "猎人"], ""],
	["ACH_K500", "kills", 500, ["전사", "Warrior", "战士"], ""],
	["ACH_K2000", "kills", 2000, ["학살자", "Slayer", "屠戮者"], ""],
	["ACH_K5000", "kills", 5000, ["전설의 사냥꾼", "Legendary Hunter", "传奇猎人"], "hair:black"],
	["ACH_B_CHIEF", "chief", 1, ["검은 부적", "The Black Charm", "黑色护符"], ""],
	["ACH_AWAK1", "awak", 1, ["각성한 자", "Awakened", "觉醒者"], ""],
	["ACH_AWAK5", "awak", 5, ["끝없는 밤의 주인", "Lord of Endless Night", "无尽之夜之主"], "cape:abyss"],
	["ACH_LORD", "lord", 1, ["숲의 주인을 꺾다", "Lord Toppler", "击败森林之主"], ""],
	["ACH_LORDALL", "lords", 0, ["숲의 평정", "Forest Pacified", "平定森林"], "hair:silver"],
	["ACH_T10", "tower", 10, ["탑 오르기", "Climbing the Tower", "登塔"], ""],
	["ACH_T25", "tower", 25, ["구름 위로", "Above the Clouds", "云端之上"], ""],
	["ACH_T50", "tower", 50, ["정상의 주인", "Master of the Summit", "登顶之主"], "cape:blue"],
	["ACH_PROMO2", "tier", 2, ["첫 전직", "First Promotion", "首次转职"], ""],
	["ACH_PROMO3", "tier", 3, ["마지막 전직", "Final Promotion", "最终转职"], "cape:violet"],
	["ACH_HIDDEN", "hidden", 1, ["숨은 길", "The Hidden Path", "隐秘之路"], "hair:pink"],
	["ACH_RELIC1", "relics", 1, ["유물 발견", "Relic Finder", "遗物发现者"], ""],
	["ACH_RELIC6", "relics", 6, ["유물 수집가", "Relic Collector", "遗物收藏家"], "hair:flame"],
	["ACH_MATES6", "mates", 6, ["든든한 동료들", "Trusty Band", "可靠的伙伴"], ""],
	["ACH_TOWN5", "town", 5, ["캠프 대장", "Camp Chief", "营地首领"], "hair:gold"],
	["ACH_RISKY", "risky", 1, ["위험을 즐기는 자", "Thrill Seeker", "冒险者"], "cape:red"],
	["ACH_DUEL", "duel", 1, ["검객을 이긴 자", "Duelist", "决斗者"], ""],
	["ACH_EVENT5", "events", 5, ["떠돌이의 친구", "Friend of Wanderers", "流浪者之友"], ""],
	["ACH_DAILY", "daily", 1, ["오늘의 도전자", "Daily Challenger", "每日挑战者"], ""],
	["ACH_DAILY7", "daily", 7, ["꾸준한 도전자", "Steady Challenger", "坚持的挑战者"], "hair:blue"],
	["ACH_COOP", "coop", 1, ["함께 지킨 밤", "Night Held Together", "共守之夜"], ""],
]

var _t := 0.0
var coop_dawns := 0             # rounds cleared while playing together (counted by RoundDirector)
var risky_held := 0             # risky nights held this run (RoundDirector)
var duels := 0                  # swordsman duels won this run (Events)
var events := 0                 # day events finished this run (Events)


static func name_of(id: String) -> String:
	for a in LIST:
		if a[0] == id:
			return Data.L3(a[3][0], a[3][1], a[3][2])
	return ""


## What to do, for the list of titles.
static func desc(a: Array) -> String:
	var v: int = a[2]
	match a[1]:
		"day": return Data.L3("라운드 %d 아침까지 버티기", "Reach the morning of round %d", "坚持到第%d回合早晨") % v
		"kills": return Data.L3("몬스터 %d마리 처치", "Defeat %d monsters", "击败%d只怪物") % v
		"chief": return Data.L3("고블린 족장 처치", "Defeat the Goblin Chief", "击败哥布林酋长")
		"awak": return Data.L3("각성한 보스 %d마리 처치", "Defeat %d awakened bosses", "击败%d只觉醒首领") % v
		"lord": return Data.L3("숲의 군주 처치", "Defeat a forest lord", "击败森林领主")
		"lords": return Data.L3("숲의 군주 4종 모두 처치", "Defeat all 4 forest lords", "击败全部4种森林领主")
		"tower": return Data.L3("도전의 탑 %d층", "Challenge Tower floor %d", "挑战之塔第%d层") % v
		"tier": return Data.L3("%d차 전직", "Reach tier %d", "%d转") % v
		"hidden": return Data.L3("히든 직업으로 플레이", "Play a hidden class", "使用隐藏职业游玩")
		"relics": return Data.L3("한 판에 유물 %d개", "%d relic(s) in one run", "一局获得%d个遗物") % v
		"mates": return Data.L3("동료 %d명", "%d companions", "%d名同伴") % v
		"town": return Data.L3("캠프 레벨 %d", "Camp level %d", "营地等级%d") % v
		"risky": return Data.L3("위험한 밤 버티기", "Hold a risky night", "撑过危险之夜")
		"duel": return Data.L3("떠돌이 검객과의 결투 승리", "Win a duel with the wandering swordsman", "赢得与流浪剑客的决斗")
		"events": return Data.L3("한 판에 낮 이벤트 %d번", "%d day events in one run", "一局完成%d次白天事件") % v
		"daily": return Data.L3("오늘의 도전 %d번", "Today's Challenge %d time(s)", "今日挑战%d次") % v
		"coop": return Data.L3("함께하기로 라운드 1번 막기", "Hold a round together", "联机守住一回合")
	return ""


func tick(g: Node, dt: float) -> void:
	_t -= dt
	if _t > 0.0:
		return
	_t = 1.0
	if g.cls.cls == "":
		return
	for a in LIST:
		if not Meta.ach.has(a[0]) and _met(g, a[1], a[2]):
			unlock(g, a)
		elif Meta.ach.has(a[0]) and not (a[0] in SteamLink.got):
			# an achievement earned before Steam was running still reaches Steam
			SteamLink.unlock(a[0])


func unlock(g: Node, a: Array) -> void:
	Meta.ach[a[0]] = true
	var rw: String = a[4]
	if rw != "":
		var p := rw.split(":")
		(Meta.hairs if p[0] == "hair" else Meta.capes)[p[1]] = 1
	Meta.save_meta()
	SteamLink.unlock(a[0])
	g.sfx.play("achieve")
	g.hud.note(Data.L3("업적: ", "Achievement: ", "成就：") + Data.L3(a[3][0], a[3][1], a[3][2]) + Data.L3(" · 칭호 획득", " · title earned", " · 获得称号")
		+ (Data.L3(" · 새 색", " · new colour", " · 新颜色") if rw != "" else ""))


func _met(g: Node, kind: String, v: int) -> bool:
	var d: RoundDirector = g.director
	match kind:
		"day":
			# "reach the morning of round N"
			return d.day >= v and d.phase != "over" and (d.day > v or d.phase == "day")
		"kills":
			return g.kills >= v
		"chief":
			return g.cls.stt["k"].get("chief", 0) >= v
		"awak":
			return d.awak_k >= v
		"lord":
			return not (g.cls.stt["lord"] as Dictionary).is_empty()
		"lords":
			return (g.cls.stt["lord"] as Dictionary).size() >= maxi(v, (Data.get_table("lords") as Array).size())
		"tower":
			return g.tower.best >= v
		"tier":
			return g.cls.tier >= v
		"hidden":
			return int(g.cls.C().get("hid", 0)) > 0
		"relics":
			return g.relics.own.size() >= v
		"mates":
			return g.days.mates.size() >= v
		"town":
			return g.days.town >= v
		"risky":
			return risky_held >= v
		"duel":
			return duels >= v
		"events":
			return events >= v
		"daily":
			return Meta.daily.size() >= v
		"coop":
			return coop_dawns >= v
	return false
