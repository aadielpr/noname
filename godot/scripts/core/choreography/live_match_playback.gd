class_name LiveMatchPlayback
extends RefCounted

const SUPPORTED_SPEEDS: Array[float] = [1.0, 2.0, 4.0, 8.0]
const CLUTCH_CLOCK_SECONDS: int = 180
const CLUTCH_MAX_MARGIN: int = 12

const HOME_TIP_OFF_SLOTS: Array[Vector2] = [
	Vector2(0.46, 0.50),
	Vector2(0.36, 0.30),
	Vector2(0.36, 0.70),
	Vector2(0.24, 0.38),
	Vector2(0.24, 0.62),
]

const AWAY_TIP_OFF_SLOTS: Array[Vector2] = [
	Vector2(0.54, 0.50),
	Vector2(0.64, 0.30),
	Vector2(0.64, 0.70),
	Vector2(0.76, 0.38),
	Vector2(0.76, 0.62),
]

var _simulator: MatchSimulator
var _choreography_builder: ChoreographyBuilder
var _cosmetic_seed: int
var _auto_coach: AutoCoach = null
var _home_auto_coach_enabled: bool = false
var _away_auto_coach_enabled: bool = false
var _home_auto_coach_subs_only: bool = false
var _away_auto_coach_subs_only: bool = false
var _auto_pause_config: AutoPauseConfig = null
var _last_auto_pause_trigger: AutoPauseConfig.AutoPauseTrigger = null

var _opponent_run_points: int = 0
var _opponent_run_triggered_for_streak: bool = false
var _foul_trouble_notified_fouls: Dictionary = {}
var _final_two_minutes_triggered_periods: Dictionary = {}

var _players_by_id: Dictionary = {}
var _play_by_play_log: Array[PlayByPlayEntry] = []
var _previous_positions_by_player_id: Dictionary = {}

var _is_paused: bool = false
var _speed_multiplier: float = 1.0
var _is_complete: bool = false

var _committed_scorebug: LiveScorebugState
var _committed_box_score: MatchBoxScore
var _committed_home_lineup: Lineup
var _committed_away_lineup: Lineup
var _pre_possession_scorebug: LiveScorebugState
var _post_possession_scorebug: LiveScorebugState
var _active_possession: PossessionResult
var _active_choreography: ChoreographyBeat.PossessionChoreography
var _active_beat_index: int = 0
var _beat_elapsed_seconds: float = 0.0
var _possession_elapsed_seconds: float = 0.0
var _total_possession_duration_seconds: float = 1.0
var _previous_ball_position: CourtPoint = CourtPoint.new(0.50, 0.50)
var _previous_ball_carrier_player_id: String = ""
var _current_frame: LiveMatchFrame

var simulator: MatchSimulator:
	get:
		return _simulator

var is_paused: bool:
	get:
		return _is_paused

var speed_multiplier: float:
	get:
		return _speed_multiplier

var is_complete: bool:
	get:
		return _is_complete

var is_at_stoppage: bool:
	get:
		return _active_possession == null and _simulator.is_dead_ball and not _is_complete

var current_frame: LiveMatchFrame:
	get:
		return _current_frame

var committed_box_score: MatchBoxScore:
	get:
		return _committed_box_score

var committed_home_lineup: Lineup:
	get:
		return _committed_home_lineup

var committed_away_lineup: Lineup:
	get:
		return _committed_away_lineup

var committed_home_gameplan: Gameplan:
	get:
		return _simulator.current_match.home_gameplan

var committed_away_gameplan: Gameplan:
	get:
		return _simulator.current_match.away_gameplan

var play_by_play_log: Array[PlayByPlayEntry]:
	get:
		return _play_by_play_log

var auto_pause_config: AutoPauseConfig:
	get:
		return _auto_pause_config

var last_auto_pause_trigger: AutoPauseConfig.AutoPauseTrigger:
	get:
		return _last_auto_pause_trigger


func _init(
	p_simulator: MatchSimulator,
	p_choreography_builder: ChoreographyBuilder,
	p_cosmetic_seed: int,
	p_auto_coach: AutoCoach = null,
	p_home_auto_coach_enabled: bool = false,
	p_away_auto_coach_enabled: bool = false,
	p_auto_pause_config: AutoPauseConfig = null,
	p_home_auto_coach_subs_only: bool = false,
	p_away_auto_coach_subs_only: bool = false
) -> void:
	_simulator = p_simulator
	_choreography_builder = p_choreography_builder
	_cosmetic_seed = p_cosmetic_seed
	_auto_coach = p_auto_coach
	_home_auto_coach_enabled = p_home_auto_coach_enabled
	_away_auto_coach_enabled = p_away_auto_coach_enabled
	_home_auto_coach_subs_only = p_home_auto_coach_subs_only
	_away_auto_coach_subs_only = p_away_auto_coach_subs_only
	_auto_pause_config = p_auto_pause_config.clone() if p_auto_pause_config != null else null
	_players_by_id = _index_players(_simulator.current_match.home_franchise, _simulator.current_match.away_franchise)

	_committed_scorebug = _capture_scorebug(_simulator.current_match)
	_committed_box_score = _simulator.current_match.box_score
	_committed_home_lineup = _simulator.current_match.home_lineup
	_committed_away_lineup = _simulator.current_match.away_lineup
	_is_complete = _committed_scorebug.is_complete
	_seed_foul_trouble_baseline(_simulator.current_match)
	_current_frame = _build_initial_frame(_simulator.current_match, _committed_scorebug)
	_capture_frame_positions(_current_frame)


