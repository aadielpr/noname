extends GutTest


# --- CalibrationStats ---

func test_mean_variance_and_std_dev_match_reference_values() -> void:
	var empty: Array[float] = []
	assert_almost_eq(CalibrationStats.mean(empty), 0.0, 0.0001)
	assert_almost_eq(CalibrationStats.variance(empty), 0.0, 0.0001)
	assert_almost_eq(CalibrationStats.std_dev(empty), 0.0, 0.0001)

	var single: Array[float] = [42.0]
	assert_almost_eq(CalibrationStats.mean(single), 42.0, 0.0001)
	assert_almost_eq(CalibrationStats.variance(single, false), 0.0, 0.0001)
	assert_almost_eq(CalibrationStats.variance(single, true), 0.0, 0.0001)

	# Values: [2, 4, 4, 4, 5, 5, 7, 9] -> mean = 5.0, pop var = 4.0, pop sd = 2.0
	# sample var = 32 / 7 = 4.57142857, sample sd = sqrt(32 / 7) = 2.1380899
	var data: Array[float] = [2.0, 4.0, 4.0, 4.0, 5.0, 5.0, 7.0, 9.0]
	assert_almost_eq(CalibrationStats.mean(data), 5.0, 0.0001)
	assert_almost_eq(CalibrationStats.variance(data, false), 4.0, 0.0001)
	assert_almost_eq(CalibrationStats.std_dev(data, false), 2.0, 0.0001)
	assert_almost_eq(CalibrationStats.variance(data, true), 32.0 / 7.0, 0.0001)
	assert_almost_eq(CalibrationStats.std_dev(data, true), sqrt(32.0 / 7.0), 0.0001)


func test_morey_pythagorean_expected_wins_and_rmsd() -> void:
	# Equal PF and PA -> exactly half of games played (41.0 in 82-match season)
	assert_almost_eq(
		CalibrationStats.morey_pythagorean_expected_wins(9000.0, 9000.0, 82, 13.91),
		41.0,
		0.0001
	)

	# Hand-calculated: PF=9500, PA=9000, games=82, exp=13.91
	# ratio = 9500 / 9000 = 1.0555555556
	# ratio^13.91 = 2.121996... -> win_pct = ratio^13.91 / (ratio^13.91 + 1) = 0.679692...
	# expected_wins = 82 * 0.679692... = 55.7347...
	var ratio_pow: float = pow(9500.0 / 9000.0, 13.91)
	var expected_strong: float = 82.0 * ratio_pow / (ratio_pow + 1.0)
	assert_almost_eq(
		CalibrationStats.morey_pythagorean_expected_wins(9500.0, 9000.0, 82, 13.91),
		expected_strong,
		0.0001
	)

	# Edge cases
	assert_almost_eq(CalibrationStats.morey_pythagorean_expected_wins(9000.0, 9000.0, 0), 0.0, 0.0001)
	assert_almost_eq(CalibrationStats.morey_pythagorean_expected_wins(0.0, 9000.0, 82), 0.0, 0.0001)
	assert_almost_eq(CalibrationStats.morey_pythagorean_expected_wins(9000.0, 0.0, 82), 82.0, 0.0001)
	assert_almost_eq(CalibrationStats.morey_pythagorean_expected_wins(0.0, 0.0, 82), 0.0, 0.0001)

	# RMSD: 3 franchises with known errors (+2.0, -2.0, 0.0) -> RMSD = sqrt((4 + 4 + 0) / 3)
	var pf: Array[float] = [9500.0, 9000.0, 8500.0]
	var pa: Array[float] = [9000.0, 9000.0, 9000.0]
	var exp_0: float = CalibrationStats.morey_pythagorean_expected_wins(pf[0], pa[0], 82, 13.91)
	var exp_1: float = CalibrationStats.morey_pythagorean_expected_wins(pf[1], pa[1], 82, 13.91)
	var exp_2: float = CalibrationStats.morey_pythagorean_expected_wins(pf[2], pa[2], 82, 13.91)
	var actual_wins: Array[float] = [exp_0 + 2.0, exp_1 - 2.0, exp_2]
	var expected_rmsd: float = sqrt(8.0 / 3.0)
	assert_almost_eq(
		CalibrationStats.morey_pythagorean_rmsd(actual_wins, pf, pa, 82, 13.91),
		expected_rmsd,
		0.0001
	)


