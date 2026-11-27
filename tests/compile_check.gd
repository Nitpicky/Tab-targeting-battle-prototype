extends Node
## Loads every script in the project so parse/compile errors surface in the log.
## Run: godot --headless --path . res://tests/compile_check.tscn

const DIRS := ["res://core", "res://resources", "res://modules", "res://scenes", "res://tests", "res://tools"]


func _ready() -> void:
	var failed := 0
	for d: String in DIRS:
		for path in _scripts(d):
			var s := load(path) as Script
			if s == null or not s.can_instantiate():
				failed += 1
				print("COMPILE FAIL: ", path)
	print("compile_check: %d failures" % failed)
	get_tree().quit(1 if failed > 0 else 0)


func _scripts(dir_path: String) -> PackedStringArray:
	var out := PackedStringArray()
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return out
	for f in dir.get_files():
		if f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
	for sub in dir.get_directories():
		out.append_array(_scripts(dir_path.path_join(sub)))
	return out
