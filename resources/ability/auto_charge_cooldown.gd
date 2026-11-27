class_name AutoChargeCooldown
extends CooldownRule
## Xenoblade 2 style: charges from landed auto-attack hits.

@export var hits_required := 4
@export var start_ready := true


func create_state() -> CooldownState:
	var s := CooldownState.new()
	s.value = float(hits_required) if start_ready else 0.0
	return s


func notify_auto_hit(state: CooldownState) -> void:
	state.value = minf(state.value + 1.0, float(hits_required))


func is_ready(state: CooldownState, _kit: Object) -> bool:
	return state.value >= float(hits_required)


func on_used(state: CooldownState, _kit: Object) -> void:
	state.value = 0.0


func progress(state: CooldownState, _kit: Object) -> float:
	return 1.0 if hits_required <= 0 else clampf(state.value / hits_required, 0.0, 1.0)
