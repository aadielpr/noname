class_name MatchConfig
extends RefCounted

var regulation_periods: int
var quarter_length_seconds: int
var overtime_length_seconds: int
var shot_clock_seconds: int
var offensive_rebound_shot_clock_seconds: int
var foul_out_limit: int
var quarter_bonus_foul_threshold: int
var regulation_timeouts_per_franchise: int
var overtime_timeouts_per_franchise: int
var tuning: SimulationTuningConfig
var home_is_back_to_back: bool
var away_is_back_to_back: bool
var neutral_site: bool


func _init(
	p_regulation_periods: int = 4,
	p_quarter_length_seconds: int = 720,
	p_overtime_length_seconds: int = 300,
	p_shot_clock_seconds: int = 24,
	p_offensive_rebound_shot_clock_seconds: int = 14,
	p_foul_out_limit: int = 6,
	p_quarter_bonus_foul_threshold: int = 5,
	p_regulation_timeouts_per_franchise: int = 7,
	p_overtime_timeouts_per_franchise: int = 2,
	p_tuning: SimulationTuningConfig = null,
	p_home_is_back_to_back: bool = false,
	p_away_is_back_to_back: bool = false,
	p_neutral_site: bool = false
) -> void:
	if p_regulation_periods < 1:
		push_error("regulation_periods must be >= 1.")
	if p_quarter_length_seconds < 1:
		push_error("quarter_length_seconds must be >= 1.")
	if p_overtime_length_seconds < 1:
		push_error("overtime_length_seconds must be >= 1.")
	if p_shot_clock_seconds < 1:
		push_error("shot_clock_seconds must be >= 1.")
	if p_offensive_rebound_shot_clock_seconds < 1 or p_offensive_rebound_shot_clock_seconds > p_shot_clock_seconds:
		push_error("offensive_rebound_shot_clock_seconds out of range.")
	if p_foul_out_limit < 1:
		push_error("foul_out_limit must be >= 1.")
	if p_quarter_bonus_foul_threshold < 1:
		push_error("quarter_bonus_foul_threshold must be >= 1.")
	if p_regulation_timeouts_per_franchise < 0:
		push_error("regulation_timeouts_per_franchise must be >= 0.")
	if p_overtime_timeouts_per_franchise < 0:
		push_error("overtime_timeouts_per_franchise must be >= 0.")

	regulation_periods = p_regulation_periods
	quarter_length_seconds = p_quarter_length_seconds
	overtime_length_seconds = p_overtime_length_seconds
	shot_clock_seconds = p_shot_clock_seconds
	offensive_rebound_shot_clock_seconds = p_offensive_rebound_shot_clock_seconds
	foul_out_limit = p_foul_out_limit
	quarter_bonus_foul_threshold = p_quarter_bonus_foul_threshold
	regulation_timeouts_per_franchise = p_regulation_timeouts_per_franchise
	overtime_timeouts_per_franchise = p_overtime_timeouts_per_franchise
	tuning = p_tuning if p_tuning != null else SimulationTuningConfig.default_config()
	home_is_back_to_back = p_home_is_back_to_back
	away_is_back_to_back = p_away_is_back_to_back
	neutral_site = p_neutral_site


static func default_config() -> MatchConfig:
	return MatchConfig.new(4, 720, 300, 24, 14, 6, 5, 7, 2, SimulationTuningConfig.default_config(), false, false, false)


static func with_tuning(p_tuning: SimulationTuningConfig) -> MatchConfig:
	return MatchConfig.new(4, 720, 300, 24, 14, 6, 5, 7, 2, p_tuning, false, false, false)
