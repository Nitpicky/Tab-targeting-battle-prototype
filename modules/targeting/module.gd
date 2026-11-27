extends GameModule
## Targeting module: server-side set_target validation + local Tab/click selection.

const MAX_TARGET_DISTANCE := 50.0


func _install() -> void:
	Intents.register_handler(&"set_target", _handle_set_target, {"target": TYPE_INT})


func _exit_tree() -> void:
	Intents.unregister_handler(&"set_target")


func _on_entity(entity: Combatant) -> void:
	if entity.def.controller == &"player" and entity.is_locally_owned():
		entity.add_component(&"target_selector", TargetSelector.new())


func _handle_set_target(actor: Combatant, intent: Dictionary) -> String:
	var id: int = intent["target"]
	if id != -1:
		var t := Entities.get_entity(id)
		if t == null:
			return "unknown target"
		if t.is_dead:
			return "target is dead"
		if actor.global_position.distance_to(t.global_position) > MAX_TARGET_DISTANCE:
			return "target too far"
	actor.target_id = id
	EventBus.target_changed.emit(actor.entity_id, id)
	return ""
