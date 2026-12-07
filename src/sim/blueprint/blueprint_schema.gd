class_name BlueprintSchema
extends RefCounted
## Canonical v1.0.0 Blueprint schema normalization, legacy v0.2.0 upgrade,
## deterministic JSON serialization (sorted keys), and SHA-256 blueprint hashing (ADR-035).

const CURRENT_SCHEMA_VERSION := "1.0.0"

const DEFAULT_GRID := {
	"bay_width": 1024,
	"bay_gap": 12,
	"spine_width": 768,
	"wing_slots": 2,
	"level_height": 576,
	"slab_gap": 18,
	"wall_margin": 460,
	"crown_cap_height": 360,
	"bedrock_floor_height": 360,
}

const ROOM_TEMPLATES := {
	"modular_shell": {
		"name": "Empty Concrete Bay Shell",
		"tier": "deep_mechanical",
		"department": "engineering",
		"tags": ["workplace_deep"],
		"room_light_mw": 1.5,
		"backdrop_tres": "res://assets/rooms/shared/room_modular_shell.tres",
		"emission_png": "res://assets/rooms/shared/room_modular_shell_e.png",
		"lights": [
			{"pos": [-0.26, -0.26], "color": "#E8A24A", "energy": 1.15, "scale": 2.0},
			{"pos": [0.0, -0.26], "color": "#E8A24A", "energy": 1.20, "scale": 2.1},
			{"pos": [0.26, -0.26], "color": "#E8A24A", "energy": 1.15, "scale": 2.0},
		],
	},
	"habitation": {
		"name": "Habitation Deck",
		"tier": "mid_deck",
		"department": "deep_labor",
		"tags": ["housing", "hab_mid"],
		"room_light_mw": 2.0,
		"backdrop_tres": "res://assets/rooms/mid_deck/room_mid_residential.tres",
		"emission_png": "res://assets/rooms/mid_deck/room_mid_residential_e.png",
		"lights": [
			{"pos": [-0.24, -0.22], "color": "#E8A24A", "energy": 1.25, "scale": 2.2},
			{"pos": [0.24, -0.22], "color": "#E8A24A", "energy": 1.15, "scale": 2.0},
		],
	},
	"deep_mechanical": {
		"name": "Mechanical Utility Bay",
		"tier": "deep_mechanical",
		"department": "engineering",
		"tags": ["workplace_deep"],
		"room_light_mw": 1.5,
		"backdrop_tres": "res://assets/rooms/deep_mechanical/room_deep_pump_station.tres",
		"emission_png": "res://assets/rooms/deep_mechanical/room_deep_pump_station_e.png",
		"lights": [
			{"pos": [-0.24, -0.24], "color": "#E8A24A", "energy": 1.25, "scale": 2.2},
			{"pos": [0.26, -0.20], "color": "#4BC8D6", "energy": 0.85, "scale": 1.7},
		],
	},
	"workshop": {
		"name": "Engineering Workshop",
		"tier": "deep_mechanical",
		"department": "engineering",
		"tags": ["engineering_shop", "workplace_deep"],
		"room_light_mw": 1.5,
		"backdrop_tres": "res://assets/rooms/deep_mechanical/room_deep_workshop.tres",
		"emission_png": "res://assets/rooms/deep_mechanical/room_deep_workshop_e.png",
		"lights": [
			{"pos": [-0.22, -0.22], "color": "#E8A24A", "energy": 1.30, "scale": 2.2},
		],
	},
	"it_core": {
		"name": "IT Relay Core",
		"tier": "it_core",
		"department": "it",
		"tags": ["it_core", "workplace_it"],
		"room_light_mw": 1.5,
		"backdrop_tres": "res://assets/rooms/it_core/room_it_vault.tres",
		"emission_png": "res://assets/rooms/it_core/room_it_vault_e.png",
		"lights": [
			{"pos": [-0.20, -0.22], "color": "#4BC8D6", "energy": 1.10, "scale": 2.1},
			{"pos": [0.24, -0.22], "color": "#E8A24A", "energy": 1.05, "scale": 2.0},
		],
	},
	"supply": {
		"name": "Supply & Hydroponics Bay",
		"tier": "mid_deck",
		"department": "deep_labor",
		"tags": ["supply_warehouse"],
		"room_light_mw": 1.5,
		"backdrop_tres": "res://assets/rooms/mid_deck/room_mid_hydroponics.tres",
		"emission_png": "res://assets/rooms/mid_deck/room_mid_hydroponics_e.png",
		"lights": [
			{"pos": [0.0, -0.22], "color": "#E8A24A", "energy": 1.25, "scale": 2.3},
		],
	},
	"foundry": {
		"name": "Deep Power & Foundry Bay",
		"tier": "deep_mechanical",
		"department": "engineering",
		"tags": ["power_gen", "workplace_deep"],
		"room_light_mw": 1.5,
		"backdrop_tres": "res://assets/rooms/deep_mechanical/room_deep_foundry.tres",
		"emission_png": "res://assets/rooms/deep_mechanical/room_deep_foundry_e.png",
		"lights": [
			{"pos": [0.0, -0.22], "color": "#E8A24A", "energy": 1.35, "scale": 2.4},
		],
	},
}


