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


func _make_synthetic_possession(
	home_lineup: Lineup,
	away_lineup: Lineup,
	offense_side: FranchiseSide.Side = FranchiseSide.Side.HOME
) -> PossessionResult:
	var res := PossessionResult.new()
	res.possession_number = 17
	res.period_before = 4
	res.period_after = 4
	res.clock_seconds_before = 90
	res.clock_seconds_after = 76
	res.clock_elapsed_seconds = 14
	res.offense_side = offense_side
	res.outcome = PossessionResult.Outcome.MADE_TWO_POINT
	var off_lineup: Lineup = home_lineup if offense_side == FranchiseSide.Side.HOME else away_lineup
	res.shooter_player_id = off_lineup.player_ids[2]
	res.assister_player_id = off_lineup.player_ids[0]
	res.points_scored = 2
	res.home_lineup_before = home_lineup
	res.away_lineup_before = away_lineup
	res.home_lineup = home_lineup
	res.away_lineup = away_lineup
	res.has_shot_zone = true
	res.shot_zone = ShotZone.Zone.AT_RIM
	res.shot_clock_phase = ShotClockPhase.Phase.HALF_COURT
	res.offensive_scheme = OffensiveScheme.Scheme.BALANCED
	res.defensive_scheme = DefensiveScheme.Scheme.BALANCED_MAN
	return res


func _find_player_pos(beat: ChoreographyBeat, player_id: String) -> CourtPoint:
	for p in beat.players:
		if p.player_id == player_id:
			return p.position
	return null


func _dist_to_right_hoop(pt: CourtPoint) -> float:
	var dx: float = pt.x - ChoreographyBuilder.RIGHT_HOOP_X
	var dy: float = pt.y - ChoreographyBuilder.CENTER_Y
	return sqrt(dx * dx + dy * dy)


func test_choreography_positions_shooter_by_actual_shot_zone() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var away: Franchise = matchup["away"]
	var builder := ChoreographyBuilder.new()

	var zone_positions: Dictionary = {}
	for zone in ShotZone.all():
		var poss: PossessionResult = _make_synthetic_possession(home.starting_lineup, away.starting_lineup, FranchiseSide.Side.HOME)
		poss.has_shot_zone = true
		poss.shot_zone = zone
		poss.outcome = PossessionResult.Outcome.MADE_THREE_POINT if ShotZone.is_three_pointer(zone) else PossessionResult.Outcome.MADE_TWO_POINT
		var ch: ChoreographyBeat.PossessionChoreography = builder.build(poss, 9001)
		var action_beat: ChoreographyBeat = ch.beats[4]
		var pos: CourtPoint = _find_player_pos(action_beat, poss.shooter_player_id)
		assert_not_null(pos)
		zone_positions[zone] = pos

	var rim_pos: CourtPoint = zone_positions[ShotZone.Zone.AT_RIM]
	var short_mid_pos: CourtPoint = zone_positions[ShotZone.Zone.SHORT_MID]
	var long_mid_pos: CourtPoint = zone_positions[ShotZone.Zone.LONG_MID]
	var corner3_pos: CourtPoint = zone_positions[ShotZone.Zone.CORNER_3]
	var ab3_pos: CourtPoint = zone_positions[ShotZone.Zone.ABOVE_BREAK_3]

	# At Rim is closest to the hoop; Short Mid is further than At Rim; Long Mid is further than Short Mid
	assert_lt(_dist_to_right_hoop(rim_pos), 0.10, "At Rim shooter should be right at the rim.")
	assert_lt(_dist_to_right_hoop(rim_pos), _dist_to_right_hoop(short_mid_pos), "Short Mid should be further from rim than At Rim.")
	assert_lt(_dist_to_right_hoop(short_mid_pos), _dist_to_right_hoop(long_mid_pos), "Long Mid should be further from rim than Short Mid.")
	# Corner 3 is deep in the corner (near baseline and sideline)
	assert_gt(corner3_pos.x, 0.84, "Corner 3 should be deep toward the baseline.")
	assert_true(corner3_pos.y < 0.14 or corner3_pos.y > 0.86, "Corner 3 should be near the sideline.")
	# Above-the-Break 3 is outside the arc in front of the basket
	assert_lt(ab3_pos.x, 0.76, "Above-the-Break 3 should be behind the top/wing arc.")
	assert_between(ab3_pos.y, 0.12, 0.88)


