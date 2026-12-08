class_name EquipmentNodeView
extends Node2D
## Simulation-owned interactive equipment sprite mounted inside RoomBayView (ADR-036).
## Composes all 5 operational states (off/operating/degraded/faulted/repaired) from 1 CanvasTexture + emission mask.

const TILE_PX := 64.0
const COL_SEL := Color(0.28, 0.90, 0.62, 0.96)
const COL_HOVER := Color(0.95, 0.72, 0.30, 0.90)
const COL_FAULT := Color(0.98, 0.24, 0.22, 0.96)
const COL_WARN := Color(0.96, 0.68, 0.22, 0.95)
const COL_OFF := Color(0.45, 0.52, 0.58, 0.85)
const COL_REPAIRED := Color(0.30, 0.94, 0.96, 0.96)

var instance_id: String = ""
var def_id: String = ""
var room_id: String = ""
var display_name: String = ""
var power_role: String = "none"
var anchor_mode: String = "floor_center"
var visual_size: Vector2 = Vector2(128.0, 128.0)
var ports: Array[Dictionary] = [] # {id, type, dir, local_pos: Vector2}

var _base_sprite: Sprite2D
var _emission_sprite: Sprite2D
var _overlay: Node2D

var _state: String = EquipmentStore.STATE_OPERATING
var _selected: bool = false
var _hovered: bool = false
var _status_label: String = ""
var _sub_label: String = ""
var _elapsed: float = 0.0
var _load_ratio: float = 0.0
var _is_tripped: bool = false
var _is_isolated: bool = false
var _breaker_closed: bool = true
var _swap_ratio: float = -1.0
var _swap_rem_s: float = 0.0
var _breaker_lockout_s: float = 0.0


func setup(
	eq_cfg: Dictionary,
	eq_def: Dictionary,
	room_size: Vector2,
	unshaded_add_mat: Material,
	floor_inset: float = 48.0
) -> void:
	instance_id = str(eq_cfg.get("instance_id", ""))
	def_id = str(eq_cfg.get("def_id", ""))
	room_id = str(eq_cfg.get("room_id", ""))
	var custom_lbl := str(eq_cfg.get("label", ""))
	display_name = custom_lbl if not custom_lbl.is_empty() else str(eq_def.get("name", instance_id))
	power_role = str(eq_def.get("power_role", "none"))
	anchor_mode = str(eq_def.get("anchor", "floor_center"))

	var fp: Array = eq_def.get("footprint_tiles", [2, 2])
	var fw := maxf(float(fp[0]) if fp.size() >= 1 else 2.0, 1.0) * TILE_PX
	var fh := maxf(float(fp[1]) if fp.size() >= 2 else 2.0, 1.0) * TILE_PX
	visual_size = Vector2(fw, fh)

	var lp: Array = eq_cfg.get("local_pos", [0.0, 0.24])
	var lx := (float(lp[0]) if lp.size() >= 1 else 0.0) * room_size.x
	var ly := (float(lp[1]) if lp.size() >= 2 else 0.24) * room_size.y
	if anchor_mode == "floor_center":
		# Anchor bottom of equipment flush onto the room's floor slab!
		var floor_local_y := room_size.y * 0.5 - floor_inset
		ly = floor_local_y - visual_size.y * 0.5 + 4.0
	position = Vector2(lx, ly)

	ports.clear()
	for p_raw in eq_def.get("ports", []):
		if not (p_raw is Dictionary):
			continue
		var pd := p_raw as Dictionary
		var ppos: Array = pd.get("local_pos", [0.0, 0.0])
		var px := (float(ppos[0]) if ppos.size() >= 1 else 0.0) * visual_size.x
		var py := (float(ppos[1]) if ppos.size() >= 2 else 0.0) * visual_size.y
		ports.append({
			"id": str(pd.get("id", "")),
			"type": str(pd.get("type", "power")),
			"dir": str(pd.get("dir", "in")),
			"local_pos": Vector2(px, py),
		})

	var asset_id := str(eq_def.get("asset_id", ""))
	var tres_path := "res://assets/props/%s.tres" % asset_id
	_base_sprite = Sprite2D.new()
	_base_sprite.name = "BaseSprite"
	if ResourceLoader.exists(tres_path):
		var tex := load(tres_path) as Texture2D
		_base_sprite.texture = tex
		if tex != null and tex.get_width() > 0 and tex.get_height() > 0:
			_base_sprite.scale = Vector2(visual_size.x / float(tex.get_width()), visual_size.y / float(tex.get_height()))
	add_child(_base_sprite)

	var em_path := "res://assets/props/%s_e.png" % asset_id
	_emission_sprite = Sprite2D.new()
	_emission_sprite.name = "EmissionSprite"
	_emission_sprite.material = unshaded_add_mat
	if ResourceLoader.exists(em_path):
		var etex := load(em_path) as Texture2D
		_emission_sprite.texture = etex
		if etex != null and etex.get_width() > 0 and etex.get_height() > 0:
			_emission_sprite.scale = Vector2(visual_size.x / float(etex.get_width()), visual_size.y / float(etex.get_height()))
	add_child(_emission_sprite)

	_overlay = Node2D.new()
	_overlay.name = "StatusOverlay"
	_overlay.z_index = 2
	var mat := CanvasItemMaterial.new()
	mat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_overlay.material = mat
	_overlay.draw.connect(_draw_overlay)
	add_child(_overlay)


