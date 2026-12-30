class_name MatchSimulator
extends RefCounted

var _config: MatchConfig
var _home_franchise: Franchise
var _away_franchise: Franchise
var _seed: int
var _rng: Xoshiro256PlusPlus
var _home_state: _FranchiseState
var _away_state: _FranchiseState
var _opening_tip_winner: FranchiseSide.Side
var _timeouts: Array[Timeout] = []

var _period: int
var _clock_seconds_remaining: int
var _shot_clock_seconds_remaining: int
var _is_complete: bool
var _is_dead_ball: bool
var _is_valid: bool = true
var _validation_error: String = ""
var _offense_side: FranchiseSide.Side
var _possession_count: int
var _current_match: MatchState

var _previous_possession_trigger: int = PossessionMath.TRIGGER_NONE
var _prev_offense_glass_active: bool = false
var _prev_offense_glass_dial: Gameplan.OffensiveGlassDial = Gameplan.OffensiveGlassDial.BALANCED
var _pending_orb_rebounder_id: String = ""
var _pending_orb_zone: ShotZone.Zone = ShotZone.Zone.AT_RIM
var _lead_changes: int = 0
var _ties: int = 0
var _current_leader: int = 0
var _last_non_zero_leader: int = 0
var _quarter_margins: Dictionary = {}
var _injury_events: Array[InjuryEvent] = []

var current_match: MatchState:
	get:
		return _current_match

var is_dead_ball: bool:
	get:
		return _is_dead_ball

var is_valid: bool:
	get:
		return _is_valid

var validation_error: String:
	get:
		return _validation_error


static func validate_starting_lineup(franchise: Franchise) -> String:
	if franchise == null or franchise.roster == null or franchise.starting_lineup == null:
		return "Franchise, Roster, and starting Lineup cannot be null."
	for player_id in franchise.starting_lineup.player_ids:
		var player: Player = franchise.roster.get_player(player_id)
		if player == null:
			return "Starting Lineup player '%s' is not on Franchise '%s' Roster." % [player_id, franchise.abbreviation]
		if player.is_out():
			return "Starting Lineup player '%s' (%s) is Out and ineligible to play." % [player.player_name, franchise.abbreviation]
	return ""


static func validate_gameplans(home: Franchise, away: Franchise) -> String:
	var err: String = home.gameplan.validate(home.roster, away.roster)
	if not err.is_empty():
		return err
	return away.gameplan.validate(away.roster, home.roster)


static func try_create(
	p_config: MatchConfig,
	p_home_franchise: Franchise,
	p_away_franchise: Franchise,
	p_seed: int
) -> MatchSimulator:
	var home_err: String = validate_starting_lineup(p_home_franchise)
	if not home_err.is_empty():
		push_error(home_err)
		return null
	var away_err: String = validate_starting_lineup(p_away_franchise)
	if not away_err.is_empty():
		push_error(away_err)
		return null
	var gp_err: String = validate_gameplans(p_home_franchise, p_away_franchise)
	if not gp_err.is_empty():
		push_error(gp_err)
		return null
	return MatchSimulator.new(p_config, p_home_franchise, p_away_franchise, p_seed)


func _init(
	p_config: MatchConfig,
	p_home_franchise: Franchise,
	p_away_franchise: Franchise,
	p_seed: int
) -> void:
	_config = p_config
	_home_franchise = p_home_franchise
	_away_franchise = p_away_franchise
	_seed = p_seed
	_rng = Xoshiro256PlusPlus.new(p_seed)

	_home_state = _FranchiseState.new(p_home_franchise, TimeoutBudget.create(p_config.regulation_timeouts_per_franchise), p_config.tuning, p_config.home_is_back_to_back)
	_away_state = _FranchiseState.new(p_away_franchise, TimeoutBudget.create(p_config.regulation_timeouts_per_franchise), p_config.tuning, p_config.away_is_back_to_back)

	for player in p_home_franchise.roster.players:
		var acc: _PlayerAccumulator = _home_state.stats_by_player_id[player.id]
		acc.match_form_delta_z = PossessionMath.sample_match_form_delta_z(_rng, p_config.tuning)
	for player in p_away_franchise.roster.players:
		var acc: _PlayerAccumulator = _away_state.stats_by_player_id[player.id]
		acc.match_form_delta_z = PossessionMath.sample_match_form_delta_z(_rng, p_config.tuning)

	_period = 1
	_clock_seconds_remaining = p_config.quarter_length_seconds
	_shot_clock_seconds_remaining = p_config.shot_clock_seconds
	_is_complete = false
	_is_dead_ball = false
	_opening_tip_winner = FranchiseSide.Side.HOME if _rng.chance(0.5) else FranchiseSide.Side.AWAY
	_offense_side = _opening_tip_winner
	_possession_count = 0

	var home_err: String = validate_starting_lineup(p_home_franchise)
	var away_err: String = validate_starting_lineup(p_away_franchise)
	var init_err: String = home_err if not home_err.is_empty() else away_err
	if init_err.is_empty():
		init_err = validate_gameplans(p_home_franchise, p_away_franchise)
	if not init_err.is_empty():
		push_error(init_err)
		_is_valid = false
		_validation_error = init_err
		_is_complete = true

	_current_match = _build_match_state()


func get_pending_substitutions(side: FranchiseSide.Side) -> Array[PendingSubstitution]:
	var pending: Array[PendingSubstitution] = _get_state(side).pending_substitutions
	var snapshot: Array[PendingSubstitution] = []
	for item in pending:
		snapshot.append(PendingSubstitution.new(item.outgoing_player_id, item.incoming_player_id, item.apply_manual_lock))
	return snapshot


func submit_command(command: CoachCommand) -> CoachCommandResult:
	if command == null:
		push_error("CoachCommand cannot be null.")
		return CoachCommandResult.reject("CoachCommand cannot be null.")
	if not _is_valid:
		return CoachCommandResult.reject(_validation_error)
	if _is_complete:
		return CoachCommandResult.reject("Cannot submit a CoachCommand after the Match is complete.")
	match command.type:
		CoachCommand.Type.CALL_TIMEOUT:
			return _handle_call_timeout(command.side)
		CoachCommand.Type.QUEUE_SUBSTITUTION:
			return _handle_queue_substitution(command.side, command.outgoing_player_id, command.incoming_player_id, command.apply_manual_lock)
		CoachCommand.Type.UPDATE_GAMEPLAN:
			return _handle_update_gameplan(command.side, command.gameplan)
		CoachCommand.Type.SET_AUTO_SUBS:
			return _handle_set_auto_subs(command.side, command.auto_subs_enabled)
		_:
			return CoachCommandResult.reject("Unsupported CoachCommand type.")


