class_name SimulationTuningConfig
extends RefCounted

var _data: Dictionary = {}

var rating_anchor: float:
	get:
		return float(_data["rating"]["anchor"])

var alpha_off: float:
	get:
		return float(_data["rating"]["alpha_off"])

var alpha_def: float:
	get:
		return float(_data["rating"]["alpha_def"])

var secondary_position_multiplier: float:
	get:
		return float(_data["effective_ratings"]["secondary_position_multiplier"])

var out_of_position_multiplier: float:
	get:
		return float(_data["effective_ratings"]["out_of_position_multiplier"])

var play_hurt_multiplier: float:
	get:
		return float(_data["effective_ratings"]["play_hurt_multiplier"])

var trait_floor_general_aura: float:
	get:
		return float(_data["traits"]["floor_general_aura"])


func _init(p_data: Dictionary = {}) -> void:
	_data = _default_data()
	if not p_data.is_empty():
		_merge_into(_data, p_data, "")


static func default_config() -> SimulationTuningConfig:
	return SimulationTuningConfig.new()


func to_dict() -> Dictionary:
	return _data.duplicate(true)


static func from_dict(data: Dictionary) -> SimulationTuningConfig:
	var cfg := SimulationTuningConfig.new()
	if not _merge_into(cfg._data, data, ""):
		return null
	return cfg


func to_json() -> String:
	return JSON.stringify(_data, "\t")


static func from_json(json_text: String) -> SimulationTuningConfig:
	var parser := JSON.new()
	var err: Error = parser.parse(json_text)
	if err != OK or not (parser.data is Dictionary):
		push_error("Invalid JSON for SimulationTuningConfig: %s" % parser.get_error_message())
		return null
	return from_dict(parser.data as Dictionary)


func has_key(dotted_key: String) -> bool:
	var parts: PackedStringArray = dotted_key.split(".", false)
	if parts.is_empty():
		return false
	var cursor: Variant = _data
	for i in range(parts.size()):
		if not (cursor is Dictionary):
			return false
		var d: Dictionary = cursor
		if not d.has(parts[i]):
			return false
		cursor = d[parts[i]]
	return not (cursor is Dictionary)


func get_value(dotted_key: String, default_value: Variant = null) -> Variant:
	var parts: PackedStringArray = dotted_key.split(".", false)
	if parts.is_empty():
		return default_value
	var cursor: Variant = _data
	for part in parts:
		if not (cursor is Dictionary):
			return default_value
		var d: Dictionary = cursor
		if not d.has(part):
			return default_value
		cursor = d[part]
	if cursor is Dictionary:
		return default_value
	return cursor


func set_override(dotted_key: String, value: Variant) -> bool:
	var parts: PackedStringArray = dotted_key.split(".", false)
	if parts.is_empty():
		push_error("Unknown SimulationTuningConfig key '%s'." % dotted_key)
		return false
	var cursor: Dictionary = _data
	for i in range(parts.size() - 1):
		var seg: String = parts[i]
		if not cursor.has(seg) or not (cursor[seg] is Dictionary):
			push_error("Unknown SimulationTuningConfig key '%s'." % dotted_key)
			return false
		cursor = cursor[seg] as Dictionary
	var leaf: String = parts[parts.size() - 1]
	if not cursor.has(leaf):
		push_error("Unknown SimulationTuningConfig key '%s'." % dotted_key)
		return false
	var existing: Variant = cursor[leaf]
	if existing is Dictionary:
		push_error("Cannot override section '%s' with a scalar value." % dotted_key)
		return false
	var coerced: Variant = _coerce_like(existing, value, dotted_key)
	if coerced == null:
		return false
	cursor[leaf] = coerced
	return true


func apply_overrides(overrides: Dictionary) -> bool:
	var ok: bool = true
	for key in overrides.keys():
		if not set_override(str(key), overrides[key]):
			ok = false
	return ok


func with_overrides(overrides: Dictionary) -> SimulationTuningConfig:
	var copy: SimulationTuningConfig = SimulationTuningConfig.from_dict(to_dict())
	if copy == null:
		return null
	if not copy.apply_overrides(overrides):
		return null
	return copy


