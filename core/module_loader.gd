extends Node
## Discovers and installs modules (autoload "ModuleLoader").
##
## Every folder in res://modules/ that contains module.gd is a module.
## No module is referenced by name anywhere else, so deleting a folder
## removes the feature cleanly.

const MODULES_DIR := "res://modules"

var _modules: Array[GameModule] = []


func _ready() -> void:
	var dir := DirAccess.open(MODULES_DIR)
	if dir == null:
		push_warning("ModuleLoader: %s not found" % MODULES_DIR)
		return
	var names := Array(dir.get_directories())
	names.sort()
	for module_name: String in names:
		var path := "%s/%s/module.gd" % [MODULES_DIR, module_name]
		if not ResourceLoader.exists(path):
			continue
		var script := load(path) as GDScript
		var module := script.new() as GameModule if script else null
		if module == null:
			push_warning("ModuleLoader: %s does not extend GameModule" % path)
			continue
		module.name = module_name
		_modules.append(module)
	_modules.sort_custom(func(a: GameModule, b: GameModule) -> bool: return a.priority < b.priority)
	for module in _modules:
		add_child(module)
		module._install()
	Entities.entity_registered.connect(_on_entity_registered)


func _on_entity_registered(entity: Combatant) -> void:
	for module in _modules:
		module._on_entity(entity)


func get_module(module_name: StringName) -> GameModule:
	for module in _modules:
		if module.name == module_name:
			return module
	return null


func module_names() -> PackedStringArray:
	var out := PackedStringArray()
	for module in _modules:
		out.append(module.name)
	return out
