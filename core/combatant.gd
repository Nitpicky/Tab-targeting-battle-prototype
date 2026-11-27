class_name Combatant
extends CharacterBody3D
## The shared entity contract: anything that can fight.
##
## Holds identity, team, ownership, stats, statuses, HP and the current target.
## Behaviour lives in components that modules attach (add_component), so a
## Combatant works even if every module is removed.
##
## Authority: the server owns HP, statuses and death. The owning peer drives
## movement of its own player (validated by the net module). Everyone else
## mirrors replicated state via apply_net_state().

signal class_kit_changed(kit: ClassKitDef)
signal died
signal respawned

enum Team { PLAYERS, ENEMIES }

const MOVING_GRACE := 0.12        # seconds after the last move still counted as "moving"
const MOVE_EPSILON_SQ := 0.0004   # 2 cm
const NET_LERP_SPEED := 12.0

var def: CombatantDef
var entity_id: int = 0
var owner_peer: int = 1
var team: int = Team.PLAYERS
var stats: Stats
var statuses: StatusContainer
var hp: int = 1
var is_dead := false
var target_id: int = -1
## True while an Art roots the combatant (set by the combat module).
var action_locked := false
var class_kit: ClassKitDef
var spawn_position := Vector3.ZERO

var _components: Dictionary = {}  # StringName -> Node
var _last_pos := Vector3.ZERO
var _last_moved_time := -1000.0
var _respawn_left := 0.0
var _net_target_pos := Vector3.ZERO
var _net_target_yaw := 0.0
var _net_max_hp := 0
var _net_move_speed := 0.0
var _net_status_ids: Array = []
var _body_mat: StandardMaterial3D
## Plain capsule + nose. Visual modules (animation) may hide it and draw their own body.
var fallback_body: Node3D


## Call before adding to the tree.
func setup(p_def: CombatantDef, p_owner_peer := 1, p_entity_id := 0) -> Combatant:
	def = p_def
	owner_peer = p_owner_peer
	entity_id = p_entity_id
	team = p_def.team
	class_kit = p_def.class_kit
	return self


func _ready() -> void:
	assert(def != null, "Combatant needs setup() before entering the tree")
	motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	collision_layer = 2
	collision_mask = 1 | 2
	stats = Stats.new(def.stats)
	stats.changed.connect(_on_stats_changed)
	statuses = StatusContainer.new(self)
	hp = max_hp()
	spawn_position = global_position
	_last_pos = global_position
	_net_target_pos = global_position
	_net_target_yaw = rotation.y
	_build_body()
	Entities.register(self)
	name = "%s_%d" % [def.id, entity_id]


func _exit_tree() -> void:
	Entities.unregister(self)


func _physics_process(delta: float) -> void:
	if is_authority():
		_track_movement()
		statuses.tick(delta)
		if is_dead and def.respawn_delay >= 0.0:
			_respawn_left -= delta
			if _respawn_left <= 0.0:
				respawn()
	elif not is_locally_owned():
		var w := clampf(delta * NET_LERP_SPEED, 0.0, 1.0)
		global_position = global_position.lerp(_net_target_pos, w)
		rotation.y = lerp_angle(rotation.y, _net_target_yaw, w)
	if _body_mat:
		_body_mat.albedo_color = def.body_color.darkened(0.7) if is_dead else def.body_color


# --- queries -----------------------------------------------------------------

func is_authority() -> bool:
	return multiplayer.is_server()


func is_locally_owned() -> bool:
	return owner_peer == multiplayer.get_unique_id()


func is_moving() -> bool:
	return Entities.sim_time - _last_moved_time < MOVING_GRACE


func max_hp() -> int:
	if not is_authority() and _net_max_hp > 0:
		return _net_max_hp
	return maxi(1, roundi(stats.get_stat(&"max_hp")))


func move_speed() -> float:
	if not is_authority() and _net_move_speed > 0.0:
		return _net_move_speed
	return maxf(stats.get_stat(&"move_speed"), 0.0)


func hp_ratio() -> float:
	return clampf(float(hp) / float(max_hp()), 0.0, 1.0)


func body_height() -> float:
	return maxf(def.body_height, def.body_radius * 2.0)


func body_radius() -> float:
	return def.body_radius


func forward() -> Vector3:
	var f := -global_basis.z
	f.y = 0.0
	return f.normalized() if f.length_squared() > 0.0001 else Vector3.FORWARD


func is_hostile_to(other: Combatant) -> bool:
	return other != null and other != self and other.team != team


## Edge-to-edge distance on the ground plane (what ability ranges measure).
func edge_distance_to(other: Combatant) -> float:
	var a := Vector2(global_position.x, global_position.z)
	var b := Vector2(other.global_position.x, other.global_position.z)
	return maxf(0.0, a.distance_to(b) - body_radius() - other.body_radius())


func status_ids() -> Array:
	return statuses.ids() if is_authority() else _net_status_ids


func face_towards(point: Vector3) -> void:
	var d := point - global_position
	d.y = 0.0
	if d.length_squared() > 0.0001:
		rotation.y = atan2(-d.x, -d.z)


# --- components --------------------------------------------------------------

func add_component(key: StringName, node: Node) -> void:
	_components[key] = node
	node.name = String(key).to_pascal_case()
	add_child(node)


func get_component(key: StringName) -> Node:
	var c: Variant = _components.get(key)
	return c if is_instance_valid(c) else null


func remove_component(key: StringName) -> void:
	var c := get_component(key)
	_components.erase(key)
	if c:
		c.queue_free()