func test_linear_regression_r_squared_and_margin_variance() -> void:
	# Perfect linear relationship y = 2x + 3 -> R^2 = 1.0
	var xs: Array[float] = [12.0, 24.0, 36.0, 46.0]
	var ys_perfect: Array[float] = [27.0, 51.0, 75.0, 95.0]
	assert_almost_eq(CalibrationStats.linear_regression_r_squared(xs, ys_perfect), 1.0, 0.0001)

	# Noisy linear relationship -> 0 < R^2 < 1
	var ys_noisy: Array[float] = [30.0, 55.0, 70.0, 98.0]
	var r2_noisy: float = CalibrationStats.linear_regression_r_squared(xs, ys_noisy)
	assert_gt(r2_noisy, 0.90)
	assert_lt(r2_noisy, 1.0)

	# Constant y edge case -> R^2 = 0.0
	var ys_const: Array[float] = [10.0, 10.0, 10.0, 10.0]
	assert_almost_eq(CalibrationStats.linear_regression_r_squared(xs, ys_const), 0.0, 0.0001)

	# Margin variance growth across quarters: sd = sqrt(t) -> var = t exactly -> R^2 = 1.0
	var q1: Array[float] = [-sqrt(12.0), sqrt(12.0)]
	var half: Array[float] = [-sqrt(24.0), sqrt(24.0)]
	var q3: Array[float] = [-sqrt(36.0), sqrt(36.0)]
	var q4_2m: Array[float] = [-sqrt(46.0), sqrt(46.0)]
	var mv: Dictionary = CalibrationStats.compute_margin_variance_r_squared(q1, half, q3, q4_2m)
	assert_almost_eq(float(mv["var_q1"]), 12.0, 0.0001)
	assert_almost_eq(float(mv["var_half"]), 24.0, 0.0001)
	assert_almost_eq(float(mv["var_q3"]), 36.0, 0.0001)
	assert_almost_eq(float(mv["var_q4_2m"]), 46.0, 0.0001)
	assert_almost_eq(float(mv["r_squared"]), 1.0, 0.0001)


# --- CalibrationReport & SweepReport ---

func test_metric_check_constructors_and_report_pass_fail() -> void:
	var c_pass_range: CalibrationReport.MetricCheck = CalibrationReport.MetricCheck.make_range(
		"A", "ppg", "Points/Franchise", 113.8, 111.0, 116.5, 113.8, "pts"
	)
	assert_true(c_pass_range.passed)
	assert_almost_eq(c_pass_range.delta, 0.0, 0.0001)

	var c_fail_range: CalibrationReport.MetricCheck = CalibrationReport.MetricCheck.make_range(
		"A", "pace", "Possessions/Match", 104.5, 96.0, 102.0, 98.9
	)
	assert_false(c_fail_range.passed)
	assert_almost_eq(c_fail_range.delta, 5.6, 0.0001)

	var c_pass_max: CalibrationReport.MetricCheck = CalibrationReport.MetricCheck.make_max(
		"B", "pyth_rmsd", "Morey Pyth RMSD", 2.9, 3.5, 3.0, "W"
	)
	assert_true(c_pass_max.passed)
	assert_almost_eq(c_pass_max.delta, -0.1, 0.0001)

	var c_fail_min: CalibrationReport.MetricCheck = CalibrationReport.MetricCheck.make_min(
		"C", "margin_var_r2", "Margin Var R^2", 0.88, 0.95
	)
	assert_false(c_fail_min.passed)
	assert_almost_eq(c_fail_min.target, 0.95, 0.0001)
	assert_almost_eq(c_fail_min.delta, -0.07, 0.0001)

	var report := CalibrationReport.new()
	report.mode = "season"
	report.seed_value = 7
	report.seasons = 1
	report.matches_simulated = 1230
	report.elapsed_ms = 420.5
	report.checks = [c_pass_range, c_fail_range, c_pass_max, c_fail_min]
	report.metadata = {"league": "canonical-30"}

	assert_false(report.is_all_passed())
	var failed: Array[CalibrationReport.MetricCheck] = report.failed_checks()
	assert_eq(failed.size(), 2)
	assert_eq(failed[0].key, "pace")
	assert_eq(failed[1].key, "margin_var_r2")

	# All-pass case
	var pass_report := CalibrationReport.new()
	pass_report.checks = [c_pass_range, c_pass_max]
	assert_true(pass_report.is_all_passed())
	assert_eq(pass_report.failed_checks().size(), 0)


