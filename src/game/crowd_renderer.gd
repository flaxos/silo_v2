class_name CrowdRenderer
extends Node2D
## High-performance MultiMeshInstance2D renderer for 500-1,200 persistent dwellers & Porters (ADR-003).
## Splits instances cleanly into Back (behind central Spine truss core & on rear gallery)
## and Front (inside rooms, on landings, and on front double-helix stair flights).
## Zero per-citizen scene nodes!

const CITIZEN_SIZE := Vector2(26.0, 46.0)
const PORTER_SIZE := Vector2(32.0, 46.0)

const DEPT_COLORS: Array[Color] = [
	Color(0.84, 0.74, 0.52, 1.0), # 0: Council (warm gold-slate)
	Color(0.42, 0.64, 0.88, 1.0), # 1: Security (tactical steel-blue)
	Color(0.76, 0.90, 0.90, 1.0), # 2: Medical (pale clinical mint)
	Color(0.32, 0.88, 0.62, 1.0), # 3: IT (phosphor green)
	Color(0.90, 0.56, 0.28, 1.0), # 4: Engineering (industrial rust-amber)
	Color(0.70, 0.64, 0.56, 1.0), # 5: Deep Labor (weathered ochre-slate)
]
const COL_PORTER := Color(0.96, 0.76, 0.34, 1.0)
const COL_AGGRIEVED := Color(0.96, 0.32, 0.26, 1.0)
const COL_REVOKED := Color(0.72, 0.28, 0.78, 1.0)
const COL_IT_SHADOW := Color(0.30, 1.0, 0.68, 1.0)
const COL_INFORMANT := Color(0.28, 0.92, 0.98, 1.0)
const COL_RIVAL_SHADOW := Color(0.98, 0.78, 0.34, 1.0)
const COL_AGITATOR_HI := Color(1.0, 0.78, 0.22, 1.0)
const COL_BACK_TINT := Color(0.55, 0.58, 0.64, 0.92)

var _back_citizens: MultiMeshInstance2D
var _front_citizens: MultiMeshInstance2D
var _back_porters: MultiMeshInstance2D
var _front_porters: MultiMeshInstance2D
var _reticle_drawer: _SelectionReticle

var _room_rects: Array[Rect2] = []
var _room_levels: PackedInt32Array = PackedInt32Array()
var _room_wings: PackedInt32Array = PackedInt32Array() # -1=left, 0=center_mega, +1=right
var _room_cx: PackedFloat32Array = PackedFloat32Array()
var _room_w: PackedFloat32Array = PackedFloat32Array()
var _room_y_floor: PackedFloat32Array = PackedFloat32Array()
var _room_min_x: PackedFloat32Array = PackedFloat32Array()
var _room_max_x: PackedFloat32Array = PackedFloat32Array()
var _room_min_x_strike: PackedFloat32Array = PackedFloat32Array()
var _room_max_x_strike: PackedFloat32Array = PackedFloat32Array()
var _rc_crisis: PackedByteArray = PackedByteArray() # 0=none, 1=strike, 2=riot, 3=raid
var _rc_power: PackedByteArray = PackedByteArray() # 0=powered, 1=brownout, 2=blackout, 3=emergency
var _rc_hurried: PackedByteArray = PackedByteArray() # 0=false, 1=true
var _sp_ys: PackedFloat32Array = PackedFloat32Array()
var _spine_view: SpineShaftView
var _floor_inset: float = 48.0
var _world_positions: PackedVector2Array = PackedVector2Array()
var _selected_dweller_id: int = -1

var last_flashlight_count: int = 0
var last_placard_count: int = 0
var last_hurried_count: int = 0
var last_cargo_count: int = 0


