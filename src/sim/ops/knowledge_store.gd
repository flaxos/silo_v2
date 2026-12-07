class_name KnowledgeStore
extends RefCounted
## Epistemic belief store & RoleViewProjection boundary (ADR-034).
## Enforces strict zero-leak separation between ground truth and each playable/AI role's beliefs:
## - "observer" / "dev_lab" / "architect": exact ground truth.
## - "it": live (noisy) sensor/CCTV observations ONLY across online DataNetworkSim links + human Informant intel;
##         offline links return frozen stale beliefs or [NO SIGNAL] with zero ground-truth leakage.
## - "engineering": exact local Power/Breaker topology + visual crew inspections in Engineering/inspected rooms +
##                  signed IT ReportRecords for remote uninspected equipment (with Discrepancy Audits on inspection!).

const ROLE_IT := "it"
const ROLE_ENG := "engineering"
const ROLE_QM := "quartermaster"
const ROLE_OBSERVER := "observer"
const ROLE_DEV_LAB := "dev_lab"
const ROLE_ARCHITECT := "architect"

const CH_GROUND := "ground_truth"
const CH_SENSOR := "sensor"
const CH_CCTV := "cctv_badge"
const CH_VISUAL := "visual_crew"
const CH_INFORMANT := "informant"
const CH_REPORT := "report"
const CH_NONE := "none"

const SIG_GROUND := "ground_truth"
const SIG_LIVE := "live"
const SIG_INFORMANT := "informant"
const SIG_REPORT := "report"
const SIG_STALE := "stale"
const SIG_NO_SIGNAL := "no_signal"

const CHOICE_VERIFIED := "verified"
const CHOICE_ALTER := "alter"
const CHOICE_SUPPRESS := "suppress"

const MAX_SIGNED_REPORTS := 32

var beliefs: Dictionary = {
	ROLE_IT: {},
	ROLE_ENG: {},
	ROLE_QM: {},
}
var signed_reports: Array[Dictionary] = []
var informant_intel: Dictionary = {} # room_id -> Dictionary
var eng_inspected_rooms: Dictionary = {} # room_id -> float (sim_time_s)
var next_report_seq: int = 1
var discrepancies_detected: int = 0
var eng_trust_in_it: float = 72.0


func reset() -> void:
	beliefs = {
		ROLE_IT: {},
		ROLE_ENG: {},
		ROLE_QM: {},
	}
	signed_reports.clear()
	informant_intel.clear()
	eng_inspected_rooms.clear()
	next_report_seq = 1
	discrepancies_detected = 0
	eng_trust_in_it = 72.0


