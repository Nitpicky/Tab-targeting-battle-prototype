extends GameModule
## Roles module: role passives (stat mods, passive enmity, auras like the tank circle).


func _on_entity(entity: Combatant) -> void:
	if entity.class_kit != null or entity.def.controller in [&"player", &"ally_ai"]:
		entity.add_component(&"role", RoleComponent.new())
