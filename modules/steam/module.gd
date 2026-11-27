extends GameModule
## Steam module (Spacewar test app 480) — OPTIONAL.
##
## Registers a "steam" transport with the net module when the GodotSteam
## GDExtension is installed. Never references GodotSteam classes by name, so
## the project parses and runs without it. Delete this folder to remove Steam.


func _install() -> void:
	if not SteamTransport.is_available():
		print_verbose("Steam module: GodotSteam not installed, Steam transport disabled.")
		return
	var net := Services.get_service(&"net")
	if net == null:
		push_warning("Steam module: net module missing, Steam transport disabled.")
		return
	var transport := SteamTransport.new()
	if transport.initialize() != OK:
		return
	net.register_transport(&"steam", transport)
	Services.register(&"steam", transport)
	set_process(true)
	_transport = transport


var _transport: SteamTransport


func _process(_delta: float) -> void:
	if _transport:
		_transport.poll()
