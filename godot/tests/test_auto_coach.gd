extends GutTest


func test_set_auto_subs_command_toggles_state_without_rng_mutation() -> void:
	var config := MatchConfig.default_config()
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var sim := MatchSimulator.new(config, matchup["home"], matchup["away"], 42)
	var rng_before: Xoshiro256PlusPlusState = sim.current_match.rng_state

	assert_true(sim.current_match.home.auto_subs_enabled)
	assert_true(sim.current_match.away.auto_subs_enabled)

	var off_res: CoachCommandResult = sim.submit_command(CoachCommand.set_auto_subs(FranchiseSide.Side.HOME, false))
	assert_true(off_res.accepted)
	assert_true(off_res.applied_immediately)
	assert_false(sim.current_match.home.auto_subs_enabled)
	assert_true(sim.current_match.away.auto_subs_enabled)
	assert_true(rng_before.equals(sim.current_match.rng_state))

	var on_res: CoachCommandResult = sim.submit_command(CoachCommand.set_auto_subs(FranchiseSide.Side.HOME, true))
	assert_true(on_res.accepted)
	assert_true(sim.current_match.home.auto_subs_enabled)
	assert_true(rng_before.equals(sim.current_match.rng_state))


func test_human_substitution_applies_manual_lock_that_ticks_down_with_match_clock() -> void:
	var config := MatchConfig.default_config()
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var sim := MatchSimulator.new(config, home, matchup["away"], 42)

	# Call timeout for immediate dead-ball substitution
	assert_true(sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME)).accepted)
	var starter_out: String = home.starting_lineup.player_ids[0]
	var bench_in: String = home.roster.players[5].id

	var sub_res: CoachCommandResult = sim.submit_command(
		CoachCommand.queue_substitution(FranchiseSide.Side.HOME, starter_out, bench_in)
	)
	assert_true(sub_res.accepted)
	assert_true(sub_res.applied_immediately)
	var expected_lock: int = int(config.tuning.get_value("auto_coach.manual_lock_seconds"))
	assert_between(expected_lock, 180, 240)
	assert_eq(int(sim.current_match.home.manual_locks.get(bench_in, 0)), expected_lock)

	# AutoCoach-flagged substitution does NOT apply a manual lock
	var starter_out2: String = home.starting_lineup.player_ids[1]
	var bench_in2: String = home.roster.players[6].id
	var auto_res: CoachCommandResult = sim.submit_command(
		CoachCommand.queue_substitution(FranchiseSide.Side.HOME, starter_out2, bench_in2, false)
	)
	assert_true(auto_res.accepted)
	assert_false(sim.current_match.home.manual_locks.has(bench_in2))

	# Advancing possessions ticks the manual lock down to expiration
	var total_elapsed: int = 0
	while not sim.current_match.is_complete and total_elapsed < expected_lock + 30:
		var p: PossessionResult = sim.step_possession()
		total_elapsed += p.clock_elapsed_seconds
	assert_false(sim.current_match.home.manual_locks.has(bench_in))


func test_auto_coach_foul_trouble_presets_and_final_4_min_retention() -> void:
	# STANDARD: 2 in Q1, 3 in Q2, 4 in Q3, 5 in Q4 > 4:00; keep 5-foul player in Q4 <= 4:00 and OT
	assert_false(AutoCoach.is_in_foul_trouble(1, 1, 4, 500, Rotation.FoulTroublePreset.STANDARD, true))
	assert_true(AutoCoach.is_in_foul_trouble(2, 1, 4, 500, Rotation.FoulTroublePreset.STANDARD, true))
	assert_false(AutoCoach.is_in_foul_trouble(2, 2, 4, 500, Rotation.FoulTroublePreset.STANDARD, true))
	assert_true(AutoCoach.is_in_foul_trouble(3, 2, 4, 500, Rotation.FoulTroublePreset.STANDARD, true))
	assert_false(AutoCoach.is_in_foul_trouble(3, 3, 4, 500, Rotation.FoulTroublePreset.STANDARD, true))
	assert_true(AutoCoach.is_in_foul_trouble(4, 3, 4, 500, Rotation.FoulTroublePreset.STANDARD, true))
	assert_false(AutoCoach.is_in_foul_trouble(4, 4, 4, 300, Rotation.FoulTroublePreset.STANDARD, true))
	assert_true(AutoCoach.is_in_foul_trouble(5, 4, 4, 300, Rotation.FoulTroublePreset.STANDARD, true))
	# Final 4:00 of Q4 and OT: 5 fouls stays on court until fouling out at 6
	assert_false(AutoCoach.is_in_foul_trouble(5, 4, 4, 240, Rotation.FoulTroublePreset.STANDARD, true))
	assert_false(AutoCoach.is_in_foul_trouble(5, 4, 4, 120, Rotation.FoulTroublePreset.STANDARD, true))
	assert_false(AutoCoach.is_in_foul_trouble(5, 5, 4, 290, Rotation.FoulTroublePreset.STANDARD, true))

	# PROTECT_STARS: stricter for stars (2 in Q2, 3 in Q3, 4 in Q4 > 4:00), still keeps 5-foul star in final 4:00/OT
	assert_true(AutoCoach.is_in_foul_trouble(2, 2, 4, 500, Rotation.FoulTroublePreset.PROTECT_STARS, true))
	assert_true(AutoCoach.is_in_foul_trouble(3, 3, 4, 500, Rotation.FoulTroublePreset.PROTECT_STARS, true))
	assert_true(AutoCoach.is_in_foul_trouble(4, 4, 4, 300, Rotation.FoulTroublePreset.PROTECT_STARS, true))
	assert_false(AutoCoach.is_in_foul_trouble(5, 4, 4, 200, Rotation.FoulTroublePreset.PROTECT_STARS, true))

	# PLAY_THROUGH: more tolerant (3 in Q1, 4 in Q2, 5 in Q3/Q4 > 4:00), keeps 5-foul in final 4:00/OT
	assert_false(AutoCoach.is_in_foul_trouble(2, 1, 4, 500, Rotation.FoulTroublePreset.PLAY_THROUGH, true))
	assert_true(AutoCoach.is_in_foul_trouble(3, 1, 4, 500, Rotation.FoulTroublePreset.PLAY_THROUGH, true))
	assert_false(AutoCoach.is_in_foul_trouble(3, 2, 4, 500, Rotation.FoulTroublePreset.PLAY_THROUGH, true))
	assert_true(AutoCoach.is_in_foul_trouble(4, 2, 4, 500, Rotation.FoulTroublePreset.PLAY_THROUGH, true))
	assert_false(AutoCoach.is_in_foul_trouble(4, 3, 4, 500, Rotation.FoulTroublePreset.PLAY_THROUGH, true))
	assert_true(AutoCoach.is_in_foul_trouble(5, 3, 4, 500, Rotation.FoulTroublePreset.PLAY_THROUGH, true))
	assert_false(AutoCoach.is_in_foul_trouble(5, 4, 4, 240, Rotation.FoulTroublePreset.PLAY_THROUGH, true))


