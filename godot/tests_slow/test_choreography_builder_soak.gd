extends GutTest


func test_multi_seed_batch_produces_valid_six_beat_choreography_without_mutating_rng() -> void:
	var builder := ChoreographyBuilder.new()
	var config := MatchConfig.default_config()
	var varied_seen: bool = false
	var ot_seen: bool = false
	var foul_out_seen: bool = false
	var possessions_checked: int = 0

	for seed_val in range(1, 201):
		if seed_val > 50 and ot_seen and foul_out_seen and varied_seen:
			break
		var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var sim := MatchSimulator.new(config, matchup["home"], matchup["away"], seed_val)
		while not sim.current_match.is_complete:
			var res: PossessionResult = sim.step_possession()
			possessions_checked += 1
			if res.overtime_started:
				ot_seen = true
			if res.foul_out_occurred:
				foul_out_seen = true
			var rng_before: Xoshiro256PlusPlusState = sim.current_match.rng_state
			var ch_a: ChoreographyBeat.PossessionChoreography = builder.build(res, 9001)
			var ch_b: ChoreographyBeat.PossessionChoreography = builder.build(res, 9001)
			var ch_alt: ChoreographyBeat.PossessionChoreography = builder.build(res, 9002)
			if not rng_before.equals(sim.current_match.rng_state):
				fail_test("Seed %d poss %d: ChoreographyBuilder mutated simulator RNG." % [seed_val, res.possession_number])
				return
			if ch_a.beats.size() != 6:
				fail_test("Seed %d poss %d: expected 6 beats, got %d." % [seed_val, res.possession_number, ch_a.beats.size()])
				return

			for b in range(6):
				var ba: ChoreographyBeat = ch_a.beats[b]
				var bb: ChoreographyBeat = ch_b.beats[b]
				if ba.duration_seconds <= 0.0:
					fail_test("Seed %d poss %d beat %d: non-positive duration %.3f." % [seed_val, res.possession_number, b, ba.duration_seconds])
					return
				if ba.ball_position.x < 0.0 or ba.ball_position.x > 1.0 or ba.ball_position.y < 0.0 or ba.ball_position.y > 1.0:
					fail_test("Seed %d poss %d beat %d: ball position out of bounds." % [seed_val, res.possession_number, b])
					return
				if ba.players.size() != 10:
					fail_test("Seed %d poss %d beat %d: expected 10 players, got %d." % [seed_val, res.possession_number, b, ba.players.size()])
					return
				var home_cnt: int = 0
				var away_cnt: int = 0
				for p_idx in range(10):
					var pa: ChoreographyBeat.PlayerCourtPosition = ba.players[p_idx]
					var pb: ChoreographyBeat.PlayerCourtPosition = bb.players[p_idx]
					if not pa.equals(pb):
						fail_test("Seed %d poss %d beat %d player %d: non-deterministic choreography." % [seed_val, res.possession_number, b, p_idx])
						return
					if pa.position.x < 0.0 or pa.position.x > 1.0 or pa.position.y < 0.0 or pa.position.y > 1.0:
						fail_test("Seed %d poss %d beat %d player %d: player position out of bounds." % [seed_val, res.possession_number, b, p_idx])
						return
					if pa.side == FranchiseSide.Side.HOME:
						home_cnt += 1
					else:
						away_cnt += 1
					if not pa.position.equals(ch_alt.beats[b].players[p_idx].position):
						varied_seen = true
				if home_cnt != 5 or away_cnt != 5:
					fail_test("Seed %d poss %d beat %d: expected 5v5 players, got %dv%d." % [seed_val, res.possession_number, b, home_cnt, away_cnt])
					return

	assert_gt(possessions_checked, 0)
	assert_true(varied_seen)
	assert_true(ot_seen)
	assert_true(foul_out_seen)