func update_from_world(ws: WorldState, sim_time_s: float) -> void:
	if ws == null or not ws.blueprint_mode:
		return
	var it_map: Dictionary = beliefs[ROLE_IT]
	var eng_map: Dictionary = beliefs[ROLE_ENG]

	# --- 1. HEAD OF IT BELIEFS (strictly gated by DataNetworkSim + Informants! Mutated in-place for zero GC churn!) ---
	var sec_bucket := int(floor(sim_time_s))
	for iid in ws.equipment.order:
		var inst: Dictionary = ws.equipment.instances[iid]
		var rid := str(inst["room_id"])
		var online := ws.data_net.is_equipment_online(iid)
		if online:
			var true_worst := ws.equipment.get_worst_component_health(iid)
			var noisy := bool(ws.data_net.eq_sensor_noisy.get(iid, false))
			var jitter := _det_jitter(iid, sec_bucket, 32.0 if noisy else 3.5)
			var est_h := clampf(true_worst + jitter, 0.0, 100.0)
			if it_map.has(iid):
				var rec: Dictionary = it_map[iid]
				rec["signal_status"] = SIG_LIVE
				rec["channel"] = CH_SENSOR
				rec["is_stale"] = false
				rec["observed_at"] = sim_time_s
				rec["operational_state"] = str(inst["operational_state"])
				rec["breaker_tripped"] = bool(inst["breaker_tripped"])
				rec["breaker_closed"] = bool(inst["breaker_closed"])
				rec["isolated"] = bool(inst["isolated"])
				rec["load_mw"] = float(inst["last_load_mw"])
				rec["powered_ratio"] = float(inst["powered_ratio"])
				rec["worst_health_est"] = est_h
				rec["sensor_noisy"] = noisy
				rec["failed_comp_hint"] = _get_failed_comp_name(inst)
			else:
				it_map[iid] = {
					"entity_id": iid,
					"entity_type": "equipment",
					"room_id": rid,
					"name": str(inst["name"]),
					"def_id": str(inst["def_id"]),
					"signal_status": SIG_LIVE,
					"channel": CH_SENSOR,
					"is_stale": false,
					"observed_at": sim_time_s,
					"operational_state": str(inst["operational_state"]),
					"breaker_tripped": bool(inst["breaker_tripped"]),
					"breaker_closed": bool(inst["breaker_closed"]),
					"isolated": bool(inst["isolated"]),
					"load_mw": float(inst["last_load_mw"]),
					"powered_ratio": float(inst["powered_ratio"]),
					"worst_health_est": est_h,
					"sensor_noisy": noisy,
					"failed_comp_hint": _get_failed_comp_name(inst),
				}
		elif informant_intel.has(rid) and ((informant_intel[rid].get("eq_snapshots", {}) as Dictionary).has(iid) or str(informant_intel[rid].get("eq_id", "")) == iid):
			var intel: Dictionary = informant_intel[rid]
			var snap: Dictionary = (intel.get("eq_snapshots", {}) as Dictionary).get(iid, intel)
			it_map[iid] = {
				"entity_id": iid,
				"entity_type": "equipment",
				"room_id": rid,
				"name": str(inst["name"]),
				"def_id": str(inst["def_id"]),
				"signal_status": SIG_INFORMANT,
				"channel": CH_INFORMANT,
				"is_stale": false,
				"observed_at": float(intel.get("sim_time_s", sim_time_s)),
				"operational_state": str(snap.get("operational_state", intel.get("operational_state", EquipmentStore.STATE_FAULTED))),
				"breaker_tripped": bool(snap.get("breaker_tripped", intel.get("breaker_tripped", false))),
				"breaker_closed": true,
				"isolated": false,
				"load_mw": float(snap.get("load_mw", intel.get("load_mw", 0.0))),
				"powered_ratio": float(snap.get("powered_ratio", intel.get("powered_ratio", 0.0))),
				"worst_health_est": float(snap.get("eq_health", intel.get("eq_health", 12.0))),
				"sensor_noisy": false,
				"failed_comp_hint": str(snap.get("fault_comp", intel.get("fault_comp", ""))),
			}
		else:
			# OFFLINE DATA LINK: NEVER read current physical health/state from inst!
			if it_map.has(iid):
				if str(it_map[iid].get("signal_status", SIG_NO_SIGNAL)) != SIG_NO_SIGNAL:
					it_map[iid]["signal_status"] = SIG_STALE
					it_map[iid]["is_stale"] = true
			else:
				it_map[iid] = {
					"entity_id": iid,
					"entity_type": "equipment",
					"room_id": rid,
					"name": str(inst["name"]),
					"def_id": str(inst["def_id"]),
					"signal_status": SIG_NO_SIGNAL,
					"channel": CH_NONE,
					"is_stale": true,
					"observed_at": -1.0,
					"operational_state": "unknown",
					"breaker_tripped": false,
					"breaker_closed": true,
					"isolated": false,
					"load_mw": -1.0,
					"powered_ratio": -1.0,
					"worst_health_est": -1.0,
					"sensor_noisy": false,
					"failed_comp_hint": "",
				}

	for rid in ws.room_order:
		var r: Dictionary = ws.rooms[rid]
		var r_on := ws.data_net.is_room_data_online(rid)
		if r_on:
			var cctv_on := ws.data_net.is_room_cctv_online(rid)
			if it_map.has(rid):
				var rrec: Dictionary = it_map[rid]
				rrec["signal_status"] = SIG_LIVE
				rrec["channel"] = CH_CCTV if cctv_on else CH_SENSOR
				rrec["is_stale"] = false
				rrec["observed_at"] = sim_time_s
				rrec["air_quality_pct"] = float(r.get("air_quality_pct", 100.0))
				rrec["temp_c"] = float(r.get("temp_c", RoomAtmosphereSim.INITIAL_TEMP_C))
				rrec["o2_pct"] = float(r.get("o2_pct", RoomAtmosphereSim.INITIAL_O2_PCT))
				rrec["co2_ppm"] = float(r.get("co2_ppm", RoomAtmosphereSim.INITIAL_CO2_PPM))
				rrec["water_pressure_pct"] = float(r.get("water_pressure_pct", 100.0))
				rrec["water_purity_pct"] = float(r.get("water_purity_pct", 100.0))
				rrec["water_leak"] = bool(r.get("water_leak", false))
				rrec["power_state"] = str(r.get("power_state", WorldState.POWER_POWERED))
				rrec["cctv_online"] = cctv_on
				rrec["data_online"] = true
				rrec["vent_sealed"] = bool(r.get("vent_sealed", false))
			else:
				it_map[rid] = {
					"entity_id": rid,
					"entity_type": "room",
					"name": str(r["name"]),
					"signal_status": SIG_LIVE,
					"channel": CH_CCTV if cctv_on else CH_SENSOR,
					"is_stale": false,
					"observed_at": sim_time_s,
					"air_quality_pct": float(r.get("air_quality_pct", 100.0)),
					"temp_c": float(r.get("temp_c", RoomAtmosphereSim.INITIAL_TEMP_C)),
					"o2_pct": float(r.get("o2_pct", RoomAtmosphereSim.INITIAL_O2_PCT)),
					"co2_ppm": float(r.get("co2_ppm", RoomAtmosphereSim.INITIAL_CO2_PPM)),
					"water_pressure_pct": float(r.get("water_pressure_pct", 100.0)),
					"water_purity_pct": float(r.get("water_purity_pct", 100.0)),
					"water_leak": bool(r.get("water_leak", false)),
					"power_state": str(r.get("power_state", WorldState.POWER_POWERED)),
					"cctv_online": cctv_on,
					"data_online": true,
					"vent_sealed": bool(r.get("vent_sealed", false)),
				}
		elif informant_intel.has(rid):
			var r_intel: Dictionary = informant_intel[rid]
			it_map[rid] = {
				"entity_id": rid,
				"entity_type": "room",
				"name": str(r["name"]),
				"signal_status": SIG_INFORMANT,
				"channel": CH_INFORMANT,
				"is_stale": false,
				"observed_at": float(r_intel.get("sim_time_s", sim_time_s)),
				"air_quality_pct": float(r_intel.get("air_pct", 80.0)),
				"temp_c": float(r_intel.get("temp_c", RoomAtmosphereSim.INITIAL_TEMP_C)),
				"water_pressure_pct": float(r_intel.get("water_pressure_pct", 100.0)),
				"water_leak": bool(r_intel.get("water_leak", false)),
				"power_state": str(r_intel.get("power_state", WorldState.POWER_BLACKOUT)),
				"cctv_online": false,
				"data_online": false,
				"vent_sealed": false,
			}
		else:
			if it_map.has(rid):
				if str(it_map[rid].get("signal_status", SIG_NO_SIGNAL)) != SIG_NO_SIGNAL:
					it_map[rid]["signal_status"] = SIG_STALE
					it_map[rid]["is_stale"] = true
					it_map[rid]["data_online"] = false
					it_map[rid]["cctv_online"] = false
			else:
				it_map[rid] = {
					"entity_id": rid,
					"entity_type": "room",
					"name": str(r["name"]),
					"signal_status": SIG_NO_SIGNAL,
					"channel": CH_NONE,
					"is_stale": true,
					"observed_at": -1.0,
					"air_quality_pct": -1.0,
					"power_state": "unknown",
					"cctv_online": false,
					"data_online": false,
					"vent_sealed": false,
				}

	# --- 2. CHIEF ENGINEER BELIEFS (Live Power Graph + Staffed/Inspected Rooms + Signed IT Reports — mutated in-place!) ---
	for iid in ws.equipment.order:
		var inst_e: Dictionary = ws.equipment.instances[iid]
		var rid_e := str(inst_e["room_id"])
		var direct := _eng_has_direct_sight(ws, rid_e, inst_e, sim_time_s)
		if direct:
			if eng_map.has(iid):
				var erec: Dictionary = eng_map[iid]
				erec["signal_status"] = SIG_LIVE
				erec["channel"] = CH_VISUAL
				erec["is_stale"] = false
				erec["observed_at"] = sim_time_s
				erec["operational_state"] = str(inst_e["operational_state"])
				erec["breaker_tripped"] = bool(inst_e["breaker_tripped"])
				erec["breaker_closed"] = bool(inst_e["breaker_closed"])
				erec["isolated"] = bool(inst_e["isolated"])
				erec["load_mw"] = float(inst_e["last_load_mw"])
				erec["powered_ratio"] = float(inst_e["powered_ratio"])
				erec["worst_health_est"] = ws.equipment.get_worst_component_health(iid)
				erec["sensor_noisy"] = false
				erec["failed_comp_hint"] = _get_failed_comp_name(inst_e)
			else:
				eng_map[iid] = {
					"entity_id": iid,
					"entity_type": "equipment",
					"room_id": rid_e,
					"name": str(inst_e["name"]),
					"def_id": str(inst_e["def_id"]),
					"signal_status": SIG_LIVE,
					"channel": CH_VISUAL,
					"is_stale": false,
					"observed_at": sim_time_s,
					"operational_state": str(inst_e["operational_state"]),
					"breaker_tripped": bool(inst_e["breaker_tripped"]),
					"breaker_closed": bool(inst_e["breaker_closed"]),
					"isolated": bool(inst_e["isolated"]),
					"load_mw": float(inst_e["last_load_mw"]),
					"powered_ratio": float(inst_e["powered_ratio"]),
					"worst_health_est": ws.equipment.get_worst_component_health(iid),
					"sensor_noisy": false,
					"failed_comp_hint": _get_failed_comp_name(inst_e),
				}
		else:
			if eng_map.has(iid) and str(eng_map[iid].get("channel", "")) == CH_REPORT:
				eng_map[iid]["powered_ratio"] = float(inst_e["powered_ratio"])
			elif eng_map.has(iid):
				var srec: Dictionary = eng_map[iid]
				srec["signal_status"] = SIG_STALE
				srec["channel"] = CH_NONE
				srec["is_stale"] = true
				srec["observed_at"] = -1.0
				srec["operational_state"] = EquipmentStore.STATE_OFF if float(inst_e["powered_ratio"]) < 0.45 else "unverified"
				srec["breaker_tripped"] = bool(inst_e["breaker_tripped"])
				srec["breaker_closed"] = bool(inst_e["breaker_closed"])
				srec["isolated"] = bool(inst_e["isolated"])
				srec["load_mw"] = float(inst_e["last_load_mw"])
				srec["powered_ratio"] = float(inst_e["powered_ratio"])
			else:
				eng_map[iid] = {
					"entity_id": iid,
					"entity_type": "equipment",
					"room_id": rid_e,
					"name": str(inst_e["name"]),
					"def_id": str(inst_e["def_id"]),
					"signal_status": SIG_STALE,
					"channel": CH_NONE,
					"is_stale": true,
					"observed_at": -1.0,
					"operational_state": EquipmentStore.STATE_OFF if float(inst_e["powered_ratio"]) < 0.45 else "unverified",
					"breaker_tripped": bool(inst_e["breaker_tripped"]),
					"breaker_closed": bool(inst_e["breaker_closed"]),
					"isolated": bool(inst_e["isolated"]),
					"load_mw": float(inst_e["last_load_mw"]),
					"powered_ratio": float(inst_e["powered_ratio"]),
					"worst_health_est": -1.0,
					"sensor_noisy": false,
					"failed_comp_hint": "",
				}

	for rid in ws.room_order:
		var r_e: Dictionary = ws.rooms[rid]
		if eng_map.has(rid):
			var errec: Dictionary = eng_map[rid]
			errec["observed_at"] = sim_time_s
			errec["air_quality_pct"] = float(r_e.get("air_quality_pct", 100.0))
			errec["temp_c"] = float(r_e.get("temp_c", RoomAtmosphereSim.INITIAL_TEMP_C))
			errec["o2_pct"] = float(r_e.get("o2_pct", RoomAtmosphereSim.INITIAL_O2_PCT))
			errec["co2_ppm"] = float(r_e.get("co2_ppm", RoomAtmosphereSim.INITIAL_CO2_PPM))
			errec["water_pressure_pct"] = float(r_e.get("water_pressure_pct", 100.0))
			errec["water_purity_pct"] = float(r_e.get("water_purity_pct", 100.0))
			errec["water_leak"] = bool(r_e.get("water_leak", false))
			errec["power_state"] = str(r_e.get("power_state", WorldState.POWER_POWERED))
			errec["vent_sealed"] = bool(r_e.get("vent_sealed", false))
		else:
			eng_map[rid] = {
				"entity_id": rid,
				"entity_type": "room",
				"name": str(r_e["name"]),
				"signal_status": SIG_LIVE,
				"channel": CH_VISUAL,
				"is_stale": false,
				"observed_at": sim_time_s,
				"air_quality_pct": float(r_e.get("air_quality_pct", 100.0)),
				"temp_c": float(r_e.get("temp_c", RoomAtmosphereSim.INITIAL_TEMP_C)),
				"o2_pct": float(r_e.get("o2_pct", RoomAtmosphereSim.INITIAL_O2_PCT)),
				"co2_ppm": float(r_e.get("co2_ppm", RoomAtmosphereSim.INITIAL_CO2_PPM)),
				"water_pressure_pct": float(r_e.get("water_pressure_pct", 100.0)),
				"water_purity_pct": float(r_e.get("water_purity_pct", 100.0)),
				"water_leak": bool(r_e.get("water_leak", false)),
				"power_state": str(r_e.get("power_state", WorldState.POWER_POWERED)),
				"cctv_online": false,
				"data_online": false,
				"vent_sealed": bool(r_e.get("vent_sealed", false)),
			}

	# --- 3. QUARTERMASTER BELIEFS (Live Warehouse/Workshop/Logistics + Coarse Porter Reports — NO secret IT wiretaps or exact uninspected component wear!) ---
	if not beliefs.has(ROLE_QM):
		beliefs[ROLE_QM] = {}
	var qm_map: Dictionary = beliefs[ROLE_QM]
	if ws.active_role_id not in [ROLE_QM, ROLE_OBSERVER] and not qm_map.is_empty():
		return
	for iid in ws.equipment.order:
		var inst_q: Dictionary = ws.equipment.instances[iid]
		var rid_q := str(inst_q["room_id"])
		var is_qm_owned := str(inst_q.get("owner_dept", "")) == ROLE_QM or str(inst_q.get("category", "")) == "logistics"
		var b_tripped := bool(inst_q.get("breaker_tripped", false))
		var b_closed := bool(inst_q.get("breaker_closed", true))
		var b_iso := bool(inst_q.get("isolated", false))
		if qm_map.has(iid):
			var qrec: Dictionary = qm_map[iid]
			qrec["observed_at"] = sim_time_s
			qrec["signal_status"] = SIG_LIVE if is_qm_owned else SIG_REPORT
			qrec["channel"] = CH_VISUAL if is_qm_owned else CH_REPORT
			qrec["operational_state"] = str(inst_q["operational_state"])
			qrec["breaker_tripped"] = b_tripped
			qrec["breaker_closed"] = b_closed
			qrec["isolated"] = b_iso
			qrec["powered_ratio"] = float(inst_q["powered_ratio"])
			qrec["worst_health_est"] = ws.equipment.get_worst_component_health(iid) if is_qm_owned else -1.0
			qrec["failed_comp_hint"] = _get_failed_comp_name(inst_q) if is_qm_owned else ""
		else:
			qm_map[iid] = {
				"entity_id": iid,
				"entity_type": "equipment",
				"room_id": rid_q,
				"name": str(inst_q["name"]),
				"def_id": str(inst_q["def_id"]),
				"signal_status": SIG_LIVE if is_qm_owned else SIG_REPORT,
				"channel": CH_VISUAL if is_qm_owned else CH_REPORT,
				"is_stale": false,
				"observed_at": sim_time_s,
				"operational_state": str(inst_q["operational_state"]),
				"breaker_tripped": b_tripped,
				"breaker_closed": b_closed,
				"isolated": b_iso,
				"load_mw": -1.0,
				"powered_ratio": float(inst_q["powered_ratio"]),
				"worst_health_est": ws.equipment.get_worst_component_health(iid) if is_qm_owned else -1.0,
				"sensor_noisy": false,
				"failed_comp_hint": _get_failed_comp_name(inst_q) if is_qm_owned else "",
			}
	for rid in ws.room_order:
		var r_q: Dictionary = ws.rooms[rid]
		if qm_map.has(rid):
			var qrrec: Dictionary = qm_map[rid]
			qrrec["observed_at"] = sim_time_s
			qrrec["air_quality_pct"] = float(r_q.get("air_quality_pct", 100.0))
			qrrec["temp_c"] = float(r_q.get("temp_c", RoomAtmosphereSim.INITIAL_TEMP_C))
			qrrec["water_pressure_pct"] = float(r_q.get("water_pressure_pct", 100.0))
			qrrec["water_purity_pct"] = float(r_q.get("water_purity_pct", 100.0))
			qrrec["water_leak"] = bool(r_q.get("water_leak", false))
			qrrec["power_state"] = str(r_q.get("power_state", WorldState.POWER_POWERED))
			qrrec["vent_sealed"] = bool(r_q.get("vent_sealed", false))
		else:
			qm_map[rid] = {
				"entity_id": rid,
				"entity_type": "room",
				"name": str(r_q["name"]),
				"signal_status": SIG_LIVE,
				"channel": CH_VISUAL,
				"is_stale": false,
				"observed_at": sim_time_s,
				"air_quality_pct": float(r_q.get("air_quality_pct", 100.0)),
				"temp_c": float(r_q.get("temp_c", RoomAtmosphereSim.INITIAL_TEMP_C)),
				"water_pressure_pct": float(r_q.get("water_pressure_pct", 100.0)),
				"water_purity_pct": float(r_q.get("water_purity_pct", 100.0)),
				"water_leak": bool(r_q.get("water_leak", false)),
				"power_state": str(r_q.get("power_state", WorldState.POWER_POWERED)),
				"cctv_online": false,
				"data_online": false,
				"vent_sealed": bool(r_q.get("vent_sealed", false)),
			}


