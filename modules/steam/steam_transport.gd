class_name SteamTransport
extends NetTransport
## Steam lobbies + SteamMultiplayerPeer through GodotSteam.
##
## UNVERIFIED: written against the GodotSteam 4.x GDScript API from memory
## (steamInitEx, createLobby, joinLobby, lobby_created, lobby_joined,
## SteamMultiplayerPeer.create_host/create_client). It could not be checked
## against the docs for Godot 4.7.2 (godotsteam.com/codeberg were unreachable).
## It is never exercised by the cloud smoke test (no Steam client there).
## Every call goes through Engine.get_singleton / ClassDB so a missing or
## renamed API fails at runtime with a warning, never at parse time.
##
## App ID 480 (Spacewar) is SHARED by every developer on Steam, so lobbies are
## tagged with LOBBY_KEY / LOBBY_VALUE and filtered when searching.
##
## Options: host {max_members: int, public: bool}; join {lobby_id: int}.

signal lobbies_found(lobby_ids: Array)

const APP_ID := 480
const LOBBY_KEY := "tab_target_proto"
const LOBBY_VALUE := "v1"
const LOBBY_TYPE_FRIENDS_ONLY := 1
const LOBBY_TYPE_PUBLIC := 2
const ENTER_RESPONSE_SUCCESS := 1

var lobby_id := 0
var _steam: Object
var _is_host := false


static func is_available() -> bool:
	return Engine.has_singleton("Steam") and ClassDB.class_exists("SteamMultiplayerPeer")


func initialize() -> Error:
	_steam = Engine.get_singleton("Steam")
	if _steam == null:
		return ERR_UNAVAILABLE
	OS.set_environment("SteamAppId", str(APP_ID))
	OS.set_environment("SteamGameId", str(APP_ID))
	var result: Variant = _steam.call("steamInitEx", true, APP_ID) if _steam.has_method("steamInitEx") else null
	if typeof(result) == TYPE_DICTIONARY and int(result.get("status", 1)) != 0:
		push_warning("Steam: init failed: %s" % result.get("verbal", "?"))
		return FAILED
	_connect(&"lobby_created", _on_lobby_created)
	_connect(&"lobby_joined", _on_lobby_joined)
	_connect(&"lobby_match_list", _on_lobby_match_list)
	_connect(&"join_requested", _on_join_requested)
	return OK


func poll() -> void:
	if _steam and _steam.has_method("run_callbacks"):
		_steam.call("run_callbacks")


func host(options: Dictionary) -> Error:
	if _steam == null:
		return ERR_UNAVAILABLE
	_is_host = true
	var lobby_type := LOBBY_TYPE_PUBLIC if options.get("public", true) else LOBBY_TYPE_FRIENDS_ONLY
	_steam.call("createLobby", lobby_type, int(options.get("max_members", 4)))
	return OK


func join(options: Dictionary) -> Error:
	if _steam == null:
		return ERR_UNAVAILABLE
	var id := int(options.get("lobby_id", 0))
	if id == 0:
		return ERR_INVALID_PARAMETER
	_is_host = false
	_steam.call("joinLobby", id)
	return OK


func find_lobbies() -> void:
	if _steam == null:
		return
	_steam.call("addRequestLobbyListStringFilter", LOBBY_KEY, LOBBY_VALUE, 0)  # 0 = equal
	_steam.call("requestLobbyList")


func close() -> void:
	if _steam and lobby_id != 0:
		_steam.call("leaveLobby", lobby_id)
	lobby_id = 0


func _on_lobby_created(connect_result: int, new_lobby_id: int) -> void:
	if connect_result != 1:
		failed.emit("Steam lobby creation failed (%d)" % connect_result)
		return
	lobby_id = new_lobby_id
	_steam.call("setLobbyData", lobby_id, LOBBY_KEY, LOBBY_VALUE)
	_steam.call("setLobbyJoinable", lobby_id, true)
	var peer := ClassDB.instantiate("SteamMultiplayerPeer") as MultiplayerPeer
	var err: int = peer.call("create_host", 0)
	if err != OK:
		failed.emit("SteamMultiplayerPeer.create_host failed (%d)" % err)
		return
	peer_ready.emit(peer, true)


func _on_lobby_joined(joined_lobby_id: int, _permissions: int, _locked: bool, response: int) -> void:
	if _is_host:
		return
	if response != ENTER_RESPONSE_SUCCESS:
		failed.emit("Steam lobby join failed (%d)" % response)
		return
	lobby_id = joined_lobby_id
	var owner_id: int = _steam.call("getLobbyOwner", lobby_id)
	var peer := ClassDB.instantiate("SteamMultiplayerPeer") as MultiplayerPeer
	var err: int = peer.call("create_client", owner_id, 0)
	if err != OK:
		failed.emit("SteamMultiplayerPeer.create_client failed (%d)" % err)
		return
	peer_ready.emit(peer, false)


func _on_lobby_match_list(lobbies: Array) -> void:
	lobbies_found.emit(lobbies)


func _on_join_requested(requested_lobby_id: int, _friend_id: int) -> void:
	var net := Services.get_service(&"net")
	if net:
		net.join(&"steam", {"lobby_id": requested_lobby_id})


func _connect(signal_name: StringName, callable: Callable) -> void:
	if _steam.has_signal(signal_name):
		_steam.connect(signal_name, callable)
	else:
		push_warning("Steam: signal '%s' not found (GodotSteam API changed?)" % signal_name)
