class_name CooldownRule
extends Resource
## Base cooldown rule. "kit" is the owning combat component (duck-typed:
## special_ratio() / consume_special()).


func create_state() -> CooldownState:
	return CooldownState.new()


func tick(_state: CooldownState, _delta: float) -> void:
	pass


func notify_auto_hit(_state: CooldownState) -> void:
	pass


func is_ready(_state: CooldownState, _kit: Object) -> bool:
	return true


func on_used(_state: CooldownState, _kit: Object) -> void:
	pass


## 0 = just used, 1 = ready.
func progress(_state: CooldownState, _kit: Object) -> float:
	return 1.0
