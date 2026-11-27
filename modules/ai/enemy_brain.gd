class_name EnemyBrain
extends Node
## Enemy AI: aggro by proximity, chase the top-enmity target, stop in range so
## auto-attacks run, and use the def's ai_rotation (telegraphed AoEs) when ready.
## Soft-depends on the "combat" and "enmity" components (works without enmity).

const LEASH_RADIUS := 30.0
const STOP_FACTOR := 0.8

var combatant: Combatant
var _combat_time := 0.0
var _approaching := true


func _ready() -> void:
	combatant = get_parent() as Combatant


func _physics_process(delta: float) -> void:
	if combatant.is_dead:
		_combat_time = 0.0
		return
	var combat := combatant.get_component(&"combat")  # duck-typed: no hard dependency on the combat module
	var enmity := combatant.get_component(&"enmity")
	var target := _pick_target(enmity)
	if target == null:
		_combat_time = 0.0
		_set_target(-1)
		_walk_toward(combatant.spawn_position, 0.5)
		return
	_combat_time += delta
	_set_target(target.entity_id)
	if combat and combat.is_casting_art():
		_stop()
		return
	if combat and _try_rotation(combat):
		_stop()
		return
	var reach: float = combat.engage_range() if combat else 2.0
	var dist := combatant.edge_distance_to(target)
	if dist > reach:
		_approaching = true
	elif dist <= reach * STOP_FACTOR:
		_approaching = false
	if _approaching:
		_walk_toward(target.global_position, 0.0)
	else:
		_stop()
		combatant.face_towards(target.global_position)
	# PROTOTYPE: crude leash so kiting enemies across the map resets them.
	if enmity and combatant.global_position.distance_to(combatant.spawn_position) > LEASH_RADIUS:
		enmity.clear()


func _pick_target(enmity: Node) -> Combatant:
	if enmity:
		if not enmity.has_entries():
			for h in Entities.hostiles_of(combatant):
				if combatant.global_position.distance_to(h.global_position) <= combatant.def.aggro_radius:
					enmity.add_threat(h.entity_id, 1.0)
		return enmity.top_target()
	var best: Combatant = null
	var best_d := combatant.def.aggro_radius
	for h in Entities.hostiles_of(combatant):
		var d := combatant.global_position.distance_to(h.global_position)
		if d <= best_d:
			best = h
			best_d = d
	return best


func _try_rotation(combat: Node) -> bool:
	var rot := combatant.def.ai_rotation
	if rot == null:
		return false
	for entry in rot.entries:
		if entry and _combat_time >= entry.initial_delay and combat.can_use(entry.ability).is_empty():
			return combat.try_use_ability(entry.ability).is_empty()
	return false


func _set_target(id: int) -> void:
	if combatant.target_id != id:
		combatant.target_id = id
		EventBus.target_changed.emit(combatant.entity_id, id)


func _walk_toward(point: Vector3, stop_distance: float) -> void:
	var d := point - combatant.global_position
	d.y = 0.0
	if d.length() <= maxf(stop_distance, 0.05):
		_stop()
		return
	combatant.velocity = d.normalized() * combatant.move_speed()
	combatant.move_and_slide()
	combatant.face_towards(point)


func _stop() -> void:
	combatant.velocity = Vector3.ZERO
