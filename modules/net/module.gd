extends GameModule
## Net module: transports (ENet built in, others plug in), replication and
## server-side validation of everything clients send. Without this module the
## game runs offline (Godot's default OfflineMultiplayerPeer is the server).


func _init() -> void:
	priority = -20


func _install() -> void:
	var service := NetService.new()
	service.name = "Service"
	add_child(service)
