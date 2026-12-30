extends GutTest


func test_default_tuning_config_contains_nba_2024_25_anchors_and_zone_totals() -> void:
	var cfg: SimulationTuningConfig = SimulationTuningConfig.default_config()
	assert_almost_eq(cfg.rating_anchor, 72.0, 0.0001)
	assert_almost_eq(cfg.alpha_off, 0.0042, 0.0001)
	assert_almost_eq(cfg.alpha_def, 0.0020, 0.0001)
	assert_almost_eq(cfg.secondary_position_multiplier, 0.95, 0.0001)
	assert_almost_eq(cfg.out_of_position_multiplier, 0.75, 0.0001)
	assert_almost_eq(cfg.play_hurt_multiplier, 0.87, 0.0001)
	assert_almost_eq(cfg.trait_floor_general_aura, 2.5, 0.0001)

	var zone_freq_sum: float = (
		float(cfg.get_value("shot_zones.at_rim.frequency"))
		+ float(cfg.get_value("shot_zones.short_mid.frequency"))
		+ float(cfg.get_value("shot_zones.long_mid.frequency"))
		+ float(cfg.get_value("shot_zones.corner_3.frequency"))
		+ float(cfg.get_value("shot_zones.above_break_3.frequency"))
	)
	assert_almost_eq(zone_freq_sum, 1.000, 0.0001)
	assert_gt(cfg.all_dotted_keys().size(), 45)


func test_json_and_dict_round_trip_preserves_all_values() -> void:
	var original: SimulationTuningConfig = SimulationTuningConfig.default_config()
	var as_dict: Dictionary = original.to_dict()
	var from_d: SimulationTuningConfig = SimulationTuningConfig.from_dict(as_dict)
	assert_not_null(from_d)
	assert_true(original.equals(from_d))

	var json_text: String = original.to_json()
	assert_false(json_text.is_empty())
	var from_j: SimulationTuningConfig = SimulationTuningConfig.from_json(json_text)
	assert_not_null(from_j)
	assert_true(original.equals(from_j))

	var bad_json: SimulationTuningConfig = SimulationTuningConfig.from_json("{not valid json")
	assert_null(bad_json)
	assert_push_error("Invalid JSON")


func test_dotted_key_overrides_and_validation() -> void:
	var base: SimulationTuningConfig = SimulationTuningConfig.default_config()
	assert_true(base.has_key("rating.alpha_off"))
	assert_false(base.has_key("rating.nonexistent"))
	assert_false(base.has_key("shot_zones.at_rim"))

	var overridden: SimulationTuningConfig = base.with_overrides({
		"rating.alpha_off": 0.030,
		"shot_zones.at_rim.base_fg_pct": 0.68,
		"traits.floor_general_aura": 3.0,
	})
	assert_not_null(overridden)
	assert_almost_eq(base.alpha_off, 0.0042, 0.0001)
	assert_almost_eq(overridden.alpha_off, 0.030, 0.0001)
	assert_almost_eq(float(overridden.get_value("shot_zones.at_rim.base_fg_pct")), 0.68, 0.0001)
	assert_almost_eq(overridden.trait_floor_general_aura, 3.0, 0.0001)
	assert_false(base.equals(overridden))

	assert_false(base.set_override("does.not.exist", 1.0))
	assert_push_error("Unknown")
	assert_false(base.set_override("shot_zones.at_rim", 1.0))
	assert_push_error("section")
	assert_false(base.set_override("rating.alpha_off", "not_a_number"))
	assert_push_error("numeric")


func test_match_config_wires_default_and_custom_tuning() -> void:
	var default_mc: MatchConfig = MatchConfig.default_config()
	assert_not_null(default_mc.tuning)
	assert_almost_eq(default_mc.tuning.rating_anchor, 72.0, 0.0001)

	var custom_tuning: SimulationTuningConfig = SimulationTuningConfig.default_config().with_overrides({"home_court.foul_rate_tilt": 0.08})
	var custom_mc: MatchConfig = MatchConfig.with_tuning(custom_tuning)
	assert_almost_eq(float(custom_mc.tuning.get_value("home_court.foul_rate_tilt")), 0.08, 0.0001)
	assert_eq(custom_mc.regulation_periods, 4)
	assert_eq(custom_mc.quarter_length_seconds, 720)
