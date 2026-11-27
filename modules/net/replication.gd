class_name Replication
extends Node
## Server -> clients: spawns, despawns, 15 Hz state snapshots, whitelisted
## EventBus events and position corrections.
## Clients -> server: intents (rate limited, schema checked by Intents) and
## their own position (speed checked, rejected while rooted or dead).

const SNAPSHOT_HZ := 15.0
const MOVE_SEND_HZ := 20.0
const MOVE_SPEED_SLACK := 1.5
const MOVE_TOLERANCE := 0.75
const SNAPSHOT_CHUNK_BYTES := 1000

## Events re-emitted on clients, with their argument counts.
const FORWARDED_EVENTS := {
	&"damage_dealt": 5, &"healed": 4, &"status_applied": 2, &"ability_started": 4,
	&"cancel_performed": 3, &"bonus_triggered": 3, &"telegraph_started": 6,
	&"telegraph_resolved": 2, &"weapon_swapped": 2, &"combatant_died": 1,
	&"combatant_respawned": 1, &"auto_chain_advanced": 2,
	&"ability_resolved": 2, &"action_interrupted": 2,
}

var service: NetService

var _snap_acc := 0.0
var _move_acc := 0.0
var _last_move_time: Dictionary = {}  # peer -> sim_time
var _pending_spawns: Array[Dictionary] = []


func _ready() -> void:
	Entities.entity_registered.connect(_on_registered)
	Entities.entity_unregistered.connect(_on_unregistered)
	EventBus.position_corrected.connect(_on_position_corrected)
	_hook_events()


func _physics_process(delta: float) -> void:
	if not _pending_spawns.is_empty() and Entities.world_root:
		var pending := _pending_spawns.duplicate()
		_pending_spawns.clear()
		for info in pending:
			_spawn_local(info)
	if not service.is_online():
		return
	if multiplayer.is_server():
		_snap_acc += delta
		if _snap_acc >= 1.0 / SNAPSHOT_HZ:
			_snap_acc = 0.0
			_broadcast_snapshot()
	else:
		_move_acc += delta
		if _move_acc >= 1.0 / MOVE_SEND_HZ:
			_move_acc = 0.0
			var me := Entities.local_player()
			if me and not me.is_dead:
				_rpc_move.rpc_id(1, me.global_position, me.rotation.y)


# --- server side -------------------------------------------------------------------

## Unreliable packets above the MTU get fragmented and are far more likely
## to be lost, so snapshots are split into chunks under SNAPSHOT_CHUNK_BYTES.
func _broadcast_snapshot() -> void:
	var chunk := {}
	var size := 0
	for e in Entities.all():
		var state := e.get_net_state()
		var bytes := var_to_bytes(state).size()
		if size + bytes > SNAPSHOT_CHUNK_BYTES and not chunk.is_empty():
			_rpc_snapshot.rpc(chunk)
			chunk = {}
			size = 0
		chunk[e.entity_id] = state
		size += bytes
	if not chunk.is_empty():
		_rpc_snapshot.rpc(chunk)


func send_world_to(peer_id: int) -> void:
	for e in Entities.all():
		_rpc_spawn.rpc_id(peer_id, e.get_spawn_info())


func forget_peer(peer_id: int) -> void:
	_last_move_time.erase(peer_id)


func send_intent(intent: Dictionary) -> void:
	_rpc_intent.rpc_id(1, intent)


func _on_registered(e: Combatant) -> void:
	if service.is_online() and multiplayer.is_server():
		_rpc_spawn.rpc(e.get_spawn_info())


func _on_unregistered(e: Combatant) -> void:
	if service.is_online() and multiplayer.is_server():
		_rpc_despawn.rpc(e.entity_id)


func _on_position_corrected(entity_id: int, _position: Vector3) -> void:
	if not (service.is_online() and multiplayer.is_server()):
		return
	var e := Entities.get_entity(entity_id)
	if e and e.owner_peer != multiplayer.get_unique_id():
		_send_correction(e)


func _send_correction(e: Combatant) -> void:
	if e.owner_peer != multiplayer.get_unique_id():
		_rpc_correct.rpc_id(e.owner_peer, e.entity_id, e.global_position)


func _forward(event_name: StringName, args: Array) -> void:
	if service.is_online() and multiplayer.is_server():
		_rpc_event.rpc(event_name, args)