func step_possession() -> PossessionResult:
	if not _is_valid:
		push_error("Cannot step an invalid Match: %s" % _validation_error)
		return null
	if _is_complete:
		push_error("Cannot step a Match that is already complete.")
		return null

	_possession_count += 1

	var home_lineup_before: Lineup = _home_state.lineup
	var away_lineup_before: Lineup = _away_state.lineup

	var offense_side: FranchiseSide.Side = _offense_side
	var defense_side: FranchiseSide.Side = FranchiseSide.opposite(offense_side)
	var offense: _FranchiseState = _get_state(offense_side)
	var defense: _FranchiseState = _get_state(defense_side)

	var period_before: int = _period
	var clock_before: int = _clock_seconds_remaining
	var pre_shot_clock: int = _shot_clock_seconds_remaining
	var used_ato_bonus: bool = offense.ato_bonus_pending
	var advanced_from_timeout: bool = offense.half_court_advance_pending
	offense.ato_bonus_pending = false
	offense.half_court_advance_pending = false

	var is_clutch: bool = PossessionMath.is_clutch_time(
		period_before,
		_config.regulation_periods,
		clock_before,
		_home_state.points,
		_away_state.points
	)

	var putback_rebounder_id: String = ""
	var putback_prev_zone: ShotZone.Zone = _pending_orb_zone
	var is_putback: bool = false
	if not _pending_orb_rebounder_id.is_empty() and offense.lineup.contains(_pending_orb_rebounder_id):
		var reb_player: Player = offense.franchise.roster.get_player(_pending_orb_rebounder_id)
		var reb_eff: EffectiveRatings = offense.effective_ratings[_pending_orb_rebounder_id]
		var pb_prob: float = PossessionMath.compute_putback_probability(reb_player, reb_eff, _pending_orb_zone, _config.tuning)
		if _rng.chance(pb_prob):
			is_putback = true
			putback_rebounder_id = _pending_orb_rebounder_id
	_pending_orb_rebounder_id = ""

	var trigger: int = _previous_possession_trigger
	_previous_possession_trigger = PossessionMath.TRIGGER_NONE
	var prev_glass_active: bool = _prev_offense_glass_active
	var prev_glass_dial: Gameplan.OffensiveGlassDial = _prev_offense_glass_dial
	_prev_offense_glass_active = false

	var hot_off_ids: Dictionary = _build_hot_player_ids(offense)
	var endgame_action: Gameplan.EndgameAction = TacticsMath.evaluate_endgame_action(
		period_before,
		_config.regulation_periods,
		clock_before,
		pre_shot_clock,
		offense.points,
		defense.points,
		is_putback,
		offense.gameplan,
		defense.gameplan,
		_config.tuning
	)
	var tactics: TacticsMath.TacticsContext = TacticsMath.build_context(
		offense.gameplan,
		defense.gameplan,
		offense.lineup,
		offense.effective_ratings,
		hot_off_ids,
		prev_glass_active,
		prev_glass_dial,
		endgame_action,
		_config.tuning
	)

	var clock_phase: ShotClockPhase.Phase = ShotClockPhase.Phase.HALF_COURT
	var is_violation_24s: bool = false
	var elapsed: int = 0

	if endgame_action == Gameplan.EndgameAction.INTENTIONAL_FOUL or endgame_action == Gameplan.EndgameAction.FOUL_UP_THREE:
		var f_min: int = int(_config.tuning.get_value("tactics.endgame.intentional_foul_min_seconds"))
		var f_max: int = 2 if endgame_action == Gameplan.EndgameAction.FOUL_UP_THREE else int(_config.tuning.get_value("tactics.endgame.intentional_foul_max_seconds"))
		var max_f_elapsed: int = maxi(1, clock_before - 1)
		f_min = clampi(f_min, 1, max_f_elapsed)
		f_max = clampi(f_max, f_min, max_f_elapsed)
		elapsed = f_max if f_min >= f_max else _rng.next_int(f_min, f_max + 1)
		clock_phase = ShotClockPhase.Phase.HALF_COURT
	elif is_putback:
		clock_phase = ShotClockPhase.Phase.HALF_COURT
		elapsed = _sample_putback_seconds(pre_shot_clock, clock_before)
	else:
		var phase_roll: Dictionary = _roll_clock_phase_and_elapsed(offense, defense, trigger, pre_shot_clock, clock_before, advanced_from_timeout, tactics, endgame_action)
		clock_phase = phase_roll["phase"]
		elapsed = int(phase_roll["elapsed"])
		is_violation_24s = bool(phase_roll["is_violation_24s"])

	var clock_after: int = clock_before - elapsed

	_credit_minutes(_home_state, elapsed)
	_credit_minutes(_away_state, elapsed)
	_home_state.tick_manual_locks(elapsed)
	_away_state.tick_manual_locks(elapsed)
	_update_energy(_home_state, elapsed, offense_side == FranchiseSide.Side.HOME)
	_update_energy(_away_state, elapsed, offense_side == FranchiseSide.Side.AWAY)

	var draft: _PossessionDraft = _resolve_possession(
		offense_side,
		offense,
		defense_side,
		defense,
		elapsed,
		clock_after,
		pre_shot_clock,
		clock_phase,
		is_violation_24s,
		is_putback,
		putback_rebounder_id,
		putback_prev_zone,
		is_clutch,
		used_ato_bonus,
		tactics,
		hot_off_ids,
		endgame_action
	)

	_check_in_match_acute_injury(offense_side, offense, defense_side, defense, elapsed, period_before, clock_after, draft)

	_update_lead_and_ties()

	var period_ended: bool = clock_after == 0
	var overtime_started: bool = false
	var match_ended: bool = false
	var next_period: int = period_before
	var next_clock: int = clock_after
	var next_shot_clock: int = draft.next_shot_clock
	var next_offense: FranchiseSide.Side = draft.next_offense

	if period_before == _config.regulation_periods and clock_after <= 120 and not _quarter_margins.has("Q4 2:00"):
		_quarter_margins["Q4 2:00"] = _home_state.points - _away_state.points

	if period_ended:
		_record_period_end_margin(period_before)
		_reset_live_carryover()
		if period_before < _config.regulation_periods:
			next_period = period_before + 1
			next_clock = _config.quarter_length_seconds
			next_shot_clock = _config.shot_clock_seconds
			_home_state.period_fouls = 0
			_away_state.period_fouls = 0
			var break_recovery: float = 0.25 if period_before == 2 else 0.10
			_apply_quarter_break(_home_state, break_recovery)
			_apply_quarter_break(_away_state, break_recovery)
			next_offense = _starting_side_for_period(next_period)
		elif _home_state.points != _away_state.points:
			match_ended = true
			_is_complete = true
			next_clock = 0
			next_shot_clock = 0
			_quarter_margins["Final"] = _home_state.points - _away_state.points
			_run_post_match_aggravation_checks()
		else:
			overtime_started = true
			next_period = period_before + 1
			next_clock = _config.overtime_length_seconds
			next_shot_clock = _config.shot_clock_seconds
			_home_state.period_fouls = 0
			_away_state.period_fouls = 0
			_apply_quarter_break(_home_state, 0.10)
			_apply_quarter_break(_away_state, 0.10)
			_home_state.timeouts = _home_state.timeouts.grant_additional(_config.overtime_timeouts_per_franchise)
			_away_state.timeouts = _away_state.timeouts.grant_additional(_config.overtime_timeouts_per_franchise)
			next_offense = FranchiseSide.Side.HOME if _rng.chance(0.5) else FranchiseSide.Side.AWAY
	elif not draft.ended_on_dead_ball:
		_previous_possession_trigger = draft.next_trigger

	var ended_on_dead_ball: bool = draft.ended_on_dead_ball or period_ended
	if ended_on_dead_ball:
		_reset_live_carryover()
	_is_dead_ball = ended_on_dead_ball and not _is_complete
	if _is_dead_ball:
		_flush_pending_substitutions(_home_state)
		_flush_pending_substitutions(_away_state)

	_period = next_period
	_clock_seconds_remaining = next_clock
	_shot_clock_seconds_remaining = next_shot_clock
	_offense_side = next_offense

	_current_match = _build_match_state()

	var pbp: String = _build_pbp_text(period_before, clock_after, draft, period_ended, overtime_started, match_ended)

	var res := PossessionResult.new()
	res.possession_number = _possession_count
	res.period_before = period_before
	res.period_after = _period
	res.clock_seconds_before = clock_before
	res.clock_seconds_after = clock_after
	res.clock_elapsed_seconds = elapsed
	res.period_ended = period_ended
	res.overtime_started = overtime_started
	res.match_ended = match_ended
	res.ended_on_dead_ball = ended_on_dead_ball
	res.offense_side = offense_side
	res.outcome = draft.outcome
	res.shooter_player_id = draft.shooter_player_id
	res.assister_player_id = draft.assister_player_id
	res.rebounder_player_id = draft.rebounder_player_id
	res.has_rebound_side = draft.has_rebound_side
	res.rebound_side = draft.rebound_side
	res.turnover_player_id = draft.turnover_player_id
	res.stealer_player_id = draft.stealer_player_id
	res.blocker_player_id = draft.blocker_player_id
	res.fouler_player_id = draft.fouler_player_id
	res.fouled_player_id = draft.fouled_player_id
	res.points_scored = draft.points_scored
	res.free_throws_made = draft.free_throws_made
	res.free_throws_attempted = draft.free_throws_attempted
	res.missed_live_shots = draft.missed_live_shots
	res.offensive_rebound_retained_possession = draft.offensive_rebound_retained_possession
	res.foul_out_occurred = draft.foul_out_occurred
	res.fouled_out_player_id = draft.fouled_out_player_id
	res.replacement_player_id = draft.replacement_player_id
	res.home_score = _home_state.points
	res.away_score = _away_state.points
	res.home_period_fouls = _home_state.period_fouls
	res.away_period_fouls = _away_state.period_fouls
	res.home_timeouts = _home_state.timeouts
	res.away_timeouts = _away_state.timeouts
	res.home_lineup_before = home_lineup_before
	res.away_lineup_before = away_lineup_before
	res.home_lineup = _home_state.lineup
	res.away_lineup = _away_state.lineup
	res.play_by_play_text = pbp
	res.has_shot_zone = draft.has_shot_zone
	res.shot_zone = draft.shot_zone
	res.has_shot_quality = draft.has_shot_quality
	res.shot_quality = draft.shot_quality
	res.has_shot_creation = draft.has_shot_creation
	res.shot_creation = draft.shot_creation
	res.shot_clock_phase = clock_phase
	res.is_shot_clock_violation = draft.is_shot_clock_violation
	res.is_putback = draft.is_putback
	res.primary_defender_player_id = draft.primary_defender_player_id
	res.was_weak_link_hunted = draft.was_weak_link_hunted
	res.is_clutch_time = is_clutch
	res.lead_changes = _lead_changes
	res.ties = _ties
	res.injury_occurred = draft.injury_occurred
	res.injury_event = draft.injury_event
	res.used_ato_bonus = used_ato_bonus
	res.advanced_from_timeout = advanced_from_timeout
	res.offensive_scheme = offense.gameplan.offensive_scheme
	res.defensive_scheme = defense.gameplan.defensive_scheme
	res.was_key_matchup_override = draft.was_key_matchup_override
	res.was_double_teamed = draft.was_double_teamed
	res.double_teamed_player_id = draft.double_teamed_player_id
	res.endgame_action = draft.endgame_action
	return res


func simulate_to_end() -> MatchState:
	while not _is_complete:
		step_possession()
	return _current_match


func _handle_call_timeout(side: FranchiseSide.Side) -> CoachCommandResult:
	var state: _FranchiseState = _get_state(side)
	var opp_state: _FranchiseState = _get_state(FranchiseSide.opposite(side))
	var reason: String = state.timeouts.rejection_reason(_period, _config.regulation_periods, _clock_seconds_remaining)
	if not reason.is_empty():
		return CoachCommandResult.reject(reason)
	state.timeouts = state.timeouts.consume_for_context(_period, _config.regulation_periods, _clock_seconds_remaining)
	var advanced_half_court: bool = (
		_period >= _config.regulation_periods
		and _clock_seconds_remaining <= 120
		and side == _offense_side
	)
	var timeout := Timeout.new(side, _period, _clock_seconds_remaining, advanced_half_court)
	_timeouts.append(timeout)
	# Effect 1: immediate stoppage & sub flush
	_is_dead_ball = true
	_reset_live_carryover()
	_flush_pending_substitutions(_home_state)
	_flush_pending_substitutions(_away_state)
	# Effect 2: reset opponent hot/cold streaks
	_reset_streaks(opp_state)
	# Effect 3: on-court stamina recovery burst (~+6-8%)
	var burst: float = float(_config.tuning.get_value("timeout.stamina_burst"))
	_apply_on_court_energy_burst(_home_state, burst)
	_apply_on_court_energy_burst(_away_state, burst)
	# Effect 4: advance inbound flag in final 2:00 of Q4/OT
	if advanced_half_court:
		state.half_court_advance_pending = true
	# Effect 5: single-Possession ATO bonus
	state.ato_bonus_pending = true
	_current_match = _build_match_state()
	return CoachCommandResult.accept(timeout, true)


func _handle_queue_substitution(
	side: FranchiseSide.Side,
	outgoing_player_id: String,
	incoming_player_id: String,
	apply_manual_lock: bool = true
) -> CoachCommandResult:
	if outgoing_player_id.strip_edges().is_empty():
		return CoachCommandResult.reject("Outgoing player id cannot be empty.")
	if incoming_player_id.strip_edges().is_empty():
		return CoachCommandResult.reject("Incoming player id cannot be empty.")
	if outgoing_player_id == incoming_player_id:
		return CoachCommandResult.reject("Outgoing and incoming players must be different.")

	var state: _FranchiseState = _get_state(side)
	if not state.franchise.roster.contains(outgoing_player_id):
		return CoachCommandResult.reject("Outgoing player '%s' is not on Roster '%s'." % [outgoing_player_id, state.franchise.abbreviation])
	if not state.franchise.roster.contains(incoming_player_id):
		return CoachCommandResult.reject("Incoming player '%s' is not on Roster '%s'." % [incoming_player_id, state.franchise.abbreviation])

	var incoming_stats: _PlayerAccumulator = state.stats_by_player_id[incoming_player_id]
	if incoming_stats.player.is_out() or incoming_stats.injured_out:
		return CoachCommandResult.reject("Incoming player '%s' is Out and ineligible to play." % incoming_player_id)
	if incoming_stats.personal_fouls >= _config.foul_out_limit:
		return CoachCommandResult.reject("Incoming player '%s' has fouled out." % incoming_player_id)

	for queued in state.pending_substitutions:
		if queued.outgoing_player_id == outgoing_player_id \
			or queued.incoming_player_id == outgoing_player_id \
			or queued.outgoing_player_id == incoming_player_id \
			or queued.incoming_player_id == incoming_player_id:
			return CoachCommandResult.reject("A pending substitution already involves '%s' or '%s'." % [outgoing_player_id, incoming_player_id])

	if not state.lineup.contains(outgoing_player_id):
		return CoachCommandResult.reject("Outgoing player '%s' is not in the active Lineup." % outgoing_player_id)
	if state.lineup.contains(incoming_player_id):
		return CoachCommandResult.reject("Incoming player '%s' is already in the active Lineup." % incoming_player_id)

	if _is_dead_ball:
		_apply_substitution(state, outgoing_player_id, incoming_player_id, apply_manual_lock)
		state.refresh_effective_ratings(_config.tuning)
		_current_match = _build_match_state()
		return CoachCommandResult.accept(null, true)

	state.pending_substitutions.append(PendingSubstitution.new(outgoing_player_id, incoming_player_id, apply_manual_lock))
	return CoachCommandResult.accept(null, false)


