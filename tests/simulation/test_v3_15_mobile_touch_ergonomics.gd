extends RefCounted
## V3-15 Verification Suite: Mobile Touch Ergonomics, Zoom-Aware Machine Hitboxes,
## Multi-Touch Camera Gestures, Responsive Scaled Layouts Without Clipping,
## Non-Keyboard Mobile Labels, Version 0.22.0 Parity, and DEC-10 Zero Audio.


func run_tests(ctx) -> void:
	_test_version_0_22_0_and_mobile_presets(ctx)
	_test_touch_labels_and_input_copy_adaptation(ctx)
	_test_zoom_aware_machine_hitboxes(ctx)
	_test_camera_touch_pan_pinch_and_emulation_dedup(ctx)
	_test_responsive_mobile_modals_and_dec10(ctx)


func _test_version_0_22_0_and_mobile_presets(ctx) -> void:
	var proj := _read_text("res://project.godot")
	var exp := _read_text("res://export_presets.cfg")
	ctx.assert_true(proj.find('config/version="0.22.0"') != -1, "project.godot version bumped to 0.22.0")
	ctx.assert_true(proj.find("pointing/emulate_mouse_from_touch=true") != -1, "project.godot enables mouse emulation from touch")
	ctx.assert_true(proj.find('renderer/rendering_method.mobile="mobile"') != -1, "project.godot targets mobile Forward+/GLES renderer")
	ctx.assert_true(exp.find('version/code=22') != -1 and exp.find('version/name="0.22.0"') != -1, "export_presets.cfg Android preset bumped to versionCode 22 / 0.22.0")
	ctx.assert_true(exp.find('application/file_version="0.22.0.0"') != -1 and exp.find('application/product_version="0.22.0"') != -1, "export_presets.cfg Windows preset synced to 0.22.0")


func _test_touch_labels_and_input_copy_adaptation(ctx) -> void:
	var prev_touch := SiloUITheme.touch_mode
	SiloUITheme.touch_mode = false
	ctx.assert_eq(SiloUITheme.label_for_input("MENU [ESC]", "MENU"), "MENU [ESC]", "Desktop preserves keyboard shortcut hint on labels")
	var desk_tip := SiloUITheme.adapt_copy_for_input("Use the Water Lens [F4] and Click any machine.")
	ctx.assert_true(desk_tip.find("[F4]") != -1 and desk_tip.find("Click") != -1, "Desktop copy leaves keyboard/mouse wording intact")

	SiloUITheme.touch_mode = true
	ctx.assert_eq(SiloUITheme.label_for_input("MENU [ESC]", "MENU"), "MENU", "Mobile strips [ESC] from HUD MENU button")
	ctx.assert_eq(SiloUITheme.label_for_input("F4 WATER", "WATER"), "WATER", "Mobile strips desktop F4 prefix from Lens button")
	var mob_tip := SiloUITheme.adapt_copy_for_input("Use the Water Lens [F4] and Right-click or Click any machine [ESC].")
	ctx.assert_true(mob_tip.find("[F4]") == -1 and mob_tip.find("[ESC]") == -1 and mob_tip.find("Right-click") == -1 and mob_tip.find("Tap") != -1, "Mobile input adapter strips desktop hotkeys & adapts Click/Right-click to Tap/Pinch (%s)" % mob_tip)
	SiloUITheme.touch_mode = prev_touch


func _test_zoom_aware_machine_hitboxes(ctx) -> void:
	var ev := EquipmentNodeView.new()
	ev.visual_size = Vector2(90.0, 90.0)
	ev.global_position = Vector2(500.0, 400.0)

	var desk_hb := ev.get_world_hitbox(0.24, false)
	var touch_hb := ev.get_world_hitbox(0.24, true)
	ctx.assert_eq(desk_hb.size, Vector2(110.0, 110.0), "Desktop machine hitbox keeps fixed +20 px world margin")
	var min_screen_px := touch_hb.size.x * 0.24
	ctx.assert_true(min_screen_px >= SiloUITheme.TOUCH_HITBOX_SCREEN_PX - 0.1, "Touch hitbox expands at 0.24x zoom to guarantee >=56px screen target (%.1f px)" % min_screen_px)
	ctx.assert_true(touch_hb.size.x > desk_hb.size.x * 2.0, "Zoomed-out touch hitbox widens substantially vs desktop (%.0f vs %.0f)" % [touch_hb.size.x, desk_hb.size.x])

	var touch_close := ev.get_world_hitbox(1.0, true)
	ctx.assert_true(touch_close.size.x < touch_hb.size.x, "Zoomed-in touch hitbox stays proportional cleanly (1.0x=%.0f < 0.24x=%.0f)" % [touch_close.size.x, touch_hb.size.x])
	ev.free()


