## NetPanel — the "Play together" window (J): your name, open a room or join one by address, who is in,
## and leave. The web build cannot open game connections, so there it only says so.
## With Steam running there are two more buttons: a friends-only Steam room, and inviting friends to it from the
## Steam overlay (friends then join from the invite or "Join game"; no address needed).
## Nothing typed here is saved; the name is sent only to the other players in the room.
class_name NetPanel
extends PanelContainer

var game: Node
var _name: LineEdit
var _agree: CheckBox            # connection notice, unticked until the player ticks it (COMPLIANCE item 6)
var _addr: LineEdit
var _host: Button
var _join: Button
var _leave: Button
var _steam_host: Button
var _invite: Button
var _close: Button
var _status: Label
var _title: Label
var _list: Label
var _key := ""


func _ready() -> void:
	visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.101, 0.075, 0.056, 0.96)
	sb.border_color = Color(UiKit.BRASS, 0.85)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 12
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(14)
	add_theme_stylebox_override("panel", sb)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	v.custom_minimum_size = Vector2(340, 0)
	add_child(v)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 18)
	_title.add_theme_color_override("font_color", Color("#ffd27a"))
	v.add_child(_title)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(340, 0)
	_status.add_theme_font_size_override("font_size", 13)
	_status.add_theme_color_override("font_color", Color("#e8e2d0"))
	v.add_child(_status)
	_name = LineEdit.new()
	_name.max_length = 10
	_name.text = ""
	v.add_child(_name)
	_addr = LineEdit.new()
	_addr.text = "127.0.0.1"
	v.add_child(_addr)
	_agree = CheckBox.new()
	_agree.button_pressed = false
	_agree.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_agree.custom_minimum_size = Vector2(340, 0)
	_agree.add_theme_font_size_override("font_size", 12)
	_agree.toggled.connect(func(_on): refresh())
	v.add_child(_agree)
	_steam_host = _btn(v)
	_steam_host.pressed.connect(func():
		game.net.host_steam()
		refresh())
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 8)
	v.add_child(h)
	_host = _btn(h)
	_host.pressed.connect(func():
		game.net.host_game(_name.text)
		refresh())
	_join = _btn(h)
	_join.pressed.connect(func():
		game.net.join(_addr.text, _name.text)
		refresh())
	_invite = _btn(v)
	_invite.pressed.connect(func(): SteamLink.invite_overlay())
	_leave = _btn(v)
	_leave.pressed.connect(func():
		game.net.leave()
		refresh())
	_list = Label.new()
	_list.add_theme_font_size_override("font_size", 13)
	_list.add_theme_color_override("font_color", Color("#9fe0ff"))
	v.add_child(_list)
	_close = _btn(v)
	_close.pressed.connect(toggle)


func _btn(parent: Control) -> Button:
	var b := Button.new()
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_size_override("font_size", 14)
	parent.add_child(b)
	return b


func toggle() -> void:
	visible = not visible
	refresh()
	if visible:
		(_name if _name.editable else _close).grab_focus.call_deferred()


