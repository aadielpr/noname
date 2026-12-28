class_name CoachCommand
extends RefCounted

enum Type {
	CALL_TIMEOUT,
	QUEUE_SUBSTITUTION,
	UPDATE_GAMEPLAN,
}

var type: Type
var side: FranchiseSide.Side
var outgoing_player_id: String
var incoming_player_id: String
var gameplan: Gameplan


func _init(
	p_type: Type,
	p_side: FranchiseSide.Side,
	p_outgoing_player_id: String = "",
	p_incoming_player_id: String = "",
	p_gameplan: Gameplan = null
) -> void:
	type = p_type
	side = p_side
	outgoing_player_id = p_outgoing_player_id
	incoming_player_id = p_incoming_player_id
	gameplan = p_gameplan.clone() if p_gameplan != null else null


static func call_timeout(p_side: FranchiseSide.Side) -> CoachCommand:
	return CoachCommand.new(Type.CALL_TIMEOUT, p_side)


static func queue_substitution(
	p_side: FranchiseSide.Side,
	p_outgoing_player_id: String,
	p_incoming_player_id: String
) -> CoachCommand:
	return CoachCommand.new(Type.QUEUE_SUBSTITUTION, p_side, p_outgoing_player_id, p_incoming_player_id)


static func update_gameplan(p_side: FranchiseSide.Side, p_gameplan: Gameplan) -> CoachCommand:
	return CoachCommand.new(Type.UPDATE_GAMEPLAN, p_side, "", "", p_gameplan)
