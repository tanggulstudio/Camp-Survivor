## DiffScreen — "Choose a difficulty" after New game (web #ovDiff, ui.js newGame / net.js DIFF, MUTS, renderMut).
## Easy / Normal / Hard, and the challenge rules above them (one line below while locked): locked until round 100 has been cleared once
## (defense.js META.dwin), then each can be switched on (+20 % XP each; embers ×1.5 with any rule on).
## Picking a difficulty sets Meta.diff and Meta.mut and goes on to the class pick.
class_name DiffScreen
extends MenuScreen

signal chosen(diff: String)

var sel: Array = []


func open() -> void:
	sel = Meta.mut.duplicate() if Meta.dwin else []
	super.open()


func render() -> void:
	_title.text = Data.L3("난이도를 골라 주세요", "Choose a difficulty", "请选择难度")
	_em.text = Data.L3("불씨 %d", "Embers %d", "余烬 %d") % Meta.em
	_close.tooltip_text = Data.L3("돌아가기", "Back", "返回")
	_clear_body()
	_body.add_child(_lbl(Data.L3("나중에 바꿀 수는 없어요. 처음이라면 쉬움부터 시작해도 좋아요.", "You can't change it later. Easy is a fine place to start.", "之后无法更改。第一次玩可以从简单开始。"), 13, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	# challenge rules (net.js renderMut, locked by defense.js until the first full clear)
	if Meta.dwin:
		_body.add_child(_head(Data.L3("도전 규칙 (선택)", "Challenge rules (optional)", "挑战规则（可选）")))
		_body.add_child(_lbl(Data.L3("더 어려운 규칙을 켤 수 있어요. 규칙 하나마다 경험치 +20%%, 하나라도 켜면 불씨 1.5배.", "Turn on harder rules if you like. Each rule gives +20%% XP; any rule on pays 1.5× embers.", "可以开启更难的规则。每条规则经验+20%%，开启任意规则余烬×1.5。").replace("%%", "%"), 12, DIM, HORIZONTAL_ALIGNMENT_LEFT))
		var g := GridContainer.new()
		g.columns = 2
		g.add_theme_constant_override("h_separation", 8)
		g.add_theme_constant_override("v_separation", 8)
		g.set_meta("mutgrid", true)
		for m in Meta.muts():
			var on: bool = sel.has(m["id"])
			var b := _row((Data.L3("[켬] ", "[ON] ", "[开] ") if on else "") + m["n"], m["d"],
				Data.L3("켬", "ON", "开") if on else Data.L3("끔", "OFF", "关"), GOLD if on else INK, GOLD if on else Color(1, 1, 1, 0.12))
			b.set_meta("fid", "mut_" + m["id"])
			var id: String = m["id"]
			b.pressed.connect(func():
				if sel.has(id):
					sel.erase(id)
				else:
					sel.append(id)
				_sfx("tab")
				_rerender("mut_" + id))
			g.add_child(b)
		_body.add_child(g)
		_body.add_child(_head(Data.L3("난이도", "Difficulty", "难度")))
	for d in Meta.diffs():
		var b := _row(d["n"], d["d"], "", d["col"], Color(d["col"], 0.6))
		b.set_meta("fid", "diff_" + d["id"])
		var id: String = d["id"]
		b.pressed.connect(func():
			Meta.diff = id
			Meta.mut = sel.duplicate()
			_sfx("tap")
			visible = false
			chosen.emit(id))
		_body.add_child(b)
	if not Meta.dwin:
		_body.add_child(_lbl(Data.L3("도전 규칙 (잠김)", "Challenge rules (locked)", "挑战规则（锁定）") + " · " + Data.L3("100라운드를 한 번 끝까지 막아 내면 열려요", "Unlocks after you clear all 100 rounds once", "完整守住100回合一次后解锁"), 12, DIM, HORIZONTAL_ALIGNMENT_LEFT))


func _focus_first() -> void:
	if _focus_id == "":
		_focus_id = "diff_normal"
	super._focus_first()


func _fit_body() -> void:
	super._fit_body()
	var w := _scroll.size.x - 14.0
	for g in _body.get_children():
		if g is GridContainer and g.has_meta("mutgrid"):
			g.columns = 2 if w >= 460.0 else 1
			for c in g.get_children():
				c.custom_minimum_size.x = (w - 8.0 * (g.columns - 1)) / g.columns
