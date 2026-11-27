class_name TimeCooldown
extends CooldownRule
## Classic seconds-based cooldown. Keeps ticking while the weapon is stowed.

@export var seconds := 6.0
@export var start_ready := true


func create_state() -> CooldownState:
	var s := CooldownState.new()
	s.value = 0.0 if start_ready else seconds
	return s


func tick(state: CooldownState, delta: float) -> void:
	state.value = maxf(0.0, state.value - delta)


func is_ready(state: CooldownState, _kit: Object) -> bool:
	return state.value <= 0.0


func on_used(state: CooldownState, _kit: Object) -> void:
	state.value = seconds


func progress(state: CooldownState, _kit: Object) -> float:
	return 1.0 if seconds <= 0.0 else clampf(1.0 - state.value / seconds, 0.0, 1.0)
