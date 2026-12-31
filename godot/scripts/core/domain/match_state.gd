class_name MatchState
extends RefCounted

var config: MatchConfig
var _home: MatchSideState
var _away: MatchSideState
var seed_value: int
var period: int
var clock_seconds_remaining: int
var shot_clock_seconds_remaining: int
var is_complete: bool
var offense_side: FranchiseSide.Side
var box_score: MatchBoxScore
var possession_count: int
var rng_state: Xoshiro256PlusPlusState
var timeouts: Array[Timeout] = []
var lead_changes: int
var ties: int
var quarter_margins: Dictionary = {}
var injury_events: Array[InjuryEvent] = []

var home: MatchSideState:
	get:
		return _home

var away: MatchSideState:
	get:
		return _away


func _init(
	p_config: MatchConfig,
	p_home: MatchSideState,
	p_away: MatchSideState,
	p_seed: int,
	p_period: int,
	p_clock_seconds_remaining: int,
	p_shot_clock_seconds_remaining: int,
	p_is_complete: bool,
	p_offense_side: FranchiseSide.Side,
	p_box_score: MatchBoxScore,
	p_possession_count: int,
	p_rng_state: Xoshiro256PlusPlusState,
	p_timeouts: Array[Timeout] = [],
	p_lead_changes: int = 0,
	p_ties: int = 0,
	p_quarter_margins: Dictionary = {},
	p_injury_events: Array[InjuryEvent] = []
) -> void:
	config = p_config
	_home = p_home
	_away = p_away
	seed_value = p_seed
	period = p_period
	clock_seconds_remaining = p_clock_seconds_remaining
	shot_clock_seconds_remaining = p_shot_clock_seconds_remaining
	is_complete = p_is_complete
	offense_side = p_offense_side
	box_score = p_box_score
	possession_count = p_possession_count
	rng_state = p_rng_state
	timeouts = p_timeouts.duplicate()
	lead_changes = p_lead_changes
	ties = p_ties
	quarter_margins = p_quarter_margins.duplicate()
	injury_events = p_injury_events.duplicate()


func get_side(side: FranchiseSide.Side) -> MatchSideState:
	return _home if side == FranchiseSide.Side.HOME else _away


func get_box_score(side: FranchiseSide.Side) -> FranchiseBoxScore:
	return box_score.get_side(side)