func test_choreography_reflects_shot_clock_phase_tempo_and_six_to_seven_second_pacing() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var away: Franchise = matchup["away"]
	var builder := ChoreographyBuilder.new()

	var trans_poss: PossessionResult = _make_synthetic_possession(home.starting_lineup, away.starting_lineup)
	trans_poss.shot_clock_phase = ShotClockPhase.Phase.TRANSITION
	var hc_poss: PossessionResult = _make_synthetic_possession(home.starting_lineup, away.starting_lineup)
	hc_poss.shot_clock_phase = ShotClockPhase.Phase.HALF_COURT
	var late_poss: PossessionResult = _make_synthetic_possession(home.starting_lineup, away.starting_lineup)
	late_poss.shot_clock_phase = ShotClockPhase.Phase.LATE_CLOCK

	var trans_ch: ChoreographyBeat.PossessionChoreography = builder.build(trans_poss, 9001)
	var hc_ch: ChoreographyBeat.PossessionChoreography = builder.build(hc_poss, 9001)
	var late_ch: ChoreographyBeat.PossessionChoreography = builder.build(late_poss, 9001)

	var trans_dur: float = 0.0
	for b in trans_ch.beats:
		trans_dur += b.duration_seconds
	var hc_dur: float = 0.0
	for b in hc_ch.beats:
		hc_dur += b.duration_seconds
	var late_dur: float = 0.0
	for b in late_ch.beats:
		late_dur += b.duration_seconds

	assert_lt(trans_dur, hc_dur - 0.8, "Transition possessions must animate noticeably faster than Half-Court.")
	assert_between(hc_dur, 6.0, 7.2, "Half-Court 1x pacing should be ~6-7s per possession.")
	assert_gt(late_dur, hc_dur, "Late-Clock possessions should grind longer than standard Half-Court.")

	# Verify full-match average 1x possession duration is in the ~6-7s band
	var sim := MatchSimulator.new(MatchConfig.default_config(), home, away, 12345)
	var total_dur: float = 0.0
	var count: int = 0
	while not sim.current_match.is_complete:
		var p: PossessionResult = sim.step_possession()
		var ch: ChoreographyBeat.PossessionChoreography = builder.build(p, 9001)
		for b in ch.beats:
			total_dur += b.duration_seconds
		count += 1
	var avg_dur: float = total_dur / float(maxi(1, count))
	assert_between(avg_dur, 5.8, 7.2, "Average 1x possession duration across a full match should be ~6-7s.")