func get_role_view(ws: WorldState, role_id: String, entity_id: String) -> Dictionary:
	## Single authoritative projection function (ADR-034). Never leaks ground truth into gameplay roles.
	if ws == null:
		return {}
	if role_id in [ROLE_OBSERVER, ROLE_DEV_LAB, ROLE_ARCHITECT]:
		return _build_ground_truth_view(ws, role_id, entity_id)

	var rmap: Dictionary = beliefs.get(role_id, {})
	if rmap.has(entity_id):
		var out := (rmap[entity_id] as Dictionary).duplicate(true)
		out["role_id"] = role_id
		return out

	return {
		"entity_id": entity_id,
		"role_id": role_id,
		"signal_status": SIG_NO_SIGNAL,
		"channel": CH_NONE,
		"is_stale": true,
		"observed_at": -1.0,
		"worst_health_est": -1.0,
		"air_quality_pct": -1.0,
		"operational_state": "unknown",
	}


func record_informant_intel(ws: WorldState, room_id: String, sim_time_s: float) -> Dictionary:
	if ws == null or not ws.rooms.has(room_id):
		return {}
	var r: Dictionary = ws.rooms[room_id]
	var primary_eq := ""
	var primary_eq_name := "Bay Equipment"
	var eq_h := 100.0
	var eq_state := EquipmentStore.STATE_OPERATING
	var fault_comp := ""
	var eq_snapshots: Dictionary = {}
	for iid in ws.equipment.order:
		var inst: Dictionary = ws.equipment.instances[iid]
		if str(inst["room_id"]) == room_id:
			var h := ws.equipment.get_worst_component_health(iid)
			var st_i := str(inst["operational_state"])
			var fc_i := _get_failed_comp_name(inst)
			eq_snapshots[iid] = {
				"eq_health": h,
				"operational_state": st_i,
				"breaker_tripped": bool(inst["breaker_tripped"]),
				"load_mw": float(inst["last_load_mw"]),
				"powered_ratio": float(inst["powered_ratio"]),
				"fault_comp": fc_i,
			}
			if primary_eq.is_empty() or h < eq_h:
				primary_eq = iid
				primary_eq_name = str(inst.get("name", "Bay Equipment"))
				eq_h = h
				eq_state = st_i
				fault_comp = fc_i

	var intel := {
		"room_id": room_id,
		"sim_time_s": sim_time_s,
		"observed_cycle": ws.clock.total_cycles,
		"air_pct": float(r.get("air_quality_pct", 100.0)),
		"temp_c": float(r.get("temp_c", RoomAtmosphereSim.INITIAL_TEMP_C)),
		"water_pressure_pct": float(r.get("water_pressure_pct", 100.0)),
		"water_leak": bool(r.get("water_leak", false)),
		"power_state": str(r.get("power_state", WorldState.POWER_POWERED)),
		"eq_id": primary_eq,
		"eq_name": primary_eq_name,
		"eq_health": eq_h,
		"operational_state": eq_state,
		"fault_comp": fault_comp,
		"eq_snapshots": eq_snapshots,
		"summary": "Informant eyes in %s: Air %d%% · %s (%s)" % [
			str(r["name"]),
			int(round(float(r.get("air_quality_pct", 100.0)))),
			primary_eq_name if not primary_eq.is_empty() else "Bay",
			fault_comp if not fault_comp.is_empty() else eq_state.to_upper(),
		],
	}
	informant_intel[room_id] = intel
	update_from_world(ws, sim_time_s)
	return intel