func _handle_set_auto_subs(side: FranchiseSide.Side, enabled: bool) -> CoachCommandResult:
	var state: _FranchiseState = _get_state(side)
	state.auto_subs_enabled = enabled
	_current_match = _build_match_state()
	return CoachCommandResult.accept(null, true)


func _build_ineligible_ids(state: _FranchiseState) -> Dictionary:
	var ineligible: Dictionary = {}
	for player in state.franchise.roster.players:
		var acc: _PlayerAccumulator = state.stats_by_player_id[player.id]
		if acc.injured_out or acc.personal_fouls >= _config.foul_out_limit:
			ineligible[player.id] = true
	return ineligible


func _handle_update_gameplan(side: FranchiseSide.Side, new_gameplan: Gameplan) -> CoachCommandResult:
	if new_gameplan == null:
		return CoachCommandResult.reject("Gameplan cannot be null.")
	var state: _FranchiseState = _get_state(side)
	var opp_state: _FranchiseState = _get_state(FranchiseSide.opposite(side))
	var err: String = new_gameplan.validate(
		state.franchise.roster,
		opp_state.franchise.roster,
		_build_ineligible_ids(state),
		_build_ineligible_ids(opp_state)
	)
	if not err.is_empty():
		return CoachCommandResult.reject(err)
	state.gameplan = new_gameplan.clone()
	_current_match = _build_match_state()
	return CoachCommandResult.accept(null, true)


func _flush_pending_substitutions(state: _FranchiseState) -> void:
	if state.pending_substitutions.is_empty():
		return
	var changed: bool = false
	for queued in state.pending_substitutions:
		if not state.lineup.contains(queued.outgoing_player_id) or state.lineup.contains(queued.incoming_player_id):
			continue
		var incoming_stats: _PlayerAccumulator = state.stats_by_player_id[queued.incoming_player_id]
		if incoming_stats.player.is_out() or incoming_stats.injured_out or incoming_stats.personal_fouls >= _config.foul_out_limit:
			continue
		_apply_substitution(state, queued.outgoing_player_id, queued.incoming_player_id, queued.apply_manual_lock)
		changed = true
	state.pending_substitutions.clear()
	if changed:
		state.refresh_effective_ratings(_config.tuning)


func _apply_substitution(
	state: _FranchiseState,
	outgoing_player_id: String,
	incoming_player_id: String,
	apply_manual_lock: bool
) -> void:
	state.lineup = state.lineup.replace(outgoing_player_id, incoming_player_id)
	state.manual_locks.erase(outgoing_player_id)
	if apply_manual_lock:
		state.manual_locks[incoming_player_id] = int(_config.tuning.get_value("auto_coach.manual_lock_seconds"))


func _roll_clock_phase_and_elapsed(
	offense: _FranchiseState,
	defense: _FranchiseState,
	trigger: int,
	shot_clock_remaining: int,
	clock_remaining: int,
	advanced_from_timeout: bool = false,
	tactics: TacticsMath.TacticsContext = null,
	endgame_action: Gameplan.EndgameAction = Gameplan.EndgameAction.NONE
) -> Dictionary:
	var max_allowed: int = mini(shot_clock_remaining, clock_remaining)
	if max_allowed <= 3:
		return {
			"phase": ShotClockPhase.Phase.DESPERATION,
			"elapsed": max_allowed,
			"is_violation_24s": false,
		}

	if endgame_action == Gameplan.EndgameAction.BLEED_CLOCK:
		var b_min: int = int(_config.tuning.get_value("tactics.endgame.bleed_clock_min_seconds"))
		var b_max: int = int(_config.tuning.get_value("tactics.endgame.bleed_clock_max_seconds"))
		if shot_clock_remaining <= _config.offensive_rebound_shot_clock_seconds:
			b_min = maxi(1, shot_clock_remaining - 5)
			b_max = maxi(b_min, shot_clock_remaining - 2)
		var b_hi: int = maxi(1, max_allowed - 1) if clock_remaining > shot_clock_remaining else max_allowed
		b_min = clampi(b_min, 1, b_hi)
		b_max = clampi(b_max, b_min, b_hi)
		var b_elapsed: int = b_max if b_min >= b_max else _rng.next_int(b_min, b_max + 1)
		return {
			"phase": ShotClockPhase.Phase.LATE_CLOCK,
			"elapsed": b_elapsed,
			"is_violation_24s": false,
		}

	if endgame_action == Gameplan.EndgameAction.HURRY_UP_THREE:
		var h_min: int = int(_config.tuning.get_value("tactics.endgame.hurry_up_min_seconds"))
		var h_max: int = int(_config.tuning.get_value("tactics.endgame.hurry_up_max_seconds"))
		h_min = clampi(h_min, 1, max_allowed)
		h_max = clampi(h_max, h_min, max_allowed)
		var h_elapsed: int = h_max if h_min >= h_max else _rng.next_int(h_min, h_max + 1)
		var h_phase: ShotClockPhase.Phase = ShotClockPhase.Phase.TRANSITION if h_elapsed <= 7 else ShotClockPhase.Phase.HALF_COURT
		return {
			"phase": h_phase,
			"elapsed": h_elapsed,
			"is_violation_24s": false,
		}

	var is_orb_clock: bool = shot_clock_remaining <= _config.offensive_rebound_shot_clock_seconds
	var phase: ShotClockPhase.Phase = ShotClockPhase.Phase.HALF_COURT
	var late_probs: Dictionary = PossessionMath.compute_late_clock_probabilities(
		offense.lineup,
		offense.effective_ratings,
		defense.lineup,
		defense.effective_ratings,
		_config.tuning,
		tactics
	)

	if not is_orb_clock:
		var trans_prob: float = PossessionMath.compute_transition_probability(
			offense.lineup,
			offense.effective_ratings,
			defense.lineup,
			defense.effective_ratings,
			trigger,
			_config.tuning,
			offense.is_back_to_back,
			defense.is_back_to_back,
			tactics
		)
		if _rng.chance(trans_prob):
			phase = ShotClockPhase.Phase.TRANSITION
		elif _rng.chance(float(late_probs["late_or_desp"])):
			if _rng.chance(float(late_probs["desp_given_late"])):
				phase = ShotClockPhase.Phase.DESPERATION
			else:
				phase = ShotClockPhase.Phase.LATE_CLOCK
		else:
			phase = ShotClockPhase.Phase.HALF_COURT
	else:
		if _rng.chance(0.28):
			if _rng.chance(0.32):
				phase = ShotClockPhase.Phase.DESPERATION
			else:
				phase = ShotClockPhase.Phase.LATE_CLOCK
		else:
			phase = ShotClockPhase.Phase.HALF_COURT

	var can_violate: bool = (
		phase == ShotClockPhase.Phase.DESPERATION
		and clock_remaining >= shot_clock_remaining
		and _rng.chance(float(late_probs["violation_24s_given_desp"]))
	)
	if can_violate:
		return {
			"phase": phase,
			"elapsed": shot_clock_remaining,
			"is_violation_24s": true,
		}

	var elapsed: int = _sample_phase_seconds(phase, shot_clock_remaining, clock_remaining, is_orb_clock)
	if tactics != null and tactics.pace_seconds_delta != 0.0 and phase == ShotClockPhase.Phase.HALF_COURT:
		var delta_f: float = tactics.pace_seconds_delta
		var delta_i: int = int(delta_f)
		var frac: float = absf(delta_f - float(delta_i))
		if frac > 0.0 and _rng.chance(frac):
			delta_i += 1 if delta_f > 0.0 else -1
		elapsed = clampi(elapsed + delta_i, 1, max_allowed)
	if advanced_from_timeout:
		elapsed = maxi(1, elapsed - 2)
	return {
		"phase": phase,
		"elapsed": elapsed,
		"is_violation_24s": false,
	}


func _sample_phase_seconds(
	phase: ShotClockPhase.Phase,
	shot_clock_remaining: int,
	clock_remaining: int,
	is_orb_clock: bool
) -> int:
	var max_allowed: int = mini(shot_clock_remaining, clock_remaining)
	var min_s: int = 8
	var max_s: int = 17
	if is_orb_clock:
		match phase:
			ShotClockPhase.Phase.LATE_CLOCK:
				min_s = maxi(1, shot_clock_remaining - 6)
				max_s = maxi(min_s, shot_clock_remaining - 4)
			ShotClockPhase.Phase.DESPERATION:
				min_s = maxi(1, shot_clock_remaining - 3)
				max_s = shot_clock_remaining
			_:
				min_s = 4
				max_s = maxi(4, shot_clock_remaining - 7)
	else:
		match phase:
			ShotClockPhase.Phase.TRANSITION:
				min_s = 5
				max_s = 7
			ShotClockPhase.Phase.HALF_COURT:
				min_s = 11
				max_s = 17
			ShotClockPhase.Phase.LATE_CLOCK:
				min_s = maxi(1, shot_clock_remaining - 6)
				max_s = maxi(min_s, shot_clock_remaining - 4)
			ShotClockPhase.Phase.DESPERATION:
				min_s = maxi(1, shot_clock_remaining - 3)
				max_s = shot_clock_remaining

	min_s = clampi(min_s, 1, max_allowed)
	max_s = clampi(max_s, min_s, max_allowed)
	if min_s >= max_s:
		return max_s
	return _rng.next_int(min_s, max_s + 1)


func _sample_putback_seconds(shot_clock_remaining: int, clock_remaining: int) -> int:
	var max_allowed: int = mini(shot_clock_remaining, clock_remaining)
	if max_allowed <= 2:
		return max_allowed
	var upper: int = mini(max_allowed, 3)
	return _rng.next_int(1, upper + 1)


