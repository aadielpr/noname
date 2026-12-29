class_name AutoPauseConfig
extends RefCounted

enum TriggerReason {
	NONE,
	INJURY,
	FOUL_TROUBLE,
	OPPONENT_RUN,
	FINAL_TWO_MINUTES_CLOSE,
}

const DEFAULT_OPPONENT_RUN_THRESHOLD: int = 8
const DEFAULT_FINAL_TWO_MINUTES_SECONDS: int = 120
const DEFAULT_FINAL_TWO_MINUTES_MAX_MARGIN: int = 6

var _pause_on_foul_trouble: bool = true
var _pause_on_opponent_run: bool = true
var _opponent_run_threshold: int = DEFAULT_OPPONENT_RUN_THRESHOLD
var _pause_on_final_two_minutes_close: bool = true
var _final_two_minutes_clock_seconds: int = DEFAULT_FINAL_TWO_MINUTES_SECONDS
var _final_two_minutes_max_margin: int = DEFAULT_FINAL_TWO_MINUTES_MAX_MARGIN
var _watched_side: FranchiseSide.Side = FranchiseSide.Side.HOME

# Mandatory: in-Match injury always forces an Auto-Pause and cannot be disabled.
var pause_on_injury: bool:
	get:
		return true

var pause_on_foul_trouble: bool:
	get:
		return _pause_on_foul_trouble
	set(value):
		_pause_on_foul_trouble = value

var pause_on_opponent_run: bool:
	get:
		return _pause_on_opponent_run
	set(value):
		_pause_on_opponent_run = value

var opponent_run_threshold: int:
	get:
		return _opponent_run_threshold
	set(value):
		_opponent_run_threshold = maxi(1, value)

var pause_on_final_two_minutes_close: bool:
	get:
		return _pause_on_final_two_minutes_close
	set(value):
		_pause_on_final_two_minutes_close = value

var final_two_minutes_clock_seconds: int:
	get:
		return _final_two_minutes_clock_seconds
	set(value):
		_final_two_minutes_clock_seconds = maxi(1, value)

var final_two_minutes_max_margin: int:
	get:
		return _final_two_minutes_max_margin
	set(value):
		_final_two_minutes_max_margin = maxi(0, value)

var watched_side: FranchiseSide.Side:
	get:
		return _watched_side
	set(value):
		_watched_side = value


func _init(
	p_watched_side: FranchiseSide.Side = FranchiseSide.Side.HOME,
	p_pause_on_foul_trouble: bool = true,
	p_pause_on_opponent_run: bool = true,
	p_pause_on_final_two_minutes_close: bool = true,
	p_opponent_run_threshold: int = DEFAULT_OPPONENT_RUN_THRESHOLD,
	p_final_two_minutes_clock_seconds: int = DEFAULT_FINAL_TWO_MINUTES_SECONDS,
	p_final_two_minutes_max_margin: int = DEFAULT_FINAL_TWO_MINUTES_MAX_MARGIN
) -> void:
	_watched_side = p_watched_side
	_pause_on_foul_trouble = p_pause_on_foul_trouble
	_pause_on_opponent_run = p_pause_on_opponent_run
	_pause_on_final_two_minutes_close = p_pause_on_final_two_minutes_close
	_opponent_run_threshold = maxi(1, p_opponent_run_threshold)
	_final_two_minutes_clock_seconds = maxi(1, p_final_two_minutes_clock_seconds)
	_final_two_minutes_max_margin = maxi(0, p_final_two_minutes_max_margin)


static func default_config(p_watched_side: FranchiseSide.Side = FranchiseSide.Side.HOME) -> AutoPauseConfig:
	return AutoPauseConfig.new(p_watched_side, true, true, true)


static func injury_only(p_watched_side: FranchiseSide.Side = FranchiseSide.Side.HOME) -> AutoPauseConfig:
	return AutoPauseConfig.new(p_watched_side, false, false, false)


func clone() -> AutoPauseConfig:
	return AutoPauseConfig.new(
		_watched_side,
		_pause_on_foul_trouble,
		_pause_on_opponent_run,
		_pause_on_final_two_minutes_close,
		_opponent_run_threshold,
		_final_two_minutes_clock_seconds,
		_final_two_minutes_max_margin
	)


static func reason_label(reason: TriggerReason) -> String:
	match reason:
		TriggerReason.INJURY:
			return "In-Match Injury"
		TriggerReason.FOUL_TROUBLE:
			return "Foul Trouble"
		TriggerReason.OPPONENT_RUN:
			return "Opponent Scoring Run"
		TriggerReason.FINAL_TWO_MINUTES_CLOSE:
			return "Final 2:00 Close Match"
		_:
			return "None"


class AutoPauseTrigger extends RefCounted:
	var reason: TriggerReason
	var side: FranchiseSide.Side
	var possession_number: int
	var period: int
	var clock_seconds_remaining: int
	var player_id: String
	var opponent_run_points: int
	var score_margin: int
	var description: String

	func _init(
		p_reason: TriggerReason,
		p_side: FranchiseSide.Side,
		p_possession_number: int,
		p_period: int,
		p_clock_seconds_remaining: int,
		p_description: String,
		p_player_id: String = "",
		p_opponent_run_points: int = 0,
		p_score_margin: int = 0
	) -> void:
		reason = p_reason
		side = p_side
		possession_number = p_possession_number
		period = p_period
		clock_seconds_remaining = maxi(0, p_clock_seconds_remaining)
		description = p_description
		player_id = p_player_id
		opponent_run_points = p_opponent_run_points
		score_margin = p_score_margin
