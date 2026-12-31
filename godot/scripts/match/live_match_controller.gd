class_name LiveMatchController
extends Control

@export var seed_value: int = 20260001
@export var cosmetic_seed: int = 9001

var _hud: LiveMatchHud
var _playback: LiveMatchPlayback

var is_paused: bool:
	get:
		return _playback.is_paused if _playback != null else false

var is_complete: bool:
	get:
		return _playback.is_complete if _playback != null else false

var is_at_stoppage: bool:
	get:
		return _playback.is_at_stoppage if _playback != null else false

var current_frame: LiveMatchPlayback.LiveMatchFrame:
	get:
		return _playback.current_frame if _playback != null else null

var committed_box_score: MatchBoxScore:
	get:
		return _playback.committed_box_score if _playback != null else null

var committed_home_lineup: Lineup:
	get:
		return _playback.committed_home_lineup if _playback != null else null

var play_by_play_count: int:
	get:
		return _playback.play_by_play_log.size() if _playback != null else 0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud = LiveMatchHud.new()
	_hud.build_ui(self)
	_hud.play_pause_toggled.connect(toggle_pause)
	_hud.speed_selected.connect(set_playback_speed)
	_hud.timeout_requested.connect(call_home_timeout)
	_hud.substitution_requested.connect(queue_home_substitution)
	_hud.sim_quarter_requested.connect(simulate_quarter)
	_hud.sim_clutch_requested.connect(simulate_to_clutch)
	_hud.sim_to_end_requested.connect(simulate_to_end)
	_hud.new_seeded_match_requested.connect(start_new_seeded_match)
	_start_match(seed_value, cosmetic_seed)


func _process(delta: float) -> void:
	if _playback == null:
		return
	var clamped_delta: float = minf(delta, 0.1)
	advance_playback(clamped_delta)


func advance_playback(delta_seconds: float) -> void:
	if _playback == null:
		return
	var result: LiveMatchPlayback.LiveMatchAdvanceResult = _playback.advance(delta_seconds)
	var snapshot: LiveMatchHud.RenderSnapshot = _build_snapshot(result.frame).with_entries(result.newly_completed_entries)
	if result.auto_pause_trigger != null:
		snapshot.with_feedback("AUTO-PAUSE: %s" % result.auto_pause_trigger.description, false)
	_hud.render(snapshot)


func toggle_pause() -> void:
	if _playback == null:
		return
	_playback.toggle_pause()
	_hud.render(_build_snapshot(_playback.current_frame))


func set_paused(paused: bool) -> void:
	if _playback == null:
		return
	_playback.set_paused(paused)
	_hud.render(_build_snapshot(_playback.current_frame))


func set_playback_speed(p_speed_multiplier: float) -> void:
	if _playback == null:
		return
	_playback.set_speed(p_speed_multiplier)
	_hud.render(_build_snapshot(_playback.current_frame))


func call_home_timeout() -> CoachCommandResult:
	if _playback == null:
		return CoachCommandResult.reject("Match is not initialized.")
	var result: LiveMatchPlayback.LiveCoachCommandResult = _playback.submit_command(
		CoachCommand.call_timeout(FranchiseSide.Side.HOME)
	)
	var snapshot: LiveMatchHud.RenderSnapshot = _build_snapshot(result.frame).with_entries(result.newly_completed_entries)
	if result.command_result.accepted:
		snapshot.with_feedback(
			"TIMEOUT called (%d left) — substitutions apply immediately." % result.frame.scorebug.home_timeouts.remaining,
			false
		)
	else:
		snapshot.with_feedback(result.command_result.rejection_reason, true)
	_hud.render(snapshot)
	return result.command_result


func queue_home_substitution(outgoing_player_id: String, incoming_player_id: String) -> CoachCommandResult:
	if _playback == null:
		return CoachCommandResult.reject("Match is not initialized.")
	var result: LiveMatchPlayback.LiveCoachCommandResult = _playback.submit_command(
		CoachCommand.queue_substitution(FranchiseSide.Side.HOME, outgoing_player_id, incoming_player_id)
	)
	var snapshot: LiveMatchHud.RenderSnapshot = _build_snapshot(result.frame)
	if result.command_result.accepted:
		snapshot.with_cleared_sub_selection()
		snapshot.with_feedback(
			"Substitution completed immediately." if result.command_result.applied_immediately else "Substitution queued for next dead ball or Timeout.",
			false
		)
	else:
		snapshot.with_feedback(result.command_result.rejection_reason, true)
	_hud.render(snapshot)
	return result.command_result


func update_home_gameplan(gameplan: Gameplan) -> CoachCommandResult:
	if _playback == null:
		return CoachCommandResult.reject("Match is not initialized.")
	var result: LiveMatchPlayback.LiveCoachCommandResult = _playback.submit_command(
		CoachCommand.update_gameplan(FranchiseSide.Side.HOME, gameplan)
	)
	var snapshot: LiveMatchHud.RenderSnapshot = _build_snapshot(result.frame)
	if result.command_result.accepted:
		snapshot.with_feedback("Gameplan updated for next Possession.", false)
	else:
		snapshot.with_feedback(result.command_result.rejection_reason, true)
	_hud.render(snapshot)
	return result.command_result