func _test_camera_touch_pan_pinch_and_emulation_dedup(ctx) -> void:
	var cam := CutawayCamera.new()
	cam.zoom = Vector2(0.30, 0.30)
	cam.target_zoom = 0.30
	cam.target_position = Vector2.ZERO

	# 1. Synthetic emulated mouse events must NOT trigger desktop pan when device == DEVICE_ID_EMULATION (-1)
	var emu_mb := InputEventMouseButton.new()
	emu_mb.device = InputEvent.DEVICE_ID_EMULATION
	emu_mb.button_index = MOUSE_BUTTON_LEFT
	emu_mb.pressed = true
	emu_mb.position = Vector2(300.0, 300.0)
	cam._unhandled_input(emu_mb)
	ctx.assert_true(not cam._left_pressed, "CutawayCamera ignores DEVICE_ID_EMULATION mouse press to prevent touch double-panning")

	# 2. Sub-threshold finger jitter (< 20 px) keeps is_gesture_active() false so short finger taps succeed
	var t0 := InputEventScreenTouch.new()
	t0.index = 0
	t0.pressed = true
	t0.position = Vector2(400.0, 400.0)
	cam._unhandled_input(t0)

	var d0 := InputEventScreenDrag.new()
	d0.index = 0
	d0.position = Vector2(412.0, 400.0)
	d0.relative = Vector2(12.0, 0.0)
	cam._unhandled_input(d0)
	ctx.assert_true(not cam.is_gesture_active(), "Finger jitter < 20 px remains click-forgiving on touchscreen")

	var d1 := InputEventScreenDrag.new()
	d1.index = 0
	d1.position = Vector2(424.0, 400.0)
	d1.relative = Vector2(12.0, 0.0)
	cam._unhandled_input(d1)
	ctx.assert_true(cam.is_gesture_active() and cam.target_position.x < 0.0, "Swipe >= 20 px activates touch camera pan smoothly")

	var t0_up := InputEventScreenTouch.new()
	t0_up.index = 0
	t0_up.pressed = false
	cam._unhandled_input(t0_up)

	# 3. 2-finger pinch adjusts target_zoom and holds is_gesture_active() across finger lift until next touch!
	var p0 := InputEventScreenTouch.new()
	p0.index = 0
	p0.pressed = true
	p0.position = Vector2(350.0, 400.0)
	cam._unhandled_input(p0)

	var p1 := InputEventScreenTouch.new()
	p1.index = 1
	p1.pressed = true
	p1.position = Vector2(450.0, 400.0)
	cam._unhandled_input(p1)

	var pd := InputEventScreenDrag.new()
	pd.index = 1
	pd.position = Vector2(540.0, 400.0)
	pd.relative = Vector2(90.0, 0.0)
	cam._unhandled_input(pd)
	ctx.assert_true(cam.target_zoom > 0.30, "Two-finger spread pinch zooms CutawayCamera in cleanly (zoom=%.3f)" % cam.target_zoom)

	var p1_up := InputEventScreenTouch.new()
	p1_up.index = 1
	p1_up.pressed = false
	cam._unhandled_input(p1_up)
	var p0_up := InputEventScreenTouch.new()
	p0_up.index = 0
	p0_up.pressed = false
	cam._unhandled_input(p0_up)
	ctx.assert_true(cam.is_gesture_active(), "Lifting pinch fingers keeps _had_multi_touch guard active to block stray release tap")

	var fresh := InputEventScreenTouch.new()
	fresh.index = 0
	fresh.pressed = true
	fresh.position = Vector2(200.0, 200.0)
	cam._unhandled_input(fresh)
	ctx.assert_true(not cam.is_gesture_active(), "Next primary touch cleanly resets _had_multi_touch gesture latch")
	cam.free()


