class_name MatchBoxScore
extends RefCounted

var home: FranchiseBoxScore
var away: FranchiseBoxScore
var periods_played: int
var overtime_count: int
var home_missed_live_shots: int
var away_missed_live_shots: int


func _init(
	p_home: FranchiseBoxScore,
	p_away: FranchiseBoxScore,
	p_periods_played: int,
	p_overtime_count: int,
	p_home_missed_live_shots: int,
	p_away_missed_live_shots: int
) -> void:
	home = p_home
	away = p_away
	periods_played = p_periods_played
	overtime_count = p_overtime_count
	home_missed_live_shots = p_home_missed_live_shots
	away_missed_live_shots = p_away_missed_live_shots


func get_side(side: FranchiseSide.Side) -> FranchiseBoxScore:
	return home if side == FranchiseSide.Side.HOME else away
