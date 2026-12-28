class_name MatchSimulator
extends RefCounted

# NBA 2024-25 baseline Mirror-72 possession probabilities.
const TURNOVER_PROBABILITY: float = 0.126
const LIVE_BALL_STEAL_SHARE: float = 0.57
const NON_SHOOTING_FOUL_PROBABILITY: float = 0.055
const THREE_POINT_ATTEMPT_SHARE: float = 0.422
const TWO_POINT_SHOOTING_FOUL_PROBABILITY: float = 0.125
const TWO_POINT_AND_ONE_SHARE: float = 0.25
const THREE_POINT_SHOOTING_FOUL_PROBABILITY: float = 0.020
const THREE_POINT_AND_ONE_SHARE: float = 0.15
const TWO_POINT_BLOCK_PROBABILITY: float = 0.095
const THREE_POINT_BLOCK_PROBABILITY: float = 0.010
const UNBLOCKED_TWO_POINT_MAKE_PROBABILITY: float = 0.603
const UNBLOCKED_THREE_POINT_MAKE_PROBABILITY: float = 0.364
const FREE_THROW_MAKE_PROBABILITY: float = 0.780
const ASSIST_ON_MADE_FG_PROBABILITY: float = 0.635
const FG_OFFENSIVE_REBOUND_PROBABILITY: float = 0.252
const FT_OFFENSIVE_REBOUND_PROBABILITY: float = 0.130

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

	_home_state = _FranchiseState.new(p_home_franchise, TimeoutBudget.create(p_config.regulation_timeouts_per_franchise))
	_away_state = _FranchiseState.new(p_away_franchise, TimeoutBudget.create(p_config.regulation_timeouts_per_franchise))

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
	var lineup_err: String = home_err if not home_err.is_empty() else away_err
	if not lineup_err.is_empty():
		push_error(lineup_err)
		_is_valid = false
		_validation_error = lineup_err
		_is_complete = true

	_current_match = _build_match_state()


func get_pending_substitutions(side: FranchiseSide.Side) -> Array[PendingSubstitution]:
	var pending: Array[PendingSubstitution] = _get_state(side).pending_substitutions
	var snapshot: Array[PendingSubstitution] = []
	for item in pending:
		snapshot.append(PendingSubstitution.new(item.outgoing_player_id, item.incoming_player_id))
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
			return _handle_queue_substitution(command.side, command.outgoing_player_id, command.incoming_player_id)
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
	var elapsed: int = _sample_possession_seconds(_shot_clock_seconds_remaining, _clock_seconds_remaining)
	var clock_after: int = clock_before - elapsed

	_credit_minutes(_home_state, elapsed)
	_credit_minutes(_away_state, elapsed)

	var draft: _PossessionDraft = _resolve_possession(offense_side, offense, defense_side, defense, elapsed, clock_after)

	var period_ended: bool = clock_after == 0
	var overtime_started: bool = false
	var match_ended: bool = false
	var next_period: int = period_before
	var next_clock: int = clock_after
	var next_shot_clock: int = draft.next_shot_clock
	var next_offense: FranchiseSide.Side = draft.next_offense

	if period_ended:
		if period_before < _config.regulation_periods:
			next_period = period_before + 1
			next_clock = _config.quarter_length_seconds
			next_shot_clock = _config.shot_clock_seconds
			_home_state.period_fouls = 0
			_away_state.period_fouls = 0
			next_offense = _starting_side_for_period(next_period)
		elif _home_state.points != _away_state.points:
			match_ended = true
			_is_complete = true
			next_clock = 0
			next_shot_clock = 0
		else:
			overtime_started = true
			next_period = period_before + 1
			next_clock = _config.overtime_length_seconds
			next_shot_clock = _config.shot_clock_seconds
			_home_state.period_fouls = 0
			_away_state.period_fouls = 0
			_home_state.timeouts = _home_state.timeouts.grant_additional(_config.overtime_timeouts_per_franchise)
			_away_state.timeouts = _away_state.timeouts.grant_additional(_config.overtime_timeouts_per_franchise)
			next_offense = FranchiseSide.Side.HOME if _rng.chance(0.5) else FranchiseSide.Side.AWAY

	var ended_on_dead_ball: bool = draft.ended_on_dead_ball or period_ended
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
	return res


func simulate_to_end() -> MatchState:
	while not _is_complete:
		step_possession()
	return _current_match


