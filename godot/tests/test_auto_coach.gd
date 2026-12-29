extends GutTest


func test_set_auto_subs_command_toggles_state_without_rng_mutation() -> void:
	var config := MatchConfig.default_config()
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var sim := MatchSimulator.new(config, matchup["home"], matchup["away"], 42)
	var rng_before: Xoshiro256PlusPlusState = sim.current_match.rng_state

	assert_true(sim.current_match.home_auto_subs_enabled)
	assert_true(sim.current_match.away_auto_subs_enabled)

	var off_res: CoachCommandResult = sim.submit_command(CoachCommand.set_auto_subs(FranchiseSide.Side.HOME, false))
	assert_true(off_res.accepted)
	assert_true(off_res.applied_immediately)
	assert_false(sim.current_match.home_auto_subs_enabled)
	assert_true(sim.current_match.away_auto_subs_enabled)
	assert_true(rng_before.equals(sim.current_match.rng_state))

	var on_res: CoachCommandResult = sim.submit_command(CoachCommand.set_auto_subs(FranchiseSide.Side.HOME, true))
	assert_true(on_res.accepted)
	assert_true(sim.current_match.home_auto_subs_enabled)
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
	assert_eq(int(sim.current_match.home_manual_locks.get(bench_in, 0)), expected_lock)

	# AutoCoach-flagged substitution does NOT apply a manual lock
	var starter_out2: String = home.starting_lineup.player_ids[1]
	var bench_in2: String = home.roster.players[6].id
	var auto_res: CoachCommandResult = sim.submit_command(
		CoachCommand.queue_substitution(FranchiseSide.Side.HOME, starter_out2, bench_in2, false)
	)
	assert_true(auto_res.accepted)
	assert_false(sim.current_match.home_manual_locks.has(bench_in2))

	# Advancing possessions ticks the manual lock down to expiration
	var total_elapsed: int = 0
	while not sim.current_match.is_complete and total_elapsed < expected_lock + 30:
		var p: PossessionResult = sim.step_possession()
		total_elapsed += p.clock_elapsed_seconds
	assert_false(sim.current_match.home_manual_locks.has(bench_in))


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
	var out_id: String = sim.current_match.home_lineup.player_ids[0]
	var deep_bench_id: String = home.roster.players[11].id
	assert_eq(home.rotation.get_target_minutes(deep_bench_id), 0)
	assert_true(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, out_id, deep_bench_id, true)).accepted)
	assert_true(sim.current_match.home_lineup.contains(deep_bench_id))
	assert_gt(int(sim.current_match.home_manual_locks.get(deep_bench_id, 0)), 0)

	# AutoCoach must NOT immediately sub out the manually locked deep bench player while fresh and out of foul trouble
	var cmds_after_lock: Array[CoachCommand] = coach.step_side(sim, FranchiseSide.Side.HOME)
	for cmd in cmds_after_lock:
		if cmd.type == CoachCommand.Type.QUEUE_SUBSTITUTION:
			assert_ne(cmd.outgoing_player_id, deep_bench_id, "AutoCoach must respect active Manual Lock.")
	assert_true(sim.current_match.home_lineup.contains(deep_bench_id))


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
	var out_id: String = sim.current_match.home_lineup.player_ids[0]
	var locked_id: String = home.roster.players[5].id
	assert_true(sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, out_id, locked_id, true)).accepted)

	var subbed_out_while_locked: bool = false
	for _i in range(45):
		var res: PossessionResult = sim.step_possession()
		if res == null:
			break
		var still_locked: bool = int(sim.current_match.home_manual_locks.get(locked_id, 0)) > 0
		var energy: float = float(sim.current_match.home_player_energy.get(locked_id, 1.0))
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


