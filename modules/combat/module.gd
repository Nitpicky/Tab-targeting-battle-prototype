extends GameModule
## Combat module: attaches CombatComponent and handles combat intents.


func _init() -> void:
	priority = -10


func _install() -> void:
	Intents.register_handler(&"use_slot", _handle_use_slot, {"slot": TYPE_INT})
	Intents.register_handler(&"swap_weapon", _handle_swap)


func _exit_tree() -> void:
	Intents.unregister_handler(&"use_slot")
	Intents.unregister_handler(&"swap_weapon")


func _on_entity(entity: Combatant) -> void:
	if entity.def.weapons.is_empty() and entity.def.ai_rotation == null and entity.def.class_kit == null:
		return
	entity.add_component(&"combat", CombatComponent.new())


func _handle_use_slot(actor: Combatant, intent: Dictionary) -> String:
	var combat := actor.get_component(&"combat") as CombatComponent
	return combat.request_slot(intent["slot"]) if combat else "no combat component"


func _handle_swap(actor: Combatant, _intent: Dictionary) -> String:
	var combat := actor.get_component(&"combat") as CombatComponent
	return combat.request_swap() if combat else "no combat component"
