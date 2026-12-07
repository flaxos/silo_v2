class_name CausalEventLog
extends RefCounted
## Bounded deterministic causal provenance log (ADR-032, ADR-034).
## Links physical wear -> breaker trip -> room air drop -> IT disclosure -> audit discrepancy
## via shared causal_id / parent_id chains and deduplicates active alerts cleanly.

const MAX_EVENTS := 64

var next_seq: int = 1
var events: Array[Dictionary] = []
var _by_id: Dictionary = {}
var _active_dedup: Dictionary = {} # dedup_key -> event_id


func reset() -> void:
	next_seq = 1
	events.clear()
	_by_id.clear()
	_active_dedup.clear()


func emit_event(
	sim_time_s: float,
	clock_label: String,
	event_type: String,
	severity: String,
	room_id: String,
	eq_id: String,
	title: String,
	summary: String,
	parent_id: String = "",
	dedup_key: String = "",
	extra: Dictionary = {}
) -> String:
	if not dedup_key.is_empty() and _active_dedup.has(dedup_key):
		return str(_active_dedup[dedup_key])

	var eid := "EVT-%04d" % next_seq
	next_seq += 1
	var rec := {
		"id": eid,
		"parent_id": parent_id,
		"dedup_key": dedup_key,
		"sim_time_s": sim_time_s,
		"clock_label": clock_label,
		"type": event_type,
		"severity": severity,
		"room_id": room_id,
		"eq_id": eq_id,
		"title": title,
		"summary": summary,
		"resolved": false,
		"extra": extra.duplicate(true),
	}
	events.append(rec)
	_by_id[eid] = rec
	if not dedup_key.is_empty():
		_active_dedup[dedup_key] = eid

	while events.size() > MAX_EVENTS:
		var dropped: Dictionary = events.pop_front()
		var did := str(dropped.get("id", ""))
		_by_id.erase(did)
		var dkey := str(dropped.get("dedup_key", ""))
		if not dkey.is_empty() and str(_active_dedup.get(dkey, "")) == did:
			_active_dedup.erase(dkey)

	return eid


func resolve_dedup(dedup_key: String) -> void:
	if not _active_dedup.has(dedup_key):
		return
	var eid := str(_active_dedup[dedup_key])
	if _by_id.has(eid):
		_by_id[eid]["resolved"] = true
	_active_dedup.erase(dedup_key)


func has_active_dedup(dedup_key: String) -> bool:
	return _active_dedup.has(dedup_key)


func get_active_id(dedup_key: String) -> String:
	return str(_active_dedup.get(dedup_key, ""))


func get_event(event_id: String) -> Dictionary:
	return _by_id.get(event_id, {})


func get_chain(event_id: String) -> Array[Dictionary]:
	var chain: Array[Dictionary] = []
	var cur := event_id
	var guard := 0
	while not cur.is_empty() and _by_id.has(cur) and guard < 16:
		var rec: Dictionary = _by_id[cur]
		chain.push_front(rec)
		cur = str(rec.get("parent_id", ""))
		guard += 1
	return chain


func get_recent(limit: int = 10) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var n := events.size()
	var start := maxi(0, n - maxi(limit, 1))
	for i in range(n - 1, start - 1, -1):
		out.append(events[i])
	return out


func count_type(event_type: String) -> int:
	var c := 0
	for e in events:
		if str(e.get("type", "")) == event_type:
			c += 1
	return c


func to_dict() -> Dictionary:
	return {
		"next_seq": next_seq,
		"events": events.duplicate(true),
		"active_dedup": _active_dedup.duplicate(true),
	}


func from_dict(data: Dictionary) -> void:
	reset()
	next_seq = maxi(1, int(data.get("next_seq", 1)))
	for ev in data.get("events", []):
		if ev is Dictionary:
			var cp := (ev as Dictionary).duplicate(true)
			events.append(cp)
			_by_id[str(cp.get("id", ""))] = cp
	var ad: Variant = data.get("active_dedup", {})
	if ad is Dictionary:
		_active_dedup = (ad as Dictionary).duplicate(true)
