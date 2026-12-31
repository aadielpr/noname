extends GutTest


func _find_check(report: CalibrationReport, key: String) -> CalibrationReport.MetricCheck:
	for check in report.checks:
		if check.key == key:
			return check
	return null


func _collect_tiers(report: CalibrationReport) -> Dictionary:
	var tiers: Dictionary = {}
	for check in report.checks:
		tiers[check.tier] = int(tiers.get(check.tier, 0)) + 1
	return tiers


func test_mirror_mode_emits_tier_a_and_tier_c_deterministically_and_formats() -> void:
	var report_a: CalibrationReport = CalibrationRunner.run_calibrate(CalibrationRunner.CalibrationRequest.make("mirror", null, 1, 17, 4))
	var report_b: CalibrationReport = CalibrationRunner.run_calibrate(CalibrationRunner.CalibrationRequest.make("mirror", null, 1, 17, 4))

	assert_eq(report_a.mode, "mirror")
	assert_eq(report_a.seed_value, 17)
	assert_eq(report_a.matches_simulated, 4)
	assert_eq(report_a.checks.size(), report_b.checks.size())

	var tiers: Dictionary = _collect_tiers(report_a)
	assert_true(tiers.has("A"), "mirror mode must include Tier A checks")
	assert_true(tiers.has("C"), "mirror mode must include Tier C checks")
	assert_false(tiers.has("B"), "mirror mode should not include Tier B checks")
	assert_false(tiers.has("D"), "mirror mode should not include Tier D checks")

	var expected_tier_a: Array[String] = [
		"franchise_ppg",
		"pace",
		"offensive_rating",
		"fga_per_match",
		"three_point_attempt_rate",
		"three_point_pct",
		"two_point_pct",
		"efg_pct",
		"ft_pct",
		"fta_per_match",
		"orb_pct",
		"tov_pct",
		"assisted_fg_pct",
		"steals_per_match",
		"blocks_per_match",
		"personal_fouls_per_match",
		"home_win_pct",
		"ot_rate",
	]
	for key in expected_tier_a:
		var check_a: CalibrationReport.MetricCheck = _find_check(report_a, key)
		var check_b: CalibrationReport.MetricCheck = _find_check(report_b, key)
		assert_not_null(check_a, "Missing Tier A check '%s'" % key)
		if check_a != null and check_b != null:
			assert_false(is_nan(check_a.actual), "Tier A check '%s' is NaN" % key)
			assert_almost_eq(check_a.actual, check_b.actual, 0.0001, "Determinism mismatch for '%s'" % key)

	var expected_tier_c: Array[String] = [
		"margin_variance_r_squared",
		"lead_changes_per_match",
		"ties_per_match",
		"rubber_banding_q4_efg_gap",
	]
	for key in expected_tier_c:
		var check_a: CalibrationReport.MetricCheck = _find_check(report_a, key)
		var check_b: CalibrationReport.MetricCheck = _find_check(report_b, key)
		assert_not_null(check_a, "Missing Tier C check '%s'" % key)
		if check_a != null and check_b != null:
			assert_false(is_nan(check_a.actual), "Tier C check '%s' is NaN" % key)
			assert_almost_eq(check_a.actual, check_b.actual, 0.0001, "Determinism mismatch for '%s'" % key)

	var table_str: String = report_a.format("table")
	assert_true(table_str.contains("Calibration Report"))
	assert_true(table_str.contains("Franchise PPG"))

	var json_str: String = report_a.format("json")
	var parsed: Variant = JSON.parse_string(json_str)
	assert_true(parsed is Dictionary, "JSON output must parse to Dictionary")
	if parsed is Dictionary:
		assert_eq(str(parsed["mode"]), "mirror")
		assert_eq(int(parsed["matches_simulated"]), 4)
		assert_eq((parsed["checks"] as Array).size(), report_a.checks.size())

	var md_str: String = report_a.format("md")
	assert_true(md_str.contains("# Calibration Report"))
	assert_true(md_str.contains("| Tier | Metric |"))


