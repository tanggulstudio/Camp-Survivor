## Names — monster and side names the web shows (combat.js codex names, data.js BOSS_NAME, zh.js).
class_name Names
extends RefCounted

const ENEMY := {
	"goblin": ["고블린", "Goblin", "哥布林"],
	"wolf": ["늑대", "Wolf", "狼"],
	"boar": ["멧돼지", "Boar", "野猪"],
	"archer": ["고블린 궁수", "Goblin Archer", "哥布林弓手"],
	"burrower": ["땅굴벌레", "Burrower", "掘地虫"],
	"toad": ["독두꺼비", "Poison Toad", "毒蟾蜍"],
	"shard": ["수정 조각", "Crystal Shard", "水晶碎片怪"],
	"imp": ["임프", "Imp", "小恶魔"],
	"magma": ["마그마 슬라임", "Magma Slime", "熔岩史莱姆"],
	"yeti": ["설인", "Yeti", "雪人"],
	"wisp": ["얼음 정령", "Ice Wisp", "冰之鬼火"],
	"bat": ["박쥐", "Bat", "蝙蝠"],
	"bee": ["벌", "Bee", "蜜蜂"],
	"leafkin": ["나뭇잎 정령", "Leafkin", "树叶精灵"],
	"sporebat": ["포자 박쥐", "Spore Bat", "孢子蝙蝠"],
	"scorp": ["전갈", "Scorpion", "蝎子"],
	"cinder": ["불씨 정령", "Cinder", "火星精灵"],
	"snowwolf": ["눈늑대", "Snow Wolf", "雪狼"],
	"mimic": ["미믹", "Mimic", "宝箱怪"],
	"chief": ["고블린 족장", "Goblin Chief", "哥布林酋长"],
	"hydra": ["독늪 히드라", "Swamp Hydra", "沼泽九头蛇"],
	"golem": ["수정 골렘", "Crystal Golem", "水晶魔像"],
	"flame": ["화염 군주", "Flame Lord", "火焰领主"],
	"frost": ["서리 여왕", "Frost Queen", "霜之女王"],
	"abyss": ["심연의 군주", "Abyss Lord", "深渊领主"],
}
const SIDE := [["북", "North", "北"], ["동", "East", "东"], ["남", "South", "南"], ["서", "West", "西"]]


static func enemy(t: String) -> String:
	var n: Array = ENEMY.get(t, [t, t, t])
	return Data.L3(n[0], n[1], n[2])


static func side(sd: int) -> String:
	var n: Array = SIDE[sd]
	return Data.L3(n[0], n[1], n[2])
