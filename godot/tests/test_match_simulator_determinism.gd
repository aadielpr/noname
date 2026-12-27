extends GutTest


func test_identical_seed_produces_identical_possessions_box_score_and_rng_state() -> void:
	var matchup_a: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var matchup_b: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var config := MatchConfig.default_config()

	var sim_a := MatchSimulator.new(config, matchup_a["home"], matchup_a["away"], 42)
	var sim_b := MatchSimulator.new(config, matchup_b["home"], matchup_b["away"], 42)

	var poss_a: Array[PossessionResult] = []
	var poss_b: Array[PossessionResult] = []

	while not sim_a.current_match.is_complete:
		poss_a.append(sim_a.step_possession())
		poss_b.append(sim_b.step_possession())

	assert_true(sim_b.current_match.is_complete)
	assert_eq(poss_a.size(), poss_b.size())
	for i in range(poss_a.size()):
		assert_eq(poss_a[i].possession_number, poss_b[i].possession_number)
		assert_eq(poss_a[i].outcome, poss_b[i].outcome)
		assert_eq(poss_a[i].home_score, poss_b[i].home_score)
		assert_eq(poss_a[i].away_score, poss_b[i].away_score)
		assert_eq(poss_a[i].play_by_play_text, poss_b[i].play_by_play_text)

	_assert_box_scores_equal(sim_a.current_match.box_score, sim_b.current_match.box_score)
	assert_true(sim_a.current_match.rng_state.equals(sim_b.current_match.rng_state))


func test_simulate_to_end_matches_step_by_step_bit_for_bit() -> void:
	var matchup_a: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var matchup_b: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var config := MatchConfig.default_config()

	var step_sim := MatchSimulator.new(config, matchup_a["home"], matchup_a["away"], 2026)
	var quick_sim := MatchSimulator.new(config, matchup_b["home"], matchup_b["away"], 2026)

	while not step_sim.current_match.is_complete:
		step_sim.step_possession()
	var final_match: MatchState = quick_sim.simulate_to_end()

	assert_true(final_match.is_complete)
	assert_eq(step_sim.current_match.period, final_match.period)
	assert_eq(step_sim.current_match.possession_count, final_match.possession_count)
	assert_true(step_sim.current_match.rng_state.equals(final_match.rng_state))
	_assert_box_scores_equal(step_sim.current_match.box_score, final_match.box_score)


func test_step_possession_after_complete_returns_null_and_errors() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var sim := MatchSimulator.new(MatchConfig.default_config(), matchup["home"], matchup["away"], 7)
	sim.simulate_to_end()
	assert_null(sim.step_possession())
	assert_push_error("already complete")


func test_different_seeds_produce_different_trajectories() -> void:
	var matchup_a: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var matchup_b: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var config := MatchConfig.default_config()

	var match_a: MatchState = MatchSimulator.new(config, matchup_a["home"], matchup_a["away"], 11).simulate_to_end()
	var match_b: MatchState = MatchSimulator.new(config, matchup_b["home"], matchup_b["away"], 99).simulate_to_end()

	var differs: bool = (
		match_a.box_score.home.points != match_b.box_score.home.points
		or match_a.box_score.away.points != match_b.box_score.away.points
		or match_a.possession_count != match_b.possession_count
		or not match_a.rng_state.equals(match_b.rng_state)
	)
	assert_true(differs)


func _assert_box_scores_equal(expected: MatchBoxScore, actual: MatchBoxScore) -> void:
	assert_eq(expected.periods_played, actual.periods_played)
	assert_eq(expected.overtime_count, actual.overtime_count)
	assert_eq(expected.home_missed_live_shots, actual.home_missed_live_shots)
	assert_eq(expected.away_missed_live_shots, actual.away_missed_live_shots)
	_assert_franchise_box_equal(expected.home, actual.home)
	_assert_franchise_box_equal(expected.away, actual.away)


func _assert_franchise_box_equal(expected: FranchiseBoxScore, actual: FranchiseBoxScore) -> void:
	assert_eq(expected.points, actual.points)
	assert_eq(expected.total_seconds_played, actual.total_seconds_played)
	assert_eq(expected.field_goals_made, actual.field_goals_made)
	assert_eq(expected.field_goals_attempted, actual.field_goals_attempted)
	assert_eq(expected.three_pointers_made, actual.three_pointers_made)
	assert_eq(expected.three_pointers_attempted, actual.three_pointers_attempted)
	assert_eq(expected.free_throws_made, actual.free_throws_made)
	assert_eq(expected.free_throws_attempted, actual.free_throws_attempted)
	assert_eq(expected.offensive_rebounds, actual.offensive_rebounds)
	assert_eq(expected.defensive_rebounds, actual.defensive_rebounds)
	assert_eq(expected.assists, actual.assists)
	assert_eq(expected.steals, actual.steals)
	assert_eq(expected.blocks, actual.blocks)
	assert_eq(expected.turnovers, actual.turnovers)
	assert_eq(expected.personal_fouls, actual.personal_fouls)
	assert_eq(expected.players.size(), actual.players.size())
	for i in range(expected.players.size()):
		var e: PlayerBoxScore = expected.players[i]
		var a: PlayerBoxScore = actual.players[i]
		assert_eq(e.player_id, a.player_id)
		assert_eq(e.seconds_played, a.seconds_played)
		assert_eq(e.points, a.points)
