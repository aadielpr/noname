extends GutTest


func test_multi_seed_batch_produces_valid_six_beat_choreography_without_mutating_rng() -> void:
	var builder := ChoreographyBuilder.new()
	var config := MatchConfig.default_config()
	var varied_seen: bool = false
	var ot_seen: bool = false
	var foul_out_seen: bool = false

	for seed_val in range(1, 201):
		if seed_val > 50 and ot_seen and foul_out_seen and varied_seen:
			break
		var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var sim := MatchSimulator.new(config, matchup["home"], matchup["away"], seed_val)
		while not sim.current_match.is_complete:
			var res: PossessionResult = sim.step_possession()
			if res.overtime_started:
				ot_seen = true
			if res.foul_out_occurred:
				foul_out_seen = true
			var rng_before: Xoshiro256PlusPlusState = sim.current_match.rng_state
			var ch_a: ChoreographyBeat.PossessionChoreography = builder.build(res, 9001)
			var ch_b: ChoreographyBeat.PossessionChoreography = builder.build(res, 9001)
			var ch_alt: ChoreographyBeat.PossessionChoreography = builder.build(res, 9002)
			assert_true(rng_before.equals(sim.current_match.rng_state))
			assert_eq(ch_a.beats.size(), 6)

			for b in range(6):
				var ba: ChoreographyBeat = ch_a.beats[b]
				var bb: ChoreographyBeat = ch_b.beats[b]
				assert_gt(ba.duration_seconds, 0.0)
				assert_between(ba.ball_position.x, 0.0, 1.0)
				assert_between(ba.ball_position.y, 0.0, 1.0)
				assert_eq(ba.players.size(), 10)
				var home_cnt: int = 0
				var away_cnt: int = 0
				for p_idx in range(10):
					var pa: ChoreographyBeat.PlayerCourtPosition = ba.players[p_idx]
					var pb: ChoreographyBeat.PlayerCourtPosition = bb.players[p_idx]
					assert_true(pa.equals(pb))
					assert_between(pa.position.x, 0.0, 1.0)
					assert_between(pa.position.y, 0.0, 1.0)
					if pa.side == FranchiseSide.Side.HOME:
						home_cnt += 1
					else:
						away_cnt += 1
					if not pa.position.equals(ch_alt.beats[b].players[p_idx].position):
						varied_seen = true
				assert_eq(home_cnt, 5)
				assert_eq(away_cnt, 5)

	assert_true(varied_seen)
	assert_true(ot_seen)
	assert_true(foul_out_seen)


func test_quick_sim_and_live_2d_produce_bit_for_bit_identical_state() -> void:
	var builder := ChoreographyBuilder.new()
	var m_live: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var m_quick: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var live_sim := MatchSimulator.new(MatchConfig.default_config(), m_live["home"], m_live["away"], 42)
	var quick_sim := MatchSimulator.new(MatchConfig.default_config(), m_quick["home"], m_quick["away"], 42)

	while not live_sim.current_match.is_complete:
		builder.build(live_sim.step_possession(), 777)

	var quick_final: MatchState = quick_sim.simulate_to_end()
	assert_true(quick_final.rng_state.equals(live_sim.current_match.rng_state))
	assert_eq(quick_final.box_score.home.points, live_sim.current_match.box_score.home.points)
	assert_eq(quick_final.box_score.away.points, live_sim.current_match.box_score.away.points)
	assert_eq(quick_final.possession_count, live_sim.current_match.possession_count)
