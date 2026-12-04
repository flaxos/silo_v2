class_name EquipmentCatalog
extends RefCounted
## Immutable catalog of discrete operational items and equipment templates (ADR-031, ADR-035).
## Zero SceneTree dependencies; shared by WorldState, SiloWorkbench, TopologyValidator, and CLI.

const DEFAULT_CATALOG_PATH := "res://data/equipment_catalog.json"

var schema_version: String = "1.0.0"
var items: Dictionary = {} # item_id -> Dictionary
var equipment_defs: Dictionary = {} # def_id -> Dictionary
var def_order: Array[String] = []


static func load_from_file(path: String = DEFAULT_CATALOG_PATH) -> EquipmentCatalog:
	var cat := EquipmentCatalog.new()
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return cat
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	if parsed is Dictionary:
		cat.load_from_dict(parsed as Dictionary)
	return cat


func load_from_dict(data: Dictionary) -> void:
	schema_version = str(data.get("schema_version", "1.0.0"))
	items = (data.get("items", {}) as Dictionary).duplicate(true)
	equipment_defs = (data.get("equipment_defs", {}) as Dictionary).duplicate(true)
	def_order.clear()
	for k in equipment_defs.keys():
		def_order.append(str(k))
	def_order.sort()


func has_def(def_id: String) -> bool:
	return equipment_defs.has(def_id)


func get_def(def_id: String) -> Dictionary:
	return equipment_defs.get(def_id, {})


func has_item(item_id: String) -> bool:
	return items.has(item_id)


func get_item(item_id: String) -> Dictionary:
	return items.get(item_id, {})


func get_ports(def_id: String) -> Array:
	var eq_def := get_def(def_id)
	return eq_def.get("ports", []) if not eq_def.is_empty() else []


func get_port(def_id: String, port_id: String) -> Dictionary:
	for p in get_ports(def_id):
		if p is Dictionary and str((p as Dictionary).get("id", "")) == port_id:
			return p as Dictionary
	return {}


func are_ports_compatible(from_def_id: String, from_port_id: String, to_def_id: String, to_port_id: String, expected_network: String = "") -> Dictionary:
	var fp := get_port(from_def_id, from_port_id)
	var tp := get_port(to_def_id, to_port_id)
	if fp.is_empty():
		return {"ok": false, "reason": "Source port '%s' not found on '%s'" % [from_port_id, from_def_id]}
	if tp.is_empty():
		return {"ok": false, "reason": "Target port '%s' not found on '%s'" % [to_port_id, to_def_id]}
	var ftype := str(fp.get("type", ""))
	var ttype := str(tp.get("type", ""))
	if ftype != ttype:
		return {"ok": false, "reason": "Port type mismatch (%s -> %s)" % [ftype, ttype]}
	if not expected_network.is_empty() and ftype != expected_network:
		return {"ok": false, "reason": "Port type '%s' incompatible with '%s' network" % [ftype, expected_network]}
	var fdir := str(fp.get("dir", "out"))
	var tdir := str(tp.get("dir", "in"))
	if fdir == tdir and fdir != "bidir":
		return {"ok": false, "reason": "Invalid port direction (%s -> %s)" % [fdir, tdir]}
	if fdir == "in" and tdir == "out":
		return {"ok": false, "reason": "Directed edge must go out -> in (got in -> out)"}
	return {"ok": true, "type": ftype}


func get_asset_tres_path(def_id: String) -> String:
	var eq_def := get_def(def_id)
	var aid := str(eq_def.get("asset_id", ""))
	return ("res://assets/props/%s.tres" % aid) if not aid.is_empty() else ""


func get_asset_emission_path(def_id: String) -> String:
	var eq_def := get_def(def_id)
	var aid := str(eq_def.get("asset_id", ""))
	return ("res://assets/props/%s_e.png" % aid) if not aid.is_empty() else ""


static func get_component_art_path(art_id: String, comp_id: String = "") -> String:
	var aid := art_id
	if aid.is_empty():
		match comp_id:
			"impeller_seal":
				aid = "comp_impeller_seal"
			"motor_winding":
				aid = "comp_motor_winding"
			"power_contactor":
				aid = "comp_power_contactor"
			"signal_repeater", "optic_feed", "scope_unit":
				aid = "comp_signal_repeater"
			"pressure_sensor", "air_sensor", "trip_sensor":
				aid = "comp_pressure_sensor"
			"tape_bus", "manifest_scanner":
				aid = "comp_tape_bus"
	return ("res://assets/components/%s.png" % aid) if not aid.is_empty() else ""
