extends GameModule
## Camera module: third-person orbit camera following the local player.


func _on_entity(entity: Combatant) -> void:
	if entity.def.controller != &"player" or not entity.is_locally_owned() or Entities.world_root == null:
		return
	var rig := OrbitCamera.new()
	rig.target = entity
	Entities.world_root.add_child(rig)
