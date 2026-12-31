extends GutTest


func test_initial_frame_shows_ten_starters_at_tip_off() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var sim := MatchSimulator.new(MatchConfig.default_config(), matchup["home"], matchup["away"], 20260001)
	var options := LiveMatchPlayback.PlaybackOptions.new(sim, ChoreographyBuilder.new(), 9001)
	var playback := LiveMatchPlayback.new(options)

	var f: LiveMatchPlayback.LiveMatchFrame = playback.current_frame
	assert_false(playback.is_complete)
	assert_false(playback.is_paused)
	assert_eq(playback.speed_multiplier, 1.0)
	assert_eq(playback.play_by_play_log.size(), 0)
	assert_eq(f.scorebug.period_label, "Q1")
	assert_eq(f.scorebug.clock_text, "12:00")
	assert_eq(f.scorebug.shot_clock_text, ":24")
	assert_eq(f.players.size(), 10)
	assert_almost_eq(f.ball_position.x, 0.50, 0.001)
	assert_almost_eq(f.ball_position.y, 0.50, 0.001)


func test_advance_commits_score_and_pbp_only_after_final_beat() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var builder := ChoreographyBuilder.new()
	var sim := MatchSimulator.new(MatchConfig.default_config(), matchup["home"], matchup["away"], 20260001)
	var playback := LiveMatchPlayback.new(LiveMatchPlayback.PlaybackOptions.new(sim, builder, 9001))

	var ref_sim := MatchSimulator.new(MatchConfig.default_config(), matchup["home"], matchup["away"], 20260001)
	var ref_poss: PossessionResult = ref_sim.step_possession()
	var ref_ch: ChoreographyBeat.PossessionChoreography = builder.build(ref_poss, 9001)
	var total_dur: float = 0.0
	for b in ref_ch.beats:
		total_dur += b.duration_seconds

	var elapsed: float = 0.0
	var saw_arc: bool = false
	while elapsed + 0.1 < total_dur - 0.05:
		var res: LiveMatchPlayback.LiveMatchAdvanceResult = playback.advance(0.1)
		elapsed += 0.1
		assert_eq(res.newly_completed_entries.size(), 0)
		assert_eq(playback.play_by_play_log.size(), 0)
		if res.frame.ball_arc_height > 0.01:
			saw_arc = true
	assert_true(saw_arc)

	var final_res: LiveMatchPlayback.LiveMatchAdvanceResult = playback.advance(total_dur - elapsed + 0.05)
	assert_eq(final_res.newly_completed_entries.size(), 1)
	assert_eq(playback.play_by_play_log.size(), 1)
	assert_eq(final_res.frame.scorebug.home_score, ref_poss.home_score)
	assert_eq(final_res.frame.scorebug.away_score, ref_poss.away_score)


func test_pause_speed_timeout_and_simulate_to_end() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var sim := MatchSimulator.new(MatchConfig.default_config(), home, matchup["away"], 42)
	var options := LiveMatchPlayback.PlaybackOptions.new(sim, ChoreographyBuilder.new(), 9001)
	var playback := LiveMatchPlayback.new(options)

	playback.set_paused(true)
	assert_eq(playback.advance(5.0).newly_completed_entries.size(), 0)
	playback.set_paused(false)
	playback.set_speed(4.0)
	playback.advance(0.25)

	var to_res: LiveMatchPlayback.LiveCoachCommandResult = playback.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME))
	assert_true(to_res.command_result.accepted)
	assert_true(playback.is_paused)
	assert_true(playback.is_at_stoppage)
	assert_eq(to_res.frame.scorebug.home_timeouts.remaining, 6)

	var bench_in: String = ""
	for p in home.roster.players:
		if not playback.committed_home_lineup.contains(p.id):
			bench_in = p.id
			break
	var out_id: String = playback.committed_home_lineup.player_ids[0]
	var sub_res: LiveMatchPlayback.LiveCoachCommandResult = playback.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, out_id, bench_in))
	assert_true(sub_res.command_result.accepted)
	assert_true(sub_res.command_result.applied_immediately)
	assert_true(playback.committed_home_lineup.contains(bench_in))

	var end_res: LiveMatchPlayback.LiveMatchAdvanceResult = playback.simulate_to_end()
	assert_true(playback.is_complete)
	assert_gt(end_res.frame.scorebug.home_score + end_res.frame.scorebug.away_score, 0)
	assert_ne(end_res.frame.scorebug.home_score, end_res.frame.scorebug.away_score)
	assert_gt(playback.play_by_play_log.size(), 0)