func set_selected(sel: bool) -> void:
	if _selected != sel:
		_selected = sel
		if _overlay != null:
			_overlay.queue_redraw()


func set_hovered(hov: bool) -> void:
	if _hovered != hov:
		_hovered = hov
		if _overlay != null:
			_overlay.queue_redraw()


func get_world_hitbox(cam_zoom_x: float = 1.0, touch_enabled: bool = false) -> Rect2:
	var pad := 10.0
	var box_size := visual_size + Vector2(pad * 2.0, pad * 2.0)
	if touch_enabled:
		var safe_z := clampf(cam_zoom_x, 0.11, 2.0)
		var min_world := SiloUITheme.TOUCH_HITBOX_SCREEN_PX / safe_z
		var touch_pad := maxf(14.0, 18.0 / safe_z)
		box_size = Vector2(
			maxf(visual_size.x + touch_pad * 2.0, min_world),
			maxf(visual_size.y + touch_pad * 2.0, min_world)
		)
	return Rect2(global_position - box_size * 0.5, box_size)


func get_port_world_pos(port_id: String) -> Vector2:
	for p in ports:
		if str(p["id"]) == port_id:
			return global_position + (p["local_pos"] as Vector2)
	return global_position


func get_all_port_world_positions() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in ports:
		out.append({
			"eq_id": instance_id,
			"def_id": def_id,
			"port_id": str(p["id"]),
			"type": str(p["type"]),
			"dir": str(p["dir"]),
			"world_pos": global_position + (p["local_pos"] as Vector2),
		})
	return out


func update_from_role_view(view: Dictionary, inst_fallback: Dictionary, elapsed: float) -> void:
	## Epistemic role-filtered cutaway rendering (ADR-034): when Head of IT has [NO SIGNAL] on a machine,
	## never leak ground-truth FAULT/OVERLOAD glow onto the cutaway sprite!
	var sig := str(view.get("signal_status", KnowledgeStore.SIG_GROUND))
	if sig == KnowledgeStore.SIG_NO_SIGNAL:
		_elapsed = elapsed
		_state = EquipmentStore.STATE_OFF
		_is_tripped = false
		_is_isolated = false
		_breaker_closed = true
		_swap_ratio = -1.0
		_swap_rem_s = 0.0
		_breaker_lockout_s = 0.0
		_load_ratio = 0.0
		_status_label = "NO SIGNAL"
		_sub_label = "OFFLINE"
		_base_sprite.modulate = Color(0.42, 0.46, 0.52, 0.90)
		_emission_sprite.modulate = Color(0.95, 0.25, 0.22, 0.14 + 0.10 * absf(sin(elapsed * 4.5)))
		if _overlay != null:
			_overlay.queue_redraw()
		return
	update_from_sim(inst_fallback, elapsed)
	if sig == KnowledgeStore.SIG_INFORMANT:
		_sub_label = "EYES"
		if _overlay != null:
			_overlay.queue_redraw()
	elif sig == KnowledgeStore.SIG_STALE:
		_sub_label = "STALE"
		if _overlay != null:
			_overlay.queue_redraw()


