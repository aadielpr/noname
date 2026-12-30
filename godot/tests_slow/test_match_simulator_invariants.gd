extends GutTest


func test_multi_seed_batch_obeys_all_tier1_invariants() -> void:
	var match_count: int = 150
	var config := MatchConfig.default_config()

	var overtime_matches: int = 0
	var bonus_fouls_observed: int = 0
	var foul_outs_observed: int = 0
	var assists_observed: int = 0
	var non_shooting_foul_checks: int = 0

	for seed_value in range(1, 401):
		if seed_value > match_count and overtime_matches > 0:
			break
		var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var home: Franchise = matchup["home"]
		var away: Franchise = matchup["away"]
		var sim := MatchSimulator.new(config, home, away, seed_value)

		var home_fouled_out: Dictionary = {}
		var away_fouled_out: Dictionary = {}
		var home_buzzer_missed_fgs: int = 0
		var away_buzzer_missed_fgs: int = 0
		var home_incomplete_ft_trips: int = 0
		var away_incomplete_ft_trips: int = 0
		var home_reb_events: int = 0
		var away_reb_events: int = 0

		if not _check_lineup_legal(sim.current_match.home_lineup, home.roster, home_fouled_out, seed_value, 0, "home pre"):
			return
		if not _check_lineup_legal(sim.current_match.away_lineup, away.roster, away_fouled_out, seed_value, 0, "away pre"):
			return

		while not sim.current_match.is_complete:
			var pre_shot_clock: int = sim.current_match.shot_clock_seconds_remaining
			var pre_def_fouls: int = sim.current_match.away_period_fouls if sim.current_match.offense_side == FranchiseSide.Side.HOME else sim.current_match.home_period_fouls

			var res: PossessionResult = sim.step_possession()
			var pnum: int = res.possession_number

			if res.outcome == PossessionResult.Outcome.MISSED_TWO_POINT or res.outcome == PossessionResult.Outcome.MISSED_THREE_POINT:
				if res.clock_seconds_after > 0:
					if res.rebounder_player_id.is_empty() or not res.has_rebound_side:
						fail_test("Seed %d poss %d: live missed FG missing rebound." % [seed_value, pnum])
						return
				else:
					if not res.rebounder_player_id.is_empty() or res.has_rebound_side:
						fail_test("Seed %d poss %d: buzzer missed FG should not have rebound." % [seed_value, pnum])
						return
					if res.offense_side == FranchiseSide.Side.HOME:
						home_buzzer_missed_fgs += 1
					else:
						away_buzzer_missed_fgs += 1

			if (res.outcome == PossessionResult.Outcome.SHOOTING_FOUL or res.outcome == PossessionResult.Outcome.BONUS_FOUL) \
				and res.clock_seconds_after > 0 and res.free_throws_made < res.free_throws_attempted:
				if res.offense_side == FranchiseSide.Side.HOME:
					home_incomplete_ft_trips += 1
				else:
					away_incomplete_ft_trips += 1

			if res.has_rebound_side:
				if res.rebound_side == FranchiseSide.Side.HOME:
					home_reb_events += 1
				else:
					away_reb_events += 1

			if res.outcome == PossessionResult.Outcome.NON_SHOOTING_FOUL and not res.period_ended:
				var expected_sc: int = maxi(config.offensive_rebound_shot_clock_seconds, pre_shot_clock - res.clock_elapsed_seconds)
				if sim.current_match.shot_clock_seconds_remaining != expected_sc:
					fail_test("Seed %d poss %d: expected shot clock %d, got %d." % [seed_value, pnum, expected_sc, sim.current_match.shot_clock_seconds_remaining])
					return
				non_shooting_foul_checks += 1

			if not res.assister_player_id.is_empty():
				assists_observed += 1
				if res.shooter_player_id == res.assister_player_id:
					fail_test("Seed %d poss %d: shooter assisted own basket." % [seed_value, pnum])
					return

			if res.outcome == PossessionResult.Outcome.BONUS_FOUL:
				bonus_fouls_observed += 1
				if pre_def_fouls < config.quarter_bonus_foul_threshold - 1 or res.free_throws_attempted != 2:
					fail_test("Seed %d poss %d: invalid bonus foul state." % [seed_value, pnum])
					return

			if res.foul_out_occurred:
				foul_outs_observed += 1
				if res.fouled_out_player_id.is_empty() or res.replacement_player_id.is_empty() or res.fouled_out_player_id == res.replacement_player_id:
					fail_test("Seed %d poss %d: invalid foul-out replacement." % [seed_value, pnum])
					return
				if res.offense_side == FranchiseSide.Side.HOME:
					away_fouled_out[res.fouled_out_player_id] = true
				else:
					home_fouled_out[res.fouled_out_player_id] = true

			if not _check_lineup_legal(res.home_lineup, home.roster, home_fouled_out, seed_value, pnum, "home"):
				return
			if not _check_lineup_legal(res.away_lineup, away.roster, away_fouled_out, seed_value, pnum, "away"):
				return

		var final_match: MatchState = sim.current_match
		var box: MatchBoxScore = final_match.box_score
		assert_ne(box.home.points, box.away.points)

		if box.overtime_count > 0:
			overtime_matches += 1

		var expected_timeouts: int = config.regulation_timeouts_per_franchise + (config.overtime_timeouts_per_franchise * box.overtime_count)
		assert_eq(final_match.home_timeouts.total_granted, expected_timeouts)
		assert_eq(final_match.away_timeouts.total_granted, expected_timeouts)

		if not _check_franchise_invariants(box.home, box.overtime_count, config, seed_value, "home"):
			return
		if not _check_franchise_invariants(box.away, box.overtime_count, config, seed_value, "away"):
			return

		var home_live_missed_fgs: int = (box.home.field_goals_attempted - box.home.field_goals_made) - home_buzzer_missed_fgs
		var away_live_missed_fgs: int = (box.away.field_goals_attempted - box.away.field_goals_made) - away_buzzer_missed_fgs

		assert_between(box.home.offensive_rebounds + box.away.defensive_rebounds, home_live_missed_fgs, home_live_missed_fgs + home_incomplete_ft_trips)
		assert_between(box.away.offensive_rebounds + box.home.defensive_rebounds, away_live_missed_fgs, away_live_missed_fgs + away_incomplete_ft_trips)
		assert_eq(home_reb_events, box.home.offensive_rebounds + box.home.defensive_rebounds)
		assert_eq(away_reb_events, box.away.offensive_rebounds + box.away.defensive_rebounds)
		assert_eq(box.home_missed_live_shots, box.home.offensive_rebounds + box.away.defensive_rebounds)
		assert_eq(box.away_missed_live_shots, box.away.offensive_rebounds + box.home.defensive_rebounds)

	assert_gt(overtime_matches, 0)
	assert_gt(bonus_fouls_observed, 0)
	assert_gt(foul_outs_observed, 0)
	assert_gt(assists_observed, 0)
	assert_gt(non_shooting_foul_checks, 0)