func test_supported_speeds_1x_2x_4x_8x_scale_advance_rate() -> void:
	assert_eq(LiveMatchPlayback.SUPPORTED_SPEEDS, [1.0, 2.0, 4.0, 8.0])

	var matchup_a: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var matchup_b: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var pb_1x := LiveMatchPlayback.new(LiveMatchPlayback.PlaybackOptions.new(MatchSimulator.new(MatchConfig.default_config(), matchup_a["home"], matchup_a["away"], 101), ChoreographyBuilder.new(), 9001))
	var pb_8x := LiveMatchPlayback.new(LiveMatchPlayback.PlaybackOptions.new(MatchSimulator.new(MatchConfig.default_config(), matchup_b["home"], matchup_b["away"], 101), ChoreographyBuilder.new(), 9001))

	pb_1x.set_speed(1.0)
	pb_8x.set_speed(8.0)

	pb_1x.advance(8.0)
	pb_8x.advance(1.0)

	assert_eq(pb_1x.play_by_play_log.size(), pb_8x.play_by_play_log.size())
	assert_eq(pb_1x.current_frame.possession_number, pb_8x.current_frame.possession_number)
	assert_eq(pb_1x.current_frame.beat_index, pb_8x.current_frame.beat_index)
	assert_almost_eq(pb_1x.current_frame.beat_progress, pb_8x.current_frame.beat_progress, 0.001)


func test_simulate_quarter_advances_to_end_of_current_period() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var sim := MatchSimulator.new(MatchConfig.default_config(), matchup["home"], matchup["away"], 202)
	var options := LiveMatchPlayback.PlaybackOptions.new(sim, ChoreographyBuilder.new(), 9001)
	var playback := LiveMatchPlayback.new(options)

	var q1_res: LiveMatchPlayback.LiveMatchAdvanceResult = playback.simulate_quarter()
	assert_false(playback.is_complete)
	assert_true(playback.is_paused)
	assert_eq(q1_res.frame.scorebug.period, 2)
	assert_eq(q1_res.frame.scorebug.clock_seconds_remaining, 720)
	assert_gt(q1_res.newly_completed_entries.size(), 10)
	assert_eq(playback.committed_box_score.home.points, sim.current_match.box_score.home.points)

	# Start Q2 mid-possession, then simulate rest of Q2
	playback.set_paused(false)
	playback.advance(1.0)
	var q2_res: LiveMatchPlayback.LiveMatchAdvanceResult = playback.simulate_quarter()
	assert_false(playback.is_complete)
	assert_true(playback.is_paused)
	assert_eq(q2_res.frame.scorebug.period, 3)
	assert_eq(q2_res.frame.scorebug.clock_seconds_remaining, 720)


func test_simulate_to_clutch_stops_at_q4_three_minutes_when_close_or_finishes_when_blowout() -> void:
	var saw_clutch_stop: bool = false
	var saw_blowout_finish: bool = false

	for seed_val in range(1, 25):
		if saw_clutch_stop and saw_blowout_finish:
			break
		var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var sim := MatchSimulator.new(MatchConfig.default_config(), matchup["home"], matchup["away"], seed_val)
		var opts := LiveMatchPlayback.PlaybackOptions.new(sim, ChoreographyBuilder.new(), 9001)
		opts.auto_coach = AutoCoach.new()
		opts.home_auto_coach_enabled = true
		opts.away_auto_coach_enabled = true
		var playback := LiveMatchPlayback.new(opts)
		var res: LiveMatchPlayback.LiveMatchAdvanceResult = playback.simulate_to_clutch()

		if playback.is_complete:
			saw_blowout_finish = true
			assert_false(playback.is_paused)
		else:
			saw_clutch_stop = true
			assert_true(playback.is_paused)
			assert_gte(res.frame.scorebug.period, 4)
			assert_lte(res.frame.scorebug.clock_seconds_remaining, 180)
			assert_lte(absi(res.frame.scorebug.home_score - res.frame.scorebug.away_score), 12)

	assert_true(saw_clutch_stop, "Should encounter at least one competitive match stopping at Clutch (Q4 <= 3:00, margin <= 12).")
	assert_true(saw_blowout_finish, "Should encounter at least one non-clutch match finishing to completion.")