func test_choreography_adapts_formations_to_offensive_and_defensive_schemes() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var away: Franchise = matchup["away"]
	var builder := ChoreographyBuilder.new()

	# Compare Pace & Space (5-Out) vs Paint / Post Attack offensive spacing
	var pns_poss: PossessionResult = _make_synthetic_possession(home.starting_lineup, away.starting_lineup)
	pns_poss.offensive_scheme = OffensiveScheme.Scheme.PACE_AND_SPACE
	var post_poss: PossessionResult = _make_synthetic_possession(home.starting_lineup, away.starting_lineup)
	post_poss.offensive_scheme = OffensiveScheme.Scheme.PAINT_POST

	var pns_set: ChoreographyBeat = builder.build(pns_poss, 9001).beats[2]
	var post_set: ChoreographyBeat = builder.build(post_poss, 9001).beats[2]

	var pns_avg_dist: float = 0.0
	var post_avg_dist: float = 0.0
	for i in range(5):
		pns_avg_dist += _dist_to_right_hoop(pns_set.players[i].position)
		post_avg_dist += _dist_to_right_hoop(post_set.players[i].position)
	pns_avg_dist /= 5.0
	post_avg_dist /= 5.0
	assert_gt(pns_avg_dist, post_avg_dist + 0.05, "Pace & Space should space offense noticeably further from the hoop than Paint/Post.")

	# Compare Pack the Paint vs Switch Everything defensive positioning
	var pack_poss: PossessionResult = _make_synthetic_possession(home.starting_lineup, away.starting_lineup)
	pack_poss.offensive_scheme = OffensiveScheme.Scheme.PACE_AND_SPACE
	pack_poss.defensive_scheme = DefensiveScheme.Scheme.PACK_THE_PAINT
	var switch_poss: PossessionResult = _make_synthetic_possession(home.starting_lineup, away.starting_lineup)
	switch_poss.offensive_scheme = OffensiveScheme.Scheme.PACE_AND_SPACE
	switch_poss.defensive_scheme = DefensiveScheme.Scheme.SWITCH_EVERYTHING

	var pack_set: ChoreographyBeat = builder.build(pack_poss, 9001).beats[2]
	var switch_set: ChoreographyBeat = builder.build(switch_poss, 9001).beats[2]

	var pack_def_dist: float = 0.0
	var switch_def_dist: float = 0.0
	for i in range(5, 10):
		pack_def_dist += _dist_to_right_hoop(pack_set.players[i].position)
		switch_def_dist += _dist_to_right_hoop(switch_set.players[i].position)
	pack_def_dist /= 5.0
	switch_def_dist /= 5.0
	assert_lt(pack_def_dist, switch_def_dist - 0.05, "Pack the Paint should pull defenders closer to the hoop than Switch Everything.")

	# Verify Blitz/Trap brings two defenders close to the ball handler
	var blitz_poss: PossessionResult = _make_synthetic_possession(home.starting_lineup, away.starting_lineup)
	blitz_poss.defensive_scheme = DefensiveScheme.Scheme.BLITZ_TRAP
	var blitz_set: ChoreographyBeat = builder.build(blitz_poss, 9001).beats[2]
	var handler_pos: CourtPoint = _find_player_pos(blitz_set, blitz_poss.assister_player_id)
	var close_defenders: int = 0
	for i in range(5, 10):
		var d: CourtPoint = blitz_set.players[i].position
		var dist: float = sqrt(pow(d.x - handler_pos.x, 2) + pow(d.y - handler_pos.y, 2))
		if dist < 0.12:
			close_defenders += 1
	assert_gte(close_defenders, 2, "Blitz/Trap should converge at least 2 defenders onto the ball handler.")


func test_choreography_reflects_assist_passer_and_timeout_half_court_inbound() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var away: Franchise = matchup["away"]
	var builder := ChoreographyBuilder.new()

	var poss: PossessionResult = _make_synthetic_possession(home.starting_lineup, away.starting_lineup, FranchiseSide.Side.HOME)
	poss.assister_player_id = home.starting_lineup.player_ids[1]
	poss.shooter_player_id = home.starting_lineup.player_ids[3]
	poss.advanced_from_timeout = true
	poss.shot_zone = ShotZone.Zone.CORNER_3
	poss.outcome = PossessionResult.Outcome.MADE_THREE_POINT

	var ch: ChoreographyBeat.PossessionChoreography = builder.build(poss, 9001)
	# Beat 0: Half-court sideline inbound (all offensive players & ball in frontcourt x >= 0.48)
	var inbound_beat: ChoreographyBeat = ch.beats[0]
	assert_gt(inbound_beat.ball_position.x, 0.48, "Timeout-advanced inbound ball should start in the frontcourt.")
	for i in range(5):
		assert_gt(inbound_beat.players[i].position.x, 0.48, "Timeout-advanced offense should inbound from the frontcourt.")

	# Beat 2 (SET_ACTION) carrier is assister; Beat 3 (PASS) transitions to shooter
	assert_eq(ch.beats[2].ball_carrier_player_id, poss.assister_player_id)
	assert_eq(ch.beats[3].ball_carrier_player_id, poss.shooter_player_id)

	# Away side timeout-advanced inbound should mirror to left frontcourt (x <= 0.52)
	var away_poss: PossessionResult = _make_synthetic_possession(home.starting_lineup, away.starting_lineup, FranchiseSide.Side.AWAY)
	away_poss.advanced_from_timeout = true
	var away_ch: ChoreographyBeat.PossessionChoreography = builder.build(away_poss, 9001)
	assert_lt(away_ch.beats[0].ball_position.x, 0.52, "Away timeout-advanced inbound should mirror into left frontcourt.")
