extends GutTest


func test_call_timeout_decrements_budget_and_rejects_when_exhausted() -> void:
	var config := MatchConfig.default_config()
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var sim := MatchSimulator.new(config, matchup["home"], matchup["away"], 42)
	var initial_rng: Xoshiro256PlusPlusState = sim.current_match.rng_state

	for i in range(1, config.regulation_timeouts_per_franchise + 1):
		var res: CoachCommandResult = sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME))
		assert_true(res.accepted)
		assert_true(res.applied_immediately)
		assert_not_null(res.timeout_recorded)
		assert_eq(sim.current_match.home_timeouts.remaining, config.regulation_timeouts_per_franchise - i)
		assert_eq(sim.current_match.home_timeouts.used, i)
		assert_eq(sim.current_match.timeouts.size(), i)
		assert_true(initial_rng.equals(sim.current_match.rng_state))

	var rejected: CoachCommandResult = sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME))
	assert_false(rejected.accepted)
	assert_false(rejected.rejection_reason.is_empty())
	assert_eq(sim.current_match.home_timeouts.remaining, 0)
	assert_true(initial_rng.equals(sim.current_match.rng_state))

	sim.simulate_to_end()
	assert_false(sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.AWAY)).accepted)


func test_call_timeout_in_overtime_grants_two_additional_timeouts() -> void:
	var config := MatchConfig.default_config()
	var ot_sim: MatchSimulator = _find_ot_sim(config)
	assert_not_null(ot_sim)
	var expected_total: int = config.regulation_timeouts_per_franchise + config.overtime_timeouts_per_franchise
	assert_eq(ot_sim.current_match.home_timeouts.total_granted, expected_total)
	assert_eq(ot_sim.current_match.home_timeouts.remaining, expected_total)
	for _i in range(expected_total):
		assert_true(ot_sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME)).accepted)
	assert_eq(ot_sim.current_match.home_timeouts.remaining, 0)
	assert_false(ot_sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME)).accepted)


func test_queue_substitution_executes_at_dead_ball_or_timeout() -> void:
	var config := MatchConfig.default_config()
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var away: Franchise = matchup["away"]
	var sim := MatchSimulator.new(config, home, away, 42)

	var starter_out: String = home.starting_lineup.player_ids[0]
	var bench_in: String = _first_bench_id(home, home.starting_lineup)

	var q_res: CoachCommandResult = sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, starter_out, bench_in))
	assert_true(q_res.accepted)
	assert_false(q_res.applied_immediately)
	assert_true(sim.current_match.home_lineup.contains(starter_out))
	assert_eq(sim.get_pending_substitutions(FranchiseSide.Side.HOME).size(), 1)

	var dead_ball_hit: bool = false
	for _i in range(40):
		var p: PossessionResult = sim.step_possession()
		if p.ended_on_dead_ball:
			dead_ball_hit = true
			break
	assert_true(dead_ball_hit)
	assert_false(sim.current_match.home_lineup.contains(starter_out))
	assert_true(sim.current_match.home_lineup.contains(bench_in))
	assert_eq(sim.get_pending_substitutions(FranchiseSide.Side.HOME).size(), 0)

	# Timeout flushes queued sub and allows immediate swap while stopped
	var away_out: String = away.starting_lineup.player_ids[1]
	var away_in: String = _first_bench_id(away, sim.current_match.away_lineup)
	while not sim.current_match.is_complete and sim.step_possession().ended_on_dead_ball:
		pass
	assert_false(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.AWAY, away_out, away_in)).applied_immediately)
	assert_true(sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.AWAY)).accepted)
	assert_true(sim.current_match.away_lineup.contains(away_in))

	var away_in2: String = _first_bench_id(away, sim.current_match.away_lineup)
	assert_true(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.AWAY, away_in, away_in2)).applied_immediately)
	assert_true(sim.current_match.away_lineup.contains(away_in2))


