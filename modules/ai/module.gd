extends GameModule
## AI module: enemy brains and the PROTOTYPE companion brain (server only).


func _on_entity(entity: Combatant) -> void:
	if not entity.is_authority():
		return
	match entity.def.controller:
		&"enemy_ai":
			entity.add_component(&"brain", EnemyBrain.new())
		&"ally_ai":
			entity.add_component(&"brain", AllyBrain.new())