func _handle_call_timeout(side: FranchiseSide.Side) -> CoachCommandResult:
	var state: _FranchiseState = _get_state(side)
	if state.timeouts.remaining <= 0:
		return CoachCommandResult.reject("Franchise '%s' has no remaining Timeouts." % state.franchise.abbreviation)
	state.timeouts = state.timeouts.consume()
	var timeout := Timeout.new(side, _period, _clock_seconds_remaining)
	_timeouts.append(timeout)
	_is_dead_ball = true
	_flush_pending_substitutions(_home_state)
	_flush_pending_substitutions(_away_state)
	_current_match = _build_match_state()
	return CoachCommandResult.accept(timeout, true)


func _handle_queue_substitution(
	side: FranchiseSide.Side,
	outgoing_player_id: String,
	incoming_player_id: String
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
	if incoming_stats.player.is_out():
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
		state.lineup = state.lineup.replace(outgoing_player_id, incoming_player_id)
		_current_match = _build_match_state()
		return CoachCommandResult.accept(null, true)

	state.pending_substitutions.append(PendingSubstitution.new(outgoing_player_id, incoming_player_id))
	return CoachCommandResult.accept(null, false)


func _flush_pending_substitutions(state: _FranchiseState) -> void:
	if state.pending_substitutions.is_empty():
		return
	for queued in state.pending_substitutions:
		if not state.lineup.contains(queued.outgoing_player_id) or state.lineup.contains(queued.incoming_player_id):
			continue
		var incoming_stats: _PlayerAccumulator = state.stats_by_player_id[queued.incoming_player_id]
		if incoming_stats.player.is_out() or incoming_stats.personal_fouls >= _config.foul_out_limit:
			continue
		state.lineup = state.lineup.replace(queued.outgoing_player_id, queued.incoming_player_id)
	state.pending_substitutions.clear()


func _resolve_possession(
	offense_side: FranchiseSide.Side,
	offense: _FranchiseState,
	defense_side: FranchiseSide.Side,
	defense: _FranchiseState,
	elapsed: int,
	clock_after: int
) -> _PossessionDraft:
	var draft := _PossessionDraft.new()
	draft.next_offense = defense_side
	draft.next_shot_clock = _config.shot_clock_seconds
	draft.ended_on_dead_ball = false

	var roll: float = _rng.next_double()
	if roll < TURNOVER_PROBABILITY:
		_resolve_turnover(offense, defense, draft)
		return draft
	if roll < TURNOVER_PROBABILITY + NON_SHOOTING_FOUL_PROBABILITY:
		_resolve_non_shooting_foul(offense_side, offense, defense_side, defense, elapsed, clock_after, draft)
		return draft

	var is_three_pointer: bool = _rng.chance(THREE_POINT_ATTEMPT_SHARE)
	_resolve_field_goal_possession(offense_side, offense, defense_side, defense, is_three_pointer, clock_after, draft)
	return draft


func _resolve_turnover(offense: _FranchiseState, defense: _FranchiseState, draft: _PossessionDraft) -> void:
	var handler_id: String = _pick_on_court_player(offense.lineup)
	var handler_stats: _PlayerAccumulator = offense.stats_by_player_id[handler_id]
	handler_stats.turnovers += 1

	draft.outcome = PossessionResult.Outcome.TURNOVER
	draft.turnover_player_id = handler_id

	if _rng.chance(LIVE_BALL_STEAL_SHARE):
		var stealer_id: String = _pick_on_court_player(defense.lineup)
		var stealer_stats: _PlayerAccumulator = defense.stats_by_player_id[stealer_id]
		stealer_stats.steals += 1
		draft.stealer_player_id = stealer_id
		draft.ended_on_dead_ball = false
		draft.summary = "%s turns it over (stolen by %s)." % [handler_stats.player.player_name, stealer_stats.player.player_name]
	else:
		draft.ended_on_dead_ball = true
		draft.summary = "%s dead-ball turnover." % handler_stats.player.player_name


func _resolve_non_shooting_foul(
	offense_side: FranchiseSide.Side,
	offense: _FranchiseState,
	defense_side: FranchiseSide.Side,
	defense: _FranchiseState,
	elapsed: int,
	clock_after: int,
	draft: _PossessionDraft
) -> void:
	var fouled_id: String = _pick_on_court_player(offense.lineup)
	var fouler_id: String = _pick_on_court_player(defense.lineup)
	var fouled_stats: _PlayerAccumulator = offense.stats_by_player_id[fouled_id]
	var fouler_stats: _PlayerAccumulator = defense.stats_by_player_id[fouler_id]

	draft.fouled_player_id = fouled_id
	draft.fouler_player_id = fouler_id
	draft.ended_on_dead_ball = true

	var is_bonus: bool = defense.period_fouls >= _config.quarter_bonus_foul_threshold - 1
	_record_defensive_foul(defense, fouler_id, draft)

	if is_bonus:
		draft.outcome = PossessionResult.Outcome.BONUS_FOUL
		var ft_res: Dictionary = _shoot_free_throws(fouled_stats, 2)
		var made: int = ft_res["made"]
		var last_missed: bool = ft_res["last_missed"]
		draft.free_throws_made = made
		draft.free_throws_attempted = 2
		draft.points_scored = made
		offense.points += made

		if last_missed and clock_after > 0:
			_resolve_live_rebound(offense_side, offense, defense_side, defense, FT_OFFENSIVE_REBOUND_PROBABILITY, draft)
		else:
			draft.next_offense = defense_side
			draft.next_shot_clock = _config.shot_clock_seconds

		draft.summary = "%s fouled in the bonus, makes %d/2 FTs." % [fouled_stats.player.player_name, made]
	else:
		draft.outcome = PossessionResult.Outcome.NON_SHOOTING_FOUL
		draft.next_offense = offense_side
		draft.next_shot_clock = maxi(_config.offensive_rebound_shot_clock_seconds, _shot_clock_seconds_remaining - elapsed)
		draft.summary = "%s personal foul on %s." % [fouler_stats.player.player_name, fouled_stats.player.player_name]


func _resolve_field_goal_possession(
	offense_side: FranchiseSide.Side,
	offense: _FranchiseState,
	defense_side: FranchiseSide.Side,
	defense: _FranchiseState,
	is_three_pointer: bool,
	clock_after: int,
	draft: _PossessionDraft
) -> void:
	var shooter_id: String = _pick_on_court_player(offense.lineup)
	var shooter_stats: _PlayerAccumulator = offense.stats_by_player_id[shooter_id]
	draft.shooter_player_id = shooter_id

	var foul_prob: float = THREE_POINT_SHOOTING_FOUL_PROBABILITY if is_three_pointer else TWO_POINT_SHOOTING_FOUL_PROBABILITY
	if _rng.chance(foul_prob):
		_resolve_shooting_foul(offense_side, offense, defense_side, defense, shooter_id, shooter_stats, is_three_pointer, clock_after, draft)
		return

	shooter_stats.field_goals_attempted += 1
	if is_three_pointer:
		shooter_stats.three_pointers_attempted += 1

	var block_prob: float = THREE_POINT_BLOCK_PROBABILITY if is_three_pointer else TWO_POINT_BLOCK_PROBABILITY
	if _rng.chance(block_prob):
		var blocker_id: String = _pick_on_court_player(defense.lineup)
		var blocker_stats: _PlayerAccumulator = defense.stats_by_player_id[blocker_id]
		blocker_stats.blocks += 1
		draft.blocker_player_id = blocker_id
		draft.outcome = PossessionResult.Outcome.MISSED_THREE_POINT if is_three_pointer else PossessionResult.Outcome.MISSED_TWO_POINT
		if clock_after > 0:
			_resolve_live_rebound(offense_side, offense, defense_side, defense, FG_OFFENSIVE_REBOUND_PROBABILITY, draft)
		var label: String = "3PT" if is_three_pointer else "2PT"
		draft.summary = "%s %s blocked by %s." % [shooter_stats.player.player_name, label, blocker_stats.player.player_name]
		return

	var make_prob: float = UNBLOCKED_THREE_POINT_MAKE_PROBABILITY if is_three_pointer else UNBLOCKED_TWO_POINT_MAKE_PROBABILITY
	if _rng.chance(make_prob):
		shooter_stats.field_goals_made += 1
		if is_three_pointer:
			shooter_stats.three_pointers_made += 1
		var pts: int = 3 if is_three_pointer else 2
		offense.points += pts
		draft.points_scored = pts
		draft.outcome = PossessionResult.Outcome.MADE_THREE_POINT if is_three_pointer else PossessionResult.Outcome.MADE_TWO_POINT
		draft.ended_on_dead_ball = true

		if _rng.chance(ASSIST_ON_MADE_FG_PROBABILITY):
			var assister_id: String = _pick_teammate(offense.lineup, shooter_id)
			var assister_stats: _PlayerAccumulator = offense.stats_by_player_id[assister_id]
			assister_stats.assists += 1
			draft.assister_player_id = assister_id
			draft.summary = "%s makes %dPT (ast %s)." % [shooter_stats.player.player_name, pts, assister_stats.player.player_name]
		else:
			draft.summary = "%s makes %dPT." % [shooter_stats.player.player_name, pts]
	else:
		draft.outcome = PossessionResult.Outcome.MISSED_THREE_POINT if is_three_pointer else PossessionResult.Outcome.MISSED_TWO_POINT
		if clock_after > 0:
			_resolve_live_rebound(offense_side, offense, defense_side, defense, FG_OFFENSIVE_REBOUND_PROBABILITY, draft)
		draft.summary = "%s misses %s." % [shooter_stats.player.player_name, "3PT" if is_three_pointer else "2PT"]


func _resolve_shooting_foul(
	offense_side: FranchiseSide.Side,
	offense: _FranchiseState,
	defense_side: FranchiseSide.Side,
	defense: _FranchiseState,
	shooter_id: String,
	shooter_stats: _PlayerAccumulator,
	is_three_pointer: bool,
	clock_after: int,
	draft: _PossessionDraft
) -> void:
	var fouler_id: String = _pick_on_court_player(defense.lineup)
	draft.outcome = PossessionResult.Outcome.SHOOTING_FOUL
	draft.fouler_player_id = fouler_id
	draft.fouled_player_id = shooter_id
	draft.ended_on_dead_ball = true

	_record_defensive_foul(defense, fouler_id, draft)

	var and_one_chance: float = THREE_POINT_AND_ONE_SHARE if is_three_pointer else TWO_POINT_AND_ONE_SHARE
	var is_and_one: bool = _rng.chance(and_one_chance)
	var ft_attempts: int = 1 if is_and_one else (3 if is_three_pointer else 2)
	var fg_points: int = 0

	if is_and_one:
		shooter_stats.field_goals_attempted += 1
		shooter_stats.field_goals_made += 1
		if is_three_pointer:
			shooter_stats.three_pointers_attempted += 1
			shooter_stats.three_pointers_made += 1
			fg_points = 3
		else:
			fg_points = 2
		if _rng.chance(ASSIST_ON_MADE_FG_PROBABILITY):
			var assister_id: String = _pick_teammate(offense.lineup, shooter_id)
			var assister_stats: _PlayerAccumulator = offense.stats_by_player_id[assister_id]
			assister_stats.assists += 1
			draft.assister_player_id = assister_id

	var ft_res: Dictionary = _shoot_free_throws(shooter_stats, ft_attempts)
	var ft_made: int = ft_res["made"]
	var last_missed: bool = ft_res["last_missed"]
	var total_points: int = fg_points + ft_made
	offense.points += total_points
	draft.points_scored = total_points
	draft.free_throws_made = ft_made
	draft.free_throws_attempted = ft_attempts

	if last_missed and clock_after > 0:
		_resolve_live_rebound(offense_side, offense, defense_side, defense, FT_OFFENSIVE_REBOUND_PROBABILITY, draft)

	if is_and_one:
		draft.summary = "%s and-one! Makes %dPT + %d/%d FT." % [shooter_stats.player.player_name, fg_points, ft_made, ft_attempts]
	else:
		draft.summary = "%s fouled shooting, makes %d/%d FTs." % [shooter_stats.player.player_name, ft_made, ft_attempts]


func _shoot_free_throws(shooter: _PlayerAccumulator, attempts: int) -> Dictionary:
	var made: int = 0
	var last_missed: bool = false
	for _i in range(attempts):
		shooter.free_throws_attempted += 1
		if _rng.chance(FREE_THROW_MAKE_PROBABILITY):
			shooter.free_throws_made += 1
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
	draft: _PossessionDraft
) -> void:
	offense.missed_live_shots += 1
	draft.missed_live_shots += 1
	draft.ended_on_dead_ball = false

	if _rng.chance(offensive_rebound_probability):
		var rebounder_id: String = _pick_on_court_player(offense.lineup)
		var rebounder_stats: _PlayerAccumulator = offense.stats_by_player_id[rebounder_id]
		rebounder_stats.offensive_rebounds += 1
		draft.rebounder_player_id = rebounder_id
		draft.has_rebound_side = true
		draft.rebound_side = offense_side
		draft.offensive_rebound_retained_possession = true
		draft.next_offense = offense_side
		draft.next_shot_clock = _config.offensive_rebound_shot_clock_seconds
	else:
		var rebounder_id: String = _pick_on_court_player(defense.lineup)
		var rebounder_stats: _PlayerAccumulator = defense.stats_by_player_id[rebounder_id]
		rebounder_stats.defensive_rebounds += 1
		draft.rebounder_player_id = rebounder_id
		draft.has_rebound_side = true
		draft.rebound_side = defense_side
		draft.offensive_rebound_retained_possession = false
		draft.next_offense = defense_side
		draft.next_shot_clock = _config.shot_clock_seconds


