class_name GameModule
extends Node
## Base class for a removable module (res://modules/<name>/module.gd).
##
## ModuleLoader instantiates every module it finds, calls _install() once,
## then _on_entity() for every Combatant that registers. Deleting a module
## folder must never break anything else: modules only talk through core
## (EventBus, Intents, Entities, Services) and duck-typed components.

## Lower runs first in _on_entity (e.g. combat attaches before AI).
var priority := 0


func _install() -> void:
	pass


func _on_entity(_entity: Combatant) -> void:
	pass
