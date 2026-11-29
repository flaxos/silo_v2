class_name CommandBus
extends RefCounted
## Decoupled FIFO command queue bridging UI/Scene inputs to authoritative WorldState mutations.

var _queue: Array[Dictionary] = []
var _handlers: Dictionary = {}
var processed_count: int = 0


func register_handler(command_type: String, handler: Callable) -> void:
	_handlers[command_type] = handler


func enqueue(command_type: String, payload: Dictionary = {}) -> void:
	_queue.append({
		"type": command_type,
		"payload": payload.duplicate(true),
	})


func pending_count() -> int:
	return _queue.size()


func clear() -> void:
	_queue.clear()


func clear_handlers() -> void:
	_queue.clear()
	_handlers.clear()


func process_all() -> Array[Dictionary]:
	## Executes all queued commands in FIFO order and returns execution results.
	var results: Array[Dictionary] = []
	while not _queue.is_empty():
		var cmd: Dictionary = _queue.pop_front()
		var cmd_type: String = cmd.get("type", "")
		var payload: Dictionary = cmd.get("payload", {})
		if _handlers.has(cmd_type):
			var handler: Callable = _handlers[cmd_type]
			var ok: bool = bool(handler.call(payload))
			processed_count += 1
			results.append({"type": cmd_type, "ok": ok, "payload": payload})
		else:
			results.append({"type": cmd_type, "ok": false, "error": "unknown_command"})
	return results
