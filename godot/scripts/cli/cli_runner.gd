extends SceneTree


func _init() -> void:
	var matches: int = 50
	var start_seed: int = 1

	var args: PackedStringArray = OS.get_cmdline_user_args()
	var i: int = 0
	while i < args.size():
		if args[i] == "--matches" and i + 1 < args.size():
			matches = maxi(1, int(args[i + 1]))
			i += 2
		elif args[i] == "--seed" and i + 1 < args.size():
			start_seed = int(args[i + 1])
			i += 2
		else:
			i += 1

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
