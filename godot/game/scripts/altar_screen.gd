## AltarScreen — "Ember Altar" from the title (web world.js renderMeta, the Defense list in gacha.js): spend embers
## on lasting upgrades. "Always-on abilities" apply in every run; "New game bonuses" from the next new game,
## including the extra starting-augment slots (60 and 150 embers). Levels show as Lv n/max with pips.
## Embers are earned and spent only in the game: nothing here is sold for money (COMPLIANCE.md).
class_name AltarScreen
extends MenuScreen


func render() -> void:
	_title.text = Data.L3("불씨 제단", "Ember Altar", "余烬祭坛")
	_em.text = Hud.clean(Data.L3("모은 불씨 %d", "Embers %d", "余烬 %d") % Meta.em + (Data.L3(" · 최고 기록 라운드 %d", " · Best: round %d", " · 最高纪录 第%d回合") % Meta.best if Meta.best > 0 else ""))
	_clear_body()
	_body.add_child(_lbl(Data.L3("게임이 끝날 때 막은 라운드 수만큼, 그리고 보스·숲의 고정 보스를 쓰러뜨릴 때, 첫 전직·첫 히든 직업·장 첫 돌파 같은 \"처음 달성\" 때 불씨가 모여요. 도전 규칙을 켠 판은 1.5배. 불씨는 게임 안에서만 벌고 써요. 증강 뽑기는 타이틀의 \"증강 도감\"에서 해요.",
		"Embers come from the rounds you held (paid when the run ends), from bosses and forest lords, and from firsts like your first promotion, first hidden class or a chapter cleared for the first time. Runs with challenge rules pay 1.5×. Embers are earned and spent only in the game. Draw augments from \"Augment Codex\" on the title screen.",
		"游戏结束时按守住的回合数获得余烬，击败首领与森林首领、首次转职·首个隐藏职业·首次突破章节等\"首次达成\"也会获得。开启挑战规则的一局×1.5。余烬只能在游戏中获得和使用。增强抽取请在标题画面的\"增强图鉴\"中进行。"),
		12, DIM, HORIZONTAL_ALIGNMENT_LEFT))
	for grp in [[1, Data.L3("늘 적용되는 능력", "Always-on abilities", "常驻能力")], [2, Data.L3("새 게임 시작 보너스", "New game bonuses", "新游戏开局加成")]]:
		_body.add_child(_head(grp[1]))
		for u in Meta.mups():
			if int(u["g"]) != grp[0]:
				continue
			var lv := Meta.mlv(u["id"])
			var mx: int = u["max"]
			var c := Meta.mup_cost(u)
			var b := _row("%s · Lv %d/%d" % [u["n"], lv, mx], u["d"],
				Data.L3("최대", "MAX", "满级") if c <= 0 else Data.L3("불씨 %d", "%d embers", "余烬 %d") % c,
				GOLD if lv >= mx else INK)
			b.disabled = c <= 0 or Meta.em < c
			b.set_meta("fid", u["id"])
			var id: String = u["id"]
			b.pressed.connect(func():
				if Meta.buy_mup(id):
					_sfx("upgrade")
					_rerender(id))
			_body.add_child(b)