func update_from_sim(inst: Dictionary, elapsed: float) -> void:
	_elapsed = elapsed
	if inst.is_empty():
		return
	_state = str(inst.get("operational_state", EquipmentStore.STATE_OPERATING))
	_is_tripped = bool(inst.get("breaker_tripped", false))
	_is_isolated = bool(inst.get("isolated", false))
	_breaker_closed = bool(inst.get("breaker_closed", true))
	_breaker_lockout_s = float(inst.get("auto_reset_lockout_s", 0.0))
	var sw_raw: Variant = inst.get("active_swap", {})
	if sw_raw is Dictionary and not (sw_raw as Dictionary).is_empty():
		var sw := sw_raw as Dictionary
		var dur := maxf(float(sw.get("duration_s", 1.0)), 0.1)
		var el := clampf(float(sw.get("elapsed_s", 0.0)), 0.0, dur)
		_swap_ratio = clampf(el / dur, 0.0, 1.0)
		_swap_rem_s = maxf(0.0, dur - el)
	else:
		_swap_ratio = -1.0
		_swap_rem_s = 0.0

	_status_label = ""
	_sub_label = ""
	if _swap_ratio >= 0.0:
		_status_label = "SWAPPING"
		_sub_label = "%.1fs" % _swap_rem_s
	elif power_role == "breaker":
		var load_mw := float(inst.get("last_load_mw", 0.0))
		var trip_mw := maxf(float(inst.get("trip_rating_mw", 24.0)), 1.0)
		_load_ratio = load_mw / trip_mw
		if _is_tripped:
			_status_label = "LOCKED HOT!" if _breaker_lockout_s > 0.0 else "TRIPPED!"
			_sub_label = "MANUAL RESET" if _breaker_lockout_s > 0.0 else "OVERLOAD"
		elif not _breaker_closed:
			_status_label = "OPEN"
		else:
			_sub_label = "%.1f/%.0fMW" % [load_mw, trip_mw]
			if _load_ratio > 1.0:
				_status_label = "OVERLOAD!"
	elif power_role == "generator":
		_sub_label = "%.0f MW" % float(inst.get("rated_supply_mw", 0.0))
	elif _is_isolated:
		_status_label = "LOCKOUT"
	elif _state == EquipmentStore.STATE_FAULTED:
		_status_label = "FAULT!"
	elif _state == EquipmentStore.STATE_DEGRADED:
		_status_label = "DEGRADED"
	elif _state == EquipmentStore.STATE_OFF:
		_status_label = "NO POWER"
	elif _state == EquipmentStore.STATE_REPAIRED:
		_status_label = "REPAIRED"

	# Compositional 5-state material modulation (ADR-036 — zero 5x sprite bloat!)
	match _state:
		EquipmentStore.STATE_OFF:
			_base_sprite.modulate = Color(0.68, 0.72, 0.76, 1.0)
			_emission_sprite.modulate = Color(0.4, 0.45, 0.5, 0.08)
		EquipmentStore.STATE_OPERATING:
			var hum := 0.92 + 0.08 * sin(elapsed * 3.6)
			_base_sprite.modulate = Color(1.0, 1.0, 1.0, 1.0)
			_emission_sprite.modulate = Color(1.0, 1.0, 1.0, hum)
		EquipmentStore.STATE_DEGRADED:
			var flk := 0.55 + 0.45 * absf(sin(elapsed * 9.5))
			_base_sprite.modulate = Color(1.0, 0.92, 0.80, 1.0)
			_emission_sprite.modulate = Color(1.0, 0.74, 0.30, flk)
		EquipmentStore.STATE_FAULTED:
			var pulse := 0.35 + 0.65 * absf(sin(elapsed * 7.5))
			_base_sprite.modulate = Color(1.0, 0.72, 0.70, 1.0)
			_emission_sprite.modulate = Color(1.0, 0.25, 0.22, pulse)
		EquipmentStore.STATE_REPAIRED:
			var glow := 0.65 + 0.35 * sin(elapsed * 8.0)
			_base_sprite.modulate = Color(0.92, 1.0, 1.0, 1.0)
			_emission_sprite.modulate = Color(0.35, 1.0, 0.92, glow)

	if _overlay != null:
		_overlay.queue_redraw()


