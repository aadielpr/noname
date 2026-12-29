extends GutTest


func test_live_match_scene_loads_coaches_and_simulates_to_completion() -> void:
	var packed: PackedScene = load("res://scenes/live_match.tscn")
	assert_not_null(packed)

	var controller := packed.instantiate() as LiveMatchController
	assert_not_null(controller)
	add_child_autofree(controller)

	# Advance a couple frames so playback starts
	controller.advance_playback(0.5)
	assert_false(controller.is_complete)
	assert_eq(controller.current_frame.players.size(), 10)

	# Call timeout and apply an immediate substitution
	var to_res: CoachCommandResult = controller.call_home_timeout()
	assert_true(to_res.accepted)
	assert_true(controller.is_paused)
	assert_true(controller.is_at_stoppage)
	assert_eq(controller.current_frame.scorebug.home_timeouts.remaining, 6)

	var out_id: String = controller.committed_home_lineup.player_ids[0]
	var bench_in: String = ""
	for p in controller.committed_box_score.home.players:
		if not controller.committed_home_lineup.contains(p.player_id):
			bench_in = p.player_id
			break
	assert_false(bench_in.is_empty())

	var sub_res: CoachCommandResult = controller.queue_home_substitution(out_id, bench_in)
	assert_true(sub_res.accepted)
	assert_true(sub_res.applied_immediately)
	assert_true(controller.committed_home_lineup.contains(bench_in))

	# Simulate to final
	controller.simulate_to_end()
	assert_true(controller.is_complete)
	assert_gt(controller.play_by_play_count, 0)
	assert_gt(controller.committed_box_score.home.points + controller.committed_box_score.away.points, 0)
	assert_ne(controller.committed_box_score.home.points, controller.committed_box_score.away.points)


func test_live_match_scene_supports_sim_quarter_clutch_jump_in_and_gameplan_commands() -> void:
	var packed: PackedScene = load("res://scenes/live_match.tscn")
	var controller := packed.instantiate() as LiveMatchController
	add_child_autofree(controller)

	# Update gameplan and toggle auto-subs live
	var gp := Gameplan.default_gameplan()
	gp.offensive_scheme = OffensiveScheme.Scheme.PICK_AND_ROLL
	gp.defensive_scheme = DefensiveScheme.Scheme.DROP_COVERAGE
	assert_true(controller.update_home_gameplan(gp).accepted)
	assert_true(controller.set_home_auto_subs(false).accepted)

	# Sim Quarter advances cleanly to Q2
	controller.simulate_quarter()
	assert_false(controller.is_complete)
	assert_true(controller.is_paused)
	assert_eq(controller.current_frame.scorebug.period, 2)

	# Sim to Clutch either stops in Q4 <= 3:00 (margin <= 12) or completes
	controller.simulate_to_clutch()
	if not controller.is_complete:
		assert_gte(controller.current_frame.scorebug.period, 4)
		assert_lte(controller.current_frame.scorebug.clock_seconds_remaining, 180)
		assert_lte(absi(controller.current_frame.scorebug.home_score - controller.current_frame.scorebug.away_score), 12)

	# Jump In to an in-progress simulator cleanly
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var sim := MatchSimulator.new(MatchConfig.default_config(), matchup["home"], matchup["away"], 777)
	for _i in range(25):
		sim.step_possession()
	controller.jump_in(sim, 9001, AutoCoach.new(), false, true, AutoPauseConfig.default_config(), true)
	assert_true(controller.is_paused)
	assert_eq(controller.current_frame.possession_number, sim.current_match.possession_count)
	assert_eq(controller.committed_box_score.home.points, sim.current_match.box_score.home.points)
	controller.simulate_to_end()
	assert_true(controller.is_complete)
