extends Node3D
## Test arena bootstrap. Builds the (PROTOTYPE) floor/lighting, starts the
## session (offline, host or join) and, on the server, spawns the encounter
## and one player per peer.
##
## Command line (after "--"):
##   --host [--port=24565]           host over ENet
##   --join=127.0.0.1 [--port=...]   join over ENet
##   --steam-host                    host a Steam lobby (needs GodotSteam)
##   --steam-join=<lobby id>         join a Steam lobby

const PLAYER_DEF := "res://content/combatants/player.tres"
const ALLY_DEF := "res://content/combatants/companion.tres"
const BOSS_DEF := "res://content/combatants/ironhide_golem.tres"
const MOB_DEF := "res://content/combatants/scrapling.tres"
const KIT_TANK := "res://content/class_kits/guardian.tres"
const KIT_ATTACKER := "res://content/class_kits/striker.tres"

const PLAYER_SPAWN := Vector3(0, 0, 10)
const BOSS_SPAWN := Vector3(0, 0, -8)
const MOB_SPAWNS: Array[Vector3] = [Vector3(-9, 0, -3), Vector3(9, 0, -3)]
const ARENA_SIZE := 60.0

## Read the command line on _ready (tests set this false and call start()).
@export var auto_start := true
@export var spawn_companion := true

var world: Node3D
var mode: StringName = &"none"
var _spawned := false
var _peer_spawn_index := 0


func _ready() -> void:
	world = Node3D.new()
	world.name = "World"
	add_child(world)
	_build_environment()
	Entities.world_root = world
	Intents.register_handler(&"switch_role", _handle_switch_role)  # PROTOTYPE
	var net := Services.get_service(&"net")
	if net:
		net.session_started.connect(_on_session_started)
		net.peer_joined.connect(_on_peer_joined)
		net.peer_left.connect(_on_peer_left)
	if auto_start:
		start_from_cmdline()


func _exit_tree() -> void:
	Intents.unregister_handler(&"switch_role")
	if Entities.world_root == world:
		Entities.world_root = null


func start_from_cmdline() -> Error:
	var args := {}
	for a in OS.get_cmdline_user_args():
		var parts := a.trim_prefix("--").split("=", true, 1)
		args[parts[0]] = parts[1] if parts.size() > 1 else ""
	var port := int(args.get("port", "24565"))
	if args.has("host"):
		return start(&"host", {"transport": &"enet", "port": port})
	if args.has("join"):
		return start(&"join", {"transport": &"enet", "address": args.join if args.join != "" else "127.0.0.1", "port": port})
	if args.has("steam-host"):
		return start(&"host", {"transport": &"steam"})
	if args.has("steam-join"):
		return start(&"join", {"transport": &"steam", "lobby_id": int(args["steam-join"])})
	return start(&"offline")


func start(p_mode: StringName, options: Dictionary = {}) -> Error:
	mode = p_mode
	if p_mode == &"offline":
		_spawn_encounter()
		return OK
	var net := Services.get_service(&"net")
	if net == null:
		push_warning("Arena: net module missing, falling back to offline")
		return start(&"offline")
	var transport: StringName = options.get("transport", &"enet")
	var err: Error = net.host(transport, options) if p_mode == &"host" else net.join(transport, options)
	if err != OK:
		push_warning("Arena: could not %s via %s (error %d), falling back to offline" % [p_mode, transport, err])
		return start(&"offline")
	return OK


func _on_session_started(role: StringName) -> void:
	if role == &"host":
		_spawn_encounter()


func _spawn_encounter() -> void:
	if _spawned or not multiplayer.is_server():
		return
	_spawned = true
	spawn(BOSS_DEF, BOSS_SPAWN, 1, PI)
	for p in MOB_SPAWNS:
		spawn(MOB_DEF, p, 1, PI)
	spawn(PLAYER_DEF, PLAYER_SPAWN, multiplayer.get_unique_id())
	if spawn_companion:
		spawn(ALLY_DEF, PLAYER_SPAWN + Vector3(-2.5, 0, 1.5), 1)


func spawn(def_path: String, pos: Vector3, owner_peer: int, yaw := 0.0) -> Combatant:
	var def := load(def_path) as CombatantDef
	var c := Combatant.new()
	c.setup(def, owner_peer)
	c.position = pos
	c.rotation.y = yaw
	world.add_child(c)
	return c


func _on_peer_joined(peer_id: int) -> void:
	_peer_spawn_index += 1
	var offset := Vector3(3.0 * _peer_spawn_index, 0, 0)
	var c := spawn(PLAYER_DEF, PLAYER_SPAWN + offset, peer_id)
	c.set_class_kit(load(KIT_ATTACKER))


func _on_peer_left(peer_id: int) -> void:
	var e := Entities.owned_by(peer_id)
	if e:
		e.queue_free()


# PROTOTYPE: debug toggle Tank <-> Attacker; the companion takes the other role.
func _handle_switch_role(actor: Combatant, _intent: Dictionary) -> String:
	var tank := load(KIT_TANK) as ClassKitDef
	var attacker := load(KIT_ATTACKER) as ClassKitDef
	var to_tank := actor.class_kit != tank
	actor.set_class_kit(tank if to_tank else attacker)
	for e in Entities.allies_of(actor, false, false):
		if e.def.controller == &"ally_ai":
			e.set_class_kit(attacker if to_tank else tank)
	return ""


# PROTOTYPE: flat floor, light, sky.
func _build_environment() -> void:
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(ARENA_SIZE, 1.0, ARENA_SIZE)
	col.shape = box
	col.position.y = -0.55
	floor_body.add_child(col)
	var mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(ARENA_SIZE, ARENA_SIZE)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.28, 0.3, 0.33)
	plane.material = mat
	mesh.mesh = plane
	floor_body.add_child(mesh)
	world.add_child(floor_body)

	var half := ARENA_SIZE * 0.5
	for wall_pos in [Vector3(half, 1, 0), Vector3(-half, 1, 0), Vector3(0, 1, half), Vector3(0, 1, -half)]:
		var wall := StaticBody3D.new()
		var wcol := CollisionShape3D.new()
		var wbox := BoxShape3D.new()
		wbox.size = Vector3(1, 2, ARENA_SIZE) if absf(wall_pos.x) > 0.0 else Vector3(ARENA_SIZE, 2, 1)
		wcol.shape = wbox
		wall.add_child(wcol)
		wall.position = wall_pos
		world.add_child(wall)

	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(deg_to_rad(-55), deg_to_rad(35), 0)
	sun.shadow_enabled = true
	world.add_child(sun)
	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color(0.12, 0.14, 0.18)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color(0.5, 0.5, 0.55)
	world.add_child(env)
	var fallback := Camera3D.new()
	fallback.position = Vector3(0, 18, 22)
	fallback.rotation = Vector3(deg_to_rad(-40), 0, 0)
	world.add_child(fallback)