func setup(
	room_order: Array[String],
	room_rect_map: Dictionary,
	rooms_dict: Dictionary,
	spine: SpineShaftView,
	max_population: int
) -> void:
	_spine_view = spine
	_floor_inset = spine.floor_inset_from_bottom

	var n_rooms := room_order.size()
	_room_rects.resize(n_rooms)
	_room_levels.resize(n_rooms)
	_room_wings.resize(n_rooms)
	_room_cx.resize(n_rooms)
	_room_w.resize(n_rooms)
	_room_y_floor.resize(n_rooms)
	_room_min_x.resize(n_rooms)
	_room_max_x.resize(n_rooms)
	_room_min_x_strike.resize(n_rooms)
	_room_max_x_strike.resize(n_rooms)
	_rc_crisis.resize(n_rooms)
	_rc_power.resize(n_rooms)
	_rc_hurried.resize(n_rooms)
	_sp_ys = PackedFloat32Array(spine._floor_ys)
	for i in range(n_rooms):
		var rid := room_order[i]
		var r: Rect2 = room_rect_map.get(rid, Rect2())
		_room_rects[i] = r
		_room_cx[i] = r.position.x + r.size.x * 0.5
		_room_w[i] = r.size.x
		_room_y_floor[i] = r.end.y - _floor_inset
		_room_min_x[i] = r.position.x + 76.0
		_room_max_x[i] = r.end.x - 76.0
		_room_min_x_strike[i] = r.position.x + 88.0
		_room_max_x_strike[i] = r.end.x - 88.0
		var rinfo: Dictionary = rooms_dict.get(rid, {})
		var lvl := int(rinfo.get("level", 1))
		var rspan := maxi(int(rinfo.get("row_span", 1)), 1)
		# Dwellers walk on the ground floor of multi-story rooms (bottom level of row_span!)
		_room_levels[i] = lvl + rspan - 1
		var w_str := str(rinfo.get("wing", "left"))
		if w_str == "left":
			_room_wings[i] = -1
		elif w_str == "right":
			_room_wings[i] = 1
		else:
			_room_wings[i] = 0

	var cap := maxi(max_population, 128)
	_world_positions.resize(cap)

	var citizen_tex := _build_silhouette_texture(false)
	var porter_tex := _build_silhouette_texture(true)

	# Back batches sit at global z_index = 3 (in front of Back Stairs @ z=2, BEHIND central core @ z=4!)
	_back_citizens = _create_batch("BackCitizens", citizen_tex, CITIZEN_SIZE, cap, 3)
	_back_porters = _create_batch("BackPorters", porter_tex, PORTER_SIZE, cap, 3)
	# Front batches sit at global z_index = 7 (in front of rooms, landings, front stairs & gantry!)
	_front_citizens = _create_batch("FrontCitizens", citizen_tex, CITIZEN_SIZE, cap, 7)
	_front_porters = _create_batch("FrontPorters", porter_tex, PORTER_SIZE, cap, 7)

	_reticle_drawer = _SelectionReticle.new()
	_reticle_drawer.name = "CitizenReticle"
	_reticle_drawer.z_as_relative = false
	_reticle_drawer.z_index = 9
	var rmat := CanvasItemMaterial.new()
	rmat.light_mode = CanvasItemMaterial.LIGHT_MODE_UNSHADED
	_reticle_drawer.material = rmat
	add_child(_reticle_drawer)


func set_selected_dweller(dweller_id: int) -> void:
	_selected_dweller_id = dweller_id
	_reticle_drawer.queue_redraw()