func _draw_overlay() -> void:
	if _overlay == null:
		return
	var r := Rect2(-visual_size * 0.5, visual_size)
	var font := SiloUITheme.sans_bold()

	if _selected:
		_overlay.draw_rect(r.grow(5.0), COL_SEL, false, 3.5)
	elif _hovered:
		_overlay.draw_rect(r.grow(4.0), COL_HOVER, false, 2.5)

	if _state == EquipmentStore.STATE_FAULTED or _is_tripped:
		var pulse := 0.45 + 0.55 * absf(sin(_elapsed * 7.5))
		_overlay.draw_rect(r.grow(2.0), Color(COL_FAULT, pulse), false, 3.0)
	elif _state == EquipmentStore.STATE_REPAIRED:
		var pulse_r := 0.5 + 0.5 * sin(_elapsed * 8.0)
		_overlay.draw_rect(r.grow(6.0 + pulse_r * 8.0), Color(COL_REPAIRED, 0.85 - pulse_r * 0.45), false, 2.5)
	elif _state == EquipmentStore.STATE_DEGRADED:
		_overlay.draw_rect(r.grow(2.0), Color(COL_WARN, 0.78), false, 2.0)

	# Crisp status chip above equipment whenever faulted, tripped, isolated, hovered, selected, or breaker load active
	var show_chip := _selected or _hovered or not _status_label.is_empty() or (power_role == "breaker" and not _sub_label.is_empty())
	if show_chip and font != null:
		var txt := _status_label if not _status_label.is_empty() else (_sub_label if not _sub_label.is_empty() else display_name)
		if not _status_label.is_empty() and not _sub_label.is_empty():
			txt = "%s · %s" % [_status_label, _sub_label]
		var fs := 22
		var mw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var cw := maxf(mw + 24.0, 118.0)
		var ch := 34.0
		var crect := Rect2(-cw * 0.5, -visual_size.y * 0.5 - ch - 8.0, cw, ch)
		var border_col := COL_SEL
		if _state == EquipmentStore.STATE_FAULTED or _is_tripped or _load_ratio > 1.0:
			border_col = COL_FAULT
		elif _state == EquipmentStore.STATE_DEGRADED or _is_isolated:
			border_col = COL_WARN
		elif _state == EquipmentStore.STATE_OFF:
			border_col = COL_OFF
		elif _state == EquipmentStore.STATE_REPAIRED:
			border_col = COL_REPAIRED
		if _swap_ratio >= 0.0:
			border_col = COL_REPAIRED
		_overlay.draw_rect(crect, Color(0.04, 0.06, 0.08, 0.94), true)
		_overlay.draw_rect(crect, border_col, false, 2.8)
		var ty := crect.position.y + (ch + font.get_ascent(fs) - font.get_descent(fs)) * 0.5
		_overlay.draw_string(font, Vector2(crect.position.x + 12.0, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, cw - 16.0, fs, border_col.lightened(0.25))
		if _swap_ratio >= 0.0:
			var prect := Rect2(crect.position.x, crect.position.y + ch - 4.0, cw * _swap_ratio, 4.0)
			_overlay.draw_rect(prect, COL_REPAIRED, true)