func all_dotted_keys() -> PackedStringArray:
	var keys: PackedStringArray = PackedStringArray()
	_collect_dotted_keys(_data, "", keys)
	keys.sort()
	return keys


func equals(other: SimulationTuningConfig) -> bool:
	if other == null:
		return false
	var keys: PackedStringArray = all_dotted_keys()
	var other_keys: PackedStringArray = other.all_dotted_keys()
	if keys.size() != other_keys.size():
		return false
	for key in keys:
		var a: Variant = get_value(key)
		var b: Variant = other.get_value(key)
		if typeof(a) == TYPE_FLOAT or typeof(a) == TYPE_INT:
			if typeof(b) != TYPE_FLOAT and typeof(b) != TYPE_INT:
				return false
			if not is_equal_approx(float(a), float(b)):
				return false
		elif a != b:
			return false
	return true


static func _default_data() -> Dictionary:
	return {
		"rating": {
			"anchor": 72.0,
			"alpha_off": 0.024,
			"alpha_def": 0.015,
		},
		"effective_ratings": {
			"secondary_position_multiplier": 0.95,
			"out_of_position_multiplier": 0.75,
			"play_hurt_multiplier": 0.87,
		},
		"clamps": {
			"shot_prob_min": 0.05,
			"shot_prob_max": 0.92,
		},
		"shot_zones": {
			"at_rim": {
				"frequency": 0.277,
				"base_fg_pct": 0.665,
				"block_rate": 0.095,
				"shooting_foul_rate": 0.215,
				"assist_rate": 0.585,
				"missed_orb_rate": 0.382,
			},
			"short_mid": {
				"frequency": 0.229,
				"base_fg_pct": 0.442,
				"block_rate": 0.102,
				"shooting_foul_rate": 0.110,
				"assist_rate": 0.491,
				"missed_orb_rate": 0.312,
			},
			"long_mid": {
				"frequency": 0.073,
				"base_fg_pct": 0.413,
				"block_rate": 0.017,
				"shooting_foul_rate": 0.070,
				"assist_rate": 0.456,
				"missed_orb_rate": 0.220,
			},
			"corner_3": {
				"frequency": 0.107,
				"base_fg_pct": 0.388,
				"block_rate": 0.011,
				"shooting_foul_rate": 0.011,
				"assist_rate": 0.963,
				"missed_orb_rate": 0.264,
			},
			"above_break_3": {
				"frequency": 0.314,
				"base_fg_pct": 0.351,
				"block_rate": 0.008,
				"shooting_foul_rate": 0.011,
				"assist_rate": 0.785,
				"missed_orb_rate": 0.242,
			},
		},
		"openness": {
			"very_tight_delta_z": -0.24,
			"tight_delta_z": 0.00,
			"open_delta_z": 0.16,
			"wide_open_delta_z": 0.31,
		},
		"creation": {
			"catch_and_shoot_delta_z": 0.19,
			"pull_up_delta_z": 0.00,
		},
		"shot_clock": {
			"late_clock_delta_z": -0.10,
			"desperation_delta_z": -0.25,
			"transition_steal_boost": 0.35,
			"transition_long_rebound_boost": 0.20,
			"violation_24s_base_rate": 0.008,
		},
		"possession_rates": {
			"base_turnover_rate": 0.126,
			"live_ball_steal_share": 0.57,
			"non_shooting_foul_rate": 0.055,
			"two_point_and_one_share": 0.25,
			"three_point_and_one_share": 0.15,
			"free_throw_base_pct": 0.780,
			"ft_missed_orb_rate": 0.130,
			"block_defense_recovery_share": 0.583,
			"weak_link_hunt_share": 0.40,
		},
		"usage": {
			"power_law_exponent": 1.65,
			"min_usage_floor": 0.05,
			"overload_slope_per_pct": -0.010,
			"overload_interior_multiplier": 1.25,
		},
		"fatigue": {
			"flat_threshold": 0.75,
			"max_delta_z": -0.22,
			"drain_per_minute": 0.028,
			"bench_recovery_per_minute": 0.065,
			"b2b_shooting_delta_z": -0.02,
			"b2b_other_drag": 0.015,
		},
		"rhythm": {
			"match_form_sigma": 0.06,
			"hot_streak_makes": 3,
			"hot_delta_z": 0.07,
			"hot_usage_pull": 0.12,
			"cold_streak_misses": 4,
			"cold_delta_z": -0.05,
		},
		"home_court": {
			"foul_rate_tilt": 0.04,
			"shooting_delta_z": 0.03,
		},
		"timeout": {
			"stamina_burst": 0.07,
			"ato_delta_z": 0.08,
			"ato_open_tilt": 0.10,
		},
		"injuries": {
			"acute_base_rate_per_min": 0.00010,
			"play_hurt_aggravation_base_rate": 0.12,
		},
		"traits": {
			"floor_general_aura": 2.5,
			"floor_general_tov_multiplier": 0.92,
			"shot_creator_contest_factor": 0.50,
			"two_way_disruptor_steal_multiplier": 1.20,
			"two_way_disruptor_contest_delta_z": -0.08,
			"glass_cleaner_rebound_multiplier": 1.15,
			"paint_anchor_rim_deterrence_multiplier": 1.25,
			"paint_anchor_block_multiplier": 1.20,
			"sharpshooter_delta_z": 0.12,
			"rim_finisher_delta_z": 0.14,
			"clutch_delta_z": 0.15,
			"lockdown_defender_delta_z": -0.14,
			"ironman_drain_multiplier": 0.75,
			"ironman_b2b_injury_multiplier": 0.60,
		},
		"tactics": {
			"fast_pace_seconds_delta": -1.5,
			"slow_pace_seconds_delta": 1.5,
			"crash_glass_orb_bonus": 0.035,
			"get_back_transition_reduction": 0.15,
		},
	}