func update_crowd(dwellers: DwellerStore, elapsed_time: float, rooms: Dictionary = {}, sim_interp_dt: float = 0.0) -> void:
	var n := dwellers.count
	if _world_positions.size() < n:
		_world_positions.resize(n)

	var bc_mm := _back_citizens.multimesh
	var fc_mm := _front_citizens.multimesh
	var bp_mm := _back_porters.multimesh
	var fp_mm := _front_porters.multimesh
	if bc_mm.instance_count < n:
		bc_mm.instance_count = n
		fc_mm.instance_count = n
		bp_mm.instance_count = n
		fp_mm.instance_count = n

	# Populate per-room state byte caches once per frame (O(31) instead of O(1200) Dict/String lookups)
	var d_rids := dwellers.room_ids
	var n_rooms := d_rids.size()
	if _rc_crisis.size() < n_rooms:
		_rc_crisis.resize(n_rooms)
		_rc_power.resize(n_rooms)
		_rc_hurried.resize(n_rooms)
	var rc_crisis := _rc_crisis
	var rc_power := _rc_power
	var rc_hurried := _rc_hurried
	for r_i in range(n_rooms):
		var rinfo: Dictionary = rooms.get(d_rids[r_i], {})
		var c_str := str(rinfo.get("crisis_state", VaultAndCrises.CRISIS_NONE))
		var c_code := 0
		if c_str == VaultAndCrises.CRISIS_STRIKE:
			c_code = 1
		elif c_str == VaultAndCrises.CRISIS_RIOT:
			c_code = 2
		elif c_str == VaultAndCrises.CRISIS_RAID:
			c_code = 3
		rc_crisis[r_i] = c_code
		var p_str := str(rinfo.get("power_state", WorldState.POWER_POWERED))
		var p_code := 0
		if p_str == WorldState.POWER_BROWNOUT:
			p_code = 1
		elif p_str == WorldState.POWER_BLACKOUT:
			p_code = 2
		elif p_str == WorldState.POWER_EMERGENCY:
			p_code = 3
		rc_power[r_i] = p_code
		var d_lock := bool(rinfo.get("door_locked", false))
		rc_hurried[r_i] = 1 if (d_lock or p_code == 3 or c_code >= 2) else 0

	var bc_i := 0
	var fc_i := 0
	var bp_i := 0
	var fp_i := 0

	var spine_hw := _spine_view.spine_width * 0.5
	var helix_r := spine_hw * 0.656
	var pulse := 0.5 + 0.5 * sin(elapsed_time * 6.5)
	var interp_base := sim_interp_dt / 15.36
	var interp_porter := sim_interp_dt / 23.04
	var markers: Array[Dictionary] = []
	var flashlights: Array[Dictionary] = []
	var placards: Array[Dictionary] = []
	var cargo_badges: Array[Dictionary] = []
	var fl_cnt := 0
	var pl_cnt := 0
	var hurried_cnt := 0
	var cargo_cnt := 0

	var d_cur := dwellers.current_room_idx
	var d_tgt := dwellers.target_room_idx
	var d_porter := dwellers.is_porter
	var d_prog := dwellers.travel_progress
	var d_slot := dwellers.room_slot_x
	var d_rflag := dwellers.role_flags
	var d_dept := dwellers.department
	var d_bflag := dwellers.badge_flags
	var d_griev := dwellers.grievance
	var d_job := dwellers.active_job_id
	var d_carry_code := dwellers.carrying_item_code
	var d_carry_qty := dwellers.carrying_qty
	var has_cargo_cols := d_carry_code.size() == n and d_carry_qty.size() == n and d_job.size() == n
	var w_pos := _world_positions
	var dept_cols := DEPT_COLORS
	var dept_cnt := dept_cols.size()

	var r_cx := _room_cx
	var r_w := _room_w
	var r_yf := _room_y_floor
	var r_min_x := _room_min_x
	var r_max_x := _room_max_x
	var r_min_xs := _room_min_x_strike
	var r_max_xs := _room_max_x_strike
	var r_lvls := _room_levels
	var r_wings := _room_wings

	if _sp_ys.size() < _spine_view._floor_ys.size():
		_sp_ys = PackedFloat32Array(_spine_view._floor_ys)
	var sp_ys := _sp_ys
	var sp_ys_sz := sp_ys.size()
	var sp_has_ys := sp_ys_sz >= 2
	var sp_r := _spine_view._helix_radius
	var sp_bow := _spine_view._ellipse_bow_y
	var sp_max_lvl := _spine_view.num_spine_levels + 1
	var sp_last := sp_ys_sz - 2

	var cit_half_h := CITIZEN_SIZE.y * 0.5
	var por_half_h := PORTER_SIZE.y * 0.5

	for i in range(n):
		var cur := d_cur[i]
		var tgt := d_tgt[i]
		var porter := d_porter[i] == 1
		var prog := clampf(d_prog[i] + (interp_porter if porter else interp_base), 0.0, 1.0) if cur != tgt else d_prog[i]
		var slot_x := d_slot[i]

		var px := 0.0
		var py := 0.0
		var is_front := true
		var facing := 1.0
		var c_code := rc_crisis[cur]
		var p_code := rc_power[cur]
		var hurried := rc_hurried[cur] == 1

		if cur == tgt:
			# Inside room: gentle living idle stroll (or tight agitated crowd gathering during Strike/Riot!)
			py = r_yf[cur]
			if c_code == 1 or c_code == 2:
				var tight_x := slot_x * r_w[cur] * 0.34
				var jitter := sin(elapsed_time * 4.8 + float(i) * 1.9) * 14.0
				px = clampf(r_cx[cur] + tight_x + jitter, r_min_xs[cur], r_max_xs[cur])
				py -= absf(sin(elapsed_time * 7.5 + float(i))) * (5.5 if c_code == 2 else 3.2)
				facing = -1.0 if tight_x > 0.0 else 1.0
			else:
				var arg := elapsed_time * (0.55 + float(i % 7) * 0.08) + float(i) * 1.37
				var drift := sin(arg) * 26.0
				px = clampf(r_cx[cur] + slot_x * r_w[cur] + drift, r_min_x[cur], r_max_x[cur])
				facing = 1.0 if cos(elapsed_time * 0.55 + float(i) * 1.37) >= 0.0 else -1.0
		else:
			var lvl_a := r_lvls[cur]
			var lvl_b := r_lvls[tgt]
			var start_x := clampf(r_cx[cur] + slot_x * r_w[cur], r_min_x[cur], r_max_x[cur])
			var end_x := clampf(r_cx[tgt] + slot_x * r_w[tgt], r_min_x[tgt], r_max_x[tgt])
			var start_y := r_yf[cur]
			var end_y := r_yf[tgt]

			if lvl_a == lvl_b:
				# Same floor horizontal traversal: through side-on doorways and Rear Circular Gallery!
				px = lerpf(start_x, end_x, prog)
				py = start_y
				facing = 1.0 if end_x >= start_x else -1.0
				if r_wings[cur] != r_wings[tgt] and absf(px) < helix_r:
					is_front = false
			else:
				# Multi-floor climb/descent along the continuous Curved Double-Helix Spine (zero-alloc math)!
				var helix_idx := i & 1
				var spine_lvl_a := mini(lvl_a, sp_max_lvl)
				var spine_lvl_b := mini(lvl_b, sp_max_lvl)
				var entry_x := 0.0
				var entry_y := 0.0
				var exit_x := 0.0
				var exit_y := 0.0
				if sp_has_ys:
					var h_x := -sp_r if helix_idx == 0 else sp_r
					entry_x = h_x
					exit_x = h_x
					entry_y = sp_ys[clampi(spine_lvl_a - 1, 0, sp_last + 1)]
					exit_y = sp_ys[clampi(spine_lvl_b - 1, 0, sp_last + 1)]
				else:
					var ep := _spine_view.sample_helix_point(float(spine_lvl_a), helix_idx)["pos"] as Vector2
					var xp := _spine_view.sample_helix_point(float(spine_lvl_b), helix_idx)["pos"] as Vector2
					entry_x = ep.x
					entry_y = ep.y
					exit_x = xp.x
					exit_y = xp.y

				if prog < 0.20:
					var u := prog / 0.20
					px = lerpf(start_x, entry_x, u)
					py = lerpf(start_y, entry_y, u)
					facing = 1.0 if entry_x >= start_x else -1.0
					if absf(px) < helix_r and signf(start_x) != signf(entry_x):
						is_front = false
				elif prog < 0.80:
					var u := (prog - 0.20) / 0.60
					var lf := lerpf(float(spine_lvl_a), float(spine_lvl_b), u)
					if sp_has_ys:
						var clamped_lf := clampf(lf, 1.0, float(sp_max_lvl))
						var i0 := clampi(int(floor(clamped_lf)) - 1, 0, sp_last)
						var frac := clamped_lf - float(i0 + 1)
						var y_lin := lerpf(sp_ys[i0], sp_ys[i0 + 1], frac)
						var angle := (clamped_lf - 1.0) * TAU + (0.0 if helix_idx == 0 else PI)
						px = -cos(angle) * sp_r
						var z_depth := sin(angle)
						py = y_lin + z_depth * sp_bow
						is_front = z_depth >= 0.0
					else:
						var sample := _spine_view.sample_helix_point(lf, helix_idx)
						var spos := sample["pos"] as Vector2
						px = spos.x
						py = spos.y
						is_front = bool(sample["is_front"])
					py -= absf(sin(u * 26.0 + float(i))) * 2.5
					facing = 1.0 if (is_front == (spine_lvl_b > spine_lvl_a)) else -1.0
				else:
					var u := (prog - 0.80) / 0.20
					px = lerpf(exit_x, end_x, u)
					py = lerpf(exit_y, end_y, u)
					facing = 1.0 if end_x >= exit_x else -1.0
					if absf(px) < helix_r and signf(end_x) != signf(exit_x):
						is_front = false

		# Walking stride vertical bob (hurried gait during alarms/lockdowns)
		if cur != tgt:
			var stride_hz := 15.0 if hurried else 9.5
			var stride_amp := 3.6 if hurried else 2.2
			py -= absf(sin(elapsed_time * stride_hz + float(i) * 0.9)) * stride_amp
		elif hurried:
			py -= absf(sin(elapsed_time * 13.0 + float(i) * 1.1)) * 2.4

		if hurried:
			hurried_cnt += 1

		# Anchor figure feet cleanly onto y_floor
		var half_h := por_half_h if porter else cit_half_h
		var draw_pos := Vector2(px, py - half_h + 2.0)
		w_pos[i] = draw_pos

		if is_front:
			if (p_code == 2 or p_code == 1) and fl_cnt < 140:
				flashlights.append({"pos": draw_pos, "facing": facing, "dim": p_code == 1})
				fl_cnt += 1
			if cur == tgt and (c_code == 1 or c_code == 2) and (i % 2 == 0) and pl_cnt < 96:
				placards.append({"pos": draw_pos, "riot": c_code == 2, "bob": sin(elapsed_time * 6.0 + float(i)) * 3.5})
				pl_cnt += 1

		# Determine jumpsuit color + covert role, active Spine cargo haul & grievance tells
		var rflag := int(d_rflag[i])
		var base_col := COL_PORTER if porter else dept_cols[clampi(d_dept[i], 0, dept_cnt - 1)]
		if has_cargo_cols and d_carry_qty[i] > 0:
			var c_code_item := clampi(int(d_carry_code[i]), 0, DwellerStore.ITEM_SHORT_TAGS.size() - 1)
			base_col = Color(1.0, 0.88, 0.34, 1.0)
			cargo_badges.append({
				"pos": draw_pos,
				"tag": DwellerStore.ITEM_SHORT_TAGS[c_code_item],
				"front": is_front,
			})
			cargo_cnt += 1
		elif has_cargo_cols and d_job[i] >= 0 and d_dept[i] == DwellerStore.DEPT_ENGINEERING:
			markers.append({"pos": draw_pos, "col": Color(0.98, 0.68, 0.24, 1.0), "size": 6.5})
		if (rflag & DwellerStore.ROLE_AGITATOR) != 0:
			base_col = COL_AGGRIEVED.lerp(COL_AGITATOR_HI, pulse)
			markers.append({"pos": draw_pos, "col": base_col, "size": 7.0})
		elif (rflag & DwellerStore.ROLE_IT_SHADOW) != 0:
			base_col = COL_IT_SHADOW
			markers.append({"pos": draw_pos, "col": COL_IT_SHADOW, "size": 6.5})
		elif (rflag & DwellerStore.ROLE_INFORMANT) != 0:
			base_col = COL_INFORMANT
			markers.append({"pos": draw_pos, "col": COL_INFORMANT, "size": 5.0})
		elif (rflag & DwellerStore.ROLE_RIVAL_SHADOW) != 0:
			base_col = base_col.lerp(COL_RIVAL_SHADOW, 0.48)
		elif (d_bflag[i] & DwellerStore.BADGE_REVOKED) != 0:
			base_col = base_col.lerp(COL_REVOKED, 0.65)
		else:
			var gv := d_griev[i]
			if gv > 65.0:
				base_col = base_col.lerp(COL_AGGRIEVED, clampf((gv - 65.0) / 35.0, 0.0, 0.85))
		if not is_front:
			base_col = base_col * COL_BACK_TINT

		var lean := (-0.14 * facing) if hurried else 0.0
		var xform := Transform2D(Vector2(facing, 0.0), Vector2(lean, 1.0), draw_pos)
		if porter:
			if is_front:
				fp_mm.set_instance_transform_2d(fp_i, xform)
				fp_mm.set_instance_color(fp_i, base_col)
				fp_i += 1
			else:
				bp_mm.set_instance_transform_2d(bp_i, xform)
				bp_mm.set_instance_color(bp_i, base_col)
				bp_i += 1
		else:
			if is_front:
				fc_mm.set_instance_transform_2d(fc_i, xform)
				fc_mm.set_instance_color(fc_i, base_col)
				fc_i += 1
			else:
				bc_mm.set_instance_transform_2d(bc_i, xform)
				bc_mm.set_instance_color(bc_i, base_col)
				bc_i += 1

	bc_mm.visible_instance_count = bc_i
	fc_mm.visible_instance_count = fc_i
	bp_mm.visible_instance_count = bp_i
	fp_mm.visible_instance_count = fp_i

	last_flashlight_count = fl_cnt
	last_placard_count = pl_cnt
	last_hurried_count = hurried_cnt
	last_cargo_count = cargo_cnt
	_reticle_drawer.markers = markers
	_reticle_drawer.flashlights = flashlights
	_reticle_drawer.placards = placards
	_reticle_drawer.cargo_badges = cargo_badges
	if _selected_dweller_id >= 0 and _selected_dweller_id < n:
		_reticle_drawer.target_pos = _world_positions[_selected_dweller_id]
		_reticle_drawer.active = true
	else:
		_reticle_drawer.active = false
	_reticle_drawer.queue_redraw()