func test_calibration_report_formatters_table_json_markdown() -> void:
	var report := CalibrationReport.new()
	report.mode = "mirror"
	report.seed_value = 42
	report.seasons = 0
	report.matches_simulated = 200
	report.elapsed_ms = 125.0
	report.checks = [
		CalibrationReport.MetricCheck.make_range("A", "ppg", "PPG", 114.0, 111.0, 116.5, 113.8),
		CalibrationReport.MetricCheck.make_max("B", "pyth_rmsd", "Pyth RMSD", 3.1, 3.5),
		CalibrationReport.MetricCheck.make_min("C", "margin_r2", "Margin R^2", 0.97, 0.95),
	]

	var table_out: String = report.format("table")
	assert_true(table_out.contains("Tier"))
	assert_true(table_out.contains("PPG"))
	assert_true(table_out.contains("PASS"))
	assert_true(table_out.contains("3/3"))

	var json_out: String = report.format("json")
	var parsed: Variant = JSON.parse_string(json_out)
	assert_typeof(parsed, TYPE_DICTIONARY)
	var d: Dictionary = parsed
	assert_eq(d["mode"], "mirror")
	assert_eq(int(d["seed"]), 42)
	assert_eq(int(d["matches_simulated"]), 200)
	assert_true(bool(d["passed"]))
	assert_eq((d["checks"] as Array).size(), 3)

	var md_out: String = report.format("md")
	assert_true(md_out.contains("# Calibration Report"))
	assert_true(md_out.contains("| Tier | Metric | Actual | Target | Band | Delta | Status |"))
	assert_true(md_out.contains("| A | PPG |"))
	assert_true(md_out.contains("PASS"))


