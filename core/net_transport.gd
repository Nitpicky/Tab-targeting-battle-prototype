class_name NetTransport
extends RefCounted
## Transport interface (lives in core so transport modules like Steam do not
## depend on the net module). Creates a MultiplayerPeer. Asynchronous transports (Steam lobbies) emit
## peer_ready when the peer exists. Register with NetService.register_transport().

signal peer_ready(peer: MultiplayerPeer, as_host: bool)
signal failed(reason: String)


func host(_options: Dictionary) -> Error:
	return ERR_UNAVAILABLE


func join(_options: Dictionary) -> Error:
	return ERR_UNAVAILABLE


func close() -> void:
	pass