static func jump_in(
	p_simulator: MatchSimulator,
	p_choreography_builder: ChoreographyBuilder,
	p_cosmetic_seed: int,
	p_auto_coach: AutoCoach = null,
	p_home_auto_coach_enabled: bool = false,
	p_away_auto_coach_enabled: bool = false,
	p_auto_pause_config: AutoPauseConfig = null,
	p_start_paused: bool = false,
	p_home_auto_coach_subs_only: bool = false,
	p_away_auto_coach_subs_only: bool = false
) -> LiveMatchPlayback:
	var pb := LiveMatchPlayback.new(
		p_simulator,
		p_choreography_builder,
		p_cosmetic_seed,
		p_auto_coach,
		p_home_auto_coach_enabled,
		p_away_auto_coach_enabled,
		p_auto_pause_config,
		p_home_auto_coach_subs_only,
		p_away_auto_coach_subs_only
	)
	if p_start_paused and not pb.is_complete:
		pb.set_paused(true)
	return pb


func set_auto_coach(
	p_auto_coach: AutoCoach,
	p_home_enabled: bool,
	p_away_enabled: bool,
	p_home_subs_only: bool = false,
	p_away_subs_only: bool = false
) -> void:
	_auto_coach = p_auto_coach
	_home_auto_coach_enabled = p_home_enabled
	_away_auto_coach_enabled = p_away_enabled
	_home_auto_coach_subs_only = p_home_subs_only
	_away_auto_coach_subs_only = p_away_subs_only


func set_auto_pause_config(p_config: AutoPauseConfig) -> void:
	_auto_pause_config = p_config.clone() if p_config != null else null
	_seed_foul_trouble_baseline(_simulator.current_match)


func get_pending_substitutions(side: FranchiseSide.Side) -> Array[PendingSubstitution]:
	return _simulator.get_pending_substitutions(side)


func set_paused(paused: bool) -> void:
	_is_paused = paused
	_current_frame = _with_playback_flags(_current_frame)


func toggle_pause() -> bool:
	set_paused(not _is_paused)
	return _is_paused


func set_speed(p_speed_multiplier: float) -> void:
	if is_nan(p_speed_multiplier) or is_inf(p_speed_multiplier) or p_speed_multiplier <= 0.0:
		push_error("Playback speed must be positive and finite.")
		return
	_speed_multiplier = p_speed_multiplier
	_current_frame = _with_playback_flags(_current_frame)


func submit_command(command: CoachCommand) -> LiveCoachCommandResult:
	if command == null:
		push_error("CoachCommand cannot be null.")
		return LiveCoachCommandResult.new(CoachCommandResult.reject("CoachCommand cannot be null."), _current_frame, [])

	var cmd_result: CoachCommandResult = _simulator.submit_command(command)
	if not cmd_result.accepted:
		return LiveCoachCommandResult.new(cmd_result, _current_frame, [])

	var newly_completed: Array[PlayByPlayEntry] = []

	if command.type == CoachCommand.Type.CALL_TIMEOUT:
		if _active_possession != null and _active_choreography != null:
			var final_beat: ChoreographyBeat = _active_choreography.beats[_active_choreography.beats.size() - 1]
			newly_completed.append(_complete_active_possession(final_beat, false))
		if _auto_pause_config != null and command.side == _auto_pause_config.watched_side:
			_opponent_run_points = 0
			_opponent_run_triggered_for_streak = false
		_is_paused = true
		_sync_committed_state_from_simulator()
		_commit_frame_with_synced_lineups(_committed_scorebug, _current_frame.beat_progress)
	elif command.type == CoachCommand.Type.QUEUE_SUBSTITUTION \
		and cmd_result.applied_immediately \
		and _active_possession == null:
		_sync_committed_state_from_simulator()
		_commit_frame_with_synced_lineups(_current_frame.scorebug, _current_frame.beat_progress)
	elif (command.type == CoachCommand.Type.UPDATE_GAMEPLAN or command.type == CoachCommand.Type.SET_AUTO_SUBS) \
		and _active_possession == null:
		_sync_committed_state_from_simulator()

	return LiveCoachCommandResult.new(cmd_result, _current_frame, newly_completed)


func simulate_quarter() -> LiveMatchAdvanceResult:
	if _is_complete:
		return LiveMatchAdvanceResult.new(_current_frame, [])

	var newly_completed: Array[PlayByPlayEntry] = []
	var last_possession: PossessionResult = null
	var target_period: int = _active_possession.period_before if _active_possession != null else _simulator.current_match.period
	var reached_period_end: bool = false
	var injury_trigger: AutoPauseConfig.AutoPauseTrigger = null

	if _active_possession != null and _active_choreography != null:
		var final_beat: ChoreographyBeat = _active_choreography.beats[_active_choreography.beats.size() - 1]
		last_possession = _active_possession
		var was_period_end: bool = _active_possession.period_ended
		newly_completed.append(_complete_active_possession(final_beat))
		injury_trigger = _check_mandatory_injury_pause(last_possession)
		if injury_trigger != null or was_period_end or _simulator.current_match.is_complete:
			reached_period_end = true

	while not reached_period_end and not _simulator.current_match.is_complete and _simulator.current_match.period == target_period:
		var possession: PossessionResult = _step_fast_sim_possession(newly_completed)
		last_possession = possession
		injury_trigger = _check_mandatory_injury_pause(possession)
		if injury_trigger != null or possession.period_ended:
			reached_period_end = true

	_sync_committed_state_from_simulator()
	_seed_foul_trouble_baseline(_simulator.current_match)
	_is_complete = _simulator.current_match.is_complete
	_is_paused = not _is_complete
	if injury_trigger != null:
		_last_auto_pause_trigger = injury_trigger
	_finalize_fast_sim_frame(last_possession)
	return LiveMatchAdvanceResult.new(_current_frame, newly_completed, injury_trigger)


