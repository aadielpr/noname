extends GutTest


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
					if cmd.type == CoachCommand.Type.UPDATE_GAMEPLAN:
						fail_test("Seed %d: AutoCoach must respect FORCE_OFF endgame toggles." % seed_val)
						return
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