func test_season_mode_emits_tier_a_b_c_with_matches_override() -> void:
	var report: CalibrationReport = CalibrationRunner.run_calibrate(CalibrationRunner.CalibrationRequest.make("season", null, 1, 7, 8))

	assert_eq(report.mode, "season")
	assert_eq(report.seasons, 1)
	assert_eq(report.matches_simulated, 8)

	var tiers: Dictionary = _collect_tiers(report)
	assert_true(tiers.has("A"))
	assert_true(tiers.has("B"))
	assert_true(tiers.has("C"))
	assert_false(tiers.has("D"))

	var expected_tier_b: Array[String] = [
		"avg_winning_margin",
		"margin_std_dev",
		"blowout_20_plus_pct",
		"clutch_5_or_less_pct",
		"matches_50_plus_per_season",
		"matches_40_plus_per_season",
		"scoring_leader_ppg",
		"scoring_leader_usage_pct",
		"rebound_leader_rpg",
		"assist_leader_apg",
		"starter_mpg",
		"main_bench_mpg",
		"top_franchise_wins",
		"bottom_franchise_wins",
		"league_win_std_dev",
		"morey_pythagorean_rmsd",
	]
	for key in expected_tier_b:
		var check: CalibrationReport.MetricCheck = _find_check(report, key)
		assert_not_null(check, "Missing Tier B check '%s'" % key)
		if check != null:
			assert_false(is_nan(check.actual), "Tier B check '%s' is NaN" % key)

	var r2_check: CalibrationReport.MetricCheck = _find_check(report, "margin_variance_r_squared")
	assert_not_null(r2_check)
	if r2_check != null:
		assert_gte(r2_check.actual, 0.0)
		assert_lte(r2_check.actual, 1.0)


func test_tactics_mode_emits_all_tier_d_checks() -> void:
	var report: CalibrationReport = CalibrationRunner.run_calibrate(CalibrationRunner.CalibrationRequest.make("tactics", null, 1, 3, 2))

	assert_eq(report.mode, "tactics")
	assert_gt(report.matches_simulated, 0)

	var tiers: Dictionary = _collect_tiers(report)
	assert_true(tiers.has("D"))
	assert_false(tiers.has("A"))
	assert_false(tiers.has("B"))
	assert_false(tiers.has("C"))

	var expected_tier_d: Array[String] = [
		"contender_vs_rebuilder_win_pct",
		"contender_vs_rebuilder_net_ppg",
		"mvp_vs_mirror_win_pct",
		"mvp_vs_mirror_net_ppg",
		"counter_scheme_net_gain",
		"counter_scheme_underdog_win_pct",
		"five_out_vs_pack_net_ppg",
		"five_out_vs_pack_tpar_delta",
		"pack_paint_vs_post_rim_cut",
		"pack_paint_vs_post_net_gain",
		"blitz_vs_iso_live_tov_gain",
		"blitz_vs_iso_star_suppression",
		"blitz_high_pass_corner3_delta",
		"fast_vs_slow_pace_shift",
		"crash_glass_orb_delta",
		"crash_glass_transition_conceded",
		"zero_sub_net_loss",
		"ironman_energy_advantage",
		"play_hurt_fg_drop",
		"lockdown_vs_shot_creator_efg_cut",
	]
	for key in expected_tier_d:
		var check: CalibrationReport.MetricCheck = _find_check(report, key)
		assert_not_null(check, "Missing Tier D check '%s'" % key)
		if check != null:
			assert_false(is_nan(check.actual), "Tier D check '%s' is NaN" % key)


func test_deep_mode_combines_all_four_tiers() -> void:
	var report: CalibrationReport = CalibrationRunner.run_calibrate(CalibrationRunner.CalibrationRequest.make("deep", null, 1, 5, 1))

	assert_eq(report.mode, "deep")
	var tiers: Dictionary = _collect_tiers(report)
	assert_true(tiers.has("A"), "deep mode must include Tier A")
	assert_true(tiers.has("B"), "deep mode must include Tier B")
	assert_true(tiers.has("C"), "deep mode must include Tier C")
	assert_true(tiers.has("D"), "deep mode must include Tier D")


