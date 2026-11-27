extends GameModule
## Input module: registers KBM + controller actions and drives the local player.


func _install() -> void:
	InputSetup.register_actions()


func _on_entity(entity: Combatant) -> void:
	if entity.def.controller == &"player" and entity.is_locally_owned():
		entity.add_component(&"controller", PlayerController.new())