func simulate_to_clutch() -> LiveMatchAdvanceResult:
	if _is_complete:
		return LiveMatchAdvanceResult.new(_current_frame, [])

	var newly_completed: Array[PlayByPlayEntry] = []
	var last_possession: PossessionResult = null
	var injury_trigger: AutoPauseConfig.AutoPauseTrigger = null

	if _active_possession != null and _active_choreography != null:
		var final_beat: ChoreographyBeat = _active_choreography.beats[_active_choreography.beats.size() - 1]
		last_possession = _active_possession
		newly_completed.append(_complete_active_possession(final_beat))
		injury_trigger = _check_mandatory_injury_pause(last_possession)

	while injury_trigger == null and not _simulator.current_match.is_complete and not _is_in_clutch_window(_simulator.current_match):
		last_possession = _step_fast_sim_possession(newly_completed)
		injury_trigger = _check_mandatory_injury_pause(last_possession)

	_sync_committed_state_from_simulator()
	_seed_foul_trouble_baseline(_simulator.current_match)
	_is_complete = _simulator.current_match.is_complete
	_is_paused = not _is_complete
	if injury_trigger != null:
		_last_auto_pause_trigger = injury_trigger
	_finalize_fast_sim_frame(last_possession)
	return LiveMatchAdvanceResult.new(_current_frame, newly_completed, injury_trigger)


func simulate_to_end() -> LiveMatchAdvanceResult:
	if _is_complete:
		return LiveMatchAdvanceResult.new(_current_frame, [])

	var newly_completed: Array[PlayByPlayEntry] = []
	var last_possession: PossessionResult = null

	if _active_possession != null and _active_choreography != null:
		var final_beat: ChoreographyBeat = _active_choreography.beats[_active_choreography.beats.size() - 1]
		last_possession = _active_possession
		newly_completed.append(_complete_active_possession(final_beat))

	while not _simulator.current_match.is_complete:
		last_possession = _step_fast_sim_possession(newly_completed)

	_sync_committed_state_from_simulator()
	_is_complete = true
	_is_paused = false
	_finalize_fast_sim_frame(last_possession)
	return LiveMatchAdvanceResult.new(_current_frame, newly_completed)


func advance(delta_seconds: float) -> LiveMatchAdvanceResult:
	if is_nan(delta_seconds) or is_inf(delta_seconds) or delta_seconds < 0.0:
		push_error("Delta time must be non-negative and finite.")
		return LiveMatchAdvanceResult.new(_current_frame, [])

	if _is_paused or _is_complete or delta_seconds == 0.0:
		_current_frame = _with_playback_flags(_current_frame)
		return LiveMatchAdvanceResult.new(_current_frame, [])

	var remaining: float = delta_seconds * _speed_multiplier
	var newly_completed: Array[PlayByPlayEntry] = []
	var triggered_pause: AutoPauseConfig.AutoPauseTrigger = null

	while remaining > 0.0:
		if _active_choreography == null:
			if _simulator.current_match.is_complete:
				_committed_scorebug = _capture_scorebug(_simulator.current_match)
				_is_complete = true
				break
			_start_next_possession()

		var beats: Array[ChoreographyBeat] = _active_choreography.beats
		var beat: ChoreographyBeat = beats[_active_beat_index]
		var time_left_in_beat: float = maxf(0.0, beat.duration_seconds - _beat_elapsed_seconds)

		if remaining >= time_left_in_beat:
			remaining -= time_left_in_beat
			_possession_elapsed_seconds += time_left_in_beat
			_capture_beat_positions(beat)
			_active_beat_index += 1
			_beat_elapsed_seconds = 0.0

			if _active_beat_index >= beats.size():
				var completed_possession: PossessionResult = _active_possession
				newly_completed.append(_complete_active_possession(beat))
				var pause_trigger: AutoPauseConfig.AutoPauseTrigger = _evaluate_auto_pause(completed_possession)
				if pause_trigger != null:
					triggered_pause = pause_trigger
					_last_auto_pause_trigger = pause_trigger
					_is_paused = true
					_current_frame = _with_playback_flags(_current_frame)
					break
				if _is_complete:
					break
		else:
			_beat_elapsed_seconds += remaining
			_possession_elapsed_seconds += remaining
			remaining = 0.0

	if _active_choreography != null and _active_possession != null and _pre_possession_scorebug != null:
		_current_frame = _build_active_frame()
	else:
		_current_frame = LiveMatchFrame.new(
			_committed_scorebug,
			_current_frame.players,
			_current_frame.ball_position,
			0.0,
			_current_frame.ball_carrier_player_id,
			_current_frame.possession_number,
			_current_frame.beat_index,
			_current_frame.beat_type,
			1.0,
			_is_paused,
			_speed_multiplier
		)

	return LiveMatchAdvanceResult.new(_current_frame, newly_completed, triggered_pause)


func _step_fast_sim_possession(newly_completed: Array[PlayByPlayEntry]) -> PossessionResult:
	var possession: PossessionResult = _simulator.step_possession()
	_run_post_possession_auto_coach(possession)
	_update_auto_pause_tracking(possession)
	var entry: PlayByPlayEntry = _create_pbp_entry(possession, _simulator.current_match)
	_play_by_play_log.append(entry)
	newly_completed.append(entry)
	return possession