func _resolve_possession(
	offense_side: FranchiseSide.Side,
	offense: _FranchiseState,
	defense_side: FranchiseSide.Side,
	defense: _FranchiseState,
	elapsed: int,
	clock_after: int,
	pre_shot_clock: int,
	clock_phase: ShotClockPhase.Phase,
	is_violation_24s: bool,
	is_putback: bool,
	putback_rebounder_id: String,
	_putback_prev_zone: ShotZone.Zone,
	is_clutch: bool,
	used_ato_bonus: bool = false,
	tactics: TacticsMath.TacticsContext = null,
	hot_ids: Dictionary = {},
	endgame_action: Gameplan.EndgameAction = Gameplan.EndgameAction.NONE
) -> _PossessionDraft:
	var draft := _PossessionDraft.new()
	draft.next_offense = defense_side
	draft.next_shot_clock = _config.shot_clock_seconds
	draft.ended_on_dead_ball = false
	draft.next_trigger = PossessionMath.TRIGGER_NONE
	draft.endgame_action = endgame_action

	# Intentional foul / Foul up 3 endgame hooks (route through _resolve_non_shooting_foul for Tier 1 parity)
	if endgame_action == Gameplan.EndgameAction.INTENTIONAL_FOUL or endgame_action == Gameplan.EndgameAction.FOUL_UP_THREE:
		var weakest_ft_id: String = TacticsMath.pick_weakest_ft_shooter(offense.lineup, offense.effective_ratings)
		_resolve_non_shooting_foul(
			offense_side,
			offense,
			defense_side,
			defense,
			weakest_ft_id,
			elapsed,
			clock_after,
			pre_shot_clock,
			is_clutch,
			draft
		)
		var label: String = "Foul up 3: " if endgame_action == Gameplan.EndgameAction.FOUL_UP_THREE else "Intentional foul: "
		draft.summary = label + draft.summary
		return draft

	# 24-second shot-clock violation (dead-ball turnover)
	if is_violation_24s:
		var violator_id: String = _pick_usage_player(offense, tactics)
		var violator_stats: _PlayerAccumulator = offense.stats_by_player_id[violator_id]
		violator_stats.turnovers += 1
		draft.outcome = PossessionResult.Outcome.TURNOVER
		draft.turnover_player_id = violator_id
		draft.ended_on_dead_ball = true
		draft.is_shot_clock_violation = true
		draft.summary = "%s 24-second shot-clock violation." % violator_stats.player.player_name
		return draft

	var hot_usage_ids: Dictionary = _build_hot_usage_ids(offense, hot_ids)
	var usage_shares: Dictionary = PossessionMath.compute_usage_shares(offense.lineup, offense.effective_ratings, _config.tuning, hot_usage_ids, tactics)

	# Immediate ORB putback jumps straight to Stages 4-6
	if is_putback:
		var pb_slot: int = _slot_index_of(offense.lineup, putback_rebounder_id)
		var pb_usage: float = float(usage_shares[putback_rebounder_id])
		_resolve_shot_stages_4_to_6(
			offense_side,
			offense,
			defense_side,
			defense,
			putback_rebounder_id,
			pb_slot,
			pb_usage,
			ShotZone.Zone.AT_RIM,
			ShotClockPhase.Phase.HALF_COURT,
			true,
			is_clutch,
			clock_after,
			used_ato_bonus,
			tactics,
			draft
		)
		return draft

	# Stage 1: Turnover & Live-Ball Steal
	var handler_id: String = _pick_weighted_from_shares(offense.lineup, usage_shares)
	var handler_eff: EffectiveRatings = offense.effective_ratings[handler_id]
	var tov_info: Dictionary = PossessionMath.compute_turnover_breakdown(
		handler_eff,
		offense.lineup,
		offense.franchise.roster,
		offense.effective_ratings,
		defense.lineup,
		defense.franchise.roster,
		defense.effective_ratings,
		clock_phase,
		_config.tuning,
		tactics
	)
	var off_score_margin: int = offense.points - defense.points
	var tov_prob: float = float(tov_info["tov_prob"])
	if absi(off_score_margin) >= 6:
		var urgency: float = clampf((float(absi(off_score_margin)) - 5.0) / 15.0, 0.0, 1.0)
		var tov_shift: float = 0.022 * urgency
		tov_prob = clampf(tov_prob + (tov_shift if off_score_margin > 0 else -tov_shift), 0.02, 0.45)
	if _rng.chance(tov_prob):
		_resolve_turnover(offense, defense, handler_id, float(tov_info["steal_share"]), draft)
		return draft

	# Stage 2: Non-Shooting Foul
	var foul_mult: float = _home_court_foul_multiplier(offense_side)
	var nsf_prob: float = PossessionMath.compute_non_shooting_foul_probability(
		offense.lineup,
		offense.effective_ratings,
		defense.lineup,
		defense.effective_ratings,
		_config.tuning,
		foul_mult,
		tactics
	)
	if _rng.chance(nsf_prob):
		_resolve_non_shooting_foul(
			offense_side,
			offense,
			defense_side,
			defense,
			handler_id,
			elapsed,
			clock_after,
			pre_shot_clock,
			is_clutch,
			draft
		)
		return draft

	# Stage 3: Finisher, 5-Zone Routing (with Rim Deterrence), Matchup, Openness & Creation Tag
	var shooter_id: String = handler_id
	var shooter_slot: int = _slot_index_of(offense.lineup, shooter_id)
	var shooter_eff: EffectiveRatings = offense.effective_ratings[shooter_id]
	var shooter_usage: float = float(usage_shares[shooter_id])

	var zone_probs: Dictionary = PossessionMath.compute_zone_probabilities(
		shooter_eff,
		defense.lineup,
		defense.franchise.roster,
		defense.effective_ratings,
		clock_phase,
		_config.tuning,
		tactics
	)
	if is_clutch and clock_after <= 45 and (offense.points - defense.points) == -2:
		var w_rim_c: float = float(zone_probs[ShotZone.Zone.AT_RIM]) * 1.8
		var w_sm_c: float = float(zone_probs[ShotZone.Zone.SHORT_MID]) * 1.4
		var w_lm_c: float = float(zone_probs[ShotZone.Zone.LONG_MID])
		var w_c3_c: float = float(zone_probs[ShotZone.Zone.CORNER_3]) * 0.4
		var w_ab3_c: float = float(zone_probs[ShotZone.Zone.ABOVE_BREAK_3]) * 0.4
		var tot_c: float = w_rim_c + w_sm_c + w_lm_c + w_c3_c + w_ab3_c
		if tot_c > 0.0:
			zone_probs[ShotZone.Zone.AT_RIM] = w_rim_c / tot_c
			zone_probs[ShotZone.Zone.SHORT_MID] = w_sm_c / tot_c
			zone_probs[ShotZone.Zone.LONG_MID] = w_lm_c / tot_c
			zone_probs[ShotZone.Zone.CORNER_3] = w_c3_c / tot_c
			zone_probs[ShotZone.Zone.ABOVE_BREAK_3] = w_ab3_c / tot_c
	var zone: ShotZone.Zone = _roll_shot_zone(zone_probs)

	_resolve_shot_stages_4_to_6(
		offense_side,
		offense,
		defense_side,
		defense,
		shooter_id,
		shooter_slot,
		shooter_usage,
		zone,
		clock_phase,
		false,
		is_clutch,
		clock_after,
		used_ato_bonus,
		tactics,
		draft
	)
	return draft