func test_queue_substitution_rejects_illegal_swaps() -> void:
	var config := MatchConfig.default_config()
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var away: Franchise = matchup["away"]
	var sim := MatchSimulator.new(config, home, away, 42)

	var starter0: String = home.starting_lineup.player_ids[0]
	var starter1: String = home.starting_lineup.player_ids[1]
	var bench0: String = _first_bench_id(home, home.starting_lineup)
	var bench1: String = _first_bench_id(home, home.starting_lineup, bench0)
	var foreign: String = away.roster.players[0].id

	assert_false(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, starter0, foreign)).accepted)
	assert_false(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, bench0, bench1)).accepted)
	assert_false(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, starter0, starter1)).accepted)
	assert_false(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, starter0, starter0)).accepted)

	assert_true(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, starter0, bench0)).accepted)
	assert_false(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, starter0, bench1)).accepted)
	assert_false(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, starter1, bench0)).accepted)

	# Reject fouled-out re-entry
	var found_foul_out: bool = false
	for seed_val in range(1, 101):
		var m: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var foul_sim := MatchSimulator.new(config, m["home"], m["away"], seed_val)
		while not foul_sim.current_match.is_complete:
			var r: PossessionResult = foul_sim.step_possession()
			if r.foul_out_occurred:
				var fo_side: FranchiseSide.Side = FranchiseSide.Side.AWAY if r.offense_side == FranchiseSide.Side.HOME else FranchiseSide.Side.HOME
				var active: Lineup = foul_sim.current_match.home_lineup if fo_side == FranchiseSide.Side.HOME else foul_sim.current_match.away_lineup
				assert_false(foul_sim.submit_command(CoachCommand.queue_substitution(fo_side, active.player_ids[0], r.fouled_out_player_id)).accepted)
				found_foul_out = true
				break
		if found_foul_out:
			break
	assert_true(found_foul_out)


func _first_bench_id(franchise: Franchise, lineup: Lineup, exclude: String = "") -> String:
	for p in franchise.roster.players:
		if not lineup.contains(p.id) and p.id != exclude:
			return p.id
	return ""


func _find_ot_sim(config: MatchConfig) -> MatchSimulator:
	for seed_val in range(1, 151):
		var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var sim := MatchSimulator.new(config, matchup["home"], matchup["away"], seed_val)
		while not sim.current_match.is_complete:
			var r: PossessionResult = sim.step_possession()
			if r.overtime_started:
				return sim
	return null


func test_match_simulator_rejects_out_players_in_starting_lineup() -> void:
	var config := MatchConfig.default_config()
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var away: Franchise = matchup["away"]
	home.roster.get_player(home.starting_lineup.player_ids[0]).injury_status = InjuryStatus.Status.OUT

	assert_null(MatchSimulator.try_create(config, home, away, 42))
	assert_push_error("is Out")

	var invalid_sim := MatchSimulator.new(config, home, away, 42)
	assert_push_error("is Out")
	assert_false(invalid_sim.is_valid)
	assert_null(invalid_sim.step_possession())
	assert_push_error("invalid")
	assert_false(invalid_sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME)).accepted)


func test_match_simulator_rejects_out_players_in_substitutions_and_foul_out_replacements() -> void:
	var config := MatchConfig.default_config()
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var away: Franchise = matchup["away"]

	var out_bench_id: String = _first_bench_id(home, home.starting_lineup)
	home.roster.get_player(out_bench_id).injury_status = InjuryStatus.Status.OUT
	var sim := MatchSimulator.new(config, home, away, 42)
	assert_true(sim.is_valid)

	var starter_id: String = home.starting_lineup.player_ids[0]
	var live_res: CoachCommandResult = sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, starter_id, out_bench_id))
	assert_false(live_res.accepted)
	assert_true(live_res.rejection_reason.contains("Out"))

	# Also rejected during Timeout stoppage
	assert_true(sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME)).accepted)
	var stop_res: CoachCommandResult = sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, starter_id, out_bench_id))
	assert_false(stop_res.accepted)
	assert_true(stop_res.rejection_reason.contains("Out"))

	# Foul-out auto-replacements must never bring an Out bench player onto the court
	for seed_val in range(1, 101):
		var m: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var h: Franchise = m["home"]
		var a: Franchise = m["away"]
		for p in h.roster.players:
			if not h.starting_lineup.contains(p.id):
				p.injury_status = InjuryStatus.Status.OUT
		# Leave only one healthy bench player on home
		var last_bench_id: String = _first_bench_id(h, h.starting_lineup)
		h.roster.get_player(last_bench_id).injury_status = InjuryStatus.Status.HEALTHY
		var fo_sim := MatchSimulator.new(config, h, a, seed_val)
		while not fo_sim.current_match.is_complete:
			var r: PossessionResult = fo_sim.step_possession()
			for pid in fo_sim.current_match.home_lineup.player_ids:
				assert_false(h.roster.get_player(pid).is_out(), "Out player entered lineup on seed %d" % seed_val)
			if r.foul_out_occurred and r.offense_side == FranchiseSide.Side.AWAY:
				assert_eq(r.replacement_player_id, last_bench_id)
				return
	pass_test("Verified no Out player entered lineup across 100 seeds")