func test_sweep_report_1d_and_2d_formatting() -> void:
	# 1D sweep
	var sweep_1d := CalibrationReport.SweepReport.new()
	sweep_1d.mode = "mirror"
	sweep_1d.seed_value = 1
	sweep_1d.seasons = 1
	sweep_1d.param1_key = "rating.alpha_off"
	sweep_1d.elapsed_ms = 310.0

	var p1 := CalibrationReport.SweepPoint.new()
	p1.param1_value = 0.020
	p1.passed = false
	p1.total_checks = 4
	p1.failed_count = 1
	p1.metrics = {"ppg": 110.2, "pace": 99.1}
	p1.failed_keys = ["ppg"]

	var p2 := CalibrationReport.SweepPoint.new()
	p2.param1_value = 0.024
	p2.passed = true
	p2.total_checks = 4
	p2.failed_count = 0
	p2.metrics = {"ppg": 113.8, "pace": 98.9}

	sweep_1d.points = [p1, p2]
	assert_false(sweep_1d.is_2d())
	assert_true(sweep_1d.has_passing_point())

	var t1: String = sweep_1d.format("table")
	assert_true(t1.contains("rating.alpha_off"))
	assert_true(t1.contains("PASS"))
	assert_true(t1.contains("FAIL"))

	var j1: Variant = JSON.parse_string(sweep_1d.format("json"))
	assert_typeof(j1, TYPE_DICTIONARY)
	assert_eq((j1 as Dictionary)["param1_key"], "rating.alpha_off")
	assert_true(bool((j1 as Dictionary)["has_passing_point"]))

	var m1: String = sweep_1d.format("md")
	assert_true(m1.contains("| rating.alpha_off |"))

	# 2D sweep
	var sweep_2d := CalibrationReport.SweepReport.new()
	sweep_2d.mode = "mirror"
	sweep_2d.seed_value = 1
	sweep_2d.param1_key = "rating.alpha_off"
	sweep_2d.param2_key = "rating.alpha_def"

	var p2d := CalibrationReport.SweepPoint.new()
	p2d.param1_value = 0.024
	p2d.has_param2 = true
	p2d.param2_value = 0.015
	p2d.passed = false
	p2d.total_checks = 4
	p2d.failed_count = 2
	p2d.metrics = {"ppg": 112.0}
	sweep_2d.points = [p2d]

	assert_true(sweep_2d.is_2d())
	assert_false(sweep_2d.has_passing_point())
	var t2: String = sweep_2d.format("table")
	assert_true(t2.contains("rating.alpha_off"))
	assert_true(t2.contains("rating.alpha_def"))
	var m2: String = sweep_2d.format("md")
	assert_true(m2.contains("| rating.alpha_off | rating.alpha_def |"))
	var j2: Variant = JSON.parse_string(sweep_2d.format("json"))
	assert_typeof(j2, TYPE_DICTIONARY)
	assert_eq((j2 as Dictionary)["param2_key"], "rating.alpha_def")


# --- CalibrationCliArgs ---

func test_cli_args_smoke_backward_compatibility() -> void:
	var default_args: CalibrationCliArgs = CalibrationCliArgs.parse(PackedStringArray([]))
	assert_true(default_args.is_valid())
	assert_eq(default_args.command, "smoke")
	assert_eq(default_args.matches, 50)
	assert_eq(default_args.seed_value, 1)

	var smoke_args: CalibrationCliArgs = CalibrationCliArgs.parse(PackedStringArray(["--matches", "25", "--seed", "99"]))
	assert_true(smoke_args.is_valid())
	assert_eq(smoke_args.command, "smoke")
	assert_eq(smoke_args.matches, 25)
	assert_eq(smoke_args.seed_value, 99)


func test_cli_args_calibrate_parsing_and_defaults() -> void:
	var cal_default: CalibrationCliArgs = CalibrationCliArgs.parse(PackedStringArray(["calibrate"]))
	assert_true(cal_default.is_valid())
	assert_eq(cal_default.command, "calibrate")
	assert_eq(cal_default.mode, "mirror")
	assert_eq(cal_default.seasons, 1)
	assert_eq(cal_default.matches, 0)
	assert_eq(cal_default.seed_value, 1)
	assert_eq(cal_default.output_format, "table")

	# Deep mode defaults to 3 seasons when --seasons is omitted
	var cal_deep: CalibrationCliArgs = CalibrationCliArgs.parse(PackedStringArray(["calibrate", "--mode", "deep"]))
	assert_true(cal_deep.is_valid())
	assert_eq(cal_deep.mode, "deep")
	assert_eq(cal_deep.seasons, 3)

	var cal_full: CalibrationCliArgs = CalibrationCliArgs.parse(PackedStringArray([
		"calibrate", "--mode", "season", "--seasons", "2", "--matches", "100",
		"--seed", "77", "--config", "tuning.json", "--format", "json"
	]))
	assert_true(cal_full.is_valid())
	assert_eq(cal_full.mode, "season")
	assert_eq(cal_full.seasons, 2)
	assert_eq(cal_full.matches, 100)
	assert_eq(cal_full.seed_value, 77)
	assert_eq(cal_full.config_path, "tuning.json")
	assert_eq(cal_full.output_format, "json")


