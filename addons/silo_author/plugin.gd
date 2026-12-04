@tool
extends EditorPlugin
## Thin (~40-line) Godot EditorPlugin launcher into runtime SiloWorkbench & BlueprintService (ADR-031).
## Zero editor-coupled authoring logic lives here — everything delegates to src/sim/blueprint/ & src/tools_runtime/.

const WORKBENCH_SCENE := "res://src/tools_runtime/silo_workbench.tscn"
const DEFAULT_BLUEPRINT := "res://data/blueprints/testbed_subsector_06.json"

var _bar: HBoxContainer


func _enter_tree() -> void:
	_bar = HBoxContainer.new()
	_bar.add_theme_constant_override("separation", 4)

	var btn_wb := Button.new()
	btn_wb.text = "SILO Workbench"
	btn_wb.tooltip_text = "Launch runtime SiloWorkbench & Sub-Sector 06 Testbed."
	btn_wb.pressed.connect(_on_launch_workbench)
	_bar.add_child(btn_wb)

	var btn_val := Button.new()
	btn_val.text = "Validate BP"
	btn_val.tooltip_text = "Run TopologyValidator on Sub-Sector 06 blueprint."
	btn_val.pressed.connect(_on_validate_blueprint)
	_bar.add_child(btn_val)

	add_control_to_container(CONTAINER_TOOLBAR, _bar)


func _exit_tree() -> void:
	if _bar != null:
		remove_control_from_container(CONTAINER_TOOLBAR, _bar)
		_bar.queue_free()
		_bar = null


func _on_launch_workbench() -> void:
	EditorInterface.play_custom_scene(WORKBENCH_SCENE)


func _on_validate_blueprint() -> void:
	var cat := EquipmentCatalog.load_from_file()
	var svc := BlueprintService.new(cat)
	for bp_path in ScenarioSchema.list_blueprint_paths(false):
		var lr := svc.load_from_file(bp_path)
		if not bool(lr.get("ok", false)):
			push_error("[SILO Author] %s" % str(lr.get("error", "load failed")))
			continue
		var val := svc.validate(true)
		print("[SILO Author] BP %s -> ok=%s (%d errors, %d warnings)" % [bp_path.get_file(), str(val["ok"]), int(val["error_count"]), int(val["warning_count"])])
	for sc_path in ScenarioSchema.list_scenario_paths(false):
		var lsc := ScenarioSchema.load_from_file(sc_path)
		if bool(lsc.get("ok", false)):
			var sval := ScenarioSchema.validate_scenario(lsc["scenario"], cat, true)
			print("[SILO Author] SC %s -> ok=%s (%d errors, %d warnings)" % [sc_path.get_file(), str(sval["ok"]), int(sval["error_count"]), int(sval["warning_count"])])