func _record_defensive_foul(defense: _FranchiseState, fouler_id: String, draft: _PossessionDraft) -> void:
	var fouler_stats: _PlayerAccumulator = defense.stats_by_player_id[fouler_id]
	fouler_stats.personal_fouls += 1
	defense.period_fouls += 1
	if fouler_stats.personal_fouls < _config.foul_out_limit:
		return
	var replacement_id: String = _find_eligible_replacement(defense, fouler_stats.player.primary_position)
	defense.lineup = defense.lineup.replace(fouler_id, replacement_id)
	draft.foul_out_occurred = true
	draft.fouled_out_player_id = fouler_id
	draft.replacement_player_id = replacement_id


func _find_eligible_replacement(state: _FranchiseState, preferred_position: PrimaryPosition.Position) -> String:
	var preferred_match: String = ""
	var fallback_id: String = ""
	var queued_fallback_id: String = ""

	for candidate in state.franchise.roster.players:
		if state.lineup.contains(candidate.id):
			continue
		var stats: _PlayerAccumulator = state.stats_by_player_id[candidate.id]
		if candidate.is_out() or stats.personal_fouls >= _config.foul_out_limit:
			continue
		if _is_queued_incoming(state, candidate.id):
			if queued_fallback_id.is_empty():
				queued_fallback_id = candidate.id
			continue
		if candidate.primary_position == preferred_position and preferred_match.is_empty():
			preferred_match = candidate.id
		if fallback_id.is_empty():
			fallback_id = candidate.id

	if not preferred_match.is_empty():
		return preferred_match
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