func _resolve_shot_stages_4_to_6(
	offense_side: FranchiseSide.Side,
	offense: _FranchiseState,
	defense_side: FranchiseSide.Side,
	defense: _FranchiseState,
	shooter_id: String,
	shooter_slot: int,
	shooter_usage: float,
	zone: ShotZone.Zone,
	clock_phase: ShotClockPhase.Phase,
	is_putback: bool,
	is_clutch: bool,
	clock_after: int,
	used_ato_bonus: bool,
	tactics: TacticsMath.TacticsContext,
	draft: _PossessionDraft
) -> void:
	var shooter: Player = offense.franchise.roster.get_player(shooter_id)
	var shooter_eff: EffectiveRatings = offense.effective_ratings[shooter_id]
	var shooter_stats: _PlayerAccumulator = offense.stats_by_player_id[shooter_id]
	var is_three: bool = ShotZone.is_three_pointer(zone)

	var matchup: Dictionary = PossessionMath.select_primary_defender(
		shooter_slot,
		zone,
		defense.lineup,
		defense.franchise.roster,
		defense.effective_ratings,
		_config.tuning,
		_rng,
		shooter_id,
		defense.gameplan,
		tactics
	)
	var defender_id: String = matchup["defender_id"]
	var defender_slot: int = int(matchup["defender_slot"])
	var was_hunted: bool = bool(matchup["was_weak_link_hunted"])
	var is_rim_help: bool = bool(matchup["is_rim_help"])
	var was_key_override: bool = bool(matchup["was_key_matchup_override"])
	var was_switched: bool = bool(matchup["was_switched"])
	var defender: Player = defense.franchise.roster.get_player(defender_id)
	var defender_eff: EffectiveRatings = defense.effective_ratings[defender_id]
	var defender_stats: _PlayerAccumulator = defense.stats_by_player_id[defender_id]

	var height_mm: float = PossessionMath.compute_height_mismatch_inches(shooter, shooter_slot, defender, defender_slot, was_hunted or was_switched, is_rim_help)
	var weight_mm: float = PossessionMath.compute_weight_mismatch_lbs(shooter, shooter_slot, defender, defender_slot, was_hunted or was_switched, is_rim_help)
	if was_switched and tactics != null and tactics.mismatch_exposure_mult != 1.0:
		height_mm *= tactics.mismatch_exposure_mult
		weight_mm *= tactics.mismatch_exposure_mult

	var def_energy_map: Dictionary = defense.build_energy_snapshot()
	var ato_open_tilt: float = float(_config.tuning.get_value("timeout.ato_open_tilt")) if used_ato_bonus else 0.0
	if is_clutch and clock_after <= 45:
		var clutch_diff: int = offense.points - defense.points
		if clutch_diff < 0 and clutch_diff >= -3:
			ato_open_tilt += 0.45
	var open_probs: Array[float] = PossessionMath.compute_openness_probabilities(
		zone,
		clock_phase,
		is_putback,
		shooter_id,
		shooter_eff,
		offense.lineup,
		offense.effective_ratings,
		defender_eff,
		defense.lineup,
		defense.effective_ratings,
		def_energy_map,
		defense.is_back_to_back,
		ato_open_tilt,
		_config.tuning,
		tactics
	)
	var openness: ShotQuality.Tier = _roll_openness(open_probs)

	var cs_prob: float = PossessionMath.compute_catch_and_shoot_probability(
		zone,
		openness,
		clock_phase,
		is_putback,
		shooter_id,
		shooter_eff,
		offense.lineup,
		offense.effective_ratings,
		_config.tuning,
		tactics
	)
	var creation: ShotCreation.Tag = ShotCreation.Tag.CATCH_AND_SHOOT if _rng.chance(cs_prob) else ShotCreation.Tag.PULL_UP

	if tactics != null and tactics.pull_up_perimeter_openness_shift != 0.0 and creation == ShotCreation.Tag.PULL_UP and (zone == ShotZone.Zone.ABOVE_BREAK_3 or zone == ShotZone.Zone.LONG_MID):
		var shift_prob: float = clampf(absf(tactics.pull_up_perimeter_openness_shift) * 2.0, 0.0, 0.8)
		if tactics.pull_up_perimeter_openness_shift > 0.0 and openness < ShotQuality.Tier.WIDE_OPEN:
			if _rng.chance(shift_prob):
				openness = (int(openness) + 1) as ShotQuality.Tier
		elif tactics.pull_up_perimeter_openness_shift < 0.0 and openness > ShotQuality.Tier.VERY_TIGHT:
			if _rng.chance(shift_prob):
				openness = (int(openness) - 1) as ShotQuality.Tier

	draft.shooter_player_id = shooter_id
	draft.has_shot_zone = true
	draft.shot_zone = zone
	draft.has_shot_quality = true
	draft.shot_quality = openness
	draft.has_shot_creation = true
	draft.shot_creation = creation
	draft.is_putback = is_putback
	draft.primary_defender_player_id = defender_id
	draft.was_weak_link_hunted = was_hunted
	draft.was_key_matchup_override = was_key_override
	if tactics != null and not tactics.active_double_team_target_id.is_empty():
		draft.was_double_teamed = (shooter_id == tactics.active_double_team_target_id)
		draft.double_teamed_player_id = tactics.active_double_team_target_id

	# Stage 5a: Shooting Foul (no FGA unless And-1)
	var foul_mult: float = _home_court_foul_multiplier(offense_side)
	var foul_prob: float = PossessionMath.compute_shooting_foul_probability(
		zone,
		openness,
		shooter,
		shooter_eff,
		defender_eff,
		weight_mm,
		_config.tuning,
		foul_mult,
		tactics
	)
	if _rng.chance(foul_prob):
		_resolve_shooting_foul(
			offense_side,
			offense,
			defense_side,
			defense,
			shooter,
			shooter_eff,
			shooter_stats,
			defender_id,
			defender_eff,
			zone,
			creation,
			is_putback,
			weight_mm,
			is_clutch,
			clock_after,
			tactics,
			draft
		)
		return

	shooter_stats.field_goals_attempted += 1
	if is_three:
		shooter_stats.three_pointers_attempted += 1

	# Stage 4: Block Check (58.3% defense recovery / 41.7% offense recovery)
	var block_prob: float = PossessionMath.compute_block_probability(
		zone,
		openness,
		shooter_eff,
		defender,
		defender_eff,
		defense.lineup,
		defense.franchise.roster,
		height_mm,
		_config.tuning,
		tactics
	)
	if _rng.chance(block_prob):
		var blocker_id: String = PossessionMath.pick_blocker(
			zone,
			defender_id,
			defense.lineup,
			defense.franchise.roster,
			defense.effective_ratings,
			_config.tuning,
			_rng
		)
		var blocker_stats: _PlayerAccumulator = defense.stats_by_player_id[blocker_id]
		blocker_stats.blocks += 1
		shooter_stats.record_fg_miss()
		draft.blocker_player_id = blocker_id
		draft.outcome = PossessionResult.Outcome.MISSED_THREE_POINT if is_three else PossessionResult.Outcome.MISSED_TWO_POINT
		if clock_after > 0:
			var blk_def_share: float = float(_config.tuning.get_value("possession_rates.block_defense_recovery_share"))
			_resolve_live_rebound(offense_side, offense, defense_side, defense, 1.0 - blk_def_share, zone, draft)
		draft.summary = "%s %s blocked by %s." % [shooter_stats.player.player_name, ShotZone.to_label(zone), blocker_stats.player.player_name]
		return

	# Stage 5b: Decomposed Log-Odds Make Check + Dynamic & Tactical Modifiers
	var shooter_fatigue_dz: float = PossessionMath.compute_fatigue_delta_z(shooter_stats.energy, _config.tuning)
	var defender_fatigue_relief_dz: float = -0.35 * PossessionMath.compute_fatigue_delta_z(defender_stats.energy, _config.tuning)
	var rhythm_dz: float = shooter_stats.match_form_delta_z + PossessionMath.compute_streak_delta_z(
		shooter_stats.consecutive_fg_makes,
		shooter_stats.consecutive_fg_misses,
		_config.tuning
	)
	var b2b_dz: float = float(_config.tuning.get_value("fatigue.b2b_shooting_delta_z")) if offense.is_back_to_back else 0.0
	var hca_dz: float = _home_court_shooting_delta_z(offense_side)
	var ato_dz: float = float(_config.tuning.get_value("timeout.ato_delta_z")) if used_ato_bonus else 0.0
	var tactics_dz: float = 0.0
	if tactics != null:
		if tactics.iso_shot_creator_bonus_dz != 0.0 and shooter.has_trait(Trait.Id.SHOT_CREATOR) and shooter_id == tactics.top_scorer_id:
			tactics_dz += tactics.iso_shot_creator_bonus_dz
		if tactics.blitz_star_dz != 0.0 and shooter_id == tactics.top_scorer_id:
			tactics_dz += tactics.blitz_star_dz
		if not tactics.active_double_team_target_id.is_empty() and shooter_id == tactics.active_double_team_target_id:
			tactics_dz += tactics.double_team_target_dz
		if tactics.pace_vs_pack_dz != 0.0:
			tactics_dz += tactics.pace_vs_pack_dz
	var extra_dz: float = shooter_fatigue_dz + defender_fatigue_relief_dz + rhythm_dz + b2b_dz + hca_dz + ato_dz + tactics_dz
	if is_clutch and clock_after <= 45:
		var clutch_diff_s: int = offense.points - defense.points
		if clutch_diff_s < 0 and clutch_diff_s >= -3:
			extra_dz += 0.56

	var make_prob: float = PossessionMath.compute_shot_make_probability(
		zone,
		openness,
		creation,
		clock_phase,
		is_putback,
		is_clutch,
		shooter,
		shooter_eff,
		shooter_usage,
		defender,
		defender_eff,
		height_mm,
		weight_mm,
		_config.tuning,
		extra_dz
	)
	if _rng.chance(make_prob):
		shooter_stats.field_goals_made += 1
		if is_three:
			shooter_stats.three_pointers_made += 1
		shooter_stats.record_fg_make()
		var pts: int = 3 if is_three else 2
		offense.points += pts
		draft.points_scored = pts
		draft.outcome = PossessionResult.Outcome.MADE_THREE_POINT if is_three else PossessionResult.Outcome.MADE_TWO_POINT
		draft.ended_on_dead_ball = true

		# Stage 6a: Zone-Specific Assist Credit
		var ast_prob: float = PossessionMath.compute_assist_probability(
			zone,
			creation,
			is_putback,
			shooter_id,
			offense.lineup,
			offense.effective_ratings,
			_config.tuning,
			tactics
		)
		if _rng.chance(ast_prob):
			var assister_id: String = PossessionMath.pick_assister(shooter_id, offense.lineup, offense.effective_ratings, _rng)
			var assister_stats: _PlayerAccumulator = offense.stats_by_player_id[assister_id]
			assister_stats.assists += 1
			draft.assister_player_id = assister_id
			draft.summary = "%s makes %dPT (%s, ast %s)." % [shooter_stats.player.player_name, pts, ShotZone.to_label(zone), assister_stats.player.player_name]
		else:
			draft.summary = "%s makes %dPT (%s%s)." % [shooter_stats.player.player_name, pts, ShotZone.to_label(zone), ", putback" if is_putback else ""]
	else:
		# Stage 6b: Zone-Specific Rebound Contest
		shooter_stats.record_fg_miss()
		draft.outcome = PossessionResult.Outcome.MISSED_THREE_POINT if is_three else PossessionResult.Outcome.MISSED_TWO_POINT
		if clock_after > 0:
			var base_orb: float = float(_config.tuning.get_value("shot_zones.%s.missed_orb_rate" % ShotZone.config_key(zone)))
			var orb_prob: float = PossessionMath.compute_orb_probability(
				base_orb,
				offense.lineup,
				offense.franchise.roster,
				offense.effective_ratings,
				defense.lineup,
				defense.franchise.roster,
				defense.effective_ratings,
				_config.tuning,
				offense.is_back_to_back,
				defense.is_back_to_back,
				tactics
			)
			var reb_margin: int = offense.points - defense.points
			if absi(reb_margin) >= 6:
				var reb_urg: float = clampf((float(absi(reb_margin)) - 5.0) / 15.0, 0.0, 1.0)
				var orb_shift: float = 0.036 * reb_urg
				orb_prob = clampf(orb_prob + (-orb_shift if reb_margin > 0 else orb_shift), 0.05, 0.65)
			_resolve_live_rebound(offense_side, offense, defense_side, defense, orb_prob, zone, draft)
		draft.summary = "%s misses %s (%s)." % [shooter_stats.player.player_name, ShotZone.to_label(zone), ShotQuality.to_label(openness)]


func _resolve_turnover(
	offense: _FranchiseState,
	defense: _FranchiseState,
	handler_id: String,
	steal_share: float,
	draft: _PossessionDraft
) -> void:
	var handler_stats: _PlayerAccumulator = offense.stats_by_player_id[handler_id]
	handler_stats.turnovers += 1

	draft.outcome = PossessionResult.Outcome.TURNOVER
	draft.turnover_player_id = handler_id

	if _rng.chance(steal_share):
		var stealer_id: String = PossessionMath.pick_stealer(
			defense.lineup,
			defense.franchise.roster,
			defense.effective_ratings,
			_config.tuning,
			_rng
		)
		var stealer_stats: _PlayerAccumulator = defense.stats_by_player_id[stealer_id]
		stealer_stats.steals += 1
		draft.stealer_player_id = stealer_id
		draft.ended_on_dead_ball = false
		draft.next_trigger = PossessionMath.TRIGGER_LIVE_BALL_STEAL
		draft.summary = "%s turns it over (stolen by %s)." % [handler_stats.player.player_name, stealer_stats.player.player_name]
	else:
		draft.ended_on_dead_ball = true
		draft.summary = "%s dead-ball turnover." % handler_stats.player.player_name


