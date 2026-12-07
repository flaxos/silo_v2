class_name AutoPauseRules
extends RefCounted
## Edge-triggered Smart Auto-Pause Engine (Sprint 7B).
## Pauses the simulation clock once when watched thresholds cross, without re-triggering
## immediately upon player resume until the condition clears or resets.

var enabled: bool = false
var rules: Dictionary = {
	"pump_critical": true,
	"agitator_emerged": true,
	"suspicion_high": true,
	"succession_ready": true,
}
var last_trigger_reason: String = ""
var _latched: Dictionary = {}
var _last_agitator_count: int = 0


func configure(p_enabled: bool = false) -> void:
	enabled = p_enabled
	rules = {
		"pump_critical": true,
		"agitator_emerged": true,
		"suspicion_high": true,
		"succession_ready": true,
	}
	last_trigger_reason = ""
	_latched.clear()
	_last_agitator_count = 0


func set_config(p_enabled: bool, p_rules: Dictionary = {}) -> void:
	enabled = p_enabled
	for k in p_rules.keys():
		if rules.has(str(k)):
			rules[str(k)] = bool(p_rules[k])


func evaluate(ws: WorldState) -> String:
	if not enabled or ws == null or ws.habitat.outcome != HabitatSim.OUTCOME_ACTIVE:
		_last_agitator_count = ws.network.agitators.size() if ws != null else 0
		return ""

	var triggered := ""

	# 1. Pump / Reactor / Scrubber Critical Wear (>= 70%)
	var pump_crit := false
	for rid in ws.resolver.get_rooms_with_any_tag(["water_reservoir", "power_gen", "air_scrubber"]):
		if float(ws.habitat.machines.get(rid, {}).get("wear", 0.0)) >= 70.0:
			pump_crit = true
			break
	if bool(rules.get("pump_critical", true)):
		if pump_crit and not bool(_latched.get("pump_critical", false)):
			_latched["pump_critical"] = true
			triggered = "Critical machinery wear reached >=70%"
		elif not pump_crit:
			_latched["pump_critical"] = false
	else:
		_latched["pump_critical"] = pump_crit

	# 2. Emergent Agitator / Whistleblower
	var ag_n := ws.network.agitators.size()
	if bool(rules.get("agitator_emerged", true)):
		if ag_n > _last_agitator_count and triggered.is_empty():
			triggered = "Emergent Agitator spotted on The Spine"
	_last_agitator_count = ag_n

	# 3. High IT Suspicion (>= 75%)
	var susp_hi := ws.habitat.it_suspicion >= 75.0
	if bool(rules.get("suspicion_high", true)):
		if susp_hi and not bool(_latched.get("suspicion_high", false)) and triggered.is_empty():
			_latched["suspicion_high"] = true
			triggered = "IT Suspicion hit >=75% (Raid threshold near)"
		elif not susp_hi:
			_latched["suspicion_high"] = false
	else:
		_latched["suspicion_high"] = susp_hi

	# 4. IT Shadow Ready for Succession
	var succ_ok := ws.network.can_voluntary_succession()
	if bool(rules.get("succession_ready", true)):
		if succ_ok and not bool(_latched.get("succession_ready", false)) and triggered.is_empty():
			_latched["succession_ready"] = true
			triggered = "IT Shadow ready for Legacy Vault Succession"
		elif not succ_ok:
			_latched["succession_ready"] = false
	else:
		_latched["succession_ready"] = succ_ok

	if not triggered.is_empty():
		last_trigger_reason = triggered
		ws.clock.set_paused(true)
		ws.shadow_ops.push_alert(
			ws.clock.format_label(),
			"warn",
			"AUTO-PAUSED: %s" % triggered,
			"Smart Auto-Pause halted clock cleanly for tactical review. Resume anytime with [Space].",
			ws.resolve_room_tag("it_core")
		)
	return triggered


func to_dict() -> Dictionary:
	return {
		"enabled": enabled,
		"rules": rules.duplicate(true),
		"last_trigger_reason": last_trigger_reason,
		"latched": _latched.duplicate(true),
		"last_agitator_count": _last_agitator_count,
	}


func from_dict(data: Dictionary) -> void:
	if data.is_empty():
		return
	enabled = bool(data.get("enabled", false))
	var r_in: Variant = data.get("rules", {})
	if r_in is Dictionary:
		for k in (r_in as Dictionary).keys():
			rules[str(k)] = bool((r_in as Dictionary)[k])
	last_trigger_reason = str(data.get("last_trigger_reason", ""))
	var l_in: Variant = data.get("latched", {})
	_latched = (l_in as Dictionary).duplicate(true) if l_in is Dictionary else {}
	_last_agitator_count = int(data.get("last_agitator_count", 0))