func _finalize_fast_sim_frame(last_possession: PossessionResult) -> void:
	if last_possession != null:
		var last_choreography: ChoreographyBeat.PossessionChoreography = _choreography_builder.build(last_possession, _cosmetic_seed)
		var final_beat: ChoreographyBeat = last_choreography.beats[last_choreography.beats.size() - 1]
		var carrier_ref: Array[String] = [final_beat.ball_carrier_player_id]
		var final_players: Array[LivePlayerFrame] = _sync_players_to_lineups(
			_build_player_frames(final_beat.players, carrier_ref[0], 1.0),
			_committed_home_lineup,
			_committed_away_lineup,
			carrier_ref
		)
		_current_frame = LiveMatchFrame.new(
			_committed_scorebug,
			final_players,
			final_beat.ball_position,
			0.0,
			carrier_ref[0],
			last_possession.possession_number,
			last_choreography.beats.size() - 1,
			final_beat.beat_type,
			1.0,
			_is_paused,
			_speed_multiplier
		)
		_capture_frame_positions(_current_frame)
	else:
		_commit_frame_with_synced_lineups(_committed_scorebug, 1.0, 0.0)


func _run_post_possession_auto_coach(possession: PossessionResult) -> void:
	if _auto_coach == null or possession == null:
		return
	_auto_coach.observe_possession(possession)
	if not _simulator.current_match.is_complete:
		if _home_auto_coach_enabled:
			_auto_coach.step_side(_simulator, FranchiseSide.Side.HOME, possession, _home_auto_coach_subs_only)
		if _away_auto_coach_enabled:
			_auto_coach.step_side(_simulator, FranchiseSide.Side.AWAY, possession, _away_auto_coach_subs_only)


func _seed_foul_trouble_baseline(match_state: MatchState) -> void:
	_foul_trouble_notified_fouls.clear()
	if _auto_pause_config == null or match_state == null:
		return
	var side: FranchiseSide.Side = _auto_pause_config.watched_side
	var franchise_box: FranchiseBoxScore = match_state.box_score.home if side == FranchiseSide.Side.HOME else match_state.box_score.away
	for pbox in franchise_box.players:
		if pbox.personal_fouls > 0:
			_foul_trouble_notified_fouls[pbox.player_id] = pbox.personal_fouls


func _update_auto_pause_tracking(possession: PossessionResult) -> void:
	if _auto_pause_config == null or possession == null:
		return
	var watched: FranchiseSide.Side = _auto_pause_config.watched_side
	if possession.points_scored > 0:
		if possession.offense_side != watched:
			_opponent_run_points += possession.points_scored
		else:
			_opponent_run_points = 0
			_opponent_run_triggered_for_streak = false
	if possession.period_ended:
		_opponent_run_points = 0
		_opponent_run_triggered_for_streak = false


func _check_mandatory_injury_pause(possession: PossessionResult) -> AutoPauseConfig.AutoPauseTrigger:
	if _auto_pause_config == null or possession == null:
		return null
	var match_state: MatchState = _simulator.current_match
	if match_state.is_complete:
		return null
	if _auto_pause_config.pause_on_injury and possession.injury_occurred and possession.injury_event != null:
		var ev: InjuryEvent = possession.injury_event
		return AutoPauseConfig.AutoPauseTrigger.new(
			AutoPauseConfig.TriggerReason.INJURY,
			ev.side,
			possession.possession_number,
			ev.period,
			ev.clock_seconds_remaining,
			"In-Match injury (%s)." % InjuryEvent.severity_label(ev.severity),
			ev.player_id,
			_opponent_run_points,
			absi(match_state.box_score.home.points - match_state.box_score.away.points)
		)
	return null


func _evaluate_auto_pause(possession: PossessionResult) -> AutoPauseConfig.AutoPauseTrigger:
	if _auto_pause_config == null or possession == null:
		return null
	_update_auto_pause_tracking(possession)

	var match_state: MatchState = _simulator.current_match
	if match_state.is_complete:
		return null

	var watched: FranchiseSide.Side = _auto_pause_config.watched_side

	# 1. Mandatory: In-Match Injury (always enforced when AutoPauseConfig is active)
	var injury_trigger: AutoPauseConfig.AutoPauseTrigger = _check_mandatory_injury_pause(possession)
	if injury_trigger != null:
		return injury_trigger

	# 2. Configurable: Foul Trouble on watched side
	if _auto_pause_config.pause_on_foul_trouble:
		var ft_player_id: String = _find_new_foul_trouble_player(match_state, watched)
		if not ft_player_id.is_empty():
			return AutoPauseConfig.AutoPauseTrigger.new(
				AutoPauseConfig.TriggerReason.FOUL_TROUBLE,
				watched,
				possession.possession_number,
				match_state.period,
				match_state.clock_seconds_remaining,
				"Foul trouble alert.",
				ft_player_id,
				_opponent_run_points,
				absi(match_state.box_score.home.points - match_state.box_score.away.points)
			)

	# 3. Configurable: Opponent scoring run (default 8-0)
	if _auto_pause_config.pause_on_opponent_run \
		and _opponent_run_points >= _auto_pause_config.opponent_run_threshold \
		and not _opponent_run_triggered_for_streak:
		_opponent_run_triggered_for_streak = true
		return AutoPauseConfig.AutoPauseTrigger.new(
			AutoPauseConfig.TriggerReason.OPPONENT_RUN,
			watched,
			possession.possession_number,
			match_state.period,
			match_state.clock_seconds_remaining,
			"Opponent %d-0 scoring run." % _opponent_run_points,
			"",
			_opponent_run_points,
			absi(match_state.box_score.home.points - match_state.box_score.away.points)
		)

	# 4. Configurable: Entering Final 2:00 within 6 points
	if _auto_pause_config.pause_on_final_two_minutes_close \
		and match_state.period >= match_state.config.regulation_periods \
		and match_state.clock_seconds_remaining <= _auto_pause_config.final_two_minutes_clock_seconds \
		and not _final_two_minutes_triggered_periods.has(match_state.period):
		var margin: int = absi(match_state.box_score.home.points - match_state.box_score.away.points)
		if margin <= _auto_pause_config.final_two_minutes_max_margin:
			_final_two_minutes_triggered_periods[match_state.period] = true
			return AutoPauseConfig.AutoPauseTrigger.new(
				AutoPauseConfig.TriggerReason.FINAL_TWO_MINUTES_CLOSE,
				watched,
				possession.possession_number,
				match_state.period,
				match_state.clock_seconds_remaining,
				"Final 2:00 within %d points." % margin,
				"",
				_opponent_run_points,
				margin
			)

	return null


