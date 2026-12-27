## Story — short scenes by the fire: an opening when a run starts, one every 10 rounds (at the dawn after rounds
## 10, 20 … 90) and an ending after round 100. 3–4 lines each, shown one at a time in a box at the bottom;
## a tap / click / Enter / Space shows the next line, "Skip" closes it. The game waits while it is open.
## Scenes seen once are kept (Meta.story) and can be watched again from Augment Codex → Story.
class_name Story
extends Control

## id -> [[ko, en, zh] title, [[speaker id, [ko, en, zh]], …]]. Speakers: "" narration · "k" the fire keeper · "me".
const SCENES := {
	"s0": [["마지막 불", "The Last Fire", "最后的火"], [
		["", ["숲 한가운데, 꺼지지 않은 불이 하나 남아 있어요.", "In the middle of the forest, one fire is still burning.", "森林中央，还剩下一堆没有熄灭的火。"]],
		["k", ["어서 와요. 오늘 밤부터 이 불을 같이 지켜 줄래요?", "Welcome. Will you help me keep this fire from tonight on?", "欢迎。从今晚起，愿意和我一起守护这堆火吗？"]],
		["me", ["네. 불이 꺼지지 않게 할게요.", "Yes. I won't let it go out.", "好。我不会让它熄灭的。"]]]],
	"s1": [["첫 손님들", "First Guests", "第一批客人"], [
		["k", ["열 밤을 버텼네요. 불빛을 보고 사람들이 하나둘 찾아오기 시작했어요.", "Ten nights held. People have started coming, drawn by the light.", "撑过了十个夜晚。人们被火光吸引，开始陆续前来。"]],
		["me", ["다들 지쳐 보여요.", "They all look tired.", "大家看起来都很疲惫。"]],
		["k", ["따뜻한 국 한 그릇이면 금방 웃을 거예요. 이 불이 그런 곳이 되면 좋겠어요.", "A warm bowl of soup and they'll smile again. I hope this fire can be that kind of place.", "一碗热汤就能让他们重新笑起来。希望这堆火能成为那样的地方。"]]]],
	"s2": [["숲의 목소리", "Voice of the Forest", "森林之声"], [
		["", ["밤마다 숲 쪽에서 낮은 울음소리가 들려요.", "Every night a low cry comes from the trees.", "每晚都会从森林那边传来低沉的哭声。"]],
		["k", ["괴물들도 원래는 숲의 일부였대요. 어둠이 짙어지면서 길을 잃은 거죠.", "They say the monsters were once part of the forest. They lost their way as the dark grew.", "听说怪物们原本也是森林的一部分。黑暗变浓后，它们迷失了方向。"]],
		["me", ["그럼 이 불이 길잡이가 될 수도 있겠네요.", "Then maybe this fire can show them the way.", "那么这堆火也许能为它们指路。"]]]],
	"s3": [["불지기의 이야기", "The Keeper's Tale", "守火人的故事"], [
		["k", ["나도 처음엔 혼자였어요. 이 불 하나 붙잡고 겨울을 났죠.", "I was alone at first too. I got through a winter holding on to this one fire.", "我一开始也是一个人。守着这一堆火熬过了一个冬天。"]],
		["k", ["그런데 지금은 이렇게 북적이네요. 당신 덕분이에요.", "And now look how busy it is. That's thanks to you.", "可现在这么热闹。都多亏了你。"]],
		["me", ["우리 모두 덕분이죠.", "Thanks to all of us.", "是多亏了我们大家。"]]]],
	"s4": [["깊어지는 밤", "The Night Grows Deep", "夜渐深"], [
		["", ["요즘 밤이 조금씩 길어지고 있어요.", "The nights are getting a little longer lately.", "最近夜晚一点点变长了。"]],
		["k", ["숲 깊은 곳에서 무언가 깨어나고 있어요. 더 큰 것이 올 거예요.", "Something is waking deep in the forest. Bigger things will come.", "森林深处有什么东西正在苏醒。会有更大的东西到来。"]],
		["me", ["괜찮아요. 우리에겐 동료가 있잖아요.", "It's all right. We have friends now.", "没关系。我们有伙伴了。"]]]],
	"s5": [["절반", "Halfway", "一半"], [
		["k", ["쉰 번째 아침이에요. 처음 만났을 때가 엊그제 같은데.", "The fiftieth morning. It feels like we met only yesterday.", "第五十个早晨了。初次见面仿佛就在昨天。"]],
		["me", ["불이 처음보다 훨씬 커졌어요.", "The fire is much bigger than it was.", "火比当初旺多了。"]],
		["k", ["불은 나눌수록 커지거든요. 조금만 더 힘내요.", "A fire grows the more it's shared. Just a little longer.", "火越分享越旺。再加把劲。"]]]],
	"s6": [["얼어붙은 바람", "A Frozen Wind", "冰冻之风"], [
		["", ["북쪽에서 차가운 바람이 불어와 숲이 하얗게 얼었어요.", "A cold wind from the north has frozen the forest white.", "北方吹来寒风，森林被冻得一片雪白。"]],
		["k", ["얼음 여왕이 이 불을 탐내고 있어요. 따뜻한 걸 잊어버린 거죠.", "The Frost Queen wants this fire. She has forgotten what warmth is.", "冰霜女王觊觎这堆火。她已经忘记了温暖。"]],
		["me", ["그럼 기억나게 해 줘야겠네요.", "Then we'll have to remind her.", "那就让她想起来吧。"]]]],
	"s7": [["불꽃의 그림자", "Shadow of the Flame", "火焰之影"], [
		["k", ["불도 너무 크면 모든 걸 태워 버려요. 불의 군주가 그랬죠.", "Too big a fire burns everything. That's what happened to the Flame Lord.", "火太大会烧尽一切。火焰领主就是这样。"]],
		["me", ["우리 불은 지키는 불이에요. 태우는 불이 아니라.", "Ours is a fire for keeping, not for burning.", "我们的火是用来守护的，不是用来焚烧的。"]],
		["k", ["그 마음이면 충분해요.", "That's all it takes.", "有这份心就够了。"]]]],
	"s8": [["마지막 준비", "Last Preparations", "最后的准备"], [
		["", ["캠프 사람들이 밤새 장작을 쌓고 활을 손질해요.", "All night the camp stacks firewood and mends bows.", "营地的人们彻夜堆柴、修弓。"]],
		["k", ["백 번째 밤이 다가와요. 숲의 가장 깊은 어둠이 올 거예요.", "The hundredth night is coming. The deepest dark of the forest will come with it.", "第一百个夜晚就要到了。森林最深的黑暗将随之而来。"]],
		["me", ["다 같이 맞이하면 돼요.", "We'll face it together.", "大家一起面对就好。"]]]],
	"s9": [["새벽 직전", "Just Before Dawn", "黎明之前"], [
		["k", ["아흔 번의 밤. 이제 열 번 남았어요.", "Ninety nights. Ten to go.", "九十个夜晚。还剩十个。"]],
		["k", ["무서우면 불을 봐요. 우리가 같이 지켜 온 불이에요.", "If you're scared, look at the fire. It's the one we kept together.", "害怕的时候就看看火。那是我们一起守护的火。"]],
		["me", ["네. 끝까지 같이 가요.", "I will. Let's go all the way together.", "嗯。一起走到最后。"]]]],
	"end": [["백 번째 아침", "The Hundredth Morning", "第一百个早晨"], [
		["", ["백 번째 밤이 지나고, 숲 위로 해가 떠올라요.", "The hundredth night passes, and the sun rises over the forest.", "第一百个夜晚过去，太阳从森林上方升起。"]],
		["k", ["해냈어요. 어둠이 걷히고 숲이 다시 숨을 쉬어요.", "We did it. The dark has lifted and the forest is breathing again.", "我们做到了。黑暗散去，森林重新开始呼吸。"]],
		["me", ["이제 이 불은 모두의 불이에요.", "Now this fire belongs to everyone.", "现在这堆火属于每一个人。"]],
		["", ["불은 오늘도 따뜻하게 타올라요. 고마워요, 불을 지켜 줘서.", "The fire burns warm again today. Thank you for keeping it.", "今天的火依旧温暖地燃烧着。谢谢你守护了它。"]]]],
}