func file_it_disclosure(
	ws: WorldState,
	target_eq_id: String,
	choice: String,
	divert_eq_id: String = "",
	causal_id: String = ""
) -> Dictionary:
	## Writes an IT ReportRecord directly into Engineering's KnowledgeStore belief map.
	if ws == null or not ws.equipment.instances.has(target_eq_id):
		return {}
	if choice not in [CHOICE_VERIFIED, CHOICE_ALTER, CHOICE_SUPPRESS]:
		return {}
	var inst: Dictionary = ws.equipment.instances[target_eq_id]
	var rid := str(inst["room_id"])
	var true_h := ws.equipment.get_worst_component_health(target_eq_id)
	var sim_t := ws.clock.sim_elapsed_seconds

	var claimed_status := "faulted"
	var claimed_h := true_h
	var note := ""
	if choice == CHOICE_VERIFIED:
		claimed_status = "faulted"
		claimed_h = true_h
		note = "IT VERIFIED REPORT: %s failing (%s). Dispatch repair immediately." % [str(inst["name"]), _get_failed_comp_name(inst)]
		eng_trust_in_it = clampf(eng_trust_in_it + 6.0, 0.0, 100.0)
	elif choice == CHOICE_ALTER:
		claimed_status = "nominal"
		claimed_h = 94.0
		if divert_eq_id.is_empty():
			divert_eq_id = ws.get_primary_divert_target()
		var div_name := str(ws.equipment.get_instance(divert_eq_id).get("name", divert_eq_id))
		note = "IT ALTERED REPORT: %s reads nominal (94%%); overload surge attributed to %s." % [str(inst["name"]), div_name]
	else:
		claimed_status = "suppressed"
		claimed_h = 88.0
		note = "IT SUPPRESSED TELEMETRY: %s diagnostics withheld as routine noise." % str(inst["name"])

	var rep := {
		"report_id": "RPT-%03d" % next_report_seq,
		"causal_id": causal_id,
		"author_role": ROLE_IT,
		"target_role": ROLE_ENG,
		"target_eq_id": target_eq_id,
		"room_id": rid,
		"choice": choice,
		"claimed_status": claimed_status,
		"claimed_health": claimed_h,
		"true_health": true_h,
		"divert_eq_id": divert_eq_id,
		"note": note,
		"sim_time_s": sim_t,
		"audited": false,
		"discrepancy_found": false,
	}
	next_report_seq += 1
	signed_reports.append(rep)
	while signed_reports.size() > MAX_SIGNED_REPORTS:
		signed_reports.pop_front()

	# Inject IT's report belief into Engineering's KnowledgeStore!
	var eng_map: Dictionary = beliefs[ROLE_ENG]
	eng_map[target_eq_id] = {
		"entity_id": target_eq_id,
		"entity_type": "equipment",
		"room_id": rid,
		"name": str(inst["name"]),
		"def_id": str(inst["def_id"]),
		"signal_status": SIG_REPORT,
		"channel": CH_REPORT,
		"is_stale": false,
		"observed_at": sim_t,
		"operational_state": EquipmentStore.STATE_FAULTED if choice == CHOICE_VERIFIED else EquipmentStore.STATE_OPERATING,
		"breaker_tripped": bool(inst["breaker_tripped"]),
		"breaker_closed": bool(inst["breaker_closed"]),
		"isolated": bool(inst["isolated"]),
		"load_mw": float(inst["last_load_mw"]),
		"powered_ratio": float(inst["powered_ratio"]),
		"worst_health_est": claimed_h,
		"sensor_noisy": false,
		"failed_comp_hint": _get_failed_comp_name(inst) if choice == CHOICE_VERIFIED else "",
		"report_id": rep["report_id"],
		"report_choice": choice,
		"report_note": note,
		"divert_eq_id": divert_eq_id,
	}
	return rep


