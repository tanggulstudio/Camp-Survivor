## Bestiary — the monster codex (Augment Codex → Monsters tab). The first time a monster, a forest lord or a boss
## goes down it is written in (Meta.mon, meta.cfg) with its picture and a line or two about it; one short note says
## so. Every 10 entries pay 10 embers, the whole book 100 more (once per device, Meta.first "mon10", "mon20",
## "monall").
class_name Bestiary
extends RefCounted

## key -> [group (m monster · l lord · b boss), picture, [ko, en, zh] line]. Lords use "lord_<id>".
const BOOK := {
	"goblin": ["m", "en/goblin", ["숲에서 가장 흔한 약탈자. 혼자는 약하지만 늘 떼로 와요.", "The forest's most common raider. Weak alone, but never alone.", "森林中最常见的掠夺者。单个很弱，但总是成群结队。"]],
	"wolf": ["m", "en/wolf", ["빠르게 달려와 물고 빠져요. 발 빠른 적부터 막아요.", "Rushes in, bites, darts off. Stop the fast ones first.", "飞奔而来咬一口就跑。先拦住跑得快的。"]],
	"boar": ["m", "en/boar", ["단단한 몸으로 화톳불까지 밀고 들어와요.", "A tough hide that shoves its way to the fire.", "凭着结实的身体一路冲向篝火。"]],
	"archer": ["m", "en/archer", ["멀리서 화살을 쏘는 고블린. 가까이 붙으면 약해요.", "A goblin that shoots from afar. Weak up close.", "从远处放箭的哥布林。贴近了就很弱。"]],
	"burrower": ["m", "en/burrower", ["땅속으로 숨어 다가오다 불쑥 솟아올라요.", "Tunnels under the ground and pops up close.", "从地下潜行，突然钻出来。"]],
	"toad": ["m", "en/toad", ["독을 뿜는 두꺼비. 오래 맞으면 체력이 줄줄 새요.", "A toad that spits poison; it adds up.", "会喷毒的蟾蜍。中毒久了血会一直掉。"]],
	"bee": ["m", "en/bee", ["작고 빠른 벌. 한 방은 약해도 귀찮게 쏘아 대요.", "Small, fast and stinging. Annoying more than deadly.", "又小又快的蜂。伤害不高却很烦人。"]],
	"leafkin": ["m", "en/leafkin", ["나뭇잎 정령. 숲이 화가 나면 걸어 나와요.", "A leaf spirit that walks out when the forest is angry.", "树叶精灵。森林发怒时会走出来。"]],
	"sporebat": ["m", "en/sporebat", ["포자를 흩뿌리며 날아다니는 박쥐.", "A bat that flies about scattering spores.", "边飞边撒孢子的蝙蝠。"]],
	"bat": ["m", "en/bat", ["밤하늘에서 갑자기 내려오는 작은 박쥐 떼.", "Little bats that drop out of the night sky.", "从夜空中突然扑下来的小蝙蝠群。"]],
	"mimic": ["m", "en/mimic", ["보물 상자인 척 기다리는 괴물. 열기 전에 한 번 더 봐요.", "Waits pretending to be a chest. Look twice before you open.", "假装成宝箱的怪物。打开前再看一眼。"]],
	"shard": ["m", "en/shard", ["수정 조각이 뭉쳐 움직이는 돌덩이. 아주 단단해요.", "Crystal shards stuck together and walking. Very hard.", "水晶碎片聚在一起行走的石块。非常坚硬。"]],
	"imp": ["m", "en/imp", ["불장난을 좋아하는 작은 악마.", "A little devil fond of playing with fire.", "喜欢玩火的小恶魔。"]],
	"magma": ["m", "en/magma", ["녹은 바위로 된 몸. 지나간 자리가 뜨거워요.", "A body of molten rock; the ground stays hot.", "熔岩构成的身体，走过的地方都很烫。"]],
	"yeti": ["m", "en/yeti", ["눈 덮인 산에서 내려온 커다란 털복숭이.", "A big furry thing down from the snowy hills.", "从雪山上下来的大毛怪。"]],
	"wisp": ["m", "en/wisp", ["떠도는 혼불. 가까이 오면 차가운 빛으로 때려요.", "A drifting spirit light that strikes with a cold glow.", "游荡的鬼火，靠近时用冰冷的光攻击。"]],
	"scorp": ["m", "en/scorp", ["독침을 단 사막 전갈. 꼬리를 조심해요.", "A desert scorpion with a poison sting. Mind the tail.", "带毒刺的沙漠蝎子。小心尾巴。"]],
	"cinder": ["m", "en/cinder", ["타다 남은 불씨가 모여 생긴 괴물.", "A creature born from leftover embers.", "由残余火星聚成的怪物。"]],
	"snowwolf": ["m", "en/snowwolf", ["눈보라와 함께 오는 흰 늑대. 무리 지어 사냥해요.", "A white wolf that comes with the blizzard, hunting in packs.", "随暴风雪而来的白狼，成群狩猎。"]],
	"chief": ["b", "en/chief", ["고블린들의 우두머리. 보스 밤마다 부하를 데리고 와요.", "The goblins' boss, back every boss night with his crew.", "哥布林的首领，每个首领之夜都会带着手下出现。"]],
	"hydra": ["b", "en/hydra", ["늪에서 깨어난 머리 여럿 달린 뱀. 머리마다 따로 노려요.", "A many-headed serpent from the swamp; each head has its own aim.", "沼泽中苏醒的多头蛇，每个头都各自瞄准。"]],
	"golem": ["b", "en/golem", ["수정 동굴을 지키던 거인. 느리지만 한 방이 아파요.", "The crystal cave's guardian. Slow, but it hits hard.", "守护水晶洞窟的巨人。很慢，但一击很痛。"]],
	"flame": ["b", "en/flame", ["불의 군주. 화톳불의 빛을 탐내 찾아왔어요.", "The Flame Lord, drawn by the campfire's light.", "火焰领主，被篝火的光芒吸引而来。"]],
	"frost": ["b", "en/frost", ["얼음 여왕. 숨결 한 번에 땅이 얼어붙어요.", "The Frost Queen. One breath and the ground freezes.", "冰霜女王。一口气就能让大地冻结。"]],
	"abyss": ["b", "en/abyss", ["깊은 어둠 속에서 올라온 숨은 주인. 백 번째 밤 너머에서 기다려요.", "The hidden lord from the deep dark, waiting past the hundredth night.", "从深渊中升起的隐秘之主，在第一百个夜晚之后等待。"]],
	"lord_boar": ["l", "en/lord_boar", ["숲 11시 방향의 멧돼지 대장. 땅을 내리찍고 돌진해요.", "The boar chief at 11 o'clock. Slams and charges.", "森林11点方向的野猪首领。会砸地和冲锋。"]],
	"lord_wolf": ["l", "en/lord_wolf", ["숲 1시 방향의 서리 늑대 우두머리. 부채꼴로 할퀴고 달려들어요.", "The frost wolf alpha at 1 o'clock. Claws in a cone, then lunges.", "森林1点方向的霜狼头领。扇形抓击后扑过来。"]],
	"lord_toad": ["l", "en/lord_toad", ["숲 5시 방향의 늪 두꺼비 왕. 내리찍기와 독 숨결을 써요.", "The swamp toad king at 5 o'clock. Slams and poison breath.", "森林5点方向的沼泽蟾蜍王。会砸地和喷毒。"]],
	"lord_crystal": ["l", "en/lord_shard", ["숲 7시 방향의 수정 거인. 주위로 수정 파동을 터뜨려요.", "The crystal giant at 7 o'clock. Bursts crystal waves around it.", "森林7点方向的水晶巨人。会向周围释放水晶冲击波。"]],
}