func test_two_way_jump_in_attaches_cleanly_to_in_progress_simulator() -> void:
	var m_jump: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var m_ref: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var sim_jump := MatchSimulator.new(MatchConfig.default_config(), m_jump["home"], m_jump["away"], 303)
	var sim_ref := MatchSimulator.new(MatchConfig.default_config(), m_ref["home"], m_ref["away"], 303)

	var coach_jump := AutoCoach.new()
	for _i in range(45):
		var p: PossessionResult = sim_jump.step_possession()
		coach_jump.observe_possession(p)
		if not sim_jump.current_match.is_complete:
			coach_jump.step_side(sim_jump, FranchiseSide.Side.HOME, p)
			coach_jump.step_side(sim_jump, FranchiseSide.Side.AWAY, p)

	var jump_opts := LiveMatchPlayback.PlaybackOptions.new(sim_jump, ChoreographyBuilder.new(), 9001)
	jump_opts.auto_coach = coach_jump
	jump_opts.home_auto_coach_enabled = true
	jump_opts.away_auto_coach_enabled = true
	var playback: LiveMatchPlayback = LiveMatchPlayback.jump_in(jump_opts)

	assert_eq(playback.current_frame.possession_number, sim_jump.current_match.possession_count)
	assert_eq(playback.current_frame.scorebug.period, sim_jump.current_match.period)
	assert_eq(playback.current_frame.scorebug.clock_seconds_remaining, sim_jump.current_match.clock_seconds_remaining)
	assert_eq(playback.current_frame.scorebug.home_score, sim_jump.current_match.box_score.home.points)
	assert_eq(playback.current_frame.scorebug.away_score, sim_jump.current_match.box_score.away.points)
	assert_eq(playback.committed_home_lineup.player_ids, sim_jump.current_match.home.lineup.player_ids)
	assert_eq(playback.committed_away_lineup.player_ids, sim_jump.current_match.away.lineup.player_ids)
	assert_eq(playback.current_frame.players.size(), 10)

	# Advance live for several possessions, then hand back to simulate_to_end
	for _j in range(20):
		playback.advance(1.0)
	playback.simulate_to_end()

	var ref_final: MatchState = AutoCoach.simulate_match(sim_ref, true, true)
	assert_true(ref_final.rng_state.equals(sim_jump.current_match.rng_state))
	assert_eq(ref_final.box_score.home.points, playback.committed_box_score.home.points)
	assert_eq(ref_final.box_score.away.points, playback.committed_box_score.away.points)
	assert_eq(ref_final.possession_count, sim_jump.current_match.possession_count)


func test_live_dispatch_of_all_expanded_coach_commands() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var sim := MatchSimulator.new(MatchConfig.default_config(), home, matchup["away"], 404)
	var options := LiveMatchPlayback.PlaybackOptions.new(sim, ChoreographyBuilder.new(), 9001)
	var playback := LiveMatchPlayback.new(options)
	var rng_before: Xoshiro256PlusPlusState = sim.current_match.rng_state

	# 1. UPDATE_GAMEPLAN
	var gp := Gameplan.default_gameplan()
	gp.offensive_scheme = OffensiveScheme.Scheme.PACE_AND_SPACE
	gp.defensive_scheme = DefensiveScheme.Scheme.ZONE_2_3
	gp.pace = Gameplan.PaceDial.FAST
	var gp_res: LiveMatchPlayback.LiveCoachCommandResult = playback.submit_command(
		CoachCommand.update_gameplan(FranchiseSide.Side.HOME, gp)
	)
	assert_true(gp_res.command_result.accepted)
	assert_eq(sim.current_match.home.gameplan.offensive_scheme, OffensiveScheme.Scheme.PACE_AND_SPACE)
	assert_eq(sim.current_match.home.gameplan.defensive_scheme, DefensiveScheme.Scheme.ZONE_2_3)

	# 2. SET_AUTO_SUBS
	var auto_res: LiveMatchPlayback.LiveCoachCommandResult = playback.submit_command(
		CoachCommand.set_auto_subs(FranchiseSide.Side.HOME, false)
	)
	assert_true(auto_res.command_result.accepted)
	assert_false(sim.current_match.home.auto_subs_enabled)

	# 3. CALL_TIMEOUT + 4. QUEUE_SUBSTITUTION with Manual Lock
	var to_res: LiveMatchPlayback.LiveCoachCommandResult = playback.submit_command(
		CoachCommand.call_timeout(FranchiseSide.Side.HOME)
	)
	assert_true(to_res.command_result.accepted)
	assert_true(playback.is_paused)

	var out_id: String = playback.committed_home_lineup.player_ids[0]
	var in_id: String = home.roster.players[5].id
	var sub_res: LiveMatchPlayback.LiveCoachCommandResult = playback.submit_command(
		CoachCommand.queue_substitution(FranchiseSide.Side.HOME, out_id, in_id, true)
	)
	assert_true(sub_res.command_result.accepted)
	assert_true(sub_res.command_result.applied_immediately)
	assert_true(playback.committed_home_lineup.contains(in_id))
	assert_gt(int(sim.current_match.home.manual_locks.get(in_id, 0)), 0)
	assert_true(rng_before.equals(sim.current_match.rng_state), "CoachCommands must never mutate simulation RNG.")