func test_depth_chart_order_governs_foul_out_and_injury_replacements() -> void:
	var config := MatchConfig.default_config()
	var found_check: bool = false
	for seed_val in range(1, 101):
		var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var home: Franchise = matchup["home"]
		var away: Franchise = matchup["away"]
		# Reverse bench PG/SG/SF/PF/C priority by putting deep bench player[10] (SG) ahead of players[6] (SG) in depth chart
		var preferred_deep_sg: String = home.roster.players[10].id
		var reordered := PackedStringArray()
		for sid in home.starting_lineup.player_ids:
			reordered.append(sid)
		reordered.append(preferred_deep_sg)
		for p in home.roster.players:
			if not reordered.has(p.id):
				reordered.append(p.id)
		home.rotation.depth_chart = reordered

		var sim := MatchSimulator.new(config, home, away, seed_val)
		while not sim.current_match.is_complete:
			var r: PossessionResult = sim.step_possession()
			if r.foul_out_occurred and r.offense_side == FranchiseSide.Side.AWAY:
				var fo_player: Player = home.roster.get_player(r.fouled_out_player_id)
				if fo_player.primary_position == PrimaryPosition.Position.SG:
					assert_eq(r.replacement_player_id, preferred_deep_sg)
					found_check = true
					break
		if found_check:
			break
	assert_true(found_check, "Foul-out replacement should follow custom Rotation depth_chart order.")

	# Also verify acute in-match injury replacement follows custom Rotation depth_chart order
	var inj_tuning: SimulationTuningConfig = SimulationTuningConfig.default_config().with_overrides({
		"injuries.acute_base_rate_per_min": 0.04,
	})
	var inj_config := MatchConfig.with_tuning(inj_tuning)
	var inj_checked: bool = false
	for seed_val in range(1, 81):
		var m2: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var h2: Franchise = m2["home"]
		var a2: Franchise = m2["away"]
		var preferred_deep_sg2: String = h2.roster.players[10].id
		var reordered2 := PackedStringArray()
		for sid in h2.starting_lineup.player_ids:
			reordered2.append(sid)
		reordered2.append(preferred_deep_sg2)
		for p in h2.roster.players:
			if not reordered2.has(p.id):
				reordered2.append(p.id)
		h2.rotation.depth_chart = reordered2

		var sim2 := MatchSimulator.new(inj_config, h2, a2, seed_val)
		for _step in range(30):
			if sim2.current_match.is_complete:
				break
			var was_on_bench: bool = not sim2.current_match.home_lineup.contains(preferred_deep_sg2)
			var r2: PossessionResult = sim2.step_possession()
			if r2.injury_occurred and r2.injury_event != null and r2.injury_event.side == FranchiseSide.Side.HOME:
				var inj_player: Player = h2.roster.get_player(r2.injury_event.player_id)
				if was_on_bench and inj_player.primary_position == PrimaryPosition.Position.SG:
					assert_eq(r2.injury_event.replacement_player_id, preferred_deep_sg2)
					inj_checked = true
					break
		if inj_checked:
			break
	assert_true(inj_checked, "Acute injury replacement should follow custom Rotation depth_chart order.")


func test_auto_coach_manages_endgame_auto_toggles_and_respects_force_off() -> void:
	var config := MatchConfig.default_config()
	var observed_endgame_cmd: bool = false
	for seed_val in range(501, 526):
		var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var home: Franchise = matchup["home"]
		var away: Franchise = matchup["away"]
		# Force OFF bleed_clock and hurry_up_three on AWAY so AutoCoach must not shift AWAY's pace
		away.gameplan.bleed_clock = Gameplan.EndgameToggle.FORCE_OFF
		away.gameplan.hurry_up_three = Gameplan.EndgameToggle.FORCE_OFF
		away.gameplan.intentional_foul = Gameplan.EndgameToggle.FORCE_OFF

		var sim := MatchSimulator.new(config, home, away, seed_val)
		var coach := AutoCoach.new()
		while not sim.current_match.is_complete:
			var res: PossessionResult = sim.step_possession()
			coach.observe_possession(res)
			if not sim.current_match.is_complete:
				var home_cmds: Array[CoachCommand] = coach.step_side(sim, FranchiseSide.Side.HOME, res)
				var away_cmds: Array[CoachCommand] = coach.step_side(sim, FranchiseSide.Side.AWAY, res)
				for cmd in home_cmds:
					if cmd.type == CoachCommand.Type.UPDATE_GAMEPLAN:
						observed_endgame_cmd = true
				for cmd in away_cmds:
					assert_ne(cmd.type, CoachCommand.Type.UPDATE_GAMEPLAN, "AutoCoach must respect FORCE_OFF endgame toggles.")
	assert_true(observed_endgame_cmd, "AutoCoach should emit UPDATE_GAMEPLAN for AUTO endgame toggles in close final 2:00 stretches.")