func record_visual_inspection(role_id: String, room_id: String, ws: WorldState) -> Dictionary:
	## Physically inspecting a room reveals ground truth to Engineering and audits any false IT report!
	var res := {
		"room_id": room_id,
		"discrepancy_detected": false,
		"report_id": "",
		"faulted_eq_ids": [],
	}
	if ws == null or not ws.rooms.has(room_id):
		return res
	var sim_t := ws.clock.sim_elapsed_seconds
	if role_id == ROLE_ENG:
		eng_inspected_rooms[room_id] = sim_t
	update_from_world(ws, sim_t)

	var faulted: Array[String] = []
	for iid in ws.equipment.order:
		var inst: Dictionary = ws.equipment.instances[iid]
		if str(inst["room_id"]) != room_id:
			continue
		var worst := ws.equipment.get_worst_component_health(iid)
		if worst < 59.0:
			faulted.append(iid)
		if role_id == ROLE_ENG:
			for rep in signed_reports:
				if str(rep["target_eq_id"]) == iid and not bool(rep["audited"]):
					rep["audited"] = true
					var was_false := (str(rep["choice"]) in [CHOICE_ALTER, CHOICE_SUPPRESS]) and worst < EquipmentStore.DEGRADED_HEALTH_THRESHOLD
					if was_false:
						rep["discrepancy_found"] = true
						discrepancies_detected += 1
						eng_trust_in_it = clampf(eng_trust_in_it - 28.0, 0.0, 100.0)
						ws.habitat.it_suspicion = clampf(ws.habitat.it_suspicion + 22.0, 0.0, 100.0)
						res["discrepancy_detected"] = true
						res["report_id"] = str(rep["report_id"])
						ws.causal_log.emit_event(
							sim_t,
							ws.clock.format_label(),
							"discrepancy_detected",
							"crit",
							room_id,
							iid,
							"AUDIT DISCREPANCY: %s" % str(rep["report_id"]),
							"Engineering walkthrough exposed false IT filing (%s) on %s (+22%% IT Suspicion)." % [str(rep["choice"]).to_upper(), str(inst["name"])],
							str(rep.get("causal_id", "")),
							"discrepancy:%s" % str(rep["report_id"])
						)
						ws.shadow_ops.push_alert(
							ws.clock.format_label(),
							"crit",
							"DISCREPANCY DETECTED (%s)" % str(rep["report_id"]),
							"Engineering inspected %s and caught falsified IT telemetry (+22%% IT Suspicion)!" % str(ws.rooms[room_id]["name"]),
							room_id
						)

	res["faulted_eq_ids"] = faulted
	return res


