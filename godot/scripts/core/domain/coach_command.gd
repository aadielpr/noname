class_name CoachCommand
extends RefCounted

enum Type {
	CALL_TIMEOUT,
	QUEUE_SUBSTITUTION,
}

var type: Type
var side: FranchiseSide.Side
var outgoing_player_id: String
var incoming_player_id: String


func _init(
	p_type: Type,
	p_side: FranchiseSide.Side,
	p_outgoing_player_id: String = "",
	p_incoming_player_id: String = ""
) -> void:
	type = p_type
	side = p_side
	outgoing_player_id = p_outgoing_player_id
	incoming_player_id = p_incoming_player_id


static func call_timeout(p_side: FranchiseSide.Side) -> CoachCommand:
	return CoachCommand.new(Type.CALL_TIMEOUT, p_side)


static func queue_substitution(
	p_side: FranchiseSide.Side,
	p_outgoing_player_id: String,
	p_incoming_player_id: String
) -> CoachCommand:
	return CoachCommand.new(Type.QUEUE_SUBSTITUTION, p_side, p_outgoing_player_id, p_incoming_player_id)
