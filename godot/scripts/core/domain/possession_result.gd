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
var has_shot_zone: bool = false
var shot_zone: ShotZone.Zone = ShotZone.Zone.AT_RIM
var has_shot_quality: bool = false
var shot_quality: ShotQuality.Tier = ShotQuality.Tier.TIGHT
var has_shot_creation: bool = false
var shot_creation: ShotCreation.Tag = ShotCreation.Tag.PULL_UP
var shot_clock_phase: ShotClockPhase.Phase = ShotClockPhase.Phase.HALF_COURT
var is_shot_clock_violation: bool = false
var is_putback: bool = false
var primary_defender_player_id: String = ""
var was_weak_link_hunted: bool = false
var is_clutch_time: bool = false
var lead_changes: int = 0
var ties: int = 0
var injury_occurred: bool = false
var injury_event: InjuryEvent = null
var used_ato_bonus: bool = false
var advanced_from_timeout: bool = false
var offensive_scheme: OffensiveScheme.Scheme = OffensiveScheme.Scheme.BALANCED
var defensive_scheme: DefensiveScheme.Scheme = DefensiveScheme.Scheme.BALANCED_MAN
var was_key_matchup_override: bool = false
var was_double_teamed: bool = false
var double_teamed_player_id: String = ""
var endgame_action: Gameplan.EndgameAction = Gameplan.EndgameAction.NONE
