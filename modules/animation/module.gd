extends GameModule
# PROTOTYPE: animation module. Replaces each combatant's static capsule with a
# procedural primitive puppet (see puppet.gd). Visual only; delete this folder
# to revert to the core fallback capsule.


func _on_entity(entity: Combatant) -> void:
	entity.add_component(&"puppet", Puppet.new())