func _check_lineup_legal(lineup: Lineup, roster: Roster, fouled_out: Dictionary, seed_value: int, pnum: int, label: String) -> bool:
	if lineup.player_ids.size() != Lineup.REQUIRED_SIZE:
		fail_test("Seed %d poss %d (%s): lineup size %d != %d." % [seed_value, pnum, label, lineup.player_ids.size(), Lineup.REQUIRED_SIZE])
		return false
	var seen: Dictionary = {}
	for id in lineup.player_ids:
		if seen.has(id):
			fail_test("Seed %d poss %d (%s): duplicate player %s in lineup." % [seed_value, pnum, label, id])
			return false
		seen[id] = true
		if not roster.contains(id):
			fail_test("Seed %d poss %d (%s): player %s not on roster." % [seed_value, pnum, label, id])
			return false
		if fouled_out.has(id):
			fail_test("Seed %d poss %d (%s): fouled-out player %s in lineup." % [seed_value, pnum, label, id])
			return false
	return true


func _check_franchise_invariants(franchise: FranchiseBoxScore, overtime_count: int, config: MatchConfig, seed_value: int, label: String) -> bool:
	var expected_seconds: int = Lineup.REQUIRED_SIZE * ((config.regulation_periods * config.quarter_length_seconds) + (overtime_count * config.overtime_length_seconds))
	if absi(franchise.total_seconds_played - expected_seconds) > 1:
		fail_test("Seed %d (%s): total_seconds_played %d != expected %d." % [seed_value, label, franchise.total_seconds_played, expected_seconds])
		return false

	var pts_sum: int = 0
	var fgm_sum: int = 0
	var fga_sum: int = 0
	var tpm_sum: int = 0
	var tpa_sum: int = 0
	var ftm_sum: int = 0
	var fta_sum: int = 0
	var ast_sum: int = 0

	for p in franchise.players:
		if p.field_goals_made > p.field_goals_attempted \
			or p.three_pointers_made > p.three_pointers_attempted \
			or p.three_pointers_attempted > p.field_goals_attempted \
			or p.free_throws_made > p.free_throws_attempted \
			or p.assists > franchise.field_goals_made \
			or p.personal_fouls < 0 or p.personal_fouls > config.foul_out_limit \
			or p.points != (2 * (p.field_goals_made - p.three_pointers_made)) + (3 * p.three_pointers_made) + p.free_throws_made:
			fail_test("Seed %d (%s): player %s box score invariant violated." % [seed_value, label, p.player_id])
			return false
		pts_sum += p.points
		fgm_sum += p.field_goals_made
		fga_sum += p.field_goals_attempted
		tpm_sum += p.three_pointers_made
		tpa_sum += p.three_pointers_attempted
		ftm_sum += p.free_throws_made
		fta_sum += p.free_throws_attempted
		ast_sum += p.assists

	if pts_sum != franchise.points or fgm_sum != franchise.field_goals_made \
		or fga_sum != franchise.field_goals_attempted or tpm_sum != franchise.three_pointers_made \
		or tpa_sum != franchise.three_pointers_attempted or ftm_sum != franchise.free_throws_made \
		or fta_sum != franchise.free_throws_attempted or ast_sum != franchise.assists \
		or franchise.points != (2 * (franchise.field_goals_made - franchise.three_pointers_made)) + (3 * franchise.three_pointers_made) + franchise.free_throws_made:
		fail_test("Seed %d (%s): franchise box score sum invariant violated." % [seed_value, label])
		return false
	return true