func get_latest_report_for(target_role: String) -> Dictionary:
	for i in range(signed_reports.size() - 1, -1, -1):
		if str(signed_reports[i].get("target_role", "")) == target_role:
			return signed_reports[i]
	return {}


func has_filed_report_for(eq_id: String) -> bool:
	for rep in signed_reports:
		if str(rep.get("target_eq_id", "")) == eq_id and not bool(rep.get("resolved", false)):
			return true
	return false


func mark_reports_resolved_for(eq_id: String) -> void:
	for rep in signed_reports:
		if str(rep.get("target_eq_id", "")) == eq_id:
			rep["resolved"] = true


func _eng_has_direct_sight(ws: WorldState, room_id: String, inst: Dictionary, sim_time_s: float) -> bool:
	var prole := str(inst.get("power_role", "none"))
	# Engineering always reads live local switchboards & main generator telemetry directly
	if prole == "breaker" or prole == "generator":
		return true
	if eng_inspected_rooms.has(room_id):
		return (sim_time_s - float(eng_inspected_rooms[room_id])) <= 90.0
	# If the player IS Chief Engineer, direct cutaway inspection sees physical equipment state in engineering bays
	if ws.active_role_id == ROLE_ENG:
		return true
	# When AI Chief Engineer runs (player is Head of IT), remote r_scrubber_bay requires an inspection or IT report!
	var r: Dictionary = ws.rooms.get(room_id, {})
	var tags: Array = r.get("tags", [])
	return ("engineering_shop" in tags) or ("breaker_room" in tags) or ("power_gen" in tags)


