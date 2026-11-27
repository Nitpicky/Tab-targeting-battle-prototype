extends GameModule
## UI module: battle HUD + floating combat text. Read-only: it never changes game state.


func _install() -> void:
	add_child(BattleHud.new())
