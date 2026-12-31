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


func test_typed_cached_sections_match_defaults_and_rebuild_on_overrides() -> void:
	var cfg: SimulationTuningConfig = SimulationTuningConfig.default_config()
	assert_not_null(cfg.rating)
	assert_almost_eq(cfg.rating.anchor, 72.0, 0.0001)
	assert_almost_eq(cfg.clamps.shot_prob_min, 0.05, 0.0001)
	assert_almost_eq(cfg.clamps.shot_prob_max, 0.92, 0.0001)
	assert_almost_eq(cfg.shot_zones.for_zone(ShotZone.Zone.AT_RIM).base_fg_pct, 0.633, 0.0001)
	assert_almost_eq(cfg.shot_zones.for_zone(ShotZone.Zone.ABOVE_BREAK_3).frequency, 0.305, 0.0001)
	assert_almost_eq(cfg.openness.delta_z_for(ShotQuality.Tier.VERY_TIGHT), -0.24, 0.0001)
	assert_almost_eq(cfg.openness.delta_z_for(ShotQuality.Tier.WIDE_OPEN), 0.31, 0.0001)
	assert_almost_eq(cfg.creation.catch_and_shoot_delta_z, 0.19, 0.0001)
	assert_almost_eq(cfg.shot_clock.violation_24s_base_rate, 0.008, 0.0001)
	assert_almost_eq(cfg.possession_rates.free_throw_base_pct, 0.780, 0.0001)
	assert_almost_eq(cfg.usage.power_law_exponent, 1.28, 0.0001)
	assert_almost_eq(cfg.fatigue.drain_per_minute, 0.0275, 0.0001)
	assert_eq(cfg.rhythm.hot_streak_makes, 3)
	assert_eq(cfg.rhythm.cold_streak_misses, 4)
	assert_almost_eq(cfg.home_court.shooting_delta_z, 0.039, 0.0001)
	assert_almost_eq(cfg.timeout.ato_delta_z, 0.08, 0.0001)
	assert_almost_eq(cfg.injuries.play_hurt_aggravation_base_rate, 0.12, 0.0001)
	assert_almost_eq(cfg.traits.lockdown_defender_delta_z, -0.26, 0.0001)
	assert_almost_eq(cfg.tactics.offensive_schemes.pace_and_space.openness_shift, 0.28, 0.0001)
	assert_almost_eq(cfg.tactics.defensive_schemes.blitz_trap.steal_mult, 1.35, 0.0001)
	assert_almost_eq(cfg.tactics.dials.go_to_primary_usage_multiplier, 1.15, 0.0001)
	assert_almost_eq(cfg.tactics.targeting.double_team_usage_mult, 0.65, 0.0001)
	assert_eq(cfg.tactics.endgame.bleed_clock_min_seconds, 18)
	assert_eq(cfg.auto_coach.manual_lock_seconds, 210)

	# Repeated reads return the same cached section instances
	var cached_tactics: SimulationTuningConfig.TacticsSection = cfg.tactics
	var cached_zones: SimulationTuningConfig.ShotZonesSection = cfg.shot_zones
	assert_same(cached_tactics, cfg.tactics)
	assert_same(cached_zones, cfg.shot_zones)

	# from_json / from_dict / with_overrides / set_override / apply_overrides keep cache in sync
	var overridden: SimulationTuningConfig = cfg.with_overrides({
		"shot_zones.corner_3.base_fg_pct": 0.415,
		"openness.wide_open_delta_z": 0.35,
		"tactics.defensive_schemes.blitz_trap.steal_mult": 1.42,
		"tactics.endgame.foul_up_three_max_clock_seconds": 12,
		"auto_coach.run_timeout_threshold": 10,
	})
	assert_not_null(overridden)
	assert_almost_eq(overridden.shot_zones.corner_3.base_fg_pct, 0.415, 0.0001)
	assert_almost_eq(overridden.shot_zones.for_zone(ShotZone.Zone.CORNER_3).base_fg_pct, 0.415, 0.0001)
	assert_almost_eq(overridden.openness.delta_z_for(ShotQuality.Tier.WIDE_OPEN), 0.35, 0.0001)
	assert_almost_eq(overridden.tactics.defensive_schemes.blitz_trap.steal_mult, 1.42, 0.0001)
	assert_eq(overridden.tactics.endgame.foul_up_three_max_clock_seconds, 12)
	assert_eq(overridden.auto_coach.run_timeout_threshold, 10)
	assert_almost_eq(cfg.shot_zones.corner_3.base_fg_pct, 0.392, 0.0001)

	assert_true(overridden.set_override("fatigue.flat_threshold", 0.70))
	assert_almost_eq(overridden.fatigue.flat_threshold, 0.70, 0.0001)

	assert_true(overridden.apply_overrides({"rhythm.hot_streak_makes": 4, "home_court.foul_rate_tilt": 0.06}))
	assert_eq(overridden.rhythm.hot_streak_makes, 4)
	assert_almost_eq(overridden.home_court.foul_rate_tilt, 0.06, 0.0001)

	var from_d: SimulationTuningConfig = SimulationTuningConfig.from_dict(overridden.to_dict())
	assert_not_null(from_d)
	assert_eq(from_d.rhythm.hot_streak_makes, 4)
	assert_almost_eq(from_d.home_court.foul_rate_tilt, 0.06, 0.0001)

	var round_tripped: SimulationTuningConfig = SimulationTuningConfig.from_json(overridden.to_json())
	assert_not_null(round_tripped)
	assert_almost_eq(round_tripped.fatigue.flat_threshold, 0.70, 0.0001)
	assert_eq(round_tripped.auto_coach.run_timeout_threshold, 10)
	assert_true(overridden.equals(round_tripped))