static func key_of(e: Enemy) -> String:
	if e.fb != "":
		return "lord_" + e.fb
	if e.totem or e.thief or e.trial or e.duel != "":
		return ""
	return e.t if BOOK.has(e.t) else ""


static func name_of(k: String) -> String:
	if k.begins_with("lord_"):
		for b in Data.get_table("lords"):
			if "lord_" + str(b["id"]) == k:
				return str(b["n"])
	return Names.enemy(k)


static func line_of(k: String) -> String:
	var l: Array = BOOK[k][2]
	return Data.L3(l[0], l[1], l[2])


## main.gd kill: writes a first kill into the book. Returns true when it was new.
static func on_kill(g: Node, e: Enemy) -> bool:
	var k := key_of(e)
	if k == "" or Meta.mon.has(k):
		return false
	Meta.mon[k] = true
	var n := Meta.mon.size()
	var em := 0
	for step in [10, 20]:
		if n >= step and not Meta.first.has("mon%d" % step):
			Meta.first["mon%d" % step] = 1
			em += Meta.give(10)
	if n >= BOOK.size() and not Meta.first.has("monall"):
		Meta.first["monall"] = 1
		em += Meta.give(100)
	Meta.save_meta()
	g.hud.note(Data.L3("몬스터 도감: ", "Bestiary: ", "怪物图鉴：") + name_of(k) + " %d/%d" % [n, BOOK.size()]
		+ (Data.L3(" · 불씨 +%d", " · +%d embers", " · 余烬+%d") % em if em > 0 else ""))
	return true