func test_auto_coach_produces_realistic_nba_minute_splits_and_timeouts() -> void:
	var config := MatchConfig.default_config()
	var starter_total_mins: float = 0.0
	var starter_count: int = 0
	var main_bench_total_mins: float = 0.0
	var main_bench_count: int = 0
	var total_timeouts_called: int = 0

	var match_count: int = 12
	for seed_val in range(101, 101 + match_count):
		var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var home: Franchise = matchup["home"]
		var away: Franchise = matchup["away"]
		var sim := MatchSimulator.new(config, home, away, seed_val)
		var final_state: MatchState = AutoCoach.simulate_match(sim, true, true)
		total_timeouts_called += final_state.timeouts.size()

		for side_pair in [[home, final_state.box_score.home], [away, final_state.box_score.away]]:
			var fr: Franchise = side_pair[0]
			var fbox: FranchiseBoxScore = side_pair[1]
			var rot: Rotation = fr.rotation
			for pbox in fbox.players:
				var mins: float = float(pbox.seconds_played) / 60.0
				if rot.starting_lineup.contains(pbox.player_id):
					starter_total_mins += mins
					starter_count += 1
				elif rot.get_target_minutes(pbox.player_id) > 0:
					main_bench_total_mins += mins
					main_bench_count += 1

	var avg_starter_mpg: float = starter_total_mins / float(starter_count)
	var avg_bench_mpg: float = main_bench_total_mins / float(main_bench_count)
	assert_between(avg_starter_mpg, 30.0, 37.0, "Starter MPG should be in 30-37 range (got %.2f)." % avg_starter_mpg)
	assert_between(avg_bench_mpg, 14.0, 24.0, "Main bench MPG should be in 14-24 range (got %.2f)." % avg_bench_mpg)
	assert_gt(total_timeouts_called, 0, "AutoCoach should call sensible AI Timeouts across matches.")


func test_auto_coach_deploys_closing_lineup_in_competitive_q4() -> void:
	var config := MatchConfig.default_config()
	var observed_closing_checks: int = 0
	var closing_sixth_man_on_court: int = 0

	for seed_val in range(201, 221):
		var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var home: Franchise = matchup["home"]
		# Put 6th man (players[5]) into Closing Lineup instead of starter[0]
		var sixth_man_id: String = home.roster.players[5].id
		var custom_closing := Lineup.new(PackedStringArray([
			sixth_man_id,
			home.starting_lineup.player_ids[1],
			home.starting_lineup.player_ids[2],
			home.starting_lineup.player_ids[3],
			home.starting_lineup.player_ids[4],
		]))
		home.rotation.closing_lineup = custom_closing

		var sim := MatchSimulator.new(config, home, matchup["away"], seed_val)
		var coach := AutoCoach.new()
		while not sim.current_match.is_complete:
			var res: PossessionResult = sim.step_possession()
			coach.observe_possession(res)
			if not sim.current_match.is_complete:
				coach.step_side(sim, FranchiseSide.Side.HOME, res)
				coach.step_side(sim, FranchiseSide.Side.AWAY, res)
				var st: MatchState = sim.current_match
				var margin_abs: int = absi(st.box_score.home.points - st.box_score.away.points)
				if st.period == 4 and st.clock_seconds_remaining <= 240 and st.clock_seconds_remaining >= 60 and margin_abs <= 12 and sim.is_dead_ball:
					var sixth_box: PlayerBoxScore = _find_player_box(st.box_score.home, sixth_man_id)
					if sixth_box != null and sixth_box.personal_fouls < config.foul_out_limit and not st.home_injured_out_ids.has(sixth_man_id):
						observed_closing_checks += 1
						if st.home_lineup.contains(sixth_man_id):
							closing_sixth_man_on_court += 1

	assert_gt(observed_closing_checks, 0, "Should observe competitive Q4 dead-ball checkpoints.")
	assert_eq(closing_sixth_man_on_court, observed_closing_checks, "Eligible Closing Lineup 6th man should be deployed on court in competitive Q4.")


func test_auto_coach_clears_bench_in_q4_garbage_time() -> void:
	var config := MatchConfig.default_config()
	var strong: Franchise = _build_rated_franchise("str", "Titans", "TTN", 88)
	var weak: Franchise = _build_rated_franchise("wek", "Minnows", "MNW", 56)

	var garbage_time_matches: int = 0
	var deep_bench_played_matches: int = 0

	for seed_val in range(301, 316):
		var sim := MatchSimulator.new(config, strong, weak, seed_val)
		var coach := AutoCoach.new()
		var hit_garbage: bool = false
		while not sim.current_match.is_complete:
			var res: PossessionResult = sim.step_possession()
			coach.observe_possession(res)
			if not sim.current_match.is_complete:
				coach.step_side(sim, FranchiseSide.Side.HOME, res)
				coach.step_side(sim, FranchiseSide.Side.AWAY, res)
				var st: MatchState = sim.current_match
				var margin_abs: int = absi(st.box_score.home.points - st.box_score.away.points)
				if AutoCoach.is_garbage_time(st.period, config.regulation_periods, st.clock_seconds_remaining, margin_abs, config.tuning):
					hit_garbage = true

		if hit_garbage:
			garbage_time_matches += 1
			var deep_seconds: int = 0
			for pbox in sim.current_match.box_score.home.players:
				if strong.rotation.get_target_minutes(pbox.player_id) == 0:
					deep_seconds += pbox.seconds_played
			if deep_seconds > 0:
				deep_bench_played_matches += 1

	assert_gt(garbage_time_matches, 0, "Strong vs weak matchup should trigger Q4 garbage time.")
	assert_eq(deep_bench_played_matches, garbage_time_matches, "AutoCoach should clear the bench and play deep reserves in every garbage-time match.")