func test_auto_pause_config_mandatory_injury_and_configurable_triggers() -> void:
	var injury_only_cfg: AutoPauseConfig = AutoPauseConfig.injury_only(FranchiseSide.Side.HOME)
	assert_true(injury_only_cfg.pause_on_injury, "Injury Auto-Pause must always be mandatory.")
	assert_false(injury_only_cfg.pause_on_foul_trouble)
	assert_false(injury_only_cfg.pause_on_opponent_run)
	assert_false(injury_only_cfg.pause_on_final_two_minutes_close)

	# 1. Mandatory Injury Auto-Pause (elevated injury rate so it triggers deterministically)
	var inj_tuning := SimulationTuningConfig.default_config()
	inj_tuning.set_override("injuries.acute_base_rate_per_min", 0.25)
	var inj_matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var inj_sim := MatchSimulator.new(MatchConfig.with_tuning(inj_tuning), inj_matchup["home"], inj_matchup["away"], 505)
	var inj_opts := LiveMatchPlayback.PlaybackOptions.new(inj_sim, ChoreographyBuilder.new(), 9001)
	inj_opts.auto_pause_config = injury_only_cfg
	var inj_pb := LiveMatchPlayback.new(inj_opts)
	var inj_trigger: AutoPauseConfig.AutoPauseTrigger = null
	for _i in range(80):
		if inj_pb.is_complete:
			break
		var adv: LiveMatchPlayback.LiveMatchAdvanceResult = inj_pb.advance(10.0)
		if adv.auto_pause_trigger != null:
			inj_trigger = adv.auto_pause_trigger
			break
	assert_not_null(inj_trigger, "Mandatory injury Auto-Pause should fire even with injury_only config.")
	assert_eq(inj_trigger.reason, AutoPauseConfig.TriggerReason.INJURY)
	assert_false(inj_trigger.player_id.is_empty())
	assert_true(inj_pb.is_paused)

	# 1b. Mandatory injury Auto-Pause also interrupts simulate_quarter() mid-quarter
	var q_inj_matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var q_inj_sim := MatchSimulator.new(MatchConfig.with_tuning(inj_tuning), q_inj_matchup["home"], q_inj_matchup["away"], 505)
	var q_inj_opts := LiveMatchPlayback.PlaybackOptions.new(q_inj_sim, ChoreographyBuilder.new(), 9001)
	q_inj_opts.auto_pause_config = injury_only_cfg
	var q_inj_pb := LiveMatchPlayback.new(q_inj_opts)
	var q_inj_res: LiveMatchPlayback.LiveMatchAdvanceResult = q_inj_pb.simulate_quarter()
	assert_not_null(q_inj_res.auto_pause_trigger, "Mandatory injury Auto-Pause should also interrupt simulate_quarter().")
	assert_eq(q_inj_res.auto_pause_trigger.reason, AutoPauseConfig.TriggerReason.INJURY)
	assert_true(q_inj_pb.is_paused)

	# 2. Configurable triggers: Foul Trouble, Opponent 8-0 Run, Final 2:00 within 6 pts
	var saw_foul_trouble: bool = false
	var saw_opp_run: bool = false
	var saw_final_2m: bool = false

	for seed_val in range(1, 30):
		if saw_foul_trouble and saw_opp_run and saw_final_2m:
			break
		var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var sim := MatchSimulator.new(MatchConfig.default_config(), matchup["home"], matchup["away"], seed_val)
		var cfg := AutoPauseConfig.default_config(FranchiseSide.Side.HOME)
		var opts := LiveMatchPlayback.PlaybackOptions.new(sim, ChoreographyBuilder.new(), 9001)
		opts.auto_coach = AutoCoach.new()
		opts.home_auto_coach_enabled = true
		opts.away_auto_coach_enabled = true
		opts.auto_pause_config = cfg
		var pb := LiveMatchPlayback.new(opts)
		while not pb.is_complete:
			var adv: LiveMatchPlayback.LiveMatchAdvanceResult = pb.advance(10.0)
			if adv.auto_pause_trigger != null:
				assert_true(pb.is_paused)
				var trig: AutoPauseConfig.AutoPauseTrigger = adv.auto_pause_trigger
				if trig.reason == AutoPauseConfig.TriggerReason.FOUL_TROUBLE:
					saw_foul_trouble = true
					assert_eq(trig.side, FranchiseSide.Side.HOME)
					assert_false(trig.player_id.is_empty())
				elif trig.reason == AutoPauseConfig.TriggerReason.OPPONENT_RUN:
					saw_opp_run = true
					assert_gte(trig.opponent_run_points, 8)
				elif trig.reason == AutoPauseConfig.TriggerReason.FINAL_TWO_MINUTES_CLOSE:
					saw_final_2m = true
					assert_gte(trig.period, 4)
					assert_lte(trig.clock_seconds_remaining, 120)
					assert_lte(trig.score_margin, 6)
				pb.set_paused(false)

	assert_true(saw_foul_trouble, "Should trigger FOUL_TROUBLE Auto-Pause when enabled.")
	assert_true(saw_opp_run, "Should trigger OPPONENT_RUN (8-0) Auto-Pause when enabled.")
	assert_true(saw_final_2m, "Should trigger FINAL_TWO_MINUTES_CLOSE Auto-Pause when enabled.")

	# 3. Verify disabling optional triggers suppresses them
	var suppressed_matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var suppressed_sim := MatchSimulator.new(MatchConfig.default_config(), suppressed_matchup["home"], suppressed_matchup["away"], 1)
	var suppressed_opts := LiveMatchPlayback.PlaybackOptions.new(suppressed_sim, ChoreographyBuilder.new(), 9001)
	suppressed_opts.auto_coach = AutoCoach.new()
	suppressed_opts.home_auto_coach_enabled = true
	suppressed_opts.away_auto_coach_enabled = true
	suppressed_opts.auto_pause_config = AutoPauseConfig.injury_only(FranchiseSide.Side.HOME)
	var suppressed_pb := LiveMatchPlayback.new(suppressed_opts)
	while not suppressed_pb.is_complete:
		var adv: LiveMatchPlayback.LiveMatchAdvanceResult = suppressed_pb.advance(10.0)
		if adv.auto_pause_trigger != null:
			assert_eq(adv.auto_pause_trigger.reason, AutoPauseConfig.TriggerReason.INJURY, "Only INJURY may fire when optional triggers are disabled.")
			suppressed_pb.set_paused(false)