static func normalize_blueprint(raw: Dictionary) -> Dictionary:
	## Normalizes either a v1.0.0 blueprint or a legacy v0.2.0 silo_layout.json into canonical v1.0.0 structure.
	var bp: Dictionary = raw.duplicate(true)
	bp["schema_version"] = CURRENT_SCHEMA_VERSION
	if not bp.has("blueprint_id") or str(bp["blueprint_id"]).is_empty():
		var sname := str(bp.get("silo_name", "custom_silo")).to_lower().replace(" ", "_").replace("-", "_")
		bp["blueprint_id"] = sname
	if not bp.has("silo_name"):
		bp["silo_name"] = "UNNAMED SILO"

	var rules: Dictionary = bp.get("rules", {}) if bp.get("rules") is Dictionary else {}
	if not rules.has("allow_lifts"):
		rules["allow_lifts"] = false
	if not rules.has("min_levels"):
		rules["min_levels"] = 3
	if not rules.has("max_levels"):
		rules["max_levels"] = 12
	bp["rules"] = rules

	var grid: Dictionary = DEFAULT_GRID.duplicate(true)
	if bp.get("grid") is Dictionary:
		for k in (bp["grid"] as Dictionary).keys():
			grid[k] = bp["grid"][k]
	bp["grid"] = grid

	var level_labels: Array = bp.get("level_labels", []) if bp.get("level_labels") is Array else []
	var rooms: Array = bp.get("rooms", []) if bp.get("rooms") is Array else []
	var max_lvl := level_labels.size()
	for r in rooms:
		if r is Dictionary:
			var r_end := int(r.get("level", 1)) + maxi(int(r.get("row_span", 1)), 1) - 1
			max_lvl = maxi(max_lvl, r_end)
	max_lvl = maxi(max_lvl, 3)

	var spine: Dictionary = bp.get("spine", {}) if bp.get("spine") is Dictionary else {}
	if not spine.has("spine_levels"):
		spine["spine_levels"] = max_lvl
	if not spine.has("has_generator_gantry"):
		spine["has_generator_gantry"] = (int(spine.get("spine_levels", max_lvl)) < max_lvl and max_lvl >= 10)
	if not spine.has("chasm_tres"):
		spine["chasm_tres"] = "res://assets/rooms/spine/spine_chasm_backdrop.tres"
	if not spine.has("chasm_emission"):
		spine["chasm_emission"] = "res://assets/rooms/spine/spine_chasm_backdrop_e.png"
	bp["spine"] = spine
	bp["level_labels"] = level_labels

	# Ensure every room carries tags array and room_light_mw
	for r in rooms:
		if not (r is Dictionary):
			continue
		var rd := r as Dictionary
		if not rd.has("tags") or not (rd["tags"] is Array):
			rd["tags"] = _infer_legacy_tags(rd)
		if not rd.has("col_span"):
			rd["col_span"] = 1
		if not rd.has("row_span"):
			rd["row_span"] = 1
		if not rd.has("slot"):
			rd["slot"] = 0
		if not rd.has("room_light_mw"):
			rd["room_light_mw"] = 1.5
		if not rd.has("props") or not (rd["props"] is Array):
			rd["props"] = []
	bp["rooms"] = rooms

	if not bp.has("equipment") or not (bp["equipment"] is Array):
		bp["equipment"] = []
	var nets: Dictionary = bp.get("networks", {}) if bp.get("networks") is Dictionary else {}
	if not nets.has("power") or not (nets["power"] is Array):
		nets["power"] = []
	if not nets.has("data") or not (nets["data"] is Array):
		nets["data"] = []
	if nets.has("water") and not (nets["water"] is Array):
		nets["water"] = []
	bp["networks"] = nets
	if not bp.has("initial_inventories") or not (bp["initial_inventories"] is Dictionary):
		bp["initial_inventories"] = {}

	return bp