func _find_new_foul_trouble_player(match_state: MatchState, side: FranchiseSide.Side) -> String:
	var franchise: Franchise = match_state.home_franchise if side == FranchiseSide.Side.HOME else match_state.away_franchise
	var rotation: Rotation = match_state.home_rotation if side == FranchiseSide.Side.HOME else match_state.away_rotation
	if rotation == null:
		rotation = Rotation.auto_generate(franchise.roster, franchise.starting_lineup)
	var franchise_box: FranchiseBoxScore = match_state.box_score.home if side == FranchiseSide.Side.HOME else match_state.box_score.away

	for pbox in franchise_box.players:
		var prev_notified: int = int(_foul_trouble_notified_fouls.get(pbox.player_id, 0))
		if pbox.personal_fouls <= prev_notified:
			continue
		var is_star: bool = rotation.starting_lineup.contains(pbox.player_id) or rotation.get_target_minutes(pbox.player_id) >= 28
		if AutoCoach.is_in_foul_trouble(
			pbox.personal_fouls,
			match_state.period,
			match_state.config.regulation_periods,
			match_state.clock_seconds_remaining,
			rotation.foul_trouble_preset,
			is_star
		):
			_foul_trouble_notified_fouls[pbox.player_id] = pbox.personal_fouls
			return pbox.player_id
	return ""


static func _is_in_clutch_window(match_state: MatchState) -> bool:
	if match_state == null or match_state.is_complete:
		return false
	if match_state.period < match_state.config.regulation_periods:
		return false
	if match_state.clock_seconds_remaining > CLUTCH_CLOCK_SECONDS:
		return false
	var margin: int = absi(match_state.box_score.home.points - match_state.box_score.away.points)
	return margin <= CLUTCH_MAX_MARGIN


func _start_next_possession() -> void:
	_capture_frame_positions(_current_frame)
	_pre_possession_scorebug = _capture_scorebug(_simulator.current_match)
	_active_possession = _simulator.step_possession()
	_post_possession_scorebug = _capture_scorebug(_simulator.current_match)
	_active_choreography = _choreography_builder.build(_active_possession, _cosmetic_seed)
	_active_beat_index = 0
	_beat_elapsed_seconds = 0.0
	_possession_elapsed_seconds = 0.0

	var total: float = 0.0
	for beat in _active_choreography.beats:
		total += beat.duration_seconds
	_total_possession_duration_seconds = total if total > 0.0 else 1.0


func _complete_active_possession(final_beat: ChoreographyBeat, run_auto_coach: bool = true) -> PlayByPlayEntry:
	var possession: PossessionResult = _active_possession
	var post_scorebug: LiveScorebugState = _post_possession_scorebug

	if run_auto_coach:
		_run_post_possession_auto_coach(possession)

	var match_state: MatchState = _simulator.current_match
	_sync_committed_state_from_simulator()
	var entry: PlayByPlayEntry = _create_pbp_entry(possession, match_state)
	_play_by_play_log.append(entry)

	var carrier_ref: Array[String] = [final_beat.ball_carrier_player_id]
	var final_players: Array[LivePlayerFrame] = _sync_players_to_lineups(
		_build_player_frames(final_beat.players, carrier_ref[0], 1.0),
		_committed_home_lineup,
		_committed_away_lineup,
		carrier_ref
	)
	_current_frame = LiveMatchFrame.new(
		_committed_scorebug,
		final_players,
		final_beat.ball_position,
		0.0,
		carrier_ref[0],
		possession.possession_number,
		_active_choreography.beats.size() - 1,
		final_beat.beat_type,
		1.0,
		_is_paused,
		_speed_multiplier
	)
	_capture_frame_positions(_current_frame)

	_is_complete = post_scorebug.is_complete
	_active_possession = null
	_active_choreography = null
	_pre_possession_scorebug = null
	_post_possession_scorebug = null
	_active_beat_index = 0
	_beat_elapsed_seconds = 0.0
	_possession_elapsed_seconds = 0.0

	return entry


func _build_initial_frame(match_state: MatchState, scorebug: LiveScorebugState) -> LiveMatchFrame:
	var players: Array[LivePlayerFrame] = []
	for i in range(match_state.home_lineup.player_ids.size()):
		var p: Player = _players_by_id[match_state.home_lineup.player_ids[i]]
		var slot: Vector2 = HOME_TIP_OFF_SLOTS[i]
		players.append(LivePlayerFrame.new(p.id, FranchiseSide.Side.HOME, p.jersey_number, p.player_name, CourtPoint.new(slot.x, slot.y), false))
	for i in range(match_state.away_lineup.player_ids.size()):
		var p: Player = _players_by_id[match_state.away_lineup.player_ids[i]]
		var slot: Vector2 = AWAY_TIP_OFF_SLOTS[i]
		players.append(LivePlayerFrame.new(p.id, FranchiseSide.Side.AWAY, p.jersey_number, p.player_name, CourtPoint.new(slot.x, slot.y), false))

	return LiveMatchFrame.new(
		scorebug,
		players,
		CourtPoint.new(0.50, 0.50),
		0.0,
		"",
		match_state.possession_count,
		0,
		ChoreographyBeat.BeatType.INBOUND,
		0.0,
		_is_paused,
		_speed_multiplier
	)


