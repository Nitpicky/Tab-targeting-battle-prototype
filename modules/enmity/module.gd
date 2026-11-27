extends GameModule
## Enmity module: threat tables on enemies (server only).


func _on_entity(entity: Combatant) -> void:
	if entity.def.uses_enmity_table and entity.is_authority():
		entity.add_component(&"enmity", EnmityTable.new())