func test_cli_args_sweep_1d_and_2d_and_grid_builder() -> void:
	var sw1: CalibrationCliArgs = CalibrationCliArgs.parse(PackedStringArray([
		"sweep", "--param", "rating.alpha_off", "--from", "0.018", "--to", "0.030", "--step", "0.004",
		"--mode", "mirror", "--seed", "5", "--format", "md"
	]))
	assert_true(sw1.is_valid())
	assert_eq(sw1.command, "sweep")
	assert_eq(sw1.param1, "rating.alpha_off")
	assert_almost_eq(sw1.from1, 0.018, 0.0001)
	assert_almost_eq(sw1.to1, 0.030, 0.0001)
	assert_almost_eq(sw1.step1, 0.004, 0.0001)
	assert_false(sw1.has_param2)
	assert_eq(sw1.output_format, "md")

	var sw2: CalibrationCliArgs = CalibrationCliArgs.parse(PackedStringArray([
		"sweep", "--param", "rating.alpha_off", "--from", "0.020", "--to", "0.028", "--step", "0.004",
		"--param2", "rating.alpha_def", "--from2", "0.012", "--to2", "0.018", "--step2", "0.003"
	]))
	assert_true(sw2.is_valid())
	assert_true(sw2.has_param2)
	assert_eq(sw2.param2, "rating.alpha_def")
	assert_almost_eq(sw2.from2, 0.012, 0.0001)
	assert_almost_eq(sw2.to2, 0.018, 0.0001)
	assert_almost_eq(sw2.step2, 0.003, 0.0001)

	# Floating-point grid builder (lives in core CalibrationRunner)
	var vals: Array[float] = CalibrationRunner.build_sweep_values(0.0, 0.3, 0.1)
	assert_eq(vals.size(), 4)
	assert_almost_eq(vals[0], 0.0, 0.0001)
	assert_almost_eq(vals[1], 0.1, 0.0001)
	assert_almost_eq(vals[2], 0.2, 0.0001)
	assert_almost_eq(vals[3], 0.3, 0.0001)

	var invalid_vals: Array[float] = CalibrationRunner.build_sweep_values(1.0, 0.5, 0.1)
	assert_eq(invalid_vals.size(), 0)
	var zero_step: Array[float] = CalibrationRunner.build_sweep_values(0.0, 1.0, 0.0)
	assert_eq(zero_step.size(), 0)


func test_cli_args_rejects_invalid_inputs() -> void:
	assert_false(CalibrationCliArgs.parse(PackedStringArray(["bogus"])).is_valid())
	assert_false(CalibrationCliArgs.parse(PackedStringArray(["calibrate", "--mode", "invalid"])).is_valid())
	assert_false(CalibrationCliArgs.parse(PackedStringArray(["calibrate", "--format", "xml"])).is_valid())
	assert_false(CalibrationCliArgs.parse(PackedStringArray(["calibrate", "--unknown"])).is_valid())
	assert_false(CalibrationCliArgs.parse(PackedStringArray(["calibrate", "--seasons", "0"])).is_valid())
	assert_false(CalibrationCliArgs.parse(PackedStringArray(["sweep", "--from", "0.1", "--to", "0.5", "--step", "0.1"])).is_valid())
	assert_false(CalibrationCliArgs.parse(PackedStringArray(["sweep", "--param", "k", "--from", "0.5", "--to", "0.1", "--step", "0.1"])).is_valid())
	assert_false(CalibrationCliArgs.parse(PackedStringArray(["sweep", "--param", "k", "--from", "0.1", "--to", "0.5", "--step", "0.0"])).is_valid())
	assert_false(CalibrationCliArgs.parse(PackedStringArray(["sweep", "--param", "k", "--from", "0.1", "--to", "0.5", "--step", "0.1", "--param2", "k2"])).is_valid())
	assert_false(CalibrationCliArgs.parse(PackedStringArray(["sweep", "--param", "k", "--from", "0.1", "--to", "0.5", "--step", "0.1", "--mode", "deep"])).is_valid())