func pick_citizen_at(world_pos: Vector2, max_radius: float = 26.0) -> int:
	var best_idx := -1
	var best_d2 := max_radius * max_radius
	for i in range(_world_positions.size()):
		var d2 := world_pos.distance_squared_to(_world_positions[i])
		if d2 < best_d2:
			best_d2 = d2
			best_idx = i
	return best_idx


func get_citizen_world_pos(dweller_id: int) -> Vector2:
	if dweller_id >= 0 and dweller_id < _world_positions.size():
		return _world_positions[dweller_id]
	return Vector2.ZERO


func _create_batch(node_name: String, tex: Texture2D, quad_size: Vector2, capacity: int, z: int) -> MultiMeshInstance2D:
	var quad := QuadMesh.new()
	quad.size = quad_size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_2D
	mm.use_colors = true
	mm.mesh = quad
	mm.instance_count = capacity
	mm.visible_instance_count = 0

	var inst := MultiMeshInstance2D.new()
	inst.name = node_name
	inst.multimesh = mm
	inst.texture = tex
	inst.z_as_relative = false
	inst.z_index = z
	add_child(inst)
	return inst


func _build_silhouette_texture(with_pack: bool) -> ImageTexture:
	## Creates a crisp hand-inked-style industrial worker/porter silhouette texture
	## (light neutral body tinted per-instance + dark ink outline + cargo pack for Porters).
	var w := 32 if with_pack else 26
	var h := 46
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	img.fill(Color(0, 0, 0, 0))

	var cx := w / 2 + (2 if with_pack else 0)
	var ink := Color(0.08, 0.10, 0.12, 1.0)
	var suit := Color(0.92, 0.93, 0.94, 1.0)
	var skin := Color(0.84, 0.76, 0.68, 1.0)
	var pack_col := Color(0.76, 0.66, 0.48, 1.0)

	# Helper lambda to paint a filled rectangle safely
	var fill_rect := func(x0: int, y0: int, rw: int, rh: int, col: Color) -> void:
		for yy in range(maxi(0, y0), mini(h, y0 + rh)):
			for xx in range(maxi(0, x0), mini(w, x0 + rw)):
				img.set_pixel(xx, yy, col)

	# Porter heavy back pack-frame
	if with_pack:
		fill_rect.call(cx - 13, 10, 10, 22, ink)
		fill_rect.call(cx - 12, 11, 8, 20, pack_col)
		fill_rect.call(cx - 12, 17, 8, 2, ink)
		fill_rect.call(cx - 12, 23, 8, 2, ink)

	# Head + dark outline
	fill_rect.call(cx - 4, 4, 9, 9, ink)
	fill_rect.call(cx - 3, 5, 7, 7, skin)
	# Cap/hair top band
	fill_rect.call(cx - 3, 5, 7, 2, ink)

	# Torso coveralls
	fill_rect.call(cx - 6, 13, 13, 18, ink)
	fill_rect.call(cx - 5, 14, 11, 16, suit)
	# Belt line
	fill_rect.call(cx - 5, 25, 11, 2, ink)

	# Legs / boots
	fill_rect.call(cx - 5, 31, 5, 14, ink)
	fill_rect.call(cx + 1, 31, 5, 14, ink)
	fill_rect.call(cx - 4, 31, 3, 11, suit.darkened(0.18))
	fill_rect.call(cx + 2, 31, 3, 11, suit.darkened(0.18))

	# QuadMesh in Godot 2D MultiMeshInstance2D maps UV v=0 to +Y (bottom on screen)
	# and v=1 to -Y (top on screen). Flip vertically so boots stand on the floor!
	img.flip_y()
	return ImageTexture.create_from_image(img)


