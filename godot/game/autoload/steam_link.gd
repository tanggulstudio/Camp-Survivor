## SteamLink — Steam for the PC release, through GodotSteam (addons/godotsteam, GDExtension 4.24, Steamworks 1.65).
## Everything goes through the "Steam" singleton by name, so the game runs the same where the plug-in isn't there
## (web, Android) or Steam isn't running (on = false). Three parts:
##   achievements  unlock("ACH_D7") — set once, stored at once (list in STEAM.md, "Godot판" section)
##   cloud         Store copies its files here (cloud_write / cloud_read / cloud_delete), Steam Remote Storage
##   lobby         host_lobby() makes a friends-only lobby and opens the invite overlay; a friend who accepts, or
##                 presses "Join game" in the friends list, comes in through join_lobby(); Net then talks over
##                 SteamMultiplayerPeer (Steam relay, no IP shown) instead of ENet.
## APP_ID 480 is Valve's public test app (Spacewar) until the real App ID exists: then change APP_ID and drop
## steam_appid.txt next to the exe for tests outside the Steam client.
## Command line: --no-steam  start without Steam even when it's there.
extends Node

const APP_ID := 480
const LOBBY_FRIENDS := 1        # Steam LobbyType: friends only
const MAX_MEMBERS := 4          # Net.MAX

signal lobby_ready(lobby_id: int)          # we made a lobby (host)
signal lobby_entered(lobby_id: int, owner: int)   # we are in someone's lobby (friend)
signal lobby_failed(why: String)

var on := false                # Steam is up and logged in
var why_off := ""
var steam: Object
var my_id := 0
var persona := ""
var lobby_id := 0
var got: Array[String] = []    # achievements unlocked this session (tests, and to avoid asking twice)
var _pending_lobby := 0        # +connect_lobby on the command line, joined once the game is ready


func _ready() -> void:
	if OS.has_feature("web") or OS.has_feature("android") or OS.has_feature("ios"):
		why_off = "platform"
		return
	if "--no-steam" in OS.get_cmdline_user_args():
		why_off = "--no-steam"
		return
	if not Engine.has_singleton("Steam"):
		why_off = "plug-in missing"
		return
	steam = Engine.get_singleton("Steam")
	var r: Dictionary = steam.call("steamInitEx", APP_ID, true)
	if int(r.get("status", -1)) != 0:
		why_off = str(r.get("verbal", "init failed"))
		print("[steam] off: ", why_off)
		return
	on = true
	my_id = int(steam.call("getSteamID"))
	persona = str(steam.call("getPersonaName"))
	print("[steam] on: app=%d user=%s peer=%s" % [APP_ID, persona, has_peer()])
	steam.connect("lobby_created", _on_lobby_created)
	steam.connect("lobby_joined", _on_lobby_joined)
	steam.connect("join_requested", _on_join_requested)
	# started from a friend's "Join game": steam.exe passes +connect_lobby <id>
	var a := OS.get_cmdline_args()
	var k := a.find("+connect_lobby")
	if k >= 0 and k + 1 < a.size():
		_pending_lobby = int(a[k + 1])


## Steam networking for Net (part of GodotSteam since 4.22; checked, not assumed).
func has_peer() -> bool:
	return ClassDB.class_exists("SteamMultiplayerPeer")


## The game asks for this once it's ready to join (after the pick screen).
func take_pending_lobby() -> int:
	var l := _pending_lobby
	_pending_lobby = 0
	return l


# ---------- achievements ----------

func unlock(api_name: String) -> void:
	if api_name in got:
		return
	got.append(api_name)
	if not on:
		return
	var a: Dictionary = steam.call("getAchievement", api_name)
	if a.get("achieved", false):
		return
	steam.call("setAchievement", api_name)
	steam.call("storeStats")
	print("[steam] achievement ", api_name)


# ---------- Steam Cloud ----------

func cloud_write(file: String, data: PackedByteArray) -> bool:
	return on and bool(steam.call("fileWrite", file, data))


func cloud_read(file: String) -> PackedByteArray:
	if not on or not bool(steam.call("fileExists", file)):
		return PackedByteArray()
	var n := int(steam.call("getFileSize", file))
	var r: Dictionary = steam.call("fileRead", file, n)
	return r.get("buf", PackedByteArray())


func cloud_delete(file: String) -> void:
	if on and bool(steam.call("fileExists", file)):
		steam.call("fileDelete", file)


# ---------- lobby ----------

func host_lobby() -> void:
	if not on:
		lobby_failed.emit(why_off)
		return
	steam.call("createLobby", LOBBY_FRIENDS, MAX_MEMBERS)


func join_lobby(id: int) -> void:
	if not on:
		lobby_failed.emit(why_off)
		return
	steam.call("joinLobby", id)


func leave_lobby() -> void:
	if on and lobby_id != 0:
		steam.call("leaveLobby", lobby_id)
	lobby_id = 0


func invite_overlay() -> void:
	if on and lobby_id != 0:
		steam.call("activateGameOverlayInviteDialog", lobby_id)


func _on_lobby_created(result: int, id: int) -> void:
	if result != 1:            # k_EResultOK
		lobby_failed.emit("lobby %d" % result)
		return
	lobby_id = id
	steam.call("setLobbyJoinable", id, true)
	steam.call("setLobbyData", id, "game", "csd")
	lobby_ready.emit(id)


func _on_lobby_joined(id: int, _perm: int, _locked: bool, response: int) -> void:
	if response != 1:          # k_EChatRoomEnterResponseSuccess
		lobby_failed.emit("enter %d" % response)
		return
	lobby_id = id
	var owner := int(steam.call("getLobbyOwner", id))
	if owner != my_id:
		lobby_entered.emit(id, owner)


## Friends list "Join game" or an accepted invite while the game is running.
func _on_join_requested(id: int, _friend: int) -> void:
	join_lobby(id)