func _local_ip() -> String:
	for a in IP.get_local_addresses():
		if a.count(".") == 3 and (a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172.")):
			return a
	return "127.0.0.1"


func refresh() -> void:
	var n: Net = game.net
	var ok := Net.supported()
	var on := n.active() or n.role == "joining"
	_title.text = Data.L3("함께하기 (최대 4명)", "Play together (up to 4)", "一起玩（最多4人）")
	_name.placeholder_text = Data.L3("내 이름 (다른 사람에게 보여요)", "Your name (others see it)", "我的名字（其他人可见）")
	_addr.placeholder_text = Data.L3("호스트 주소 (예: 192.168.0.5)", "Host address (e.g. 192.168.0.5)", "房主地址（例：192.168.0.5）")
	_host.text = Data.L3("방 열기", "Open a room", "开房")
	_join.text = Data.L3("참가", "Join", "加入")
	_leave.text = Data.L3("나가기", "Leave", "离开")
	_close.text = Data.L3("닫기 (J)", "Close (J)", "关闭 (J)")
	_name.editable = ok and not on
	_addr.editable = ok and not on
	_name.visible = ok and not on
	_addr.visible = ok and not on
	_host.visible = ok and not on
	_join.visible = ok and not on
	_agree.visible = ok and not on
	var steam := Net.steam_ready()
	_steam_host.visible = ok and not on and steam
	_steam_host.text = Data.L3("Steam 친구와 방 열기", "Open a room for Steam friends", "为Steam好友开房")
	_invite.visible = n.is_host() and n.via_steam
	_invite.text = Data.L3("Steam 친구 초대", "Invite Steam friends", "邀请Steam好友")
	if steam:
		_agree.text = Data.L3("(필수) Steam 방은 내 Steam 이름이 Steam(Valve) 중계를 거쳐 같은 방 사람에게 전달되고, 주소로 여는 방은 내 이름과 이 PC의 네트워크 주소(IP)가 같은 방 사람의 게임에 직접 전달돼요. 이 게임은 아무 데도 저장하지 않으며, 나가면 연결이 끊겨요. 이 내용에 동의합니다",
			"(Required) In a Steam room your Steam name reaches the people in the room through Steam's (Valve's) relay; in a room opened by address your name and this PC's network address (IP) go straight to their games. This game stores none of it, and leaving ends the connection. I agree",
			"（必选）Steam房间会通过Steam（Valve）中继把我的Steam名字发送给同房间玩家；用地址开的房间会把我的名字和本机网络地址（IP）直接发送给他们的游戏。本游戏不做任何保存，离开即断开。我同意")
	else:
		_agree.text = Data.L3("(필수) 방을 열거나 참가하면 내 이름과 이 PC의 네트워크 주소(IP)가 같은 방 사람의 게임에 직접 전달돼요. 외부 서버를 거치지 않고, 아무 데도 저장하지 않으며, 나가면 연결이 끊겨요. 이 내용에 동의합니다",
			"(Required) Opening or joining a room sends your name and this PC's network address (IP) straight to the games of the people in the room. No outside server, nothing is stored, and leaving ends the connection. I agree",
			"（必选）开房或加入后，我的名字和本机网络地址（IP）会直接发送给同房间玩家的游戏。不经过外部服务器，不做任何保存，离开即断开。我同意")
	_host.disabled = not _agree.button_pressed
	_join.disabled = not _agree.button_pressed
	_steam_host.disabled = not _agree.button_pressed
	_leave.visible = ok and on
	var st := ""
	if not ok:
		st = Data.L3("웹판에서는 함께하기를 할 수 없어요. 브라우저는 게임용 직접 연결을 열 수 없어서, PC판에서 같은 네트워크의 친구와 함께할 수 있어요.",
			"Multiplayer is not available in the web build: a browser cannot open direct game connections. Use the PC build to play with friends on the same network.",
			"网页版无法联机：浏览器不能建立游戏直连。请用电脑版与同一网络的朋友一起玩。")
	elif not on:
		st = Data.L3("호스트가 세계(몬스터·화톳불·건물)를 맡고, 직업·레벨·금화·장비·강화는 각자 가져요. 인원수만큼 밤이 여러 방향에서 와요. 같은 네트워크(또는 포트 %d를 연 호스트)에서만 연결돼요. 외부 서버를 거치지 않아요.",
			"The host keeps the world (monsters, campfire, buildings); class, level, gold, gear and upgrades are each player's own. Nights come from one side per player. Connects on the same network (or to a host with port %d open); no outside server is used.",
			"房主负责世界（怪物、篝火、建筑）；职业、等级、金币、装备、强化各自拥有。几个人夜晚就从几个方向来。只能在同一网络（或开放端口 %d 的房主）连接，不经过外部服务器。") % Net.PORT
		if n.status != "":
			st = n.status + "\n\n" + st
	else:
		st = n.status
		if n.is_host():
			st += "\n" + Data.L3("이 PC 주소: ", "This PC: ", "本机地址：") + _local_ip()
	_status.text = st
	var names := n.names()
	_list.text = "" if names.is_empty() else Data.L3("참가자: ", "Players: ", "玩家：") + ", ".join(names)
	_key = n.status + ", ".join(names)
	reset_size()
	var s := get_viewport_rect().size
	position = ((s - get_combined_minimum_size()) / 2.0).floor()


var _poll := 0.0


## the status and the player list change as people come and go
func _process(dt: float) -> void:
	_poll -= dt
	if visible and game and _poll <= 0.0:
		_poll = 0.5
		var n: Net = game.net
		if n.status + ", ".join(n.names()) != _key:
			refresh()
