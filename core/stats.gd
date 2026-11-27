class_name Stats
extends RefCounted
## Runtime stat sheet: StatBlock base values + keyed modifier lists.
## final = (base + sum(flat)) * (1 + sum(percent)) * product(multiplier)

signal changed

var base: StatBlock
var _mods: Dictionary = {}  # StringName key -> Array[StatModifier]


func _init(p_base: StatBlock = null) -> void:
	base = p_base if p_base else StatBlock.new()


## Replace every modifier registered under key (empty array removes them).
func set_modifiers(key: StringName, mods: Array) -> void:
	if mods.is_empty():
		_mods.erase(key)
	else:
		_mods[key] = mods.duplicate()
	changed.emit()


func clear_modifiers(key: StringName) -> void:
	if _mods.erase(key):
		changed.emit()


func get_stat(stat: StringName) -> float:
	var flat := 0.0
	var pct := 0.0
	var mult := 1.0
	for list: Array in _mods.values():
		for m: StatModifier in list:
			if m and m.stat == stat:
				flat += m.flat
				pct += m.percent
				mult *= m.multiplier
	return (base.get_base(stat) + flat) * (1.0 + pct) * mult
