extends GutTest


func test_initial_frame_shows_ten_starters_at_tip_off() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var sim := MatchSimulator.new(MatchConfig.default_config(), matchup["home"], matchup["away"], 20260001)
	var playback := LiveMatchPlayback.new(sim, ChoreographyBuilder.new(), 9001)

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
	var playback := LiveMatchPlayback.new(sim, builder, 9001)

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
	var playback := LiveMatchPlayback.new(sim, ChoreographyBuilder.new(), 9001)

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