func _build_active_frame() -> LiveMatchFrame:
	var beat: ChoreographyBeat = _active_choreography.beats[_active_beat_index]
	var raw_t: float = clampf(_beat_elapsed_seconds / beat.duration_seconds, 0.0, 1.0)
	var eased_t: float = _ease_out_cubic(raw_t)

	var players: Array[LivePlayerFrame] = _build_player_frames(beat.players, beat.ball_carrier_player_id, eased_t)
	var is_actual_pass: bool = beat.beat_type == ChoreographyBeat.BeatType.PASS \
		and not _previous_ball_carrier_player_id.is_empty() \
		and not beat.ball_carrier_player_id.is_empty() \
		and _previous_ball_carrier_player_id != beat.ball_carrier_player_id

	var ball_pos: CourtPoint
	var ball_arc_height: float = 0.0
	var parabola: float = 4.0 * raw_t * (1.0 - raw_t)
	if beat.beat_type == ChoreographyBeat.BeatType.SHOT:
		ball_pos = _lerp_point(_previous_ball_position, beat.ball_position, raw_t)
		ball_arc_height = parabola
	elif is_actual_pass:
		var receiver_pos: CourtPoint = _find_beat_player_position(beat.players, beat.ball_carrier_player_id, beat.ball_position)
		ball_pos = _lerp_point(_previous_ball_position, receiver_pos, raw_t)
		ball_arc_height = 0.35 * parabola
	elif not beat.ball_carrier_player_id.is_empty():
		var carrier_pos: CourtPoint = _find_live_player_position(players, beat.ball_carrier_player_id, _lerp_point(_previous_ball_position, beat.ball_position, eased_t))
		ball_pos = carrier_pos
		ball_arc_height = 0.0
	else:
		ball_pos = _lerp_point(_previous_ball_position, beat.ball_position, eased_t)
		ball_arc_height = 0.0

	var poss_fraction: float = clampf(_possession_elapsed_seconds / _total_possession_duration_seconds, 0.0, 1.0)
	var elapsed_clock: int = int(round(poss_fraction * float(_active_possession.clock_elapsed_seconds)))
	var display_clock: int = maxi(_active_possession.clock_seconds_after, _active_possession.clock_seconds_before - elapsed_clock)
	var display_shot_clock: int = mini(display_clock, maxi(0, _pre_possession_scorebug.shot_clock_seconds_remaining - elapsed_clock))
	var display_scorebug: LiveScorebugState = _pre_possession_scorebug.with_clocks(display_clock, display_shot_clock)

	return LiveMatchFrame.new(
		display_scorebug,
		players,
		ball_pos,
		ball_arc_height,
		beat.ball_carrier_player_id,
		_active_possession.possession_number,
		_active_beat_index,
		beat.beat_type,
		raw_t,
		_is_paused,
		_speed_multiplier
	)


func _build_player_frames(
	target_players: Array[ChoreographyBeat.PlayerCourtPosition],
	ball_carrier_player_id: String,
	eased_t: float
) -> Array[LivePlayerFrame]:
	var frames: Array[LivePlayerFrame] = []
	for target in target_players:
		var meta: Player = _players_by_id[target.player_id]
		var start_pos: CourtPoint = _previous_positions_by_player_id.get(target.player_id, CourtPoint.new(target.position.x, 0.04))
		var pos: CourtPoint = _lerp_point(start_pos, target.position, eased_t)
		var has_ball: bool = not ball_carrier_player_id.is_empty() and target.player_id == ball_carrier_player_id
		frames.append(LivePlayerFrame.new(target.player_id, target.side, meta.jersey_number, meta.player_name, pos, has_ball))
	return frames


func _with_playback_flags(frame: LiveMatchFrame) -> LiveMatchFrame:
	return LiveMatchFrame.new(
		frame.scorebug,
		frame.players,
		frame.ball_position,
		frame.ball_arc_height,
		frame.ball_carrier_player_id,
		frame.possession_number,
		frame.beat_index,
		frame.beat_type,
		frame.beat_progress,
		_is_paused,
		_speed_multiplier
	)


func _capture_frame_positions(frame: LiveMatchFrame) -> void:
	_previous_positions_by_player_id.clear()
	for p in frame.players:
		_previous_positions_by_player_id[p.player_id] = p.position
	_previous_ball_position = frame.ball_position
	_previous_ball_carrier_player_id = frame.ball_carrier_player_id


func _capture_beat_positions(beat: ChoreographyBeat) -> void:
	_previous_positions_by_player_id.clear()
	for p in beat.players:
		_previous_positions_by_player_id[p.player_id] = p.position
	_previous_ball_carrier_player_id = beat.ball_carrier_player_id
	if beat.beat_type == ChoreographyBeat.BeatType.PASS and not beat.ball_carrier_player_id.is_empty():
		_previous_ball_position = _find_beat_player_position(beat.players, beat.ball_carrier_player_id, beat.ball_position)
	else:
		_previous_ball_position = beat.ball_position