func _sample_possession_seconds(shot_clock_remaining: int, clock_remaining: int) -> int:
	var max_allowed: int = mini(shot_clock_remaining, clock_remaining)
	if max_allowed <= 4:
		return max_allowed
	var min_allowed: int = mini(max_allowed, 3 if shot_clock_remaining <= _config.offensive_rebound_shot_clock_seconds else 8)
	var target_max: int = mini(max_allowed, 11 if shot_clock_remaining <= _config.offensive_rebound_shot_clock_seconds else 20)
	if min_allowed >= target_max:
		return max_allowed
	return _rng.next_int(min_allowed, target_max + 1)


func _pick_on_court_player(lineup: Lineup) -> String:
	return lineup.player_ids[_rng.next_int_max(Lineup.REQUIRED_SIZE)]


func _pick_teammate(lineup: Lineup, excluded_player_id: String) -> String:
	var index: int = _rng.next_int_max(Lineup.REQUIRED_SIZE - 1)
	var seen: int = 0
	for id in lineup.player_ids:
		if id == excluded_player_id:
			continue
		if seen == index:
			return id
		seen += 1
	push_error("Could not select an on-court teammate.")
	return lineup.player_ids[0]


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
		_timeouts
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
	var period_fouls: int = 0
	var points: int = 0
	var missed_live_shots: int = 0
	var stats_by_player_id: Dictionary = {}
	var pending_substitutions: Array[PendingSubstitution] = []

	func _init(p_franchise: Franchise, p_timeouts: TimeoutBudget) -> void:
		franchise = p_franchise
		lineup = p_franchise.starting_lineup
		timeouts = p_timeouts
		for player in p_franchise.roster.players:
			stats_by_player_id[player.id] = _PlayerAccumulator.new(player)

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

	func _init(p_player: Player) -> void:
		player = p_player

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
	var summary: String = ""