func set_home_auto_subs(enabled: bool) -> CoachCommandResult:
	if _playback == null:
		return CoachCommandResult.reject("Match is not initialized.")
	var result: LiveMatchPlayback.LiveCoachCommandResult = _playback.submit_command(
		CoachCommand.set_auto_subs(FranchiseSide.Side.HOME, enabled)
	)
	var snapshot: LiveMatchHud.RenderSnapshot = _build_snapshot(result.frame)
	if result.command_result.accepted:
		snapshot.with_feedback("Auto-Subs %s." % ("ON" if enabled else "OFF"), false)
	else:
		snapshot.with_feedback(result.command_result.rejection_reason, true)
	_hud.render(snapshot)
	return result.command_result


func simulate_quarter() -> void:
	if _playback == null:
		return
	var result: LiveMatchPlayback.LiveMatchAdvanceResult = _playback.simulate_quarter()
	_apply_fast_sim_result(result, "Simulated to end of period.")


func simulate_to_clutch() -> void:
	if _playback == null:
		return
	var result: LiveMatchPlayback.LiveMatchAdvanceResult = _playback.simulate_to_clutch()
	var msg: String = "Match simulated to final." if _playback.is_complete else "Jumped to Clutch (%s)." % LiveMatchPlayback.clutch_window_label()
	_apply_fast_sim_result(result, msg)


func simulate_to_end() -> void:
	if _playback == null:
		return
	var result: LiveMatchPlayback.LiveMatchAdvanceResult = _playback.simulate_to_end()
	_apply_fast_sim_result(result, "Match simulated to final.")


func _apply_fast_sim_result(result: LiveMatchPlayback.LiveMatchAdvanceResult, default_message: String) -> void:
	var snapshot: LiveMatchHud.RenderSnapshot = _build_snapshot(result.frame).with_entries(result.newly_completed_entries)
	if result.auto_pause_trigger != null:
		snapshot.with_feedback("AUTO-PAUSE: %s" % result.auto_pause_trigger.description, false)
	else:
		snapshot.with_feedback(default_message, false)
	_hud.render(snapshot)


func start_new_seeded_match() -> void:
	seed_value += 1
	cosmetic_seed += 1
	_start_match(seed_value, cosmetic_seed)


func jump_in(
	p_simulator: MatchSimulator,
	p_cosmetic_seed: int,
	p_auto_coach: AutoCoach = null,
	p_home_auto_coach: bool = false,
	p_away_auto_coach: bool = true,
	p_auto_pause_config: AutoPauseConfig = null,
	p_start_paused: bool = false
) -> void:
	cosmetic_seed = p_cosmetic_seed
	var state: MatchState = p_simulator.current_match
	seed_value = state.seed_value
	var options := LiveMatchPlayback.PlaybackOptions.new(p_simulator, ChoreographyBuilder.new(), p_cosmetic_seed)
	options.auto_coach = p_auto_coach
	options.home_auto_coach_enabled = p_home_auto_coach
	options.away_auto_coach_enabled = p_away_auto_coach
	options.auto_pause_config = p_auto_pause_config
	options.start_paused = p_start_paused
	_playback = LiveMatchPlayback.jump_in(options)
	_hud.bind_match(state.home.franchise, state.away.franchise, state.config.foul_out_limit)
	_hud.render(_build_snapshot(_playback.current_frame))


func _start_match(match_seed: int, match_cosmetic_seed: int) -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var away: Franchise = matchup["away"]
	var config := MatchConfig.default_config()
	var simulator := MatchSimulator.new(config, home, away, match_seed)
	var options := LiveMatchPlayback.PlaybackOptions.new(simulator, ChoreographyBuilder.new(), match_cosmetic_seed)
	options.auto_coach = AutoCoach.new()
	options.home_auto_coach_enabled = false
	options.away_auto_coach_enabled = true
	options.auto_pause_config = AutoPauseConfig.default_config(FranchiseSide.Side.HOME)
	_playback = LiveMatchPlayback.new(options)

	_hud.bind_match(home, away, config.foul_out_limit)
	_hud.render(_build_snapshot(_playback.current_frame))


func _build_snapshot(frame: LiveMatchPlayback.LiveMatchFrame) -> LiveMatchHud.RenderSnapshot:
	var snapshot := LiveMatchHud.RenderSnapshot.new()
	snapshot.frame = frame
	snapshot.box_score = _playback.committed_box_score
	snapshot.home_lineup = _playback.committed_home_lineup
	snapshot.away_lineup = _playback.committed_away_lineup
	snapshot.pending_home_subs = _playback.get_pending_substitutions(FranchiseSide.Side.HOME)
	snapshot.is_at_stoppage = _playback.is_at_stoppage
	snapshot.seed_value = seed_value
	snapshot.state_revision = _playback.state_revision
	return snapshot