func set_class_kit(kit: ClassKitDef) -> void:
	class_kit = kit
	class_kit_changed.emit(kit)


# --- authority-side mutation ---------------------------------------------------

func apply_damage(raw: float, source: Combatant, ability_id: StringName, is_crit := false) -> int:
	if not is_authority() or is_dead:
		return 0
	var defense := maxf(stats.get_stat(&"defense"), 0.0)
	var taken := maxf(stats.get_stat(&"damage_taken_mult"), 0.0)
	var amount := maxi(1, roundi(raw * 100.0 / (100.0 + defense) * taken))
	hp = maxi(0, hp - amount)
	EventBus.damage_dealt.emit(source.entity_id if source else -1, entity_id, amount, is_crit, ability_id)
	if hp <= 0:
		die()
	return amount


func apply_heal(raw: float, source: Combatant, ability_id: StringName) -> int:
	if not is_authority() or is_dead:
		return 0
	var amount := mini(max_hp() - hp, roundi(raw))
	if amount <= 0:
		return 0
	hp += amount
	EventBus.healed.emit(source.entity_id if source else -1, entity_id, amount, ability_id)
	return amount


func die() -> void:
	if is_dead:
		return
	is_dead = true
	hp = 0
	target_id = -1
	action_locked = false
	statuses.clear()
	_respawn_left = def.respawn_delay
	EventBus.combatant_died.emit(entity_id)
	died.emit()


func respawn() -> void:
	is_dead = false
	hp = max_hp()
	teleport(spawn_position)
	EventBus.combatant_respawned.emit(entity_id)
	respawned.emit()


## Server-driven position change that must NOT count as player movement.
func teleport(pos: Vector3) -> void:
	global_position = pos
	_last_pos = pos
	_net_target_pos = pos
	EventBus.position_corrected.emit(entity_id, pos)


## Server-driven collision-aware displacement (lunges, knockbacks).
func displace(motion: Vector3) -> void:
	motion.y = 0.0
	move_and_collide(motion)
	_last_pos = global_position
	_net_target_pos = global_position
	EventBus.position_corrected.emit(entity_id, global_position)


func _track_movement() -> void:
	if global_position.distance_squared_to(_last_pos) > MOVE_EPSILON_SQ:
		_last_moved_time = Entities.sim_time
	_last_pos = global_position


func _on_stats_changed() -> void:
	if is_authority():
		hp = mini(hp, max_hp())


# --- replication -----------------------------------------------------------------

func get_spawn_info() -> Dictionary:
	return {"id": entity_id, "def": def.resource_path, "owner": owner_peer,
		"pos": global_position, "yaw": rotation.y}


func get_net_state() -> Dictionary:
	var s := {
		"p": global_position, "y": rotation.y, "hp": hp, "mhp": max_hp(), "ms": move_speed(),
		"d": is_dead, "t": target_id, "l": action_locked, "st": statuses.ids(),
		"ck": class_kit.resource_path if class_kit else "",
	}
	for key: StringName in _components:
		var c := get_component(key)
		if c and c.has_method(&"get_net_state"):
			s[String(key)] = c.get_net_state()
	return s


func apply_net_state(s: Dictionary) -> void:
	if not is_locally_owned():
		_net_target_pos = s.get("p", _net_target_pos)
		_net_target_yaw = s.get("y", _net_target_yaw)
	hp = int(s.get("hp", hp))
	_net_max_hp = int(s.get("mhp", _net_max_hp))
	_net_move_speed = float(s.get("ms", _net_move_speed))
	is_dead = bool(s.get("d", is_dead))
	target_id = int(s.get("t", target_id))
	action_locked = bool(s.get("l", action_locked))
	_net_status_ids = s.get("st", [])
	var ck := String(s.get("ck", ""))
	if ContentPaths.is_safe(ck) and (class_kit == null or class_kit.resource_path != ck):
		var kit := load(ck) as ClassKitDef
		if kit:
			set_class_kit(kit)
	for key: StringName in _components:
		var c := get_component(key)
		if c and s.has(String(key)) and c.has_method(&"apply_net_state"):
			c.apply_net_state(s[String(key)])


# --- visuals (PROTOTYPE: primitive shapes) -------------------------------------

func _build_body() -> void:
	var height := maxf(def.body_height, def.body_radius * 2.0)
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = def.body_radius
	cap.height = height
	col.shape = cap
	col.position.y = height * 0.5
	add_child(col)

	fallback_body = Node3D.new()
	fallback_body.name = "FallbackBody"
	add_child(fallback_body)
	var body := MeshInstance3D.new()
	var mesh := CapsuleMesh.new()
	mesh.radius = def.body_radius
	mesh.height = height
	_body_mat = StandardMaterial3D.new()
	_body_mat.albedo_color = def.body_color
	mesh.material = _body_mat
	body.mesh = mesh
	body.position.y = height * 0.5
	fallback_body.add_child(body)

	# "Nose" so facing (and therefore back/side attacks) is readable.
	var nose := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.5, 0.4, 0.6) * def.body_radius * 1.6
	var nose_mat := StandardMaterial3D.new()
	nose_mat.albedo_color = def.body_color.darkened(0.5)
	box.material = nose_mat
	nose.mesh = box
	nose.position = Vector3(0.0, height * 0.75, -def.body_radius)
	fallback_body.add_child(nose)

	var label := Label3D.new()
	label.text = def.display_name
	label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	label.font_size = 40
	label.outline_size = 8
	label.pixel_size = 0.006
	label.position.y = height + 0.35
	add_child(label)