func _resolve_non_shooting_foul(
	offense_side: FranchiseSide.Side,
	offense: _FranchiseState,
	defense_side: FranchiseSide.Side,
	defense: _FranchiseState,
	fouled_id: String,
	elapsed: int,
	clock_after: int,
	pre_shot_clock: int,
	is_clutch: bool,
	draft: _PossessionDraft
) -> void:
	var fouler_id: String = _pick_foul_prone_defender(defense)
	var fouled_player: Player = offense.franchise.roster.get_player(fouled_id)
	var fouled_eff: EffectiveRatings = offense.effective_ratings[fouled_id]
	var fouled_stats: _PlayerAccumulator = offense.stats_by_player_id[fouled_id]
	var fouler_stats: _PlayerAccumulator = defense.stats_by_player_id[fouler_id]

	draft.fouled_player_id = fouled_id
	draft.fouler_player_id = fouler_id
	draft.ended_on_dead_ball = true

	var is_bonus: bool = defense.period_fouls >= _config.quarter_bonus_foul_threshold - 1
	_record_defensive_foul(defense, fouler_id, draft)

	if is_bonus:
		draft.outcome = PossessionResult.Outcome.BONUS_FOUL
		var ft_prob: float = PossessionMath.compute_free_throw_probability(fouled_player, fouled_eff, is_clutch, _config.tuning)
		var ft_res: Dictionary = _shoot_free_throws(offense, fouled_stats, 2, ft_prob)
		var made: int = int(ft_res["made"])
		var last_missed: bool = bool(ft_res["last_missed"])
		draft.free_throws_made = made
		draft.free_throws_attempted = 2
		draft.points_scored = made

		if last_missed and clock_after > 0:
			_resolve_ft_miss_rebound(offense_side, offense, defense_side, defense, draft)
		else:
			draft.next_offense = defense_side
			draft.next_shot_clock = _config.shot_clock_seconds

		draft.summary = "%s fouled in the bonus, makes %d/2 FTs." % [fouled_stats.player.player_name, made]
	else:
		draft.outcome = PossessionResult.Outcome.NON_SHOOTING_FOUL
		draft.next_offense = offense_side
		draft.next_shot_clock = maxi(_config.offensive_rebound_shot_clock_seconds, pre_shot_clock - elapsed)
		draft.summary = "%s personal foul on %s." % [fouler_stats.player.player_name, fouled_stats.player.player_name]


func _resolve_shooting_foul(
	offense_side: FranchiseSide.Side,
	offense: _FranchiseState,
	defense_side: FranchiseSide.Side,
	defense: _FranchiseState,
	shooter: Player,
	shooter_eff: EffectiveRatings,
	shooter_stats: _PlayerAccumulator,
	defender_id: String,
	defender_eff: EffectiveRatings,
	zone: ShotZone.Zone,
	creation: ShotCreation.Tag,
	is_putback: bool,
	weight_mm: float,
	is_clutch: bool,
	clock_after: int,
	tactics: TacticsMath.TacticsContext,
	draft: _PossessionDraft
) -> void:
	var is_three: bool = ShotZone.is_three_pointer(zone)
	draft.outcome = PossessionResult.Outcome.SHOOTING_FOUL
	draft.fouler_player_id = defender_id
	draft.fouled_player_id = shooter.id
	draft.ended_on_dead_ball = true

	_record_defensive_foul(defense, defender_id, draft)

	var and_one_prob: float = PossessionMath.compute_and_one_probability(
		zone,
		shooter,
		shooter_eff,
		defender_eff,
		weight_mm,
		is_clutch,
		_config.tuning
	)
	var is_and_one: bool = _rng.chance(and_one_prob)
	var ft_attempts: int = 1 if is_and_one else (3 if is_three else 2)
	var fg_points: int = 0

	if is_and_one:
		shooter_stats.field_goals_attempted += 1
		shooter_stats.field_goals_made += 1
		if is_three:
			shooter_stats.three_pointers_attempted += 1
			shooter_stats.three_pointers_made += 1
			fg_points = 3
		else:
			fg_points = 2
		shooter_stats.record_fg_make()
		offense.points += fg_points
		_update_lead_and_ties()
		var ast_prob: float = PossessionMath.compute_assist_probability(
			zone,
			creation,
			is_putback,
			shooter.id,
			offense.lineup,
			offense.effective_ratings,
			_config.tuning,
			tactics
		)
		if _rng.chance(ast_prob):
			var assister_id: String = PossessionMath.pick_assister(shooter.id, offense.lineup, offense.effective_ratings, _rng)
			var assister_stats: _PlayerAccumulator = offense.stats_by_player_id[assister_id]
			assister_stats.assists += 1
			draft.assister_player_id = assister_id

	var ft_prob: float = PossessionMath.compute_free_throw_probability(shooter, shooter_eff, is_clutch, _config.tuning)
	var ft_res: Dictionary = _shoot_free_throws(offense, shooter_stats, ft_attempts, ft_prob)
	var ft_made: int = int(ft_res["made"])
	var last_missed: bool = bool(ft_res["last_missed"])
	var total_points: int = fg_points + ft_made
	draft.points_scored = total_points
	draft.free_throws_made = ft_made
	draft.free_throws_attempted = ft_attempts

	if last_missed and clock_after > 0:
		_resolve_ft_miss_rebound(offense_side, offense, defense_side, defense, draft)

	if is_and_one:
		draft.summary = "%s and-one! Makes %dPT + %d/%d FT." % [shooter_stats.player.player_name, fg_points, ft_made, ft_attempts]
	else:
		draft.summary = "%s fouled shooting, makes %d/%d FTs." % [shooter_stats.player.player_name, ft_made, ft_attempts]


func _shoot_free_throws(offense: _FranchiseState, shooter: _PlayerAccumulator, attempts: int, make_prob: float) -> Dictionary:
	var made: int = 0
	var last_missed: bool = false
	for _i in range(attempts):
		shooter.free_throws_attempted += 1
		if _rng.chance(make_prob):
			shooter.free_throws_made += 1
			offense.points += 1
			_update_lead_and_ties()
			made += 1
			last_missed = false
		else:
			last_missed = true
	return {"made": made, "last_missed": last_missed}


func _resolve_live_rebound(
	offense_side: FranchiseSide.Side,
	offense: _FranchiseState,
	defense_side: FranchiseSide.Side,
	defense: _FranchiseState,
	offensive_rebound_probability: float,
	shot_zone: ShotZone.Zone,
	draft: _PossessionDraft
) -> void:
	offense.missed_live_shots += 1
	draft.missed_live_shots += 1
	draft.ended_on_dead_ball = false

	if _rng.chance(offensive_rebound_probability):
		var rebounder_id: String = PossessionMath.pick_rebounder(
			offense.lineup,
			offense.franchise.roster,
			offense.effective_ratings,
			true,
			_config.tuning,
			_rng
		)
		var rebounder_stats: _PlayerAccumulator = offense.stats_by_player_id[rebounder_id]
		rebounder_stats.offensive_rebounds += 1
		draft.rebounder_player_id = rebounder_id
		draft.has_rebound_side = true
		draft.rebound_side = offense_side
		draft.offensive_rebound_retained_possession = true
		draft.next_offense = offense_side
		draft.next_shot_clock = _config.offensive_rebound_shot_clock_seconds
		draft.next_trigger = PossessionMath.TRIGGER_NONE
		_pending_orb_rebounder_id = rebounder_id
		_pending_orb_zone = shot_zone
	else:
		var rebounder_id: String = PossessionMath.pick_rebounder(
			defense.lineup,
			defense.franchise.roster,
			defense.effective_ratings,
			false,
			_config.tuning,
			_rng
		)
		var rebounder_stats: _PlayerAccumulator = defense.stats_by_player_id[rebounder_id]
		rebounder_stats.defensive_rebounds += 1
		draft.rebounder_player_id = rebounder_id
		draft.has_rebound_side = true
		draft.rebound_side = defense_side
		draft.offensive_rebound_retained_possession = false
		draft.next_offense = defense_side
		draft.next_shot_clock = _config.shot_clock_seconds
		draft.next_trigger = PossessionMath.TRIGGER_LONG_REBOUND if ShotZone.is_perimeter(shot_zone) else PossessionMath.TRIGGER_NONE
		_prev_offense_glass_active = true
		_prev_offense_glass_dial = offense.gameplan.offensive_glass
		_pending_orb_rebounder_id = ""


func _record_defensive_foul(defense: _FranchiseState, fouler_id: String, draft: _PossessionDraft) -> void:
	var fouler_stats: _PlayerAccumulator = defense.stats_by_player_id[fouler_id]
	fouler_stats.personal_fouls += 1
	defense.period_fouls += 1
	if fouler_stats.personal_fouls < _config.foul_out_limit:
		return
	var replacement_id: String = _find_eligible_replacement(defense, fouler_stats.player.primary_position)
	if not replacement_id.is_empty():
		defense.lineup = defense.lineup.replace(fouler_id, replacement_id)
		defense.refresh_effective_ratings(_config.tuning)
	draft.foul_out_occurred = true
	draft.fouled_out_player_id = fouler_id
	draft.replacement_player_id = replacement_id


func _find_eligible_replacement(state: _FranchiseState, preferred_position: PrimaryPosition.Position) -> String:
	var ordered_candidates: Array[Player] = []
	var seen: Dictionary = {}
	if state.rotation != null:
		for pid in state.rotation.depth_chart:
			if state.franchise.roster.contains(pid) and not seen.has(pid):
				seen[pid] = true
				ordered_candidates.append(state.franchise.roster.get_player(pid))
	for p in state.franchise.roster.players:
		if not seen.has(p.id):
			seen[p.id] = true
			ordered_candidates.append(p)

	var preferred_match: String = ""
	var secondary_match: String = ""
	var fallback_id: String = ""
	var queued_fallback_id: String = ""

	for candidate in ordered_candidates:
		if state.lineup.contains(candidate.id):
			continue
		var stats: _PlayerAccumulator = state.stats_by_player_id[candidate.id]
		if candidate.is_out() or stats.injured_out or stats.personal_fouls >= _config.foul_out_limit:
			continue
		if _is_queued_incoming(state, candidate.id):
			if queued_fallback_id.is_empty():
				queued_fallback_id = candidate.id
			continue
		if candidate.primary_position == preferred_position and preferred_match.is_empty():
			preferred_match = candidate.id
		if candidate.has_secondary_position(preferred_position) and secondary_match.is_empty():
			secondary_match = candidate.id
		if fallback_id.is_empty():
			fallback_id = candidate.id

	if not preferred_match.is_empty():
		return preferred_match
	if not secondary_match.is_empty():
		return secondary_match
	if not fallback_id.is_empty():
		return fallback_id
	if not queued_fallback_id.is_empty():
		return queued_fallback_id

	push_error("Franchise '%s' has no eligible bench players left to replace a fouled-out player." % state.franchise.id)
	return ""