func test_auto_coach_quick_sim_is_bit_for_bit_deterministic_and_passes_tier1_invariants() -> void:
	var config := MatchConfig.default_config()

	# Bit-for-bit determinism for identical seed
	var m_a: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var m_b: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var sim_a := MatchSimulator.new(config, m_a["home"], m_a["away"], 2026)
	var sim_b := MatchSimulator.new(config, m_b["home"], m_b["away"], 2026)
	var final_a: MatchState = AutoCoach.simulate_match(sim_a, true, true)
	var final_b: MatchState = AutoCoach.simulate_match(sim_b, true, true)

	assert_eq(final_a.possession_count, final_b.possession_count)
	assert_eq(final_a.box_score.home.points, final_b.box_score.home.points)
	assert_eq(final_a.box_score.away.points, final_b.box_score.away.points)
	assert_eq(final_a.timeouts.size(), final_b.timeouts.size())
	assert_true(final_a.rng_state.equals(final_b.rng_state))
	for i in range(final_a.box_score.home.players.size()):
		assert_eq(final_a.box_score.home.players[i].seconds_played, final_b.box_score.home.players[i].seconds_played)
		assert_eq(final_a.box_score.home.players[i].points, final_b.box_score.home.players[i].points)

	# Multi-seed Tier 1 accounting invariants batch
	for seed_val in range(401, 431):
		var m: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var sim := MatchSimulator.new(config, m["home"], m["away"], seed_val)
		var st: MatchState = AutoCoach.simulate_match(sim, true, true)
		var box: MatchBoxScore = st.box_score
		assert_ne(box.home.points, box.away.points)
		var expected_seconds: int = Lineup.REQUIRED_SIZE * ((config.regulation_periods * config.quarter_length_seconds) + (box.overtime_count * config.overtime_length_seconds))
		assert_lte(absi(box.home.total_seconds_played - expected_seconds), 1)
		assert_lte(absi(box.away.total_seconds_played - expected_seconds), 1)
		assert_eq(box.home_missed_live_shots, box.home.offensive_rebounds + box.away.defensive_rebounds)
		assert_eq(box.away_missed_live_shots, box.away.offensive_rebounds + box.home.defensive_rebounds)
		for fbox in [box.home, box.away]:
			var pts_sum: int = 0
			for p in fbox.players:
				assert_between(p.personal_fouls, 0, config.foul_out_limit)
				assert_lte(p.field_goals_made, p.field_goals_attempted)
				assert_lte(p.three_pointers_made, p.three_pointers_attempted)
				assert_lte(p.free_throws_made, p.free_throws_attempted)
				pts_sum += p.points
			assert_eq(pts_sum, fbox.points)


func _find_player_box(fbox: FranchiseBoxScore, player_id: String) -> PlayerBoxScore:
	for p in fbox.players:
		if p.player_id == player_id:
			return p
	return null


func _build_rated_franchise(fid: String, fname: String, abbr: String, rating: int) -> Franchise:
	var positions: Array[PrimaryPosition.Position] = [
		PrimaryPosition.Position.PG,
		PrimaryPosition.Position.SG,
		PrimaryPosition.Position.SF,
		PrimaryPosition.Position.PF,
		PrimaryPosition.Position.C,
	]
	var players: Array[Player] = []
	var starters := PackedStringArray()
	for i in range(12):
		var pid: String = "%s-p%02d" % [fid, i + 1]
		var r: int = clampi(rating - (i / 5) * 4, 45, 95)
		var attrs := PlayerAttributes.new(r, r, r, r, r, r, r, r, r, r, r, r, r, r, r, r)
		players.append(Player.new(pid, "%s %d" % [fname, i + 1], i + 1, positions[i % 5], attrs))
		if i < Lineup.REQUIRED_SIZE:
			starters.append(pid)
	return Franchise.new(fid, fname, abbr, Roster.new(players), Lineup.new(starters))