static func _merge_into(target: Dictionary, source: Dictionary, prefix: String) -> bool:
	var ok: bool = true
	for raw_key in source.keys():
		var key: String = str(raw_key)
		var full_key: String = key if prefix.is_empty() else "%s.%s" % [prefix, key]
		if not target.has(key):
			push_error("Unknown SimulationTuningConfig key '%s'." % full_key)
			ok = false
			continue
		var target_val: Variant = target[key]
		var source_val: Variant = source[raw_key]
		if target_val is Dictionary:
			if not (source_val is Dictionary):
				push_error("SimulationTuningConfig key '%s' expects a Dictionary section." % full_key)
				ok = false
				continue
			if not _merge_into(target_val as Dictionary, source_val as Dictionary, full_key):
				ok = false
		else:
			var coerced: Variant = _coerce_like(target_val, source_val, full_key)
			if coerced == null:
				ok = false
				continue
			target[key] = coerced
	return ok


static func _coerce_like(existing: Variant, incoming: Variant, dotted_key: String) -> Variant:
	var t_existing: int = typeof(existing)
	var t_incoming: int = typeof(incoming)
	if t_existing == TYPE_FLOAT:
		if t_incoming == TYPE_FLOAT or t_incoming == TYPE_INT:
			return float(incoming)
		push_error("SimulationTuningConfig key '%s' requires a numeric value." % dotted_key)
		return null
	if t_existing == TYPE_INT:
		if t_incoming == TYPE_INT or t_incoming == TYPE_FLOAT:
			return int(roundf(float(incoming)))
		push_error("SimulationTuningConfig key '%s' requires a numeric value." % dotted_key)
		return null
	if t_existing == TYPE_BOOL and t_incoming == TYPE_BOOL:
		return incoming
	if t_existing == TYPE_STRING and t_incoming == TYPE_STRING:
		return incoming
	push_error("SimulationTuningConfig key '%s' received incompatible value type." % dotted_key)
	return null


static func _collect_dotted_keys(node: Dictionary, prefix: String, out_keys: PackedStringArray) -> void:
	for raw_key in node.keys():
		var key: String = str(raw_key)
		var full_key: String = key if prefix.is_empty() else "%s.%s" % [prefix, key]
		var val: Variant = node[raw_key]
		if val is Dictionary:
			_collect_dotted_keys(val as Dictionary, full_key, out_keys)
		else:
			out_keys.append(full_key)
