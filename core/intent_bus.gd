extends Node
## Intents are the ONLY way player input reaches the simulation (autoload "Intents").
##
## Local input calls submit(). On the server/offline the intent is handled
## immediately; on a client the net module installs remote_sender to forward it.
## The server never trusts an actor id from the client: the actor is always
## the entity owned by the sending peer.
##
## Each handler declares a schema {field: TYPE_*}. Intents with missing,
## extra or mistyped fields are rejected before the handler runs.

signal intent_rejected(peer_id: int, intent: Dictionary, reason: String)

## Set by the net module on clients: func(intent: Dictionary) -> void
var remote_sender: Callable

var _handlers: Dictionary = {}  # StringName -> Callable(actor: Combatant, intent: Dictionary) -> String
var _schemas: Dictionary = {}   # StringName -> Dictionary


func register_handler(type: StringName, handler: Callable, schema: Dictionary = {}) -> void:
	_handlers[type] = handler
	_schemas[type] = schema


func unregister_handler(type: StringName) -> void:
	_handlers.erase(type)
	_schemas.erase(type)


func has_handler(type: StringName) -> bool:
	return _handlers.has(type)


func submit(intent: Dictionary) -> void:
	if multiplayer.is_server():
		receive(multiplayer.get_unique_id(), intent)
	elif remote_sender.is_valid():
		remote_sender.call(intent)


## Server side. Returns "" on success, otherwise the rejection reason.
func receive(peer_id: int, intent: Dictionary) -> String:
	var reason := _validate(intent)
	var actor: Combatant = null
	if reason.is_empty():
		actor = Entities.owned_by(peer_id)
		if actor == null:
			reason = "peer owns no actor"
	if reason.is_empty():
		var handler: Callable = _handlers[StringName(intent["type"])]
		reason = handler.call(actor, intent)
	if not reason.is_empty():
		intent_rejected.emit(peer_id, intent, reason)
	return reason


func _validate(intent: Dictionary) -> String:
	var raw_type: Variant = intent.get("type")
	if typeof(raw_type) != TYPE_STRING_NAME and typeof(raw_type) != TYPE_STRING:
		return "missing type"
	var type := StringName(raw_type)
	if not _handlers.has(type):
		return "unknown intent type"
	var schema: Dictionary = _schemas[type]
	if intent.size() != schema.size() + 1:
		return "unexpected fields"
	for field: String in schema:
		if not intent.has(field) or typeof(intent[field]) != schema[field]:
			return "bad field '%s'" % field
	return ""
