## ShopPanel — one window for the town (classes.js renderDShop / armoryHtml, engine.js renderShop 'tower'),
## the bag (I) and the tower's "floor cleared" card (#ovFloor). Built on ClassPanel's frame and buttons.
## mode: smith · shop · gem · inn · altar · tower · bag · floor. The game is paused while it is open.
## Esc or Close shuts it (on the floor card, Close means leaving the tower).
class_name ShopPanel
extends ClassPanel

var mode := ""
var _next_btn: Button


func open_mode(m: String) -> void:
	mode = m
	open()
	if m == "floor":
		_fit()
		# after open()'s own deferred focus on Close, so "Climb on" is the default
		(func(): if is_instance_valid(_next_btn): _next_btn.grab_focus()).call_deferred()


## The floor card is a small box in the middle; the shops use the full ClassPanel frame.
func _fit() -> void:
	super._fit()
	if mode == "floor":
		var s := get_viewport().get_visible_rect().size
		var w := minf(460.0, s.x - 24.0)
		_box.position = Vector2((s.x - w) / 2.0, s.y * 0.3)
		_box.custom_minimum_size = Vector2(w, 180)
		_box.size = Vector2(w, 180)


func close() -> void:
	if mode == "floor" and visible:
		visible = false
		game.tower.leave()
		return
	visible = false


func render() -> void:
	if game == null or mode == "":
		return
	for c in _v.get_children():
		c.queue_free()
	var L := Data.L3
	_close.text = L.call("닫기 (Esc)", "Close (Esc)", "关闭 (Esc)")
	var stone: String = L.call("강화석", "Upgrade Stone", "强化石")
	if mode == "bag" or mode == "relic":
		# the bag has two tabs: gear and relics
		var tr := _row()
		for t in [["bag", L.call("장비", "Gear", "装备")], ["relic", L.call("유물", "Relics", "遗物") + " %d/%d" % [game.relics.own.size(), Relics.MAX]]]:
			var b := _button(t[1], mode == t[0])
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var k: String = t[0]
			b.pressed.connect(func(): mode = k; render())
			tr.add_child(b)
	match mode:
		"bag":
			_head.text = L.call("가방 · 장비", "Bag · Gear", "背包 · 装备")
			_bag(stone)
		"relic":
			_head.text = L.call("가방 · 유물", "Bag · Relics", "背包 · 遗物")
			_relics()
		"tower":
			_head.text = Shops.shop_name("tower")[0]
			_tower()
		"floor":
			var t: Tower = game.tower
			_head.text = L.call("%d층 돌파!" % t.flr, "Floor %d cleared!" % t.flr, "第%d层通过！" % t.flr)
			_close.text = L.call("나가기", "Leave", "离开")
			_label(t.summary, 14)
			var r := _row()
			var b := _button(L.call("%d층 도전" % (t.flr + 1), "Climb to floor %d" % (t.flr + 1), "挑战第%d层" % (t.flr + 1)), true)
			b.pressed.connect(func(): visible = false; t.next_floor())
			r.add_child(b)
			_next_btn = b
		_:
			var N := Shops.shop_name(mode)
			_head.text = N[0]
			_label(N[1], 12, DIM)
			_label("%s %d · %s %d" % [L.call("금화", "Gold", "金币"), game.gold, stone, game.estone], 13, GOLD)
			if mode == "smith":
				_armory(stone)
			else:
				var sh: Shops = game.shops
				for it in sh.items(mode):
					var off: bool = it.get("off", false)
					var r := _row()
					# sprites.js sprIconHtml: the illustrated icon in front of the row
					var ic := SpriteArt.shop_icon(it["k"])
					if ic != null:
						var tr := TextureRect.new()
						tr.texture = ic
						tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
						tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
						tr.custom_minimum_size = Vector2(28, 28)
						tr.size_flags_vertical = Control.SIZE_SHRINK_CENTER
						tr.modulate.a = 0.5 if off else 1.0
						r.add_child(tr)
					var l := Label.new()
					l.text = Hud.clean(it["n"] + " — " + it["d"])
					l.add_theme_font_size_override("font_size", 13)
					l.add_theme_color_override("font_color", Color(DIM, 0.7) if off else INK)
					l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
					l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
					r.add_child(l)
					var es: int = int(it.get("es", 0))
					var can: bool = game.gold >= it["g"] and game.estone >= es
					var b := _button(("%dG" % it["g"]) + (" · %s %d" % [stone, es] if es > 0 else ""), not off and can)
					b.disabled = off or not can
					var k: String = it["k"]
					var m := mode
					b.pressed.connect(func(): sh.buy(m, k); _after())
					r.add_child(b)


