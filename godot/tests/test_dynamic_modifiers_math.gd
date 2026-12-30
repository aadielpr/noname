extends GutTest


func test_convex_fatigue_curve_is_flat_above_75_and_convex_below() -> void:
	var tuning: SimulationTuningConfig = SimulationTuningConfig.default_config()

	assert_almost_eq(PossessionMath.compute_fatigue_delta_z(1.0, tuning), 0.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_fatigue_delta_z(0.75, tuning), 0.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_fatigue_closeout_penalty(1.0, tuning), 0.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_fatigue_closeout_penalty(0.75, tuning), 0.0, 0.0001)

	var d60: float = PossessionMath.compute_fatigue_delta_z(0.60, tuning)
	var d45: float = PossessionMath.compute_fatigue_delta_z(0.45, tuning)
	var d30: float = PossessionMath.compute_fatigue_delta_z(0.30, tuning)
	var d00: float = PossessionMath.compute_fatigue_delta_z(0.0, tuning)
	assert_lt(d60, 0.0)
	assert_lt(d45, d60)
	assert_lt(d30, d45)
	assert_lt(d45 - d60, d60) # strictly convex
	assert_almost_eq(d30, -0.22, 0.0001)
	assert_almost_eq(d00, -0.22, 0.0001)

	var c60: float = PossessionMath.compute_fatigue_closeout_penalty(0.60, tuning)
	var c30: float = PossessionMath.compute_fatigue_closeout_penalty(0.30, tuning)
	assert_gt(c60, 0.0)
	assert_almost_eq(c30, 6.0, 0.0001)


func test_energy_drain_scales_with_stamina_ironman_and_b2b() -> void:
	var tuning: SimulationTuningConfig = SimulationTuningConfig.default_config()

	var base_drain: float = PossessionMath.compute_energy_drain(60, 72.0, false, false, tuning)
	var high_stam: float = PossessionMath.compute_energy_drain(60, 90.0, false, false, tuning)
	var ironman_drain: float = PossessionMath.compute_energy_drain(60, 72.0, true, false, tuning)
	var b2b_drain: float = PossessionMath.compute_energy_drain(60, 72.0, false, true, tuning)

	assert_lt(high_stam, base_drain)
	assert_almost_eq(ironman_drain / base_drain, 0.75, 0.0001)
	assert_gt(b2b_drain, base_drain)

	var base_rec: float = PossessionMath.compute_bench_recovery(60, 72.0, tuning)
	var high_rec: float = PossessionMath.compute_bench_recovery(60, 90.0, tuning)
	assert_gt(high_rec, base_rec)
	assert_gt(base_rec, base_drain)


func test_streak_bounds_and_match_form_distribution() -> void:
	var tuning: SimulationTuningConfig = SimulationTuningConfig.default_config()

	assert_almost_eq(PossessionMath.compute_streak_delta_z(0, 0, tuning), 0.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_streak_delta_z(2, 0, tuning), 0.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_streak_delta_z(3, 0, tuning), 0.07, 0.0001)
	assert_almost_eq(PossessionMath.compute_streak_delta_z(8, 0, tuning), 0.07, 0.0001)
	assert_almost_eq(PossessionMath.compute_streak_delta_z(0, 3, tuning), 0.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_streak_delta_z(0, 4, tuning), -0.05, 0.0001)
	assert_almost_eq(PossessionMath.compute_streak_delta_z(0, 10, tuning), -0.05, 0.0001)

	var sigma_cfg: float = float(tuning.get_value("rhythm.match_form_sigma"))
	var clamp_bound: float = 3.0 * sigma_cfg + 0.0001
	var rng := Xoshiro256PlusPlus.new(2026)
	var sum: float = 0.0
	var sq_sum: float = 0.0
	var n: int = 500
	for _i in range(n):
		var v: float = PossessionMath.sample_match_form_delta_z(rng, tuning)
		assert_between(v, -clamp_bound, clamp_bound)
		sum += v
		sq_sum += v * v
	var mean: float = sum / float(n)
	var std: float = sqrt((sq_sum / float(n)) - (mean * mean))
	assert_between(mean, -0.015, 0.015)
	assert_between(std, sigma_cfg * 0.75, sigma_cfg * 1.25)


