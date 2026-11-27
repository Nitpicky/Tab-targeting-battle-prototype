extends Node
## Global gameplay event bus (autoload "EventBus").
##
## Authority (server) code emits these. The net module forwards a whitelisted
## subset to clients, which re-emit them locally so visuals/UI behave the same
## on every peer. Listeners must NOT run authoritative logic unless
## multiplayer.is_server() is true.
##
## All payloads are plain Variants (ids, StringNames, Dictionaries) so they can
## travel over the network unchanged.

signal damage_dealt(source_id: int, target_id: int, amount: int, is_crit: bool, ability_id: StringName)
signal healed(source_id: int, target_id: int, amount: int, ability_id: StringName)
## target_id == -1 means "every enemy that already has source_id on its enmity list".
signal enmity_generated(source_id: int, target_id: int, amount: float)
signal status_applied(target_id: int, status_id: StringName)
signal ability_started(caster_id: int, ability_id: StringName, cast_time: float, is_auto: bool)
signal ability_resolved(caster_id: int, ability_id: StringName)
## An action ended early (auto interrupted by movement, Art cut short by a cancel, death).
signal action_interrupted(caster_id: int, ability_id: StringName)
signal auto_chain_advanced(caster_id: int, next_step: int)
## cancel_type is CombatTypes.CancelType.
signal cancel_performed(caster_id: int, cancel_type: int, ability_id: StringName)
signal bonus_triggered(caster_id: int, ability_id: StringName, bonus_name: StringName)
## shape is ShapeDef.to_dict().
signal telegraph_started(caster_id: int, ability_id: StringName, shape: Dictionary, origin: Vector3, forward: Vector3, duration: float)
signal telegraph_resolved(caster_id: int, ability_id: StringName)
signal target_changed(entity_id: int, target_id: int)
signal weapon_swapped(entity_id: int, weapon_index: int)
signal combatant_died(entity_id: int)
signal combatant_respawned(entity_id: int)
## Server moved an entity on its own (displacement, respawn, rejected move).
signal position_corrected(entity_id: int, position: Vector3)