func test_sweep_1d_and_2d_and_rejects_unknown_key() -> void:
	var args_1d: CalibrationCliArgs = CalibrationCliArgs.parse(PackedStringArray([
		"sweep",
		"--param", "rating.alpha_off",
		"--from", "0.020",
		"--to", "0.024",
		"--step", "0.004",
		"--mode", "mirror",
		"--matches", "2",
		"--seed", "1",
	]))
	assert_true(args_1d.is_valid())
	var sweep_1d: CalibrationReport.SweepReport = CalibrationRunner.run_sweep(args_1d.to_sweep_request())
	assert_false(sweep_1d.is_2d())
	assert_eq(sweep_1d.points.size(), 2)
	assert_almost_eq(sweep_1d.points[0].param1_value, 0.020, 0.0001)
	assert_almost_eq(sweep_1d.points[1].param1_value, 0.024, 0.0001)
	assert_true(sweep_1d.points[0].metrics.has("ppg"))
	assert_true(sweep_1d.points[0].metrics.has("pace"))
	assert_true(sweep_1d.format("table").contains("rating.alpha_off"))
	assert_true(JSON.parse_string(sweep_1d.format("json")) is Dictionary)

	var args_2d: CalibrationCliArgs = CalibrationCliArgs.parse(PackedStringArray([
		"sweep",
		"--param", "rating.alpha_off",
		"--from", "0.020",
		"--to", "0.024",
		"--step", "0.004",
		"--param2", "rating.alpha_def",
		"--from2", "0.020",
		"--to2", "0.024",
		"--step2", "0.004",
		"--mode", "mirror",
		"--matches", "2",
		"--seed", "1",
	]))
	assert_true(args_2d.is_valid())
	var sweep_2d: CalibrationReport.SweepReport = CalibrationRunner.run_sweep(args_2d.to_sweep_request())
	assert_true(sweep_2d.is_2d())
	assert_eq(sweep_2d.points.size(), 4)
	assert_true(sweep_2d.points[0].has_param2)

	var args_bad: CalibrationCliArgs = CalibrationCliArgs.parse(PackedStringArray([
		"sweep",
		"--param", "does.not.exist",
		"--from", "0.1",
		"--to", "0.2",
		"--step", "0.1",
		"--mode", "mirror",
		"--matches", "2",
	]))
	assert_true(args_bad.is_valid())
	var sweep_bad: CalibrationReport.SweepReport = CalibrationRunner.run_sweep(args_bad.to_sweep_request())
	assert_eq(sweep_bad.points.size(), 0)
	assert_true(sweep_bad.metadata.has("error"))


func test_run_smoke_is_deterministic() -> void:
	var result_a: CalibrationRunner.SmokeResult = CalibrationRunner.run_smoke(2, 1)
	var result_b: CalibrationRunner.SmokeResult = CalibrationRunner.run_smoke(2, 1)
	assert_true(result_a.is_passed())
	assert_eq(result_a.matches, 2)
	assert_eq(result_a.start_seed, 1)
	assert_eq(result_a.total_points, result_b.total_points)
	assert_eq(result_a.total_possessions, result_b.total_possessions)
	assert_eq(result_a.total_fga, result_b.total_fga)


func test_cli_runner_executes_with_config_json_and_report_formats() -> void:
	var cfg_path: String = OS.get_user_data_dir().path_join("test_cli_tuning_override.json")
	var custom_tuning: SimulationTuningConfig = SimulationTuningConfig.default_config().with_overrides({"rating.alpha_off": 0.025})
	var file: FileAccess = FileAccess.open(cfg_path, FileAccess.WRITE)
	assert_not_null(file, "Must be able to write temporary tuning JSON")
	if file != null:
		file.store_string(custom_tuning.to_json())
		file.close()

	var godot_bin: String = OS.get_executable_path()
	var project_dir: String = ProjectSettings.globalize_path("res://")
	var out_json: Array = []
	var exit_json: int = OS.execute(
		godot_bin,
		PackedStringArray([
			"--headless", "--path", project_dir,
			"-s", "res://scripts/cli/cli_runner.gd",
			"--", "calibrate", "--mode", "mirror", "--matches", "2", "--seed", "1",
			"--config", cfg_path, "--format", "json"
		]),
		out_json,
		true
	)
	assert_true(exit_json == 0 or exit_json == 1, "CLI calibrate must exit 0 or 1 (got %d)" % exit_json)
	var joined: String = "\n".join(out_json)
	var brace_idx: int = joined.find("{")
	assert_gte(brace_idx, 0, "CLI JSON output must contain a JSON object")
	if brace_idx >= 0:
		var parsed: Variant = JSON.parse_string(joined.substr(brace_idx))
		assert_true(parsed is Dictionary, "CLI JSON output must parse cleanly")
		if parsed is Dictionary:
			assert_eq(str(parsed["mode"]), "mirror")
			assert_eq(int(parsed["matches_simulated"]), 2)

	DirAccess.remove_absolute(cfg_path)
