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

	var report: CalibrationReport = CalibrationRunner.run_calibrate(
		parsed.mode,
		tuning,
		parsed.seasons,
		parsed.seed_value,
		parsed.matches
	)
	print(report.format(parsed.output_format))
	quit(0 if report.is_all_passed() else 1)


func _run_sweep(parsed: CalibrationCliArgs) -> void:
	var tuning: SimulationTuningConfig = _load_tuning_config(parsed.config_path)
	if tuning == null:
		quit(1)
		return

	if not tuning.has_key(parsed.param1):
		printerr("Unknown SimulationTuningConfig key: '%s'" % parsed.param1)
		quit(1)
		return
	if parsed.has_param2 and not tuning.has_key(parsed.param2):
		printerr("Unknown SimulationTuningConfig key: '%s'" % parsed.param2)
		quit(1)
		return

	var sweep_report: CalibrationReport.SweepReport = CalibrationRunner.run_sweep(parsed, tuning)
	print(sweep_report.format(parsed.output_format))
	quit(0 if sweep_report.has_passing_point() else 1)


func _run_smoke(matches: int, start_seed: int) -> void:
	var config := MatchConfig.default_config()
	var total_points: int = 0
	var total_possessions: int = 0
	var overtime_matches: int = 0
	var total_fga: int = 0
	var total_fgm: int = 0
	var total_3pa: int = 0
	var total_3pm: int = 0
	var failures: int = 0

	var start_usec: int = Time.get_ticks_usec()
	for offset in range(matches):
		var seed_value: int = start_seed + offset
		var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var sim := MatchSimulator.new(config, matchup["home"], matchup["away"], seed_value)
		var final_match: MatchState = sim.simulate_to_end()
		var box: MatchBoxScore = final_match.box_score

		if box.home.points == box.away.points:
			push_error("Seed %d ended in a tie!" % seed_value)
			failures += 1
		if box.overtime_count > 0:
			overtime_matches += 1

		total_points += box.home.points + box.away.points
		total_possessions += final_match.possession_count
		total_fga += box.home.field_goals_attempted + box.away.field_goals_attempted
		total_fgm += box.home.field_goals_made + box.away.field_goals_made
		total_3pa += box.home.three_pointers_attempted + box.away.three_pointers_attempted
		total_3pm += box.home.three_pointers_made + box.away.three_pointers_made

	var elapsed_ms: float = float(Time.get_ticks_usec() - start_usec) / 1000.0
	var team_games: float = float(matches * 2)
	var ppg: float = float(total_points) / team_games
	var pace: float = float(total_possessions) / float(matches)
	var fg_pct: float = (100.0 * float(total_fgm) / float(total_fga)) if total_fga > 0 else 0.0
	var tp_pct: float = (100.0 * float(total_3pm) / float(total_3pa)) if total_3pa > 0 else 0.0
	var ot_pct: float = 100.0 * float(overtime_matches) / float(matches)

	print("Frontcourt Godot CLI Benchmark")
	print("  Matches:   %d (start seed=%d)" % [matches, start_seed])
	print("  PPG/team:  %.2f" % ppg)
	print("  Poss/game: %.2f" % pace)
	print("  FG%%:       %.1f%% | 3P%%: %.1f%%" % [fg_pct, tp_pct])
	print("  OT Rate:   %d/%d (%.1f%%)" % [overtime_matches, matches, ot_pct])
	print("  Elapsed:   %.1f ms (%.2f ms/match)" % [elapsed_ms, elapsed_ms / float(matches)])
	print("  Failures:  %d" % failures)

	quit(0 if failures == 0 else 1)
