class_name PlayerController
extends Node
## Drives the locally owned player: camera-relative movement (blocked while an
## Art roots you or you are dead) and hotbar intents.
## Movement is client-side; the net module reports it and the server validates.

var combatant: Combatant


func _ready() -> void:
	combatant = get_parent() as Combatant


func _physics_process(_delta: float) -> void:
	if combatant.is_dead or combatant.action_locked:
		combatant.velocity = Vector3.ZERO
		return
	var input := Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	var cam := get_viewport().get_camera_3d()
	var yaw := cam.global_rotation.y if cam else 0.0
	var dir := Vector3(input.x, 0.0, input.y).rotated(Vector3.UP, yaw)
	if dir.length_squared() > 0.01:
		combatant.velocity = dir.limit_length(1.0) * combatant.move_speed()
		combatant.move_and_slide()
		combatant.face_towards(combatant.global_position + dir)
	else:
		combatant.velocity = Vector3.ZERO
		var t := Entities.get_entity(combatant.target_id)
		if t and t != combatant:
			combatant.face_towards(t.global_position)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_echo():
		return
	for i in InputSetup.SLOT_ACTIONS.size():
		if event.is_action_pressed(InputSetup.SLOT_ACTIONS[i]):
			Intents.submit({"type": &"use_slot", "slot": i})
			get_viewport().set_input_as_handled()
			return
	if event.is_action_pressed(&"swap_weapon"):
		Intents.submit({"type": &"swap_weapon"})
	elif event.is_action_pressed(&"debug_switch_role"):
		Intents.submit({"type": &"switch_role"})  # PROTOTYPE