static func _is_queued_incoming(state: _FranchiseState, player_id: String) -> bool:
	for item in state.pending_substitutions:
		if item.incoming_player_id == player_id:
			return true
	return false


func _resolve_ft_miss_rebound(
	offense_side: FranchiseSide.Side,
	offense: _FranchiseState,
	defense_side: FranchiseSide.Side,
	defense: _FranchiseState,
	draft: _PossessionDraft
) -> void:
	var base_ft_orb: float = float(_config.tuning.get_value("possession_rates.ft_missed_orb_rate"))
	var ft_orb_prob: float = PossessionMath.compute_orb_probability(
		base_ft_orb,
		offense.lineup,
		offense.franchise.roster,
		offense.effective_ratings,
		defense.lineup,
		defense.franchise.roster,
		defense.effective_ratings,
		_config.tuning,
		offense.is_back_to_back,
		defense.is_back_to_back
	)
	_resolve_live_rebound(offense_side, offense, defense_side, defense, ft_orb_prob, ShotZone.Zone.AT_RIM, draft)


func _reset_live_carryover() -> void:
	_pending_orb_rebounder_id = ""
	_previous_possession_trigger = PossessionMath.TRIGGER_NONE
	_prev_offense_glass_active = false


func _home_court_foul_multiplier(offense_side: FranchiseSide.Side) -> float:
	if _config.neutral_site:
		return 1.0
	var tilt: float = float(_config.tuning.get_value("home_court.foul_rate_tilt"))
	return (1.0 + tilt) if offense_side == FranchiseSide.Side.HOME else maxf(0.5, 1.0 - tilt)


func _home_court_shooting_delta_z(offense_side: FranchiseSide.Side) -> float:
	if _config.neutral_site:
		return 0.0
	var half_dz: float = 0.5 * float(_config.tuning.get_value("home_court.shooting_delta_z"))
	return half_dz if offense_side == FranchiseSide.Side.HOME else -half_dz


func _build_hot_player_ids(state: _FranchiseState) -> Dictionary:
	var hot_makes: int = int(_config.tuning.get_value("rhythm.hot_streak_makes"))
	var hot: Dictionary = {}
	for pid in state.lineup.player_ids:
		var acc: _PlayerAccumulator = state.stats_by_player_id[pid]
		if acc.consecutive_fg_makes >= hot_makes:
			hot[pid] = true
	return hot


func _build_hot_usage_ids(state: _FranchiseState, hot_streak_ids: Dictionary) -> Dictionary:
	var hot: Dictionary = hot_streak_ids.duplicate()
	for pid in state.lineup.player_ids:
		var acc: _PlayerAccumulator = state.stats_by_player_id[pid]
		if acc.match_form_delta_z >= 0.075:
			hot[pid] = true
	return hot


func _update_energy(state: _FranchiseState, elapsed_seconds: int, is_on_offense: bool = false) -> void:
	for player in state.franchise.roster.players:
		var acc: _PlayerAccumulator = state.stats_by_player_id[player.id]
		if acc.injured_out or player.is_out():
			continue
		if state.lineup.contains(player.id):
			var eff: EffectiveRatings = state.effective_ratings[player.id]
			var tac_drain_mult: float = TacticsMath.compute_player_drain_multiplier(
				player.id,
				is_on_offense,
				state.gameplan,
				state.lineup,
				state.effective_ratings,
				_config.tuning
			)
			var drain: float = PossessionMath.compute_energy_drain(
				elapsed_seconds,
				eff.get_by_key("stamina"),
				player.has_trait(Trait.Id.IRONMAN),
				state.is_back_to_back,
				_config.tuning,
				tac_drain_mult
			)
			acc.energy = clampf(acc.energy - drain, 0.0, 1.0)
		else:
			var rec: float = PossessionMath.compute_bench_recovery(elapsed_seconds, float(player.attributes.stamina), _config.tuning)
			acc.energy = clampf(acc.energy + rec, 0.0, 1.0)


func _apply_on_court_energy_burst(state: _FranchiseState, burst: float) -> void:
	for pid in state.lineup.player_ids:
		var acc: _PlayerAccumulator = state.stats_by_player_id[pid]
		if not acc.injured_out:
			acc.energy = clampf(acc.energy + burst, 0.0, 1.0)


func _apply_quarter_break(state: _FranchiseState, recovery: float) -> void:
	state.ato_bonus_pending = false
	state.half_court_advance_pending = false
	for player in state.franchise.roster.players:
		var acc: _PlayerAccumulator = state.stats_by_player_id[player.id]
		acc.reset_streak()
		if not acc.injured_out and not player.is_out():
			acc.energy = clampf(acc.energy + recovery, 0.0, 1.0)


func _reset_streaks(state: _FranchiseState) -> void:
	for player in state.franchise.roster.players:
		var acc: _PlayerAccumulator = state.stats_by_player_id[player.id]
		acc.reset_streak()


func _check_in_match_acute_injury(
	offense_side: FranchiseSide.Side,
	offense: _FranchiseState,
	defense_side: FranchiseSide.Side,
	defense: _FranchiseState,
	elapsed_seconds: int,
	period_before: int,
	clock_after: int,
	draft: _PossessionDraft
) -> void:
	if draft.injury_occurred:
		return
	var pairs: Array = [[offense_side, offense], [defense_side, defense]]
	for pair in pairs:
		var side: FranchiseSide.Side = pair[0]
		var state: _FranchiseState = pair[1]
		for pid in state.lineup.player_ids:
			var acc: _PlayerAccumulator = state.stats_by_player_id[pid]
			if acc.injured_out or acc.player.is_out():
				continue
			var prob: float = PossessionMath.compute_acute_injury_probability(
				elapsed_seconds,
				float(acc.player.attributes.durability),
				acc.energy,
				state.is_back_to_back,
				acc.player.has_trait(Trait.Id.IRONMAN),
				acc.player.is_playing_hurt(),
				_config.tuning
			)
			if _rng.chance(prob):
				var sev_roll: float = _rng.next_double()
				var severity: InjuryEvent.Severity = InjuryEvent.Severity.MINOR
				var status: InjuryStatus.Status = InjuryStatus.Status.DAY_TO_DAY
				if sev_roll >= 0.90:
					severity = InjuryEvent.Severity.SEVERE
					status = InjuryStatus.Status.OUT
				elif sev_roll >= 0.65:
					severity = InjuryEvent.Severity.MODERATE
					status = InjuryStatus.Status.OUT
				acc.injured_out = true
				var replacement_id: String = _find_eligible_replacement(state, acc.player.primary_position)
				if not replacement_id.is_empty():
					state.lineup = state.lineup.replace(pid, replacement_id)
					state.refresh_effective_ratings(_config.tuning)
				var ev := InjuryEvent.new(pid, side, severity, InjuryEvent.Cause.ACUTE_IN_MATCH, period_before, clock_after, status, replacement_id)
				_injury_events.append(ev)
				draft.injury_occurred = true
				draft.injury_event = ev
				draft.ended_on_dead_ball = true
				draft.summary += " INJURY: %s (%s)." % [acc.player.player_name, InjuryEvent.severity_label(severity)]
				return


func _run_post_match_aggravation_checks() -> void:
	var sides: Array = [[FranchiseSide.Side.HOME, _home_state], [FranchiseSide.Side.AWAY, _away_state]]
	for pair in sides:
		var side: FranchiseSide.Side = pair[0]
		var state: _FranchiseState = pair[1]
		for player in state.franchise.roster.players:
			if not player.is_playing_hurt():
				continue
			var acc: _PlayerAccumulator = state.stats_by_player_id[player.id]
			if acc.injured_out or acc.seconds_played <= 0:
				continue
			var prob: float = PossessionMath.compute_play_hurt_aggravation_probability(
				acc.seconds_played,
				float(player.attributes.durability),
				state.is_back_to_back,
				player.has_trait(Trait.Id.IRONMAN),
				_config.tuning
			)
			if _rng.chance(prob):
				var severity: InjuryEvent.Severity = InjuryEvent.Severity.SEVERE if _rng.chance(0.25) else InjuryEvent.Severity.MODERATE
				acc.injured_out = true
				var ev := InjuryEvent.new(player.id, side, severity, InjuryEvent.Cause.PLAY_HURT_AGGRAVATION, _period, 0, InjuryStatus.Status.OUT, "")
				_injury_events.append(ev)


func _update_lead_and_ties() -> void:
	var diff: int = _home_state.points - _away_state.points
	var new_leader: int = 1 if diff > 0 else (-1 if diff < 0 else 0)
	if new_leader == 0:
		if _current_leader != 0:
			_ties += 1
	else:
		if _last_non_zero_leader != 0 and new_leader != _last_non_zero_leader:
			_lead_changes += 1
		_last_non_zero_leader = new_leader
	_current_leader = new_leader


func _record_period_end_margin(period_before: int) -> void:
	var margin: int = _home_state.points - _away_state.points
	match period_before:
		1:
			_quarter_margins["Q1"] = margin
		2:
			_quarter_margins["Halftime"] = margin
		3:
			_quarter_margins["Q3"] = margin


func _pick_usage_player(offense: _FranchiseState, tactics: TacticsMath.TacticsContext = null) -> String:
	var shares: Dictionary = PossessionMath.compute_usage_shares(offense.lineup, offense.effective_ratings, _config.tuning, {}, tactics)
	return _pick_weighted_from_shares(offense.lineup, shares)


func _pick_weighted_from_shares(lineup: Lineup, shares: Dictionary) -> String:
	var target: float = _rng.next_double()
	var acc: float = 0.0
	for pid in lineup.player_ids:
		acc += float(shares[pid])
		if target < acc:
			return pid
	return lineup.player_ids[lineup.player_ids.size() - 1]


func _pick_foul_prone_defender(defense: _FranchiseState) -> String:
	var weights: Array[float] = []
	var total: float = 0.0
	for pid in defense.lineup.player_ids:
		var eff: EffectiveRatings = defense.effective_ratings[pid]
		var w: float = maxf(1.0, 120.0 - eff.get_by_key("defensive_iq"))
		weights.append(w)
		total += w
	var target: float = _rng.next_double() * total
	var acc: float = 0.0
	for i in range(weights.size()):
		acc += weights[i]
		if target < acc:
			return defense.lineup.player_ids[i]
	return defense.lineup.player_ids[defense.lineup.player_ids.size() - 1]


func _roll_shot_zone(zone_probs: Dictionary) -> ShotZone.Zone:
	var target: float = _rng.next_double()
	var acc: float = 0.0
	var zones: Array[ShotZone.Zone] = ShotZone.all()
	for z in zones:
		acc += float(zone_probs[z])
		if target < acc:
			return z
	return ShotZone.Zone.ABOVE_BREAK_3


