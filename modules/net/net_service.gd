class_name NetService
extends Node
## Session management (Services: &"net"). Topology: one host (server + player)
## and clients. The server is authoritative for all combat; clients send
## intents and their own position, both validated here.
##
## Hardening:
## - SceneMultiplayer.server_relay = false: clients cannot message each other.
## - allow_object_decoding stays false: no Objects over the wire.
## - Client-callable RPCs are only Replication._rpc_intent and _rpc_move.

signal session_started(role: StringName)  # &"host" or &"client"
signal session_ended
signal peer_joined(peer_id: int)
signal peer_left(peer_id: int)
signal connection_failed(reason: String)

var role: StringName = &"offline"
var replication: Replication
var rate_limiter := IntentRateLimiter.new()

var _transports: Dictionary = {}  # StringName -> NetTransport
var _active: NetTransport


func _ready() -> void:
	replication = Replication.new()
	replication.name = "Replication"
	replication.service = self
	add_child(replication)
	register_transport(&"enet", ENetTransport.new())
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	multiplayer.connected_to_server.connect(_on_connected_to_server)
	multiplayer.connection_failed.connect(_on_connection_failed)
	multiplayer.server_disconnected.connect(_on_server_disconnected)
	Services.register(&"net", self)


func _exit_tree() -> void:
	Services.unregister(&"net")


func register_transport(transport_name: StringName, transport: NetTransport) -> void:
	_transports[transport_name] = transport
	transport.peer_ready.connect(_on_peer_ready.bind(transport))
	transport.failed.connect(_on_transport_failed.bind(transport))


func has_transport(transport_name: StringName) -> bool:
	return _transports.has(transport_name)


func is_online() -> bool:
	var peer := multiplayer.multiplayer_peer
	return peer != null and not (peer is OfflineMultiplayerPeer) \
		and peer.get_connection_status() == MultiplayerPeer.CONNECTION_CONNECTED


func host(transport_name: StringName, options: Dictionary = {}) -> Error:
	return _start(transport_name, options, true)


func join(transport_name: StringName, options: Dictionary = {}) -> Error:
	return _start(transport_name, options, false)


func leave() -> void:
	if _active:
		_active.close()
		_active = null
	var was_online := role != &"offline"
	role = &"offline"
	Intents.remote_sender = Callable()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	if was_online:
		session_ended.emit()


func _start(transport_name: StringName, options: Dictionary, as_host: bool) -> Error:
	var t: NetTransport = _transports.get(transport_name)
	if t == null:
		return ERR_UNAVAILABLE
	leave()
	_active = t
	var err := t.host(options) if as_host else t.join(options)
	if err != OK:
		_active = null
	return err


func _on_peer_ready(peer: MultiplayerPeer, as_host: bool, transport: NetTransport) -> void:
	if transport != _active:
		return
	var sm := multiplayer as SceneMultiplayer
	if sm:
		sm.server_relay = false
		sm.allow_object_decoding = false
	multiplayer.multiplayer_peer = peer
	if as_host:
		role = &"host"
		session_started.emit(role)


func _on_connected_to_server() -> void:
	role = &"client"
	Intents.remote_sender = replication.send_intent
	session_started.emit(role)


func _on_peer_connected(peer_id: int) -> void:
	if multiplayer.is_server():
		replication.send_world_to(peer_id)
		peer_joined.emit(peer_id)


func _on_peer_disconnected(peer_id: int) -> void:
	if multiplayer.is_server():
		rate_limiter.forget(peer_id)
		replication.forget_peer(peer_id)
		peer_left.emit(peer_id)


func _on_connection_failed() -> void:
	leave()
	connection_failed.emit("connection failed")


func _on_server_disconnected() -> void:
	leave()


func _on_transport_failed(reason: String, transport: NetTransport) -> void:
	if transport == _active:
		_active = null
		connection_failed.emit(reason)