func test_hands_off_live_2d_and_quick_sim_with_auto_coach_are_bit_for_bit_identical() -> void:
	for seed_val in range(1, 9):
		var m_live: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var m_quick: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var live_sim := MatchSimulator.new(MatchConfig.default_config(), m_live["home"], m_live["away"], seed_val)
		var quick_sim := MatchSimulator.new(MatchConfig.default_config(), m_quick["home"], m_quick["away"], seed_val)

		var live_opts := LiveMatchPlayback.PlaybackOptions.new(live_sim, ChoreographyBuilder.new(), 9001 + seed_val)
		live_opts.auto_coach = AutoCoach.new()
		live_opts.home_auto_coach_enabled = true
		live_opts.away_auto_coach_enabled = true
		var live_pb := LiveMatchPlayback.new(live_opts)
		live_pb.set_speed(8.0)
		while not live_pb.is_complete:
			live_pb.advance(0.5)

		var quick_final: MatchState = AutoCoach.simulate_match(quick_sim, true, true)

		assert_true(quick_final.rng_state.equals(live_sim.current_match.rng_state), "Seed %d RNG state must match bit-for-bit." % seed_val)
		assert_eq(quick_final.possession_count, live_sim.current_match.possession_count)
		assert_eq(quick_final.box_score.home.points, live_pb.committed_box_score.home.points)
		assert_eq(quick_final.box_score.away.points, live_pb.committed_box_score.away.points)

		for side_boxes in [
			[quick_final.box_score.home.players, live_pb.committed_box_score.home.players],
			[quick_final.box_score.away.players, live_pb.committed_box_score.away.players],
		]:
			var q_players: Array[PlayerBoxScore] = side_boxes[0]
			var l_players: Array[PlayerBoxScore] = side_boxes[1]
			for i in range(q_players.size()):
				var qp: PlayerBoxScore = q_players[i]
				var lp: PlayerBoxScore = l_players[i]
				assert_eq(qp.points, lp.points)
				assert_eq(qp.field_goals_made, lp.field_goals_made)
				assert_eq(qp.field_goals_attempted, lp.field_goals_attempted)
				assert_eq(qp.three_pointers_made, lp.three_pointers_made)
				assert_eq(qp.three_pointers_attempted, lp.three_pointers_attempted)
				assert_eq(qp.free_throws_made, lp.free_throws_made)
				assert_eq(qp.free_throws_attempted, lp.free_throws_attempted)
				assert_eq(qp.total_rebounds, lp.total_rebounds)
				assert_eq(qp.assists, lp.assists)
				assert_eq(qp.personal_fouls, lp.personal_fouls)
				assert_eq(qp.seconds_played, lp.seconds_played)