class _SelectionReticle extends Node2D:
	var active: bool = false
	var target_pos: Vector2 = Vector2.ZERO
	var markers: Array[Dictionary] = []
	var flashlights: Array[Dictionary] = []
	var placards: Array[Dictionary] = []
	var cargo_badges: Array[Dictionary] = []

	func _draw() -> void:
		for fl in flashlights:
			var fp: Vector2 = fl["pos"]
			var dir: float = float(fl["facing"])
			var dim: bool = bool(fl["dim"])
			var beam_origin := fp + Vector2(dir * 7.0, -4.0)
			var alpha_near := 0.14 if dim else 0.28
			var beam := PackedVector2Array([
				beam_origin,
				beam_origin + Vector2(dir * 46.0, -14.0),
				beam_origin + Vector2(dir * 46.0, 14.0),
			])
			draw_colored_polygon(beam, Color(1.0, 0.94, 0.76, alpha_near))
		for pl in placards:
			var pp: Vector2 = pl["pos"]
			var bob: float = float(pl["bob"])
			var is_riot: bool = bool(pl["riot"])
			var base := pp + Vector2(0.0, -18.0 + bob)
			draw_line(base, base + Vector2(0.0, -24.0), Color(0.55, 0.44, 0.30, 0.95), 2.2)
			var sign_col := Color(0.95, 0.24, 0.20, 0.96) if is_riot else Color(0.94, 0.72, 0.24, 0.96)
			var sign_rect := Rect2(base + Vector2(-12.0, -34.0), Vector2(24.0, 13.0))
			draw_rect(sign_rect, sign_col, true)
			draw_rect(sign_rect, Color(0.08, 0.10, 0.12, 0.95), false, 1.5)
			draw_line(sign_rect.position + Vector2(4.0, 6.5), sign_rect.end - Vector2(4.0, 6.5), Color(0.10, 0.10, 0.12, 0.9), 2.0)
		var c_font := SiloUITheme.sans_bold() if not cargo_badges.is_empty() else null
		for cb in cargo_badges:
			var cp: Vector2 = cb["pos"]
			var tag := str(cb.get("tag", "PART"))
			var box_r := Rect2(cp + Vector2(-34.0, -56.0), Vector2(68.0, 26.0))
			draw_rect(box_r, Color(0.98, 0.74, 0.20, 0.98), true)
			draw_rect(box_r, Color(0.06, 0.08, 0.10, 0.98), false, 2.6)
			if c_font != null:
				draw_string(c_font, Vector2(box_r.position.x + 8.0, box_r.position.y + 19.0), tag, HORIZONTAL_ALIGNMENT_LEFT, 56.0, 17, Color(0.06, 0.08, 0.10, 1.0))
		for m in markers:
			var p: Vector2 = m["pos"]
			var c: Color = m["col"]
			var sz: float = float(m["size"])
			var top := p + Vector2(0.0, -34.0)
			var pts := PackedVector2Array([
				top + Vector2(0.0, -sz),
				top + Vector2(sz * 0.78, 0.0),
				top + Vector2(0.0, sz),
				top + Vector2(-sz * 0.78, 0.0),
			])
			draw_colored_polygon(pts, c)
			draw_polyline(PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]]), Color(0.05, 0.07, 0.09, 0.9), 1.4)
		if not active:
			return
		var col := Color(0.28, 0.92, 0.58, 0.96)
		var r := Rect2(target_pos - Vector2(20.0, 28.0), Vector2(40.0, 56.0))
		var b := 9.0
		# Four crisp tactical corner brackets
		draw_line(r.position, r.position + Vector2(b, 0), col, 2.2)
		draw_line(r.position, r.position + Vector2(0, b), col, 2.2)
		draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x - b, r.position.y), col, 2.2)
		draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.position.y + b), col, 2.2)
		draw_line(Vector2(r.position.x, r.end.y), Vector2(r.position.x + b, r.end.y), col, 2.2)
		draw_line(Vector2(r.position.x, r.end.y), Vector2(r.position.x, r.end.y - b), col, 2.2)
		draw_line(r.end, r.end - Vector2(b, 0), col, 2.2)
		draw_line(r.end, r.end - Vector2(0, b), col, 2.2)
