extends SceneTree


func _init() -> void:
	var parsed: CalibrationCliArgs = CalibrationCliArgs.parse(OS.get_cmdline_user_args())
	if not parsed.is_valid():
		printerr("CLI argument error: %s" % parsed.error)
		quit(1)
		return

	match parsed.command:
		"smoke":
			_run_smoke(parsed.matches, parsed.seed_value)
		"calibrate":
			_run_calibrate(parsed)
		"sweep":
			_run_sweep(parsed)
		_:
			printerr("Unsupported command: '%s'" % parsed.command)
			quit(1)


func _load_tuning_config(config_path: String) -> SimulationTuningConfig:
	if config_path.is_empty():
		return SimulationTuningConfig.default_config()
	if not FileAccess.file_exists(config_path):
		printerr("Config file not found: '%s'" % config_path)
		return null
	var json_text: String = FileAccess.get_file_as_string(config_path)
	if json_text.is_empty():
		printerr("Config file is empty or unreadable: '%s'" % config_path)
		return null
	var tuning: SimulationTuningConfig = SimulationTuningConfig.from_json(json_text)
	if tuning == null:
		printerr("Failed to parse SimulationTuningConfig JSON from '%s'" % config_path)
		return null
	return tuning


func _run_calibrate(parsed: CalibrationCliArgs) -> void:
	var tuning: SimulationTuningConfig = _load_tuning_config(parsed.config_path)
	if tuning == null:
		quit(1)
		return

	var report: CalibrationReport = CalibrationRunner.run_calibrate(parsed.to_calibration_request(tuning))
	print(report.format(parsed.output_format))
	quit(0 if report.is_all_passed() else 1)


func _run_sweep(parsed: CalibrationCliArgs) -> void:
	var tuning: SimulationTuningConfig = _load_tuning_config(parsed.config_path)
	if tuning == null:
		quit(1)
		return

	var sweep_report: CalibrationReport.SweepReport = CalibrationRunner.run_sweep(parsed.to_sweep_request(), tuning)
	if sweep_report.metadata.has("error"):
		printerr(str(sweep_report.metadata["error"]))
		quit(1)
		return
	print(sweep_report.format(parsed.output_format))
	quit(0 if sweep_report.has_passing_point() else 1)


func _run_smoke(matches: int, start_seed: int) -> void:
	var result: CalibrationRunner.SmokeResult = CalibrationRunner.run_smoke(matches, start_seed)
	var team_matches: float = float(result.matches * 2)
	var ppg: float = float(result.total_points) / team_matches
	var pace: float = float(result.total_possessions) / float(result.matches)
	var fg_pct: float = (100.0 * float(result.total_fgm) / float(result.total_fga)) if result.total_fga > 0 else 0.0
	var tp_pct: float = (100.0 * float(result.total_3pm) / float(result.total_3pa)) if result.total_3pa > 0 else 0.0
	var ot_pct: float = 100.0 * float(result.overtime_matches) / float(result.matches)

	print("Frontcourt Godot CLI Benchmark")
	print("  Matches:   %d (start seed=%d)" % [result.matches, result.start_seed])
	print("  PPG/team:  %.2f" % ppg)
	print("  Poss/game: %.2f" % pace)
	print("  FG%%:       %.1f%% | 3P%%: %.1f%%" % [fg_pct, tp_pct])
	print("  OT Rate:   %d/%d (%.1f%%)" % [result.overtime_matches, result.matches, ot_pct])
	print("  Elapsed:   %.1f ms (%.2f ms/match)" % [result.elapsed_ms, result.elapsed_ms / float(result.matches)])
	print("  Failures:  %d" % result.failures)
	quit(0 if result.is_passed() else 1)