signal closed

const INK := Color("#f6eedc")
const GOLD := Color("#ffd27a")
const DIM := Color("#b9ad94")

var game: Node
var id := ""
var line := 0
var _box: PanelContainer
var _who: Label
var _txt: Label
var _skip: Button
var _next: Button


static func for_round(held: int) -> String:
	if held >= 100:
		return "end"
	if held > 0 and held % 10 == 0 and held < 100:
		return "s%d" % (held / 10)
	return ""


static func title_of(sid: String) -> String:
	var t: Array = SCENES[sid][0]
	return Data.L3(t[0], t[1], t[2])


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.35)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)
	_box = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.101, 0.075, 0.056, 0.95)
	sb.border_color = Color(GOLD, 0.45)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(14)
	sb.content_margin_left = 18
	sb.content_margin_right = 18
	sb.content_margin_top = 12
	sb.content_margin_bottom = 12
	_box.add_theme_stylebox_override("panel", sb)
	add_child(_box)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	_box.add_child(v)
	_who = Label.new()
	_who.add_theme_font_size_override("font_size", 14)
	_who.add_theme_color_override("font_color", GOLD)
	v.add_child(_who)
	_txt = Label.new()
	_txt.add_theme_font_size_override("font_size", 17)
	_txt.add_theme_color_override("font_color", INK)
	_txt.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_txt)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)
	_skip = Button.new()
	_skip.pressed.connect(close)
	row.add_child(_skip)
	_next = Button.new()
	_next.pressed.connect(advance)
	row.add_child(_next)
	visible = false
	get_viewport().size_changed.connect(_fit)