static func _infer_legacy_tags(rd: Dictionary) -> Array:
	var tags: Array = []
	var rid := str(rd.get("id", "")).to_lower()
	var dept := str(rd.get("department", ""))
	var tier := str(rd.get("tier", ""))
	if rid.find("it_core") != -1:
		tags.append("it_core")
		tags.append("workplace_it")
	if rid.find("legacy_vault") != -1:
		tags.append("legacy_vault")
		tags.append("locked_init")
	if rid.find("sealed_bedrock") != -1 or rid.find("bedrock_vault") != -1:
		tags.append("sealed_vault")
		tags.append("locked_init")
	if rid.find("generator") != -1:
		tags.append("power_gen")
		tags.append("workplace_deep")
	if rid.find("substation") != -1:
		tags.append("substation")
		tags.append("breaker_room")
		tags.append("workplace_deep")
	if rid.find("turbine_control") != -1:
		tags.append("turbine_control")
		tags.append("workplace_deep")
	if rid.find("deep_sump") != -1:
		tags.append("deep_sump")
		tags.append("workplace_deep")
	if rid.find("scrubber") != -1:
		tags.append("air_scrubber")
		tags.append("life_support")
		tags.append("workplace_deep")
	if rid.find("water_reservoir") != -1:
		tags.append("water_reservoir")
		tags.append("water_pump")
		tags.append("life_support")
		tags.append("workplace_deep")
	elif rid.find("water_filtration") != -1 or rid.find("filtration") != -1:
		tags.append("water_filtration")
		tags.append("water_pump")
		tags.append("workplace_mid")
	elif rid.find("water") != -1 or rid.find("pump") != -1:
		tags.append("water_pump")
	if rid.find("warehouse") != -1 or rid.find("supply") != -1:
		tags.append("supply_warehouse")
		tags.append("workplace_mid")
	if rid.find("porter_hub") != -1:
		tags.append("porter_hub")
		tags.append("workplace_mid")
	if rid.find("agro") != -1 or rid.find("farm") != -1 or rid.find("hydro") != -1:
		tags.append("agro_farm")
		tags.append("workplace_mid")
	if rid.find("council") != -1:
		tags.append("council")
		tags.append("workplace_crown")
	if rid.find("topside") != -1 or rid.find("airlock") != -1:
		tags.append("topside")
		tags.append("workplace_crown")
	if rid.find("medical") != -1 or rid.find("hospital") != -1 or rid.find("clinic") != -1:
		tags.append("medical")
		tags.append("workplace_crown")
	if rid.find("security_hq") != -1:
		tags.append("security_hq")
		tags.append("workplace_crown")
	if rid.find("jail") != -1 or rid.find("holding") != -1:
		tags.append("jail")
		tags.append("workplace_crown")
	if rid.find("school") != -1:
		tags.append("school")
		tags.append("workplace_mid")
	if rid.find("cafeteria") != -1:
		tags.append("canteen")
		tags.append("crown_cafeteria")
		tags.append("workplace_crown")
	elif rid.find("canteen") != -1:
		tags.append("canteen")
		tags.append("mid_canteen")
		tags.append("workplace_mid")
	elif rid.find("mess") != -1:
		tags.append("canteen")
		tags.append("deep_mess")
		tags.append("workplace_deep")
	if rid.find("hab") != -1 or rid.find("apt") != -1 or rid.find("dorm") != -1 or rid.find("quarter") != -1:
		tags.append("housing")
		if tier == "crown" or rid.find("upper") != -1:
			tags.append("hab_crown")
		elif tier == "deep_mechanical" or rid.find("deep") != -1:
			tags.append("hab_deep")
		else:
			tags.append("hab_mid")
	if rid.find("shop") != -1 or rid.find("maint") != -1:
		tags.append("engineering_shop")
		tags.append("workplace_deep")
	if rid.find("foundry") != -1:
		tags.append("foundry")
		tags.append("workplace_deep")
	if dept == "engineering" and tags.is_empty():
		tags.append("workplace_deep")
	return tags


static func to_canonical_json(bp: Dictionary) -> String:
	## Produces deterministic canonical JSON with sorted object keys so save -> load -> re-export is byte-identical.
	var roundtrip: Variant = JSON.parse_string(JSON.stringify(bp, "", true, false))
	var target: Variant = roundtrip if roundtrip is Dictionary else bp
	return JSON.stringify(target, "  ", true, false) + "\n"


static func compute_blueprint_hash(bp: Dictionary) -> String:
	var canonical := to_canonical_json(bp)
	return canonical.sha256_text()


static func make_room_from_template(
	room_id: String,
	template_id: String,
	level: int,
	wing: String,
	slot: int,
	col_span: int = 1,
	row_span: int = 1
) -> Dictionary:
	var tmpl: Dictionary = ROOM_TEMPLATES.get(template_id, ROOM_TEMPLATES["deep_mechanical"])
	return {
		"id": room_id,
		"name": "%s L%02d" % [str(tmpl.get("name", "Room")), level],
		"level": level,
		"wing": wing,
		"slot": slot,
		"col_span": maxi(col_span, 1),
		"row_span": maxi(row_span, 1),
		"tier": str(tmpl.get("tier", "deep_mechanical")),
		"department": str(tmpl.get("department", "engineering")),
		"tags": (tmpl.get("tags", []) as Array).duplicate(true),
		"room_light_mw": float(tmpl.get("room_light_mw", 1.5)),
		"backdrop_tres": str(tmpl.get("backdrop_tres", "")),
		"emission_png": str(tmpl.get("emission_png", "")),
		"lights": (tmpl.get("lights", []) as Array).duplicate(true),
		"props": [],
	}
