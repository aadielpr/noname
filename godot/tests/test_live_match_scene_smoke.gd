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


func test_live_match_hud_gates_box_score_and_lineup_refresh_by_revision() -> void:
	var host := Control.new()
	add_child_autofree(host)

	var hud := LiveMatchHud.new()
	hud.build_ui(host)
	assert_false("court_view" in hud, "LiveMatchHud must own Court2D privately instead of exposing court_view.")
	assert_eq(LiveMatchHud.COL_HOME, Court2D.DEFAULT_HOME_COLOR)
	assert_eq(LiveMatchHud.COL_AWAY, Court2D.DEFAULT_AWAY_COLOR)
	assert_eq(LiveMatchPlayback.clutch_window_label(), "Q4 3:00")

	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var away: Franchise = matchup["away"]
	var config := MatchConfig.default_config()
	var sim := MatchSimulator.new(config, home, away, 808)
	var playback := LiveMatchPlayback.new(LiveMatchPlayback.PlaybackOptions.new(sim, ChoreographyBuilder.new(), 9001))

	hud.bind_match(home, away, config.foul_out_limit)
	hud.render(_make_hud_snapshot(playback, 808, 0))

	var home_section: Node = hud.root_container.find_child("HomeSection", true, false)
	assert_not_null(home_section)
	var total_lbl := home_section.get_child(home_section.get_child_count() - 1) as Label
	assert_not_null(total_lbl)
	var initial_box_text: String = total_lbl.text

	# Collect all lineup player button texts to confirm lineup controls also respect state_revision gating
	var lineup_btns: Array[Button] = []
	_collect_buttons_with_prefix(hud.root_container, "#", lineup_btns)
	assert_gt(lineup_btns.size(), 0)
	var initial_lineup_text: String = _join_button_texts(lineup_btns)

	# Advance simulation so underlying box score & lineup stats change, but keep state_revision identical
	playback.simulate_quarter()
	hud.render(_make_hud_snapshot(playback, 808, 0))
	assert_eq(total_lbl.text, initial_box_text, "HUD must skip box-score formatting when state_revision is unchanged.")
	assert_eq(_join_button_texts(lineup_btns), initial_lineup_text, "HUD must skip lineup control updates when state_revision is unchanged.")

	# Bumping state_revision refreshes both box-score rows and lineup controls
	hud.render(_make_hud_snapshot(playback, 808, 1))
	assert_ne(total_lbl.text, initial_box_text, "HUD must refresh box-score rows when state_revision changes.")
	assert_ne(_join_button_texts(lineup_btns), initial_lineup_text, "HUD must refresh lineup controls when state_revision changes.")


func _make_hud_snapshot(playback: LiveMatchPlayback, seed_val: int, revision: int) -> LiveMatchHud.RenderSnapshot:
	var snap := LiveMatchHud.RenderSnapshot.new()
	snap.frame = playback.current_frame
	snap.box_score = playback.committed_box_score
	snap.home_lineup = playback.committed_home_lineup
	snap.away_lineup = playback.committed_away_lineup
	snap.pending_home_subs = playback.get_pending_substitutions(FranchiseSide.Side.HOME)
	snap.is_at_stoppage = playback.is_at_stoppage
	snap.seed_value = seed_val
	snap.state_revision = revision
	return snap


func _collect_buttons_with_prefix(root: Node, prefix: String, out: Array[Button]) -> void:
	for child in root.get_children():
		if child is Button and (child as Button).text.begins_with(prefix):
			out.append(child as Button)
		_collect_buttons_with_prefix(child, prefix, out)


func _join_button_texts(buttons: Array[Button]) -> String:
	var parts := PackedStringArray()
	for btn in buttons:
		parts.append(btn.text)
	return "\n".join(parts)

