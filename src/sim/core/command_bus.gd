class_name CommandBus
extends RefCounted
## Decoupled FIFO command queue bridging UI/Scene inputs to authoritative WorldState mutations.
## V3-2 upgrade (ADR-034): enforces per-command role/authority permissions when enforce_authority is true.

var _queue: Array[Dictionary] = []
var _handlers: Dictionary = {}
var _permissions: Dictionary = {} # command_type -> Array[String] of allowed role_ids / authorities
var processed_count: int = 0
var rejected_count: int = 0
var enforce_authority: bool = false
var default_role_id: String = "it"
var default_authority: String = "role"


func register_handler(command_type: String, handler: Callable) -> void:
	_handlers[command_type] = handler


func register_permission(command_type: String, allowed_roles: Array[String]) -> void:
	_permissions[command_type] = allowed_roles.duplicate()


func is_authorized(command_type: String, meta: Dictionary = {}) -> bool:
	if not enforce_authority or not _permissions.has(command_type):
		return true
	var allowed: Array = _permissions[command_type]
	var role_id := str(meta.get("role_id", default_role_id))
	var authority := str(meta.get("authority", default_authority))
	if role_id in allowed:
		return true
	if not authority.is_empty() and authority in allowed:
		return true
	return false


func enqueue(command_type: String, payload: Dictionary = {}, meta: Dictionary = {}) -> void:
	_queue.append({
		"type": command_type,
		"payload": payload.duplicate(true),
		"meta": meta.duplicate(true),
	})


func pending_count() -> int:
	return _queue.size()


func clear() -> void:
	_queue.clear()


func export_queue() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for cmd in _queue:
		out.append((cmd as Dictionary).duplicate(true))
	return out


func import_queue(raw_items: Variant) -> void:
	_queue.clear()
	if not (raw_items is Array):
		return
	for item in raw_items:
		if item is Dictionary:
			var d := item as Dictionary
			_queue.append({
				"type": str(d.get("type", "")),
				"payload": (d.get("payload", {}) as Dictionary).duplicate(true),
				"meta": (d.get("meta", {}) as Dictionary).duplicate(true),
			})


func clear_handlers() -> void:
	_queue.clear()
	_handlers.clear()
	_permissions.clear()


func process_all() -> Array[Dictionary]:
	## Executes all queued commands in FIFO order and returns execution results.
	var results: Array[Dictionary] = []
	while not _queue.is_empty():
		var cmd: Dictionary = _queue.pop_front()
		var cmd_type: String = str(cmd.get("type", ""))
		var payload: Dictionary = cmd.get("payload", {})
		var meta: Dictionary = cmd.get("meta", {})
		if not _handlers.has(cmd_type):
			results.append({"type": cmd_type, "ok": false, "error": "unknown_command", "payload": payload})
			continue
		if not is_authorized(cmd_type, meta):
			rejected_count += 1
			results.append({
				"type": cmd_type,
				"ok": false,
				"error": "unauthorized_role",
				"role_id": str(meta.get("role_id", default_role_id)),
				"authority": str(meta.get("authority", default_authority)),
				"payload": payload,
			})
			continue
		var handler: Callable = _handlers[cmd_type]
		var ok: bool = bool(handler.call(payload))
		processed_count += 1
		results.append({
			"type": cmd_type,
			"ok": ok,
			"role_id": str(meta.get("role_id", default_role_id)),
			"payload": payload,
		})
	return results