func play(sid: String) -> void:
	if not SCENES.has(sid):
		return
	id = sid
	line = 0
	if not Meta.story.has(sid):
		Meta.story[sid] = true
		Meta.save_meta()
	visible = true
	_show()
	_next.grab_focus.call_deferred()


func _show() -> void:
	var L: Array = SCENES[id][1][line]
	var who: String = L[0]
	var sp := Data.L3("불지기", "Fire Keeper", "守火人") if who == "k" else Data.L3("나", "Me", "我") if who == "me" else ""
	_who.text = title_of(id) + ("  ·  " + sp if sp != "" else "")
	_txt.text = Data.L3(L[1][0], L[1][1], L[1][2])
	_txt.add_theme_color_override("font_color", DIM if who == "" else INK)
	var last: bool = line >= SCENES[id][1].size() - 1
	_skip.text = Data.L3("건너뛰기", "Skip", "跳过")
	_skip.visible = not last
	_next.text = Data.L3("닫기", "Close", "关闭") if last else Data.L3("다음 →", "Next →", "下一句 →")
	_fit()
	# the wrapped text knows its height only after a layout pass
	await get_tree().process_frame
	_fit()


func advance() -> void:
	if not visible:
		return
	if line >= SCENES[id][1].size() - 1:
		close()
		return
	line += 1
	_show()


func close() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func _gui_input(ev: InputEvent) -> void:
	# a tap anywhere outside the buttons shows the next line
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		advance()
		accept_event()


func _fit() -> void:
	var s := get_viewport().get_visible_rect().size
	var w := minf(640.0, s.x - 20.0)
	_txt.custom_minimum_size = Vector2(w - 36.0, 0)
	_box.custom_minimum_size = Vector2(w, 0)
	_box.size = Vector2(w, 0)
	_box.size = Vector2(w, _box.get_combined_minimum_size().y)
	var bottom := s.y - 24.0 - (TouchUI.BOTTOM + TouchUI.STACK if Controls.touch_mode else 70.0)
	_box.position = Vector2((s.x - w) / 2.0, maxf(8.0, bottom - _box.size.y))
