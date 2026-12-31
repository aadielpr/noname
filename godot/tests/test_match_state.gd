extends GutTest


func test_match_state_side_accessors_match_home_and_away() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var away: Franchise = matchup["away"]
	var sim := MatchSimulator.new(MatchConfig.default_config(), home, away, 42)
	var state: MatchState = sim.current_match

	assert_same(state.get_side(FranchiseSide.Side.HOME), state.home)
	assert_same(state.get_side(FranchiseSide.Side.AWAY), state.away)
	assert_same(state.home.franchise, home)
	assert_same(state.away.franchise, away)
	assert_same(state.get_box_score(FranchiseSide.Side.HOME), state.box_score.home)
	assert_same(state.get_box_score(FranchiseSide.Side.AWAY), state.box_score.away)
	assert_eq(state.home.lineup.player_ids, home.starting_lineup.player_ids)
	assert_eq(state.away.lineup.player_ids, away.starting_lineup.player_ids)


func test_match_side_state_snapshots_isolate_mutators_from_simulator() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var away: Franchise = matchup["away"]
	var sim := MatchSimulator.new(MatchConfig.default_config(), home, away, 42)

	# Create a manual lock so manual_locks dict is non-empty
	assert_true(sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME)).accepted)
	var out_id: String = home.starting_lineup.player_ids[0]
	var in_id: String = home.roster.players[5].id
	assert_true(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, out_id, in_id, true)).accepted)

	var snap: MatchState = sim.current_match
	var home_side: MatchSideState = snap.get_side(FranchiseSide.Side.HOME)

	var expected_energy: float = float(home_side.player_energy[in_id])
	var expected_lock: int = int(home_side.manual_locks[in_id])
	var expected_lineup_ids: PackedStringArray = home_side.lineup.player_ids.duplicate()
	var expected_timeouts_remaining: int = home_side.timeouts.remaining
	var expected_scheme: OffensiveScheme.Scheme = home_side.gameplan.offensive_scheme
	var expected_depth_first: String = home_side.rotation.depth_chart[0]

	# Mutate every returned dictionary and cloned object from the snapshot
	var lineup_copy: Lineup = home_side.lineup
	lineup_copy.player_ids.clear()
	var timeouts_copy: TimeoutBudget = home_side.timeouts
	timeouts_copy.remaining = 0
	timeouts_copy.used = 99
	var energy_copy: Dictionary = home_side.player_energy
	energy_copy[in_id] = 0.01
	var streaks_copy: Dictionary = home_side.player_streaks
	streaks_copy[in_id] = 99
	var form_copy: Dictionary = home_side.player_form
	form_copy[in_id] = 9.0
	var locks_copy: Dictionary = home_side.manual_locks
	locks_copy.clear()
	var injured_copy: Dictionary = home_side.injured_out_ids
	injured_copy[in_id] = true
	var gp_copy: Gameplan = home_side.gameplan
	gp_copy.offensive_scheme = OffensiveScheme.Scheme.PAINT_POST
	var rot_copy: Rotation = home_side.rotation
	rot_copy.depth_chart[0] = "mutated-id"

	# Verify neither the snapshot nor MatchSimulator changed
	assert_eq(home_side.lineup.player_ids, expected_lineup_ids)
	assert_eq(home_side.timeouts.remaining, expected_timeouts_remaining)
	assert_almost_eq(float(home_side.player_energy[in_id]), expected_energy, 0.0001)
	assert_eq(int(home_side.player_streaks.get(in_id, 0)), 0)
	assert_eq(int(home_side.manual_locks.get(in_id, 0)), expected_lock)
	assert_false(home_side.injured_out_ids.has(in_id))
	assert_eq(home_side.gameplan.offensive_scheme, expected_scheme)
	assert_eq(home_side.rotation.depth_chart[0], expected_depth_first)

	var fresh: MatchSideState = sim.current_match.get_side(FranchiseSide.Side.HOME)
	assert_eq(fresh.lineup.player_ids, expected_lineup_ids)
	assert_eq(fresh.timeouts.remaining, expected_timeouts_remaining)
	assert_almost_eq(float(fresh.player_energy[in_id]), expected_energy, 0.0001)
	assert_eq(int(fresh.manual_locks.get(in_id, 0)), expected_lock)
	assert_false(fresh.injured_out_ids.has(in_id))
	assert_eq(fresh.gameplan.offensive_scheme, expected_scheme)
	assert_eq(fresh.rotation.depth_chart[0], expected_depth_first)


func test_match_side_state_defensively_copies_constructor_inputs() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var energy: Dictionary = {"h-p01": 0.85}
	var streaks: Dictionary = {"h-p01": 3}
	var form: Dictionary = {"h-p01": 0.25}
	var locks: Dictionary = {"h-p01": 120}
	var injured: Dictionary = {}
	var gp := Gameplan.default_gameplan()
	var rot: Rotation = home.rotation.clone()

	var timeouts_input := TimeoutBudget.create(7)
	var lineup_input := Lineup.new(home.starting_lineup.player_ids)
	var side_state := MatchSideState.new(
		home,
		lineup_input,
		2,
		timeouts_input,
		energy,
		streaks,
		form,
		true,
		gp,
		rot,
		false,
		locks,
		injured
	)

	lineup_input.player_ids.clear()
	timeouts_input.remaining = 0
	energy["h-p01"] = 0.0
	streaks.clear()
	form.clear()
	locks.clear()
	injured["h-p01"] = true
	gp.offensive_scheme = OffensiveScheme.Scheme.PAINT_POST
	rot.depth_chart[0] = "tampered"

	assert_almost_eq(float(side_state.player_energy["h-p01"]), 0.85, 0.0001)
	assert_eq(int(side_state.player_streaks["h-p01"]), 3)
	assert_almost_eq(float(side_state.player_form["h-p01"]), 0.25, 0.0001)
	assert_eq(int(side_state.manual_locks["h-p01"]), 120)
	assert_false(side_state.injured_out_ids.has("h-p01"))
	assert_eq(side_state.gameplan.offensive_scheme, Gameplan.default_gameplan().offensive_scheme)
	assert_ne(side_state.rotation.depth_chart[0], "tampered")
	assert_true(side_state.ato_bonus_pending)
	assert_false(side_state.auto_subs_enabled)
	assert_eq(side_state.lineup.player_ids, home.starting_lineup.player_ids)
	assert_eq(side_state.period_fouls, 2)
	assert_eq(side_state.timeouts.remaining, 7)
