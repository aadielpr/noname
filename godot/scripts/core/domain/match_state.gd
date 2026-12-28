class_name MatchState
extends RefCounted

var config: MatchConfig
var home_franchise: Franchise
var away_franchise: Franchise
var seed_value: int
var period: int
var clock_seconds_remaining: int
var shot_clock_seconds_remaining: int
var is_complete: bool
var offense_side: FranchiseSide.Side
var home_lineup: Lineup
var away_lineup: Lineup
var home_period_fouls: int
var away_period_fouls: int
var home_timeouts: TimeoutBudget
var away_timeouts: TimeoutBudget
var box_score: MatchBoxScore
var possession_count: int
var rng_state: Xoshiro256PlusPlusState
var timeouts: Array[Timeout] = []
var lead_changes: int
var ties: int
var quarter_margins: Dictionary = {}


func _init(
	p_config: MatchConfig,
	p_home_franchise: Franchise,
	p_away_franchise: Franchise,
	p_seed: int,
	p_period: int,
	p_clock_seconds_remaining: int,
	p_shot_clock_seconds_remaining: int,
	p_is_complete: bool,
	p_offense_side: FranchiseSide.Side,
	p_home_lineup: Lineup,
	p_away_lineup: Lineup,
	p_home_period_fouls: int,
	p_away_period_fouls: int,
	p_home_timeouts: TimeoutBudget,
	p_away_timeouts: TimeoutBudget,
	p_box_score: MatchBoxScore,
	p_possession_count: int,
	p_rng_state: Xoshiro256PlusPlusState,
	p_timeouts: Array[Timeout] = [],
	p_lead_changes: int = 0,
	p_ties: int = 0,
	p_quarter_margins: Dictionary = {}
) -> void:
	config = p_config
	home_franchise = p_home_franchise
	away_franchise = p_away_franchise
	seed_value = p_seed
	period = p_period
	clock_seconds_remaining = p_clock_seconds_remaining
	shot_clock_seconds_remaining = p_shot_clock_seconds_remaining
	is_complete = p_is_complete
	offense_side = p_offense_side
	home_lineup = p_home_lineup
	away_lineup = p_away_lineup
	home_period_fouls = p_home_period_fouls
	away_period_fouls = p_away_period_fouls
	home_timeouts = p_home_timeouts
	away_timeouts = p_away_timeouts
	box_score = p_box_score
	possession_count = p_possession_count
	rng_state = p_rng_state
	timeouts = p_timeouts.duplicate()
	lead_changes = p_lead_changes
	ties = p_ties
	quarter_margins = p_quarter_margins.duplicate()