func _test_responsive_mobile_modals_and_dec10(ctx) -> void:
	var prev_touch := SiloUITheme.touch_mode
	var prev_scale := SiloUITheme.ui_scale
	SiloUITheme.touch_mode = true
	SiloUITheme.ui_scale = SiloUITheme.MOBILE_UI_SCALE

	var phone_vp := Vector2(1280.0, 720.0)
	var sim_cfg := _load_json("res://data/sim_config.json")
	var bal_cfg := _load_json("res://data/balance_config.json")
	var ws := WorldState.new(9001)
	ws.load_scenario("res://data/scenarios/silo_09_campaign.json", KnowledgeStore.ROLE_ENG, 9001, sim_cfg, bal_cfg)

	# 1. EquipmentWorkbenchModal fits comfortably inside 1280x720 scaled mobile viewport
	var wb := EquipmentWorkbenchModal.new()
	wb.setup()
	wb.fit_viewport(phone_vp)
	wb.open_for_equipment(ws, "eq_pump_l06")
	var wb_rect := Rect2(wb.offset_left, phone_vp.y * 0.5 + wb.offset_top, wb.offset_right - wb.offset_left, wb.offset_bottom - wb.offset_top)
	ctx.assert_true(wb_rect.position.x >= 0.0 and wb_rect.end.x <= phone_vp.x and wb_rect.position.y >= 0.0 and wb_rect.end.y <= phone_vp.y, "EquipmentWorkbenchModal fits cleanly inside 1280x720 scaled phone viewport (%s)" % str(wb_rect))
	ctx.assert_true(wb._close_btn.text == "CLOSE" and wb._close_btn.custom_minimum_size.y >= 48.0, "Workbench uses clean CLOSE label >= 48px on touch")
	wb.free()

	# 2. ScenarioRolePicker & PauseMenuOverlay & SystemicOutcomeModal fit 1280x720 without keyboard labels
	var picker := ScenarioRolePicker.new()
	picker.setup()
	picker.fit_viewport(phone_vp)
	ctx.assert_true(picker._frame.custom_minimum_size.x <= phone_vp.x - 20.0 and picker._frame.custom_minimum_size.y <= phone_vp.y - 20.0, "ScenarioRolePicker fits inside 1280x720 phone viewport")
	ctx.assert_eq(picker._close_btn.text, "CLOSE", "ScenarioRolePicker strips [ESC] on mobile")
	picker.free()

	var pm := PauseMenuOverlay.new()
	pm.setup()
	pm.fit_viewport(phone_vp)
	ctx.assert_true(pm._frame.custom_minimum_size.x <= phone_vp.x - 20.0 and pm._scroll.custom_minimum_size.y <= phone_vp.y - 50.0, "PauseMenuOverlay constrains height with scroll container on phone viewports")
	ctx.assert_eq(pm._resume_btn.text, "RESUME OPERATION", "PauseMenuOverlay strips [ESC] on mobile")
	pm.free()

	var om := SystemicOutcomeModal.new()
	om.setup()
	om.fit_viewport(phone_vp)
	ctx.assert_true(om._frame.custom_minimum_size.x <= phone_vp.x - 20.0 and om._scroll.custom_minimum_size.y <= phone_vp.y - 50.0, "SystemicOutcomeModal wraps body cleanly in ScrollContainer for phone viewports")
	om.free()
	ws.dispose()

	SiloUITheme.touch_mode = prev_touch
	SiloUITheme.ui_scale = prev_scale

	# 3. DEC-10 Zero-Audio compliance across V3-15 touched scripts
	for p in [
		"res://src/ui/silo_ui_theme.gd",
		"res://src/game/equipment_node_view.gd",
		"res://src/game/cutaway_camera.gd",
		"res://src/game/title_stage.gd",
		"res://src/game/vertical_slice_stage.gd",
		"res://src/ui/equipment_workbench_modal.gd",
		"res://src/ui/scenario_role_picker.gd",
		"res://src/ui/pause_menu_overlay.gd",
		"res://src/ui/systemic_outcome_modal.gd",
		"res://src/ui/directive_card.gd",
		"res://src/ui/tutorial_overlay.gd",
		"res://src/ui/role_slice_panel.gd",
		"res://src/tools_runtime/silo_architect_stage.gd",
	]:
		var src := _read_text(p)
		ctx.assert_true(src.find("AudioStreamPlayer") == -1 and src.find("AudioServer") == -1, "DEC-10 zero-audio preserved in %s" % p.get_file())


static func _read_text(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return ""
	var t := f.get_as_text()
	f.close()
	return t


static func _load_json(path: String) -> Dictionary:
	var parsed: Variant = JSON.parse_string(_read_text(path))
	return parsed as Dictionary if parsed is Dictionary else {}