func _roll_openness(probs: Array[float]) -> ShotQuality.Tier:
	var target: float = _rng.next_double()
	var acc: float = 0.0
	var tiers: Array[ShotQuality.Tier] = ShotQuality.all()
	for i in range(tiers.size()):
		acc += probs[i]
		if target < acc:
			return tiers[i]
	return ShotQuality.Tier.WIDE_OPEN


static func _slot_index_of(lineup: Lineup, player_id: String) -> int:
	for i in range(lineup.player_ids.size()):
		if lineup.player_ids[i] == player_id:
			return i
	return 0


func _starting_side_for_period(period: int) -> FranchiseSide.Side:
	if period == 1 or period == 4:
		return _opening_tip_winner
	return FranchiseSide.opposite(_opening_tip_winner)


func _get_state(side: FranchiseSide.Side) -> _FranchiseState:
	return _home_state if side == FranchiseSide.Side.HOME else _away_state


static func _credit_minutes(state: _FranchiseState, seconds: int) -> void:
	for id in state.lineup.player_ids:
		var acc: _PlayerAccumulator = state.stats_by_player_id[id]
		acc.seconds_played += seconds


func _build_match_state() -> MatchState:
	var periods_played: int = _period
	var overtime_count: int = maxi(0, periods_played - _config.regulation_periods)
	var box_score := MatchBoxScore.new(
		_home_state.build_box_score(),
		_away_state.build_box_score(),
		periods_played,
		overtime_count,
		_home_state.missed_live_shots,
		_away_state.missed_live_shots
	)
	return MatchState.new(
		_config,
		_home_franchise,
		_away_franchise,
		_seed,
		_period,
		_clock_seconds_remaining,
		_shot_clock_seconds_remaining,
		_is_complete,
		_offense_side,
		_home_state.lineup,
		_away_state.lineup,
		_home_state.period_fouls,
		_away_state.period_fouls,
		_home_state.timeouts,
		_away_state.timeouts,
		box_score,
		_possession_count,
		_rng.capture_state(),
		_timeouts,
		_lead_changes,
		_ties,
		_quarter_margins,
		_home_state.build_energy_snapshot(),
		_away_state.build_energy_snapshot(),
		_home_state.build_streak_snapshot(),
		_away_state.build_streak_snapshot(),
		_home_state.build_form_snapshot(),
		_away_state.build_form_snapshot(),
		_injury_events,
		_home_state.ato_bonus_pending,
		_away_state.ato_bonus_pending,
		_home_state.gameplan,
		_away_state.gameplan,
		_home_state.rotation,
		_away_state.rotation,
		_home_state.auto_subs_enabled,
		_away_state.auto_subs_enabled,
		_home_state.manual_locks,
		_away_state.manual_locks,
		_home_state.build_injured_out_snapshot(),
		_away_state.build_injured_out_snapshot()
	)


func _build_pbp_text(
	period_before: int,
	clock_after: int,
	draft: _PossessionDraft,
	period_ended: bool,
	overtime_started: bool,
	match_ended: bool
) -> String:
	var period_label: String = "Q%d" % period_before if period_before <= _config.regulation_periods else "OT%d" % (period_before - _config.regulation_periods)
	var minutes: int = int(clock_after / 60.0)
	var seconds: int = clock_after % 60
	var text: String = "[%s %02d:%02d] %s" % [period_label, minutes, seconds, draft.summary]
	if draft.foul_out_occurred and not draft.fouled_out_player_id.is_empty() and not draft.replacement_player_id.is_empty():
		text += " FOUL OUT -> sub %s." % draft.replacement_player_id
	if overtime_started:
		text += " End of period, heading to OT."
	elif match_ended:
		text += " Final buzzer."
	elif period_ended:
		text += " End of quarter."
	return text


class _FranchiseState:
	var franchise: Franchise
	var lineup: Lineup
	var timeouts: TimeoutBudget
	var gameplan: Gameplan
	var rotation: Rotation
	var auto_subs_enabled: bool = true
	var manual_locks: Dictionary = {}
	var is_back_to_back: bool = false
	var ato_bonus_pending: bool = false
	var half_court_advance_pending: bool = false
	var period_fouls: int = 0
	var points: int = 0
	var missed_live_shots: int = 0
	var stats_by_player_id: Dictionary = {}
	var effective_ratings: Dictionary = {}
	var pending_substitutions: Array[PendingSubstitution] = []

	func _init(p_franchise: Franchise, p_timeouts: TimeoutBudget, tuning: SimulationTuningConfig, p_is_back_to_back: bool = false) -> void:
		franchise = p_franchise
		lineup = p_franchise.starting_lineup
		timeouts = p_timeouts
		gameplan = p_franchise.gameplan.clone() if p_franchise.gameplan != null else Gameplan.default_gameplan()
		rotation = p_franchise.rotation.clone() if p_franchise.rotation != null else null
		is_back_to_back = p_is_back_to_back
		for player in p_franchise.roster.players:
			stats_by_player_id[player.id] = _PlayerAccumulator.new(player)
		refresh_effective_ratings(tuning)

	func tick_manual_locks(elapsed_seconds: int) -> void:
		if manual_locks.is_empty():
			return
		var expired: Array[String] = []
		for raw_pid in manual_locks.keys():
			var pid: String = str(raw_pid)
			var rem: int = int(manual_locks[raw_pid]) - elapsed_seconds
			if rem <= 0:
				expired.append(pid)
			else:
				manual_locks[raw_pid] = rem
		for pid in expired:
			manual_locks.erase(pid)

	func build_injured_out_snapshot() -> Dictionary:
		var snap: Dictionary = {}
		for player in franchise.roster.players:
			var acc: _PlayerAccumulator = stats_by_player_id[player.id]
			if acc.injured_out or player.is_out():
				snap[player.id] = true
		return snap

	func refresh_effective_ratings(tuning: SimulationTuningConfig) -> void:
		effective_ratings = EffectiveRatings.compute_for_lineup(lineup, franchise.roster, tuning)

	func build_energy_snapshot() -> Dictionary:
		var snap: Dictionary = {}
		for player in franchise.roster.players:
			var acc: _PlayerAccumulator = stats_by_player_id[player.id]
			snap[player.id] = acc.energy
		return snap

	func build_streak_snapshot() -> Dictionary:
		var snap: Dictionary = {}
		for player in franchise.roster.players:
			var acc: _PlayerAccumulator = stats_by_player_id[player.id]
			snap[player.id] = acc.consecutive_fg_makes if acc.consecutive_fg_makes > 0 else -acc.consecutive_fg_misses
		return snap

	func build_form_snapshot() -> Dictionary:
		var snap: Dictionary = {}
		for player in franchise.roster.players:
			var acc: _PlayerAccumulator = stats_by_player_id[player.id]
			snap[player.id] = acc.match_form_delta_z
		return snap

	func build_box_score() -> FranchiseBoxScore:
		var box_scores: Array[PlayerBoxScore] = []
		for player in franchise.roster.players:
			var acc: _PlayerAccumulator = stats_by_player_id[player.id]
			box_scores.append(acc.to_box_score())
		return FranchiseBoxScore.new(franchise.id, franchise.franchise_name, franchise.abbreviation, box_scores)


class _PlayerAccumulator:
	var player: Player
	var seconds_played: int = 0
	var field_goals_made: int = 0
	var field_goals_attempted: int = 0
	var three_pointers_made: int = 0
	var three_pointers_attempted: int = 0
	var free_throws_made: int = 0
	var free_throws_attempted: int = 0
	var offensive_rebounds: int = 0
	var defensive_rebounds: int = 0
	var assists: int = 0
	var steals: int = 0
	var blocks: int = 0
	var turnovers: int = 0
	var personal_fouls: int = 0
	var energy: float = 1.0
	var match_form_delta_z: float = 0.0
	var consecutive_fg_makes: int = 0
	var consecutive_fg_misses: int = 0
	var injured_out: bool = false

	func _init(p_player: Player) -> void:
		player = p_player

	func record_fg_make() -> void:
		consecutive_fg_makes += 1
		consecutive_fg_misses = 0

	func record_fg_miss() -> void:
		consecutive_fg_misses += 1
		consecutive_fg_makes = 0

	func reset_streak() -> void:
		consecutive_fg_makes = 0
		consecutive_fg_misses = 0

	func to_box_score() -> PlayerBoxScore:
		return PlayerBoxScore.new(
			player.id,
			player.player_name,
			player.jersey_number,
			player.primary_position,
			seconds_played,
			field_goals_made,
			field_goals_attempted,
			three_pointers_made,
			three_pointers_attempted,
			free_throws_made,
			free_throws_attempted,
			offensive_rebounds,
			defensive_rebounds,
			assists,
			steals,
			blocks,
			turnovers,
			personal_fouls
		)


class _PossessionDraft:
	var next_offense: FranchiseSide.Side
	var next_shot_clock: int
	var ended_on_dead_ball: bool = false
	var next_trigger: int = PossessionMath.TRIGGER_NONE
	var outcome: PossessionResult.Outcome = PossessionResult.Outcome.MADE_TWO_POINT
	var shooter_player_id: String = ""
	var assister_player_id: String = ""
	var rebounder_player_id: String = ""
	var has_rebound_side: bool = false
	var rebound_side: FranchiseSide.Side = FranchiseSide.Side.HOME
	var turnover_player_id: String = ""
	var stealer_player_id: String = ""
	var blocker_player_id: String = ""
	var fouler_player_id: String = ""
	var fouled_player_id: String = ""
	var points_scored: int = 0
	var free_throws_made: int = 0
	var free_throws_attempted: int = 0
	var missed_live_shots: int = 0
	var offensive_rebound_retained_possession: bool = false
	var foul_out_occurred: bool = false
	var fouled_out_player_id: String = ""
	var replacement_player_id: String = ""
	var has_shot_zone: bool = false
	var shot_zone: ShotZone.Zone = ShotZone.Zone.AT_RIM
	var has_shot_quality: bool = false
	var shot_quality: ShotQuality.Tier = ShotQuality.Tier.TIGHT
	var has_shot_creation: bool = false
	var shot_creation: ShotCreation.Tag = ShotCreation.Tag.PULL_UP
	var is_shot_clock_violation: bool = false
	var is_putback: bool = false
	var primary_defender_player_id: String = ""
	var was_weak_link_hunted: bool = false
	var was_key_matchup_override: bool = false
	var was_double_teamed: bool = false
	var double_teamed_player_id: String = ""
	var endgame_action: Gameplan.EndgameAction = Gameplan.EndgameAction.NONE
	var injury_occurred: bool = false
	var injury_event: InjuryEvent = null
	var summary: String = ""
