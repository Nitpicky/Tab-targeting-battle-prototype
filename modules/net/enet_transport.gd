class_name ENetTransport
extends NetTransport
## Plain UDP via ENet. Options: port (int), address (String), max_clients (int).

const DEFAULT_PORT := 24565
const DEFAULT_MAX_CLIENTS := 8


func host(options: Dictionary) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(int(options.get("port", DEFAULT_PORT)), int(options.get("max_clients", DEFAULT_MAX_CLIENTS)))
	if err != OK:
		return err
	peer_ready.emit.call_deferred(peer, true)
	return OK


func join(options: Dictionary) -> Error:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(String(options.get("address", "127.0.0.1")), int(options.get("port", DEFAULT_PORT)))
	if err != OK:
		return err
	peer_ready.emit.call_deferred(peer, false)
	return OK
