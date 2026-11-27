extends Node
## Soft service registry (autoload "Services").
##
## Modules register optional services here (e.g. &"net") so other code can use
## them WITHOUT a hard reference. Always null-check: a removed module simply
## means get_service() returns null.

var _services: Dictionary = {}


func register(service_name: StringName, service: Object) -> void:
	_services[service_name] = service


func unregister(service_name: StringName) -> void:
	_services.erase(service_name)


func get_service(service_name: StringName) -> Object:
	var s: Object = _services.get(service_name)
	return s if is_instance_valid(s) else null


func has_service(service_name: StringName) -> bool:
	return get_service(service_name) != null
