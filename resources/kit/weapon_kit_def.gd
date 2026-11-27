class_name WeaponKitDef
extends Resource
## The "right hand" kit (Torna style): auto chain + 3 weapon Arts (X/Y/B) + Special (A).
## Swapping weapons swaps this whole kit.

@export var id: StringName = &"weapon"
@export var display_name := "Weapon"
@export var color := Color.WHITE
## Each step is an AbilityDef (auto-attacks behave like small Arts).
@export var auto_chain: Array[AbilityDef] = []
## Delay after stopping before the first auto-attack (Xenoblade 3 style).
@export var auto_windup := 0.6
## Damage multiplier for any Art used as a cancel (auto cancel or Art cancel).
@export var cancel_damage_multiplier := 1.25
@export var arts: Array[AbilityDef] = []
@export var special: AbilityDef


func engage_range() -> float:
	return auto_chain[0].max_range if not auto_chain.is_empty() and auto_chain[0] else 2.0