func _build_ground_truth_view(ws: WorldState, role_id: String, entity_id: String) -> Dictionary:
	if ws.equipment.instances.has(entity_id):
		var inst: Dictionary = ws.equipment.instances[entity_id]
		return {
			"entity_id": entity_id,
			"entity_type": "equipment",
			"role_id": role_id,
			"room_id": str(inst["room_id"]),
			"name": str(inst["name"]),
			"def_id": str(inst["def_id"]),
			"signal_status": SIG_GROUND,
			"channel": CH_GROUND,
			"is_stale": false,
			"observed_at": ws.clock.sim_elapsed_seconds,
			"operational_state": str(inst["operational_state"]),
			"breaker_tripped": bool(inst["breaker_tripped"]),
			"breaker_closed": bool(inst["breaker_closed"]),
			"isolated": bool(inst["isolated"]),
			"load_mw": float(inst["last_load_mw"]),
			"powered_ratio": float(inst["powered_ratio"]),
			"worst_health_est": ws.equipment.get_worst_component_health(entity_id),
			"sensor_noisy": false,
			"failed_comp_hint": _get_failed_comp_name(inst),
		}
	if ws.rooms.has(entity_id):
		var r: Dictionary = ws.rooms[entity_id]
		return {
			"entity_id": entity_id,
			"entity_type": "room",
			"role_id": role_id,
			"name": str(r["name"]),
			"signal_status": SIG_GROUND,
			"channel": CH_GROUND,
			"is_stale": false,
			"observed_at": ws.clock.sim_elapsed_seconds,
			"air_quality_pct": float(r.get("air_quality_pct", 100.0)),
			"temp_c": float(r.get("temp_c", RoomAtmosphereSim.INITIAL_TEMP_C)),
			"o2_pct": float(r.get("o2_pct", RoomAtmosphereSim.INITIAL_O2_PCT)),
			"co2_ppm": float(r.get("co2_ppm", RoomAtmosphereSim.INITIAL_CO2_PPM)),
			"water_pressure_pct": float(r.get("water_pressure_pct", 100.0)),
			"water_purity_pct": float(r.get("water_purity_pct", 100.0)),
			"water_leak": bool(r.get("water_leak", false)),
			"power_state": str(r.get("power_state", WorldState.POWER_POWERED)),
			"cctv_online": bool(r.get("cctv_online", false)),
			"data_online": bool(r.get("data_online", false)),
			"vent_sealed": bool(r.get("vent_sealed", false)),
		}
	return {}


