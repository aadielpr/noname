class_name PossessionResult
extends RefCounted

enum Outcome {
	MADE_TWO_POINT,
	MISSED_TWO_POINT,
	MADE_THREE_POINT,
	MISSED_THREE_POINT,
	TURNOVER,
	SHOOTING_FOUL,
	BONUS_FOUL,
	NON_SHOOTING_FOUL,
}

var possession_number: int
var period_before: int
var period_after: int
var clock_seconds_before: int
var clock_seconds_after: int
var clock_elapsed_seconds: int
var period_ended: bool
var overtime_started: bool
var match_ended: bool
var ended_on_dead_ball: bool
var offense_side: FranchiseSide.Side
var outcome: Outcome
var shooter_player_id: String
var assister_player_id: String
var rebounder_player_id: String
var has_rebound_side: bool
var rebound_side: FranchiseSide.Side
var turnover_player_id: String
var stealer_player_id: String
var blocker_player_id: String
var fouler_player_id: String
var fouled_player_id: String
var points_scored: int
var free_throws_made: int
var free_throws_attempted: int
var missed_live_shots: int
var offensive_rebound_retained_possession: bool
var foul_out_occurred: bool
var fouled_out_player_id: String
var replacement_player_id: String
var home_score: int
var away_score: int
var home_period_fouls: int
var away_period_fouls: int
var home_timeouts: TimeoutBudget
var away_timeouts: TimeoutBudget
var home_lineup_before: Lineup
var away_lineup_before: Lineup
var home_lineup: Lineup
var away_lineup: Lineup
var play_by_play_text: String