func test_auto_coach_honors_set_auto_subs_off_and_manual_lock() -> void:
	var config := MatchConfig.default_config()
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var sim := MatchSimulator.new(config, home, matchup["away"], 77)
	var coach := AutoCoach.new()

	# Turn auto-subs OFF for HOME
	assert_true(sim.submit_command(CoachCommand.set_auto_subs(FranchiseSide.Side.HOME, false)).accepted)
	for _i in range(60):
		var res: PossessionResult = sim.step_possession()
		if res == null:
			break
		var cmds: Array[CoachCommand] = coach.step_side(sim, FranchiseSide.Side.HOME, res)
		for cmd in cmds:
			assert_ne(cmd.type, CoachCommand.Type.QUEUE_SUBSTITUTION, "AutoCoach must not emit subs when AutoSubs is OFF.")

	# Turn auto-subs back ON and apply a human manual sub with a deep bench player (0 target mins)
	assert_true(sim.submit_command(CoachCommand.set_auto_subs(FranchiseSide.Side.HOME, true)).accepted)
	assert_true(sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME)).accepted)
	var out_id: String = sim.current_match.home.lineup.player_ids[0]
	var deep_bench_id: String = home.roster.players[11].id
	assert_eq(home.rotation.get_target_minutes(deep_bench_id), 0)
	assert_true(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, out_id, deep_bench_id, true)).accepted)
	assert_true(sim.current_match.home.lineup.contains(deep_bench_id))
	assert_gt(int(sim.current_match.home.manual_locks.get(deep_bench_id, 0)), 0)

	# AutoCoach must NOT immediately sub out the manually locked deep bench player while fresh and out of foul trouble
	var cmds_after_lock: Array[CoachCommand] = coach.step_side(sim, FranchiseSide.Side.HOME)
	for cmd in cmds_after_lock:
		if cmd.type == CoachCommand.Type.QUEUE_SUBSTITUTION:
			assert_ne(cmd.outgoing_player_id, deep_bench_id, "AutoCoach must respect active Manual Lock.")
	assert_true(sim.current_match.home.lineup.contains(deep_bench_id))


func test_manual_lock_yields_to_critical_fatigue_below_60_percent() -> void:
	var tuning: SimulationTuningConfig = SimulationTuningConfig.default_config().with_overrides({
		"fatigue.drain_per_minute": 0.12,
		"auto_coach.manual_lock_seconds": 600,
	})
	var config := MatchConfig.with_tuning(tuning)
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var sim := MatchSimulator.new(config, home, matchup["away"], 88)
	var coach := AutoCoach.new()

	# Manually sub in bench player with a long lock (600s)
	assert_true(sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME)).accepted)
	var out_id: String = sim.current_match.home.lineup.player_ids[0]
	var locked_id: String = home.roster.players[5].id
	assert_true(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, out_id, locked_id, true)).accepted)

	var subbed_out_while_locked: bool = false
	for _i in range(45):
		var res: PossessionResult = sim.step_possession()
		if res == null:
			break
		var still_locked: bool = int(sim.current_match.home.manual_locks.get(locked_id, 0)) > 0
		var energy: float = float(sim.current_match.home.player_energy.get(locked_id, 1.0))
		var cmds: Array[CoachCommand] = coach.step_side(sim, FranchiseSide.Side.HOME, res)
		for cmd in cmds:
			if cmd.type == CoachCommand.Type.QUEUE_SUBSTITUTION and cmd.outgoing_player_id == locked_id:
				assert_true(still_locked)
				assert_lt(energy, 0.60, "Locked player should only be subbed out below 60% energy (or foul trouble).")
				subbed_out_while_locked = true
				break
		if subbed_out_while_locked:
			break
	assert_true(subbed_out_while_locked, "AutoCoach should override Manual Lock once energy drops below 60%.")