func _line(text: String, btn: String, ok: bool, f: Callable, dim := false) -> void:
	var r := _row()
	var l := Label.new()
	l.text = Hud.clean(text)
	l.add_theme_font_size_override("font_size", 13)
	l.add_theme_color_override("font_color", Color(DIM, 0.7) if dim else INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	r.add_child(l)
	if btn != "":
		var b := _button(btn, ok)
		b.disabled = not ok
		b.pressed.connect(func(): f.call(); _after())
		r.add_child(b)


func _stat(id: String) -> String:
	var e := Gear.item(id)
	var m: float = 1.0 + 0.1 * game.gear.lv(id)
	var a: Array[String] = []
	if e.has("atk"): a.append(Data.L3("공격 ", "ATK ", "攻击 ") + str(roundi(float(e["atk"]) * m)))
	if e.has("def"): a.append(Data.L3("방어 ", "DEF ", "防御 ") + str(roundi(float(e["def"]) * m)))
	if e.has("hp"): a.append(Data.L3("체력 ", "HP ", "生命 ") + str(roundi(float(e["hp"]) * m)))
	if e.has("spd"): a.append(Data.L3("속도 +", "Speed +", "速度 +") + str(roundi(float(e["spd"]) * 100)) + "%")
	if e.has("regen"): a.append(Data.L3("재생 ", "Regen ", "再生 ") + str(e["regen"]) + "/s")
	return " · ".join(a)


func _iname(id: String) -> String:
	var lv: int = game.gear.lv(id)
	return Gear.item(id).get("n", id) + (" +%d" % lv if lv > 0 else "")


## classes.js armoryHtml: one offer per slot (the class weapon line for the weapon), then gear upgrades.
func _armory(stone: String) -> void:
	var L := Data.L3
	var gr: Gear = game.gear
	_h3(L.call("장비 판매", "Gear for sale", "出售装备") + " · " + L.call("라운드가 오를수록 더 좋은 장비가 들어와요", "Better gear arrives as rounds go up", "回合越高货越好"))
	var wo := gr.weapon_offer()
	if wo.is_empty():
		_line(Gear.slot_name("weapon") + " — " + L.call("지금 직업 무기보다 좋은 무기가 아직 없어요 (직업 창에서 합성)", "Nothing better than your class weapon yet (fuse it in the class panel)", "暂无比职业武器更好的武器（在职业面板合成）"), "", false, Callable(), true)
	else:
		_line(Gear.slot_name("weapon") + " · " + Gear.item(wo[0]).get("n", "") + " — " + _stat(wo[0]) + " · " + L.call("지금: ", "Now: ", "当前：") + _iname(game.cls.wid),
			"%dG" % wo[1], game.gold >= wo[1], func(): gr.buy(wo[0], wo[1]))
	for sl in ["head", "body", "hands", "feet", "neck", "acc"]:
		var id := gr.best_buy(sl)
		var nm := Gear.slot_name(sl)
		if id == "":
			_line(nm + " — " + L.call("지금 살 수 있는 더 좋은 장비가 없어요", "Nothing better to buy right now", "暂时没有更好的可买"), "", false, Callable(), true)
			continue
		var pr := gr.buy_price(id)
		var cur: String = ", ".join([gr.eq["acc1"], gr.eq["acc2"]].filter(func(x): return x != "").map(func(x): return Gear.item(x).get("n", ""))) if sl == "acc" else (Gear.item(gr.eq[sl]).get("n", "-") if gr.eq[sl] != "" else "-")
		_line(nm + " · " + Gear.item(id).get("n", "") + " — " + _stat(id) + " · " + L.call("지금: ", "Now: ", "当前：") + (cur if cur != "" else "-"),
			"%dG" % pr, game.gold >= pr, func(): gr.buy(id, pr))
	_h3(L.call("장비 강화", "Upgrade gear", "强化装备") + " · +10" + L.call("까지", " max", "为止"))
	var any := false
	for sl in Gear.SLOTS:
		var id: String = gr.eq[sl]
		if id == "":
			continue
		any = true
		var lv := gr.lv(id)
		var c := gr.enh_cost(id)
		_line(_iname(id) + " — " + _stat(id), "MAX" if lv >= 10 else "%dG · %s %d" % [c["g"], stone, c["es"]], gr.can_enhance(id), func(): gr.enhance(id), lv >= 10)
	if not any:
		_label(L.call("착용한 장비가 없어요", "No gear worn yet", "还没有装备"), 12, DIM)
	_label(L.call("직업 무기 강화와 합성은 직업 창(%s)에서 해요. 강화석은 잡화점에서도 살 수 있어요",
		"Upgrade and fuse your class weapon in the class panel (%s). Stones are also sold at the general store",
		"职业武器的强化与合成在职业面板 (%s)。强化石也可在杂货店购买") % Controls.key_name("class"), 11, DIM)


func _bag(stone: String) -> void:
	var L := Data.L3
	var gr: Gear = game.gear
	_h3(L.call("착용 중", "Worn", "已装备"))
	_line(Gear.slot_name("weapon") + " · " + _iname(game.cls.wid), "", false, Callable())
	for sl in Gear.SLOTS:
		var id: String = gr.eq[sl]
		var nm := Gear.slot_name("acc" if sl.begins_with("acc") else sl)
		if id == "":
			_line(nm + " · -", "", false, Callable(), true)
		else:
			_line(nm + " · " + _iname(id) + " — " + _stat(id), L.call("벗기", "Take off", "卸下"), true, func(): gr.unequip(sl))
	var sc := gr.set_counts()
	for k in sc:
		if sc[k] >= 2:
			_label(L.call("세트 ", "Set ", "套装 ") + k + " ×%d" % sc[k], 12, Color("#c9a6ff"))
	_h3(L.call("가방", "Bag", "背包") + " (%d)" % gr.inv.size())
	if gr.inv.is_empty():
		_label(L.call("가방이 비었어요. 고정 보스와 도전의 탑에서 장비가 나와요", "The bag is empty. Lords and the Challenge Tower drop gear", "背包是空的。固定首领和挑战之塔会掉落装备"), 12, DIM)
	for id in gr.inv.duplicate():
		var e := Gear.item(id)
		if e.get("slot", "") in ["weapon", "relic"]:
			_line("[" + Gear.slot_name(e.get("slot", "")) + "] " + _iname(id) + " — " + L.call("직업 무기만 쓸 수 있어요", "Only the class weapon can be used", "只能使用职业武器"), "", false, Callable(), true)
			continue
		_line("[" + Gear.slot_name(e.get("slot", "")) + "] " + _iname(id) + " — " + _stat(id), L.call("장착", "Equip", "装备"), true, func(): gr.equip(id))
	_h3(L.call("재료", "Materials", "材料"))
	_label("%s %dG · %s %d · %s %d · %s %d · %s %d · %s %d" % [L.call("금화", "Gold", "金币"), game.gold, stone, game.estone,
		L.call("보스의 혼", "Boss Soul", "首领之魂"), game.soul, L.call("폭탄", "Bombs", "炸弹"), game.shops.bombs,
		L.call("탑 입장권", "Tower Ticket", "塔入场券"), game.tickets, L.call("탑 증표", "Tower tokens", "塔之证"), game.tokens], 13)


## The relics held this run, with their partner card ("resonance": ×1.5 with that card taken).
func _relics() -> void:
	var L := Data.L3
	var rl: Relics = game.relics
	if rl.own.is_empty():
		_label(L.call("아직 유물이 없어요. 숲의 군주(10%)와 습격 보스(30%)가 가끔 떨어뜨려요. 한 판에 최대 6개.",
			"No relics yet. Forest lords (10%) and raid bosses (30%) sometimes drop one. Up to 6 a run.",
			"还没有遗物。森林领主（10%）和突袭首领（30%）偶尔掉落。每局最多6个。"), 12, DIM)
	for id in rl.own:
		var r := _row()
		r.add_child(Relics.icon_ctl(id, 30))
		var l := Label.new()
		var rs := rl.res(id)
		l.text = Relics.name_of(id) + " — " + Relics.desc_of(id) + "
" + (L.call("공명 중! 효과 ×1.5", "Resonating! Effect ×1.5", "共鸣中！效果×1.5") if rs else L.call("공명 카드: ", "Resonance card: ", "共鸣卡：") + Relics.pair_name(id))
		l.add_theme_font_size_override("font_size", 13)
		l.add_theme_color_override("font_color", Color("#ffe08a") if rs else INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r.add_child(l)


## engine.js renderShop('tower') + the Defense ticket line (classes.js).
func _tower() -> void:
	var L := Data.L3
	var t: Tower = game.tower
	_label(L.call("탑 입장권 %d장 · 들어갈 때마다 1장. 습격 보스·고정 보스를 잡으면 얻어요. 한 번 들어가면 나올 때까지 여러 층을 계속 오를 수 있어요" % game.tickets,
		"Tower tickets: %d · 1 per entry. Earned from raid bosses and forest lords. One entry lets you climb floors until you leave" % game.tickets,
		"塔入场券 %d张 · 每次进入消耗1张。击败来袭首领和固定首领获得。进入一次可连续攀登直到离开" % game.tickets), 13, GOLD)
	_label(L.call("최고 기록 %d층 · 보유 탑 증표 %d개. 탑 안에서는 시간이 흐르지 않고, 쓰러져도 잃는 것 없이 밖으로 나와요." % [t.best, game.tokens],
		"Best floor %d · %d tower tokens. Time stands still inside, and falling just puts you outside with nothing lost." % [t.best, game.tokens],
		"最高纪录 %d层 · 持有塔之证 %d个。塔内时间不流动，倒下也只会被送出塔外，不会损失任何东西。" % [t.best, game.tokens]), 13)
	_h3(L.call("도전하기", "Challenge", "挑战"))
	var day: bool = game.director.phase == "day"
	for f in t.starts():
		_line(L.call("%d층부터 도전" % f, "Start at floor %d" % f, "从第%d层开始" % f) + " — " + (L.call("처음부터 차근차근", "From the very start", "从头开始") if f == 1 else L.call("5층마다 기록되는 체크포인트", "Checkpoint every 5 floors", "每5层一个检查点")),
			L.call("입장", "Enter", "进入") if day else L.call("낮에만", "Day only", "仅白天"), day and game.tickets > 0, func(): t.enter(f))
	_h3(L.call("증표 상점 · 영구 강화", "Token shop · permanent upgrades", "证物商店 · 永久强化"))
	for i in Tower.TOKEN_SHOP.size():
		var o: Dictionary = Tower.TOKEN_SHOP[i]
		var lv: int = t.tbuy.get(o["id"], 0)
		var c := t.token_cost(o)
		var mx: bool = lv >= int(o["max"])
		var nm := Tower.token_name(o["id"])
		_line("%s (%d/%d) — %s" % [nm[0], lv, o["max"], nm[1]], L.call("완료", "Done", "完成") if mx else L.call("%d 증표" % c, "%d tokens" % c, "%d 证" % c),
			not mx and game.tokens >= c, func(): t.buy_token(i), mx)
	_label(L.call("장비는 탑 안에서 파밍할 수 있어요. 층이 높을수록 더 좋은 등급이 드물게 떨어지고, 15층부터는 탑 전용 장비(탑지기의 투구, 등반가의 장화, 탑의 심장, 정상의 검)도 아주 드물게 나와요.",
		"Gear can be farmed in the tower. Higher floors rarely drop better tiers, and from floor 15 the tower's own gear (Warden's Helm, Climber's Boots, Tower Heart, Summit Blade) very rarely appears.",
		"塔内可以刷装备。层数越高越可能掉落更好的品级，15层起极少数情况下会出现塔专属装备（守塔人头盔、攀登者长靴、塔之心、山顶之剑）。"), 11, DIM)