func _commit_frame_with_synced_lineups(
	scorebug: LiveScorebugState,
	beat_progress: float,
	ball_arc_height: float = -1.0
) -> void:
	var carrier_ref: Array[String] = [_current_frame.ball_carrier_player_id]
	var synced_players: Array[LivePlayerFrame] = _sync_players_to_lineups(
		_current_frame.players,
		_committed_home_lineup,
		_committed_away_lineup,
		carrier_ref
	)
	var arc: float = _current_frame.ball_arc_height if ball_arc_height < 0.0 else ball_arc_height
	_current_frame = LiveMatchFrame.new(
		scorebug,
		synced_players,
		_current_frame.ball_position,
		arc,
		carrier_ref[0],
		_current_frame.possession_number,
		_current_frame.beat_index,
		_current_frame.beat_type,
		beat_progress,
		_is_paused,
		_speed_multiplier
	)
	_capture_frame_positions(_current_frame)


func _sync_committed_state_from_simulator() -> void:
	var match_state: MatchState = _simulator.current_match
	_committed_scorebug = _capture_scorebug(match_state)
	_committed_box_score = match_state.box_score
	_committed_home_lineup = match_state.home_lineup
	_committed_away_lineup = match_state.away_lineup
	_is_complete = match_state.is_complete


func _sync_players_to_lineups(
	current_players: Array[LivePlayerFrame],
	home_lineup: Lineup,
	away_lineup: Lineup,
	carrier_ref: Array[String]
) -> Array[LivePlayerFrame]:
	var result: Array[LivePlayerFrame] = current_players.duplicate()
	_sync_side_to_lineup(result, FranchiseSide.Side.HOME, home_lineup, carrier_ref)
	_sync_side_to_lineup(result, FranchiseSide.Side.AWAY, away_lineup, carrier_ref)
	return result


func _sync_side_to_lineup(
	players: Array[LivePlayerFrame],
	side: FranchiseSide.Side,
	target_lineup: Lineup,
	carrier_ref: Array[String]
) -> void:
	var active_ids: Dictionary = {}
	for p in players:
		if p.side == side:
			active_ids[p.player_id] = true

	var missing_ids: Array[String] = []
	for id in target_lineup.player_ids:
		if not active_ids.has(id):
			missing_ids.append(id)

	if missing_ids.is_empty():
		return

	var missing_index: int = 0
	for i in range(players.size()):
		if missing_index >= missing_ids.size():
			break
		var frame: LivePlayerFrame = players[i]
		if frame.side != side or target_lineup.contains(frame.player_id):
			continue
		var incoming: Player = _players_by_id[missing_ids[missing_index]]
		missing_index += 1
		if frame.has_ball or (not carrier_ref[0].is_empty() and carrier_ref[0] == frame.player_id):
			carrier_ref[0] = incoming.id
		players[i] = LivePlayerFrame.new(incoming.id, side, incoming.jersey_number, incoming.player_name, frame.position, frame.has_ball)


static func _create_pbp_entry(possession: PossessionResult, match_state: MatchState) -> PlayByPlayEntry:
	var score_text: String = "%s %d - %d %s" % [
		match_state.away_franchise.abbreviation,
		possession.away_score,
		possession.home_score,
		match_state.home_franchise.abbreviation,
	]
	return PlayByPlayEntry.new(
		possession.possession_number,
		possession.offense_side,
		possession.play_by_play_text,
		possession.home_score,
		possession.away_score,
		possession.points_scored,
		score_text
	)


static func _capture_scorebug(match_state: MatchState) -> LiveScorebugState:
	return LiveScorebugState.new(
		match_state.period,
		match_state.config.regulation_periods,
		match_state.clock_seconds_remaining,
		match_state.shot_clock_seconds_remaining,
		match_state.box_score.home.points,
		match_state.box_score.away.points,
		match_state.home_period_fouls,
		match_state.away_period_fouls,
		match_state.config.quarter_bonus_foul_threshold,
		match_state.home_timeouts,
		match_state.away_timeouts,
		match_state.offense_side,
		match_state.is_complete
	)


static func _index_players(home: Franchise, away: Franchise) -> Dictionary:
	var dict: Dictionary = {}
	for p in home.roster.players:
		dict[p.id] = p
	for p in away.roster.players:
		dict[p.id] = p
	return dict


static func _find_beat_player_position(players: Array[ChoreographyBeat.PlayerCourtPosition], player_id: String, fallback: CourtPoint) -> CourtPoint:
	for p in players:
		if p.player_id == player_id:
			return p.position
	return fallback


static func _find_live_player_position(players: Array[LivePlayerFrame], player_id: String, fallback: CourtPoint) -> CourtPoint:
	for p in players:
		if p.player_id == player_id:
			return p.position
	return fallback


static func _lerp_point(a: CourtPoint, b: CourtPoint, t: float) -> CourtPoint:
	return CourtPoint.new(a.x + ((b.x - a.x) * t), a.y + ((b.y - a.y) * t))


static func _ease_out_cubic(t: float) -> float:
	var inv: float = 1.0 - t
	return 1.0 - (inv * inv * inv)


