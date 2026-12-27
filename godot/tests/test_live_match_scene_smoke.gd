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
