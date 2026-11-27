class_name AllyBrain
extends Node
# PROTOTYPE: minimal companion so the tank circle, enmity and positional
# bonuses can be seen with a single human player. Replace with real party AI.

const FOLLOW_DISTANCE := 3.0
const SLOT_ORDER := [0, 1, 2, 4, 5, 6, 3]

var combatant: Combatant
var _moving_to_spot := true


func _ready() -> void:
	combatant = get_parent() as Combatant


func _physics_process(_delta: float) -> void:
	if combatant.is_dead:
		return
	var combat := combatant.get_component(&"combat")  # duck-typed: no hard dependency on the combat module
	if combat == null:
		return
	var leader := _leader()
	var target := _pick_target(leader)
	if target == null:
		combatant.target_id = -1
		if leader and combatant.global_position.distance_to(leader.global_position) > FOLLOW_DISTANCE:
			_walk_toward(leader.global_position)
		else:
			combatant.velocity = Vector3.ZERO
		return
	combatant.target_id = target.entity_id
	if combat.is_casting_art():
		return
	# Flank: stand behind the target to show off back-attack bonuses.
	var reach: float = combat.engage_range()
	var spot: Vector3 = target.global_position - target.forward() * (target.body_radius() + combatant.body_radius() + reach * 0.5)
	var off := Vector2(spot.x - combatant.global_position.x, spot.z - combatant.global_position.z).length()
	if off > 1.5 or combatant.edge_distance_to(target) > reach:
		_moving_to_spot = true
	elif off < 0.4:
		_moving_to_spot = false
	if _moving_to_spot:
		_walk_toward(spot)
		return
	combatant.velocity = Vector3.ZERO
	combatant.face_towards(target.global_position)
	# Fire Arts inside cancel windows to show off auto/Art cancels.
	if combat.open_cancel_type() != CombatTypes.CancelType.NONE:
		for slot: int in SLOT_ORDER:
			if combat.can_use(combat.slot_ability(slot)).is_empty():
				combat.request_slot(slot)
				return


func _leader() -> Combatant:
	for e in Entities.allies_of(combatant, false):
		if e.def.controller == &"player":
			return e
	return null


func _pick_target(leader: Combatant) -> Combatant:
	if leader:
		var t := Entities.get_entity(leader.target_id)
		if t and not t.is_dead and combatant.is_hostile_to(t):
			return t
	for h in Entities.hostiles_of(combatant):
		if h.target_id == combatant.entity_id or (leader and h.target_id == leader.entity_id):
			return h
	return null


func _walk_toward(point: Vector3) -> void:
	var d := point - combatant.global_position
	d.y = 0.0
	if d.length() < 0.05:
		return
	combatant.velocity = d.normalized() * combatant.move_speed()
	combatant.move_and_slide()
	combatant.face_towards(point)