class LiveScorebugState extends RefCounted:
	var period: int
	var regulation_periods: int
	var clock_seconds_remaining: int
	var shot_clock_seconds_remaining: int
	var home_score: int
	var away_score: int
	var home_period_fouls: int
	var away_period_fouls: int
	var quarter_bonus_foul_threshold: int
	var home_timeouts: TimeoutBudget
	var away_timeouts: TimeoutBudget
	var offense_side: FranchiseSide.Side
	var is_complete: bool

	var period_label: String:
		get:
			if period <= regulation_periods:
				return "Q%d" % period
			var ot: int = period - regulation_periods
			return "OT" if ot == 1 else "%dOT" % ot

	var clock_text: String:
		get:
			return "%d:%02d" % [int(clock_seconds_remaining / 60.0), clock_seconds_remaining % 60]

	var shot_clock_text: String:
		get:
			return ":%02d" % shot_clock_seconds_remaining

	var home_in_bonus: bool:
		get:
			return away_period_fouls >= quarter_bonus_foul_threshold - 1

	var away_in_bonus: bool:
		get:
			return home_period_fouls >= quarter_bonus_foul_threshold - 1

	func _init(
		p_period: int,
		p_regulation_periods: int,
		p_clock_seconds_remaining: int,
		p_shot_clock_seconds_remaining: int,
		p_home_score: int,
		p_away_score: int,
		p_home_period_fouls: int,
		p_away_period_fouls: int,
		p_bonus_threshold: int,
		p_home_timeouts: TimeoutBudget,
		p_away_timeouts: TimeoutBudget,
		p_offense_side: FranchiseSide.Side,
		p_is_complete: bool
	) -> void:
		period = p_period
		regulation_periods = p_regulation_periods
		clock_seconds_remaining = maxi(0, p_clock_seconds_remaining)
		shot_clock_seconds_remaining = mini(clock_seconds_remaining, maxi(0, p_shot_clock_seconds_remaining))
		home_score = p_home_score
		away_score = p_away_score
		home_period_fouls = p_home_period_fouls
		away_period_fouls = p_away_period_fouls
		quarter_bonus_foul_threshold = p_bonus_threshold
		home_timeouts = p_home_timeouts
		away_timeouts = p_away_timeouts
		offense_side = p_offense_side
		is_complete = p_is_complete

	func with_clocks(p_clock: int, p_shot_clock: int) -> LiveScorebugState:
		return LiveScorebugState.new(
			period, regulation_periods, p_clock, p_shot_clock,
			home_score, away_score, home_period_fouls, away_period_fouls,
			quarter_bonus_foul_threshold, home_timeouts, away_timeouts,
			offense_side, is_complete
		)


class PlayByPlayEntry extends RefCounted:
	var possession_number: int
	var offense_side: FranchiseSide.Side
	var text: String
	var home_score: int
	var away_score: int
	var points_scored: int
	var score_text: String

	func _init(
		p_possession_number: int,
		p_offense_side: FranchiseSide.Side,
		p_text: String,
		p_home_score: int,
		p_away_score: int,
		p_points_scored: int,
		p_score_text: String
	) -> void:
		possession_number = p_possession_number
		offense_side = p_offense_side
		text = p_text
		home_score = p_home_score
		away_score = p_away_score
		points_scored = p_points_scored
		score_text = p_score_text


class LivePlayerFrame extends RefCounted:
	var player_id: String
	var side: FranchiseSide.Side
	var jersey_number: int
	var player_name: String
	var position: CourtPoint
	var has_ball: bool

	func _init(
		p_player_id: String,
		p_side: FranchiseSide.Side,
		p_jersey_number: int,
		p_player_name: String,
		p_position: CourtPoint,
		p_has_ball: bool
	) -> void:
		player_id = p_player_id
		side = p_side
		jersey_number = p_jersey_number
		player_name = p_player_name
		position = p_position
		has_ball = p_has_ball


class LiveMatchFrame extends RefCounted:
	var scorebug: LiveScorebugState
	var players: Array[LivePlayerFrame] = []
	var ball_position: CourtPoint
	var ball_arc_height: float
	var ball_carrier_player_id: String
	var possession_number: int
	var beat_index: int
	var beat_type: ChoreographyBeat.BeatType
	var beat_progress: float
	var is_paused: bool
	var speed_multiplier: float

	func _init(
		p_scorebug: LiveScorebugState,
		p_players: Array[LivePlayerFrame],
		p_ball_position: CourtPoint,
		p_ball_arc_height: float,
		p_ball_carrier_player_id: String,
		p_possession_number: int,
		p_beat_index: int,
		p_beat_type: ChoreographyBeat.BeatType,
		p_beat_progress: float,
		p_is_paused: bool,
		p_speed_multiplier: float
	) -> void:
		scorebug = p_scorebug
		players = p_players.duplicate()
		ball_position = p_ball_position
		ball_arc_height = p_ball_arc_height
		ball_carrier_player_id = p_ball_carrier_player_id
		possession_number = p_possession_number
		beat_index = p_beat_index
		beat_type = p_beat_type
		beat_progress = p_beat_progress
		is_paused = p_is_paused
		speed_multiplier = p_speed_multiplier


class LiveMatchAdvanceResult extends RefCounted:
	var frame: LiveMatchFrame
	var newly_completed_entries: Array[PlayByPlayEntry] = []
	var auto_pause_trigger: AutoPauseConfig.AutoPauseTrigger = null

	func _init(
		p_frame: LiveMatchFrame,
		p_entries: Array[PlayByPlayEntry],
		p_auto_pause_trigger: AutoPauseConfig.AutoPauseTrigger = null
	) -> void:
		frame = p_frame
		newly_completed_entries = p_entries.duplicate()
		auto_pause_trigger = p_auto_pause_trigger


class LiveCoachCommandResult extends RefCounted:
	var command_result: CoachCommandResult
	var frame: LiveMatchFrame
	var newly_completed_entries: Array[PlayByPlayEntry] = []

	func _init(p_command_result: CoachCommandResult, p_frame: LiveMatchFrame, p_entries: Array[PlayByPlayEntry]) -> void:
		command_result = p_command_result
		frame = p_frame
		newly_completed_entries = p_entries.duplicate()
