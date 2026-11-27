extends Node
## Two-process ENet loopback test (server + client), driven by run_smoke.sh.
##   server: godot --headless --path . res://tests/net/net_smoke.tscn -- --role=server --port=24599
##   client: godot --headless --path . res://tests/net/net_smoke.tscn -- --role=client --port=24599
## The client asserts replication, server-side validation and authority;
## both exit 0 on success.

const ARENA_SCENE := "res://scenes/arena/arena.tscn"
const TIMEOUT := 40.0

var _role := ""
var _port := 24599
var _arena: Node3D
var _failures: PackedStringArray = []
var _peer_joined := false


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--role="):
			_role = a.trim_prefix("--role=")
		elif a.begins_with("--port="):
			_port = int(a.trim_prefix("--port="))
	_arena = load(ARENA_SCENE).instantiate()
	_arena.auto_start = false
	_arena.spawn_companion = false
	add_child(_arena)
	get_tree().create_timer(TIMEOUT).timeout.connect(func() -> void:
		print("NET SMOKE %s: TIMEOUT" % _role)
		get_tree().quit(2))
	if _role == "server":
		_run_server.call_deferred()
	else:
		_run_client.call_deferred()


func _run_server() -> void:
	var net := Services.get_service(&"net")
	net.peer_joined.connect(func(_id: int) -> void: _peer_joined = true)
	net.peer_left.connect(func(_id: int) -> void:
		print("NET SMOKE server: client left, rejected intents seen: %d" % _rejected)
		get_tree().quit(0 if _peer_joined else 1))
	Intents.intent_rejected.connect(func(_p: int, _i: Variant, _r: String) -> void: _rejected += 1)
	var err: Error = _arena.start(&"host", {"transport": &"enet", "port": _port})
	print("NET SMOKE server: hosting on %d (err %d)" % [_port, err])


var _rejected := 0


func _run_client() -> void:
	var err: Error = _arena.start(&"join", {"transport": &"enet", "address": "127.0.0.1", "port": _port})
	check(err == OK, "join started")
	var net := Services.get_service(&"net")
	check(await wait_for(func() -> bool: return net.role == &"client", 10.0), "connected to server")
	check(await wait_for(func() -> bool: return Entities.local_player() != null and _enemies().size() >= 3, 10.0), "world replicated (player + 3 enemies)")
	var me := Entities.local_player()
	if me == null:
		return _finish()
	check(me.get_component(&"controller") != null and me.get_component(&"combat") != null, "client player has controller + combat mirror")
	check(not me.is_authority(), "client is not authoritative")
	await seconds(0.5)

	# 1. Teleport cheat must be corrected by the server.
	var legit := me.global_position
	me.global_position = legit + Vector3(25, 0, 0)
	check(await wait_for(func() -> bool: return me.global_position.distance_to(legit) < 2.0, 3.0), "server corrected a teleport hack")

	# 2. Garbage must not break the server (later steps prove it is alive).
	var rep: Replication = net.replication
	rep._rpc_intent.rpc_id(1, "not a dictionary")
	rep._rpc_intent.rpc_id(1, {"type": &"use_slot", "slot": "x"})
	rep._rpc_intent.rpc_id(1, {"type": &"use_slot", "slot": 1, "actor": 1})
	rep._rpc_intent.rpc_id(1, {"type": &"set_target", "target": 123456})
	rep._rpc_move.rpc_id(1, "nope", 3)

	# 3. Target the boss through the normal intent path.
	var boss := _boss()
	check(boss != null, "boss replicated")
	if boss == null:
		return _finish()
	Intents.submit({"type": &"set_target", "target": boss.entity_id})
	await seconds(0.5)
	check(me.target_id == boss.entity_id, "server confirmed the target")

	# 4. Swap to the bow (ranged) and let auto-attacks run from range.
	Intents.submit({"type": &"swap_weapon"})
	var combat := me.get_component(&"combat") as CombatComponent
	check(await wait_for(func() -> bool: return combat.active_weapon == 1, 3.0), "weapon swap replicated")
	var hp0 := boss.hp
	check(await wait_for(func() -> bool: return boss.hp < hp0, 8.0), "boss HP dropped from client auto-attacks (%d -> %d)" % [hp0, boss.hp])

	# 5. Client cannot set HP: a local edit is overwritten by the next snapshot.
	boss.hp = 1
	await seconds(0.5)
	check(boss.hp > 1, "server state overrides client-side tampering")
	_finish()


func _finish() -> void:
	for f in _failures:
		print("  - ", f)
	print("NET SMOKE client: %s" % ("PASS" if _failures.is_empty() else "FAIL"))
	Services.get_service(&"net").leave()
	await seconds(0.3)
	get_tree().quit(0 if _failures.is_empty() else 1)


func _enemies() -> Array[Combatant]:
	var out: Array[Combatant] = []
	for e in Entities.all():
		if e.team == Combatant.Team.ENEMIES:
			out.append(e)
	return out


func _boss() -> Combatant:
	for e in _enemies():
		if e.def.id == &"ironhide_golem":
			return e
	return null


func check(cond: bool, msg: String) -> void:
	if not cond:
		_failures.append(msg)


func seconds(t: float) -> void:
	await get_tree().create_timer(t).timeout


func wait_for(cond: Callable, timeout: float) -> bool:
	var end := Time.get_ticks_msec() + int(timeout * 1000.0)
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await get_tree().process_frame
	return cond.call()
