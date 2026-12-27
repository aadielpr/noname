class_name ChoreographyBeat
extends RefCounted

enum BeatType {
	INBOUND,
	ADVANCE,
	SET_ACTION,
	PASS,
	SHOT,
	FOUL,
	TURNOVER,
	REBOUND,
	MAKE,
	DEAD_BALL,
}

var beat_type: BeatType
var duration_seconds: float
var players: Array[PlayerCourtPosition] = []
var ball_position: CourtPoint
var ball_carrier_player_id: String


func _init(
	p_beat_type: BeatType,
	p_duration_seconds: float,
	p_players: Array[PlayerCourtPosition],
	p_ball_position: CourtPoint,
	p_ball_carrier_player_id: String = ""
) -> void:
	if is_nan(p_duration_seconds) or is_inf(p_duration_seconds) or p_duration_seconds <= 0.0:
		push_error("Beat duration must be positive and finite.")
	beat_type = p_beat_type
	duration_seconds = p_duration_seconds
	players = p_players.duplicate()
	ball_position = p_ball_position
	ball_carrier_player_id = p_ball_carrier_player_id


class PlayerCourtPosition extends RefCounted:
	var player_id: String
	var side: FranchiseSide.Side
	var position: CourtPoint

	func _init(p_player_id: String, p_side: FranchiseSide.Side, p_position: CourtPoint) -> void:
		player_id = p_player_id
		side = p_side
		position = p_position

	func equals(other: PlayerCourtPosition) -> bool:
		if other == null:
			return false
		return player_id == other.player_id and side == other.side and position.equals(other.position)


class PossessionChoreography extends RefCounted:
	var possession_number: int
	var offense_side: FranchiseSide.Side
	var beats: Array[ChoreographyBeat] = []

	func _init(p_possession_number: int, p_offense_side: FranchiseSide.Side, p_beats: Array[ChoreographyBeat]) -> void:
		possession_number = p_possession_number
		offense_side = p_offense_side
		beats = p_beats.duplicate()