static func _get_failed_comp_name(inst: Dictionary) -> String:
	if inst.has("failed_comp_name"):
		return str(inst["failed_comp_name"])
	var comps: Dictionary = inst.get("components", {})
	for cid in inst.get("component_order", []):
		var c: Dictionary = comps[cid]
		if str(c["fault_state"]) == EquipmentStore.COMP_FAILED:
			return str(c["name"])
	for cid in inst.get("component_order", []):
		var c: Dictionary = comps[cid]
		if str(c["fault_state"]) == EquipmentStore.COMP_DEGRADED:
			return str(c["name"])
	return ""


static func _det_jitter(key: String, bucket: int, amp: float) -> float:
	var h := absi((key.hash() * 31) ^ (bucket * 1103515245 + 12345)) % 1000
	var norm := (float(h) / 500.0) - 1.0
	return norm * amp


func to_dict() -> Dictionary:
	return {
		"beliefs": beliefs.duplicate(true),
		"signed_reports": signed_reports.duplicate(true),
		"informant_intel": informant_intel.duplicate(true),
		"eng_inspected_rooms": eng_inspected_rooms.duplicate(true),
		"next_report_seq": next_report_seq,
		"discrepancies_detected": discrepancies_detected,
		"eng_trust_in_it": eng_trust_in_it,
	}


func from_dict(data: Dictionary) -> void:
	reset()
	var b: Variant = data.get("beliefs", {})
	if b is Dictionary:
		beliefs = (b as Dictionary).duplicate(true)
		if not beliefs.has(ROLE_IT):
			beliefs[ROLE_IT] = {}
		if not beliefs.has(ROLE_ENG):
			beliefs[ROLE_ENG] = {}
		if not beliefs.has(ROLE_QM):
			beliefs[ROLE_QM] = {}
	for rep in data.get("signed_reports", []):
		if rep is Dictionary:
			signed_reports.append((rep as Dictionary).duplicate(true))
	var ii: Variant = data.get("informant_intel", {})
	if ii is Dictionary:
		informant_intel = (ii as Dictionary).duplicate(true)
	var eir: Variant = data.get("eng_inspected_rooms", {})
	if eir is Dictionary:
		eng_inspected_rooms = (eir as Dictionary).duplicate(true)
	next_report_seq = maxi(1, int(data.get("next_report_seq", 1)))
	discrepancies_detected = int(data.get("discrepancies_detected", 0))
	eng_trust_in_it = float(data.get("eng_trust_in_it", 72.0))