func test_injury_probabilities_scale_with_durability_fatigue_b2b_and_ironman() -> void:
	var tuning: SimulationTuningConfig = SimulationTuningConfig.default_config()

	var p_base: float = PossessionMath.compute_acute_injury_probability(60, 72.0, 1.0, false, false, false, tuning)
	var p_fragile: float = PossessionMath.compute_acute_injury_probability(60, 50.0, 1.0, false, false, false, tuning)
	var p_tired: float = PossessionMath.compute_acute_injury_probability(60, 72.0, 0.40, false, false, false, tuning)
	var p_b2b: float = PossessionMath.compute_acute_injury_probability(60, 72.0, 1.0, true, false, false, tuning)
	var p_b2b_iron: float = PossessionMath.compute_acute_injury_probability(60, 72.0, 1.0, true, true, false, tuning)
	var p_hurt: float = PossessionMath.compute_acute_injury_probability(60, 72.0, 1.0, false, false, true, tuning)

	assert_gt(p_fragile, p_base)
	assert_gt(p_tired, p_base)
	assert_gt(p_b2b, p_base)
	assert_almost_eq(p_b2b_iron / p_b2b, 0.60, 0.0001)
	assert_gt(p_hurt, p_base)

	assert_almost_eq(PossessionMath.compute_play_hurt_aggravation_probability(0, 72.0, false, false, tuning), 0.0, 0.0001)
	var agg_base: float = PossessionMath.compute_play_hurt_aggravation_probability(1800, 72.0, false, false, tuning)
	var agg_long_fragile: float = PossessionMath.compute_play_hurt_aggravation_probability(2400, 55.0, false, false, tuning)
	var agg_b2b: float = PossessionMath.compute_play_hurt_aggravation_probability(1800, 72.0, true, false, tuning)
	var agg_b2b_iron: float = PossessionMath.compute_play_hurt_aggravation_probability(1800, 72.0, true, true, tuning)
	assert_almost_eq(agg_base, 0.12, 0.0001)
	assert_gt(agg_long_fragile, agg_base)
	assert_gt(agg_b2b, agg_base)
	assert_almost_eq(agg_b2b_iron / agg_b2b, 0.60, 0.0001)


func test_timeout_budget_enforces_full_nba_caps_and_ot_reset() -> void:
	var b: TimeoutBudget = TimeoutBudget.create(7)
	assert_true(b.can_call(1, 4, 500))
	assert_true(b.equals(TimeoutBudget.new(7, 0, 7, 0, 0, 4, 2)))

	# Spend 3 timeouts before Q4
	for _i in range(3):
		b = b.consume_for_context(2, 4, 400)
	assert_eq(b.remaining, 4)
	assert_eq(b.used_in_q4, 0)

	# Spend 2 in Q4 before final 3:00
	b = b.consume_for_context(4, 4, 500)
	b = b.consume_for_context(4, 4, 300)
	assert_eq(b.used_in_q4, 2)
	assert_eq(b.used_in_final_3min, 0)

	# Spend 2 in final 3:00 -> hits both Q4 (4) and final 3:00 (2) caps
	b = b.consume_for_context(4, 4, 150)
	b = b.consume_for_context(4, 4, 60)
	assert_eq(b.used_in_q4, 4)
	assert_eq(b.used_in_final_3min, 2)
	assert_eq(b.remaining, 0)

	# Test final 3:00 cap independently (with remaining timeouts available)
	var b3: TimeoutBudget = TimeoutBudget.create(7)
	b3 = b3.consume_for_context(4, 4, 180)
	b3 = b3.consume_for_context(4, 4, 90)
	assert_false(b3.can_call(4, 4, 30))
	assert_true(b3.rejection_reason(4, 4, 30).contains("final 3:00"))

	# Test Q4 cap independently (before final 3:00)
	var b4: TimeoutBudget = TimeoutBudget.create(7)
	for _i in range(4):
		b4 = b4.consume_for_context(4, 4, 400)
	assert_false(b4.can_call(4, 4, 300))
	assert_true(b4.rejection_reason(4, 4, 300).contains("Q4"))

	# Grant OT timeouts -> resets used_in_final_3min to 0 while keeping total remaining accurate
	var bot: TimeoutBudget = b3.grant_additional(2)
	assert_eq(bot.remaining, 7)
	assert_eq(bot.used_in_final_3min, 0)
	assert_true(bot.can_call(5, 4, 120))