func _hook_events() -> void:
	EventBus.damage_dealt.connect(func(a, b, c, d, e): _forward(&"damage_dealt", [a, b, c, d, e]))
	EventBus.healed.connect(func(a, b, c, d): _forward(&"healed", [a, b, c, d]))
	EventBus.status_applied.connect(func(a, b): _forward(&"status_applied", [a, b]))
	EventBus.ability_started.connect(func(a, b, c, d): _forward(&"ability_started", [a, b, c, d]))
	EventBus.cancel_performed.connect(func(a, b, c): _forward(&"cancel_performed", [a, b, c]))
	EventBus.bonus_triggered.connect(func(a, b, c): _forward(&"bonus_triggered", [a, b, c]))
	EventBus.telegraph_started.connect(func(a, b, c, d, e, f): _forward(&"telegraph_started", [a, b, c, d, e, f]))
	EventBus.telegraph_resolved.connect(func(a, b): _forward(&"telegraph_resolved", [a, b]))
	EventBus.weapon_swapped.connect(func(a, b): _forward(&"weapon_swapped", [a, b]))
	EventBus.combatant_died.connect(func(a): _forward(&"combatant_died", [a]))
	EventBus.combatant_respawned.connect(func(a): _forward(&"combatant_respawned", [a]))
	EventBus.auto_chain_advanced.connect(func(a, b): _forward(&"auto_chain_advanced", [a, b]))
	EventBus.ability_resolved.connect(func(a, b): _forward(&"ability_resolved", [a, b]))
	EventBus.action_interrupted.connect(func(a, b): _forward(&"action_interrupted", [a, b]))


# --- client -> server (the ONLY any_peer RPCs) -------------------------------------------

@rpc("any_peer", "call_remote", "reliable")
func _rpc_intent(intent: Variant) -> void:
	if not multiplayer.is_server():
		return
	var peer := multiplayer.get_remote_sender_id()
	if typeof(intent) != TYPE_DICTIONARY or (intent as Dictionary).size() > 8:
		return
	if not service.rate_limiter.allow(peer, Entities.sim_time):
		Intents.intent_rejected.emit(peer, intent, "rate limited")
		return
	Intents.receive(peer, intent)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rpc_move(pos: Variant, yaw: Variant) -> void:
	if not multiplayer.is_server():
		return
	if typeof(pos) != TYPE_VECTOR3 or typeof(yaw) != TYPE_FLOAT:
		return
	var p: Vector3 = pos
	var y: float = yaw
	if not p.is_finite() or not is_finite(y):
		return
	var peer := multiplayer.get_remote_sender_id()
	var e := Entities.owned_by(peer)
	if e == null:
		return
	var target := Vector3(p.x, e.global_position.y, p.z)
	if e.is_dead or e.action_locked:
		if target.distance_to(e.global_position) > 0.05:
			_send_correction(e)
		return
	var now := Entities.sim_time
	var last: float = _last_move_time.get(peer, now - 1.0 / MOVE_SEND_HZ)
	_last_move_time[peer] = now
	var dt := clampf(now - last, 1.0 / 60.0, 0.5)
	var allowed := e.move_speed() * dt * MOVE_SPEED_SLACK + MOVE_TOLERANCE
	if e.global_position.distance_to(target) > allowed:
		_send_correction(e)
		return
	e.move_and_collide(target - e.global_position)
	if e.global_position.distance_to(target) > MOVE_TOLERANCE:
		_send_correction(e)
	e.rotation.y = wrapf(y, -PI, PI)


# --- server -> clients ------------------------------------------------------------------

@rpc("authority", "call_remote", "reliable")
func _rpc_spawn(info: Dictionary) -> void:
	_spawn_local(info)


@rpc("authority", "call_remote", "reliable")
func _rpc_despawn(entity_id: int) -> void:
	var e := Entities.get_entity(entity_id)
	if e:
		e.queue_free()


@rpc("authority", "call_remote", "unreliable_ordered")
func _rpc_snapshot(states: Dictionary) -> void:
	for id: Variant in states:
		var e := Entities.get_entity(int(id))
		if e and typeof(states[id]) == TYPE_DICTIONARY:
			e.apply_net_state(states[id])


@rpc("authority", "call_remote", "reliable")
func _rpc_event(event_name: StringName, args: Array) -> void:
	if FORWARDED_EVENTS.get(event_name, -1) != args.size():
		return
	EventBus.callv(&"emit_signal", [event_name] + args)


@rpc("authority", "call_remote", "reliable")
func _rpc_correct(entity_id: int, pos: Vector3) -> void:
	var e := Entities.get_entity(entity_id)
	if e and e.is_locally_owned():
		e.global_position = pos


func _spawn_local(info: Dictionary) -> void:
	var id := int(info.get("id", 0))
	if id <= 0 or Entities.get_entity(id) != null:
		return
	var def_path := String(info.get("def", ""))
	if not ContentPaths.is_safe(def_path):
		push_warning("Replication: refused spawn with def '%s'" % def_path)
		return
	if Entities.world_root == null:
		_pending_spawns.append(info)
		return
	var def := load(def_path) as CombatantDef
	if def == null:
		return
	var c := Combatant.new()
	c.setup(def, int(info.get("owner", 1)), id)
	c.position = info.get("pos", Vector3.ZERO)
	c.rotation.y = float(info.get("yaw", 0.0))
	Entities.world_root.add_child(c)