func test_state_revision_stays_stable_within_possession_and_bumps_on_state_changes() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var sim := MatchSimulator.new(MatchConfig.default_config(), home, matchup["away"], 606)
	var playback := LiveMatchPlayback.new(LiveMatchPlayback.PlaybackOptions.new(sim, ChoreographyBuilder.new(), 9001))

	# Start first possession
	playback.advance(0.05)
	var rev_in_poss: int = playback.state_revision

	# Subsequent 60 Hz frames inside the same possession must NOT bump state_revision
	var saw_mid_poss_frame: bool = false
	for _i in range(10):
		var step: LiveMatchPlayback.LiveMatchAdvanceResult = playback.advance(0.016)
		if not step.newly_completed_entries.is_empty():
			break
		saw_mid_poss_frame = true
		if playback.state_revision != rev_in_poss:
			fail_test("Intra-possession advance() frames must not bump state_revision (got %d, expected %d)." % [playback.state_revision, rev_in_poss])
			return
	assert_true(saw_mid_poss_frame)

	# Queuing a mid-possession substitution must bump state_revision so lineup panel updates pending marker
	var out_id: String = playback.committed_home_lineup.player_ids[0]
	var bench_in: String = ""
	for p in home.roster.players:
		if not playback.committed_home_lineup.contains(p.id):
			bench_in = p.id
			break
	var q_res: LiveMatchPlayback.LiveCoachCommandResult = playback.submit_command(
		CoachCommand.queue_substitution(FranchiseSide.Side.HOME, out_id, bench_in)
	)
	assert_true(q_res.command_result.accepted)
	var rev_after_queue: int = playback.state_revision
	assert_gt(rev_after_queue, rev_in_poss, "Accepted queued substitution must bump state_revision.")

	# Calling timeout finishes possession and enters stoppage -> bumps state_revision
	var to_res: LiveMatchPlayback.LiveCoachCommandResult = playback.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME))
	assert_true(to_res.command_result.accepted)
	assert_true(playback.is_at_stoppage)
	var rev_after_to: int = playback.state_revision
	assert_gt(rev_after_to, rev_after_queue, "Accepted timeout must bump state_revision.")

	# Leaving stoppage into the next possession bumps state_revision
	playback.set_paused(false)
	playback.advance(0.05)
	assert_false(playback.is_at_stoppage)
	var rev_after_resume: int = playback.state_revision
	assert_gt(rev_after_resume, rev_after_to, "Transitioning out of stoppage into a possession must bump state_revision.")

	# Fast-sim quarter bumps state_revision
	playback.simulate_quarter()
	assert_gt(playback.state_revision, rev_after_resume, "simulate_quarter must bump state_revision.")

	# Verify start_paused via PlaybackOptions on jump_in
	var paused_opts := LiveMatchPlayback.PlaybackOptions.new(sim, ChoreographyBuilder.new(), 9001)
	paused_opts.start_paused = true
	var paused_pb := LiveMatchPlayback.jump_in(paused_opts)
	assert_true(paused_pb.is_paused)
	assert_eq(paused_pb.current_frame.possession_number, sim.current_match.possession_count)

