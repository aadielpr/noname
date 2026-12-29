class_name LiveMatchController
extends Control

@export var seed_value: int = 20260001
@export var cosmetic_seed: int = 9001

var _hud: LiveMatchHud
var _playback: LiveMatchPlayback

var is_paused: bool:
	get:
		return _playback.is_paused if _playback != null else false

var speed_multiplier: float:
	get:
		return _playback.speed_multiplier if _playback != null else 1.0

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

var committed_away_lineup: Lineup:
	get:
		return _playback.committed_away_lineup if _playback != null else null

var play_by_play_count: int:
	get:
		return _playback.play_by_play_log.size() if _playback != null else 0

var last_auto_pause_trigger: AutoPauseConfig.AutoPauseTrigger:
	get:
		return _playback.last_auto_pause_trigger if _playback != null else null

var hud: LiveMatchHud:
	get:
		return _hud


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
	_hud.court_view.render_frame(result.frame)
	_apply_hud_state()
	if not result.newly_completed_entries.is_empty():
		_hud.append_play_by_play(result.newly_completed_entries)
	if result.auto_pause_trigger != null:
		_hud.show_coach_feedback("AUTO-PAUSE: %s" % result.auto_pause_trigger.description, false)


func toggle_pause() -> void:
	if _playback == null:
		return
	_playback.toggle_pause()
	_apply_hud_state()


func set_paused(paused: bool) -> void:
	if _playback == null:
		return
	_playback.set_paused(paused)
	_apply_hud_state()


func set_playback_speed(p_speed_multiplier: float) -> void:
	if _playback == null:
		return
	_playback.set_speed(p_speed_multiplier)
	_apply_hud_state()


func call_home_timeout() -> CoachCommandResult:
	if _playback == null:
		return CoachCommandResult.reject("Match is not initialized.")
	var result: LiveMatchPlayback.LiveCoachCommandResult = _playback.submit_command(
		CoachCommand.call_timeout(FranchiseSide.Side.HOME)
	)
	if not result.newly_completed_entries.is_empty():
		_hud.append_play_by_play(result.newly_completed_entries)
	if result.command_result.accepted:
		_hud.show_coach_feedback(
			"TIMEOUT called (%d left) — substitutions apply immediately." % result.frame.scorebug.home_timeouts.remaining,
			false
		)
	else:
		_hud.show_coach_feedback(result.command_result.rejection_reason, true)
	_hud.court_view.render_frame(result.frame)
	_apply_hud_state()
	return result.command_result


func queue_home_substitution(outgoing_player_id: String, incoming_player_id: String) -> CoachCommandResult:
	if _playback == null:
		return CoachCommandResult.reject("Match is not initialized.")
	var result: LiveMatchPlayback.LiveCoachCommandResult = _playback.submit_command(
		CoachCommand.queue_substitution(FranchiseSide.Side.HOME, outgoing_player_id, incoming_player_id)
	)
	if result.command_result.accepted:
		_hud.clear_substitution_selection()
		_hud.show_coach_feedback(
			"Substitution completed immediately." if result.command_result.applied_immediately else "Substitution queued for next dead ball or Timeout.",
			false
		)
	else:
		_hud.show_coach_feedback(result.command_result.rejection_reason, true)
	_hud.court_view.render_frame(result.frame)
	_apply_hud_state()
	return result.command_result


func update_home_gameplan(gameplan: Gameplan) -> CoachCommandResult:
	if _playback == null:
		return CoachCommandResult.reject("Match is not initialized.")
	var result: LiveMatchPlayback.LiveCoachCommandResult = _playback.submit_command(
		CoachCommand.update_gameplan(FranchiseSide.Side.HOME, gameplan)
	)
	if result.command_result.accepted:
		_hud.show_coach_feedback("Gameplan updated for next Possession.", false)
	else:
		_hud.show_coach_feedback(result.command_result.rejection_reason, true)
	_apply_hud_state()
	return result.command_result


func set_home_auto_subs(enabled: bool) -> CoachCommandResult:
	if _playback == null:
		return CoachCommandResult.reject("Match is not initialized.")
	var result: LiveMatchPlayback.LiveCoachCommandResult = _playback.submit_command(
		CoachCommand.set_auto_subs(FranchiseSide.Side.HOME, enabled)
	)
	if result.command_result.accepted:
		_hud.show_coach_feedback("Auto-Subs %s." % ("ON" if enabled else "OFF"), false)
	else:
		_hud.show_coach_feedback(result.command_result.rejection_reason, true)
	_apply_hud_state()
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
	_apply_fast_sim_result(result, "Match simulated to final." if _playback.is_complete else "Jumped to Clutch (Q4 3:00).")


func simulate_to_end() -> void:
	if _playback == null:
		return
	var result: LiveMatchPlayback.LiveMatchAdvanceResult = _playback.simulate_to_end()
	_apply_fast_sim_result(result, "Match simulated to final.")


func _apply_fast_sim_result(result: LiveMatchPlayback.LiveMatchAdvanceResult, default_message: String) -> void:
	if not result.newly_completed_entries.is_empty():
		_hud.append_play_by_play(result.newly_completed_entries)
	if result.auto_pause_trigger != null:
		_hud.show_coach_feedback("AUTO-PAUSE: %s" % result.auto_pause_trigger.description, false)
	else:
		_hud.show_coach_feedback(default_message, false)
	_hud.court_view.render_frame(result.frame)
	_apply_hud_state()


func start_new_seeded_match() -> void:
	seed_value += 1
	cosmetic_seed += 1
	_start_match(seed_value, cosmetic_seed)


func get_pending_home_substitutions() -> Array[PendingSubstitution]:
	if _playback == null:
		return []
	return _playback.get_pending_substitutions(FranchiseSide.Side.HOME)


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
	_playback = LiveMatchPlayback.jump_in(
		p_simulator,
		ChoreographyBuilder.new(),
		p_cosmetic_seed,
		p_auto_coach,
		p_home_auto_coach,
		p_away_auto_coach,
		p_auto_pause_config,
		p_start_paused
	)
	_hud.bind_match(state.home_franchise, state.away_franchise, state.config.foul_out_limit)
	_hud.court_view.render_frame(_playback.current_frame)
	_apply_hud_state()


func _start_match(match_seed: int, match_cosmetic_seed: int) -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"]
	var away: Franchise = matchup["away"]
	var config := MatchConfig.default_config()
	var simulator := MatchSimulator.new(config, home, away, match_seed)
	var choreography_builder := ChoreographyBuilder.new()
	_playback = LiveMatchPlayback.new(
		simulator,
		choreography_builder,
		match_cosmetic_seed,
		AutoCoach.new(),
		false,
		true,
		AutoPauseConfig.default_config(FranchiseSide.Side.HOME)
	)

	_hud.bind_match(home, away, config.foul_out_limit)
	_hud.court_view.render_frame(_playback.current_frame)
	_apply_hud_state()


func _apply_hud_state() -> void:
	if _playback == null or _hud == null:
		return
	_hud.apply_state(
		_playback.current_frame,
		_playback.committed_box_score,
		_playback.committed_home_lineup,
		_playback.committed_away_lineup,
		_playback.get_pending_substitutions(FranchiseSide.Side.HOME),
		_playback.is_at_stoppage,
		seed_value
	)
