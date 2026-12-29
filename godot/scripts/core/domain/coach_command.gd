class_name CoachCommand
extends RefCounted

enum Type {
	CALL_TIMEOUT,
	QUEUE_SUBSTITUTION,
	UPDATE_GAMEPLAN,
	SET_AUTO_SUBS,
}

var type: Type
var side: FranchiseSide.Side
var outgoing_player_id: String
var incoming_player_id: String
var gameplan: Gameplan
var auto_subs_enabled: bool
var apply_manual_lock: bool


func _init(
	p_type: Type,
	p_side: FranchiseSide.Side,
	p_outgoing_player_id: String = "",
	p_incoming_player_id: String = "",
	p_gameplan: Gameplan = null,
	p_auto_subs_enabled: bool = true,
	p_apply_manual_lock: bool = true
) -> void:
	type = p_type
	side = p_side
	outgoing_player_id = p_outgoing_player_id
	incoming_player_id = p_incoming_player_id
	gameplan = p_gameplan.clone() if p_gameplan != null else null
	auto_subs_enabled = p_auto_subs_enabled
	apply_manual_lock = p_apply_manual_lock


static func call_timeout(p_side: FranchiseSide.Side) -> CoachCommand:
	return CoachCommand.new(Type.CALL_TIMEOUT, p_side)


static func queue_substitution(
	p_side: FranchiseSide.Side,
	p_outgoing_player_id: String,
	p_incoming_player_id: String,
	p_apply_manual_lock: bool = true
) -> CoachCommand:
	return CoachCommand.new(Type.QUEUE_SUBSTITUTION, p_side, p_outgoing_player_id, p_incoming_player_id, null, true, p_apply_manual_lock)


static func update_gameplan(p_side: FranchiseSide.Side, p_gameplan: Gameplan) -> CoachCommand:
	return CoachCommand.new(Type.UPDATE_GAMEPLAN, p_side, "", "", p_gameplan)


static func set_auto_subs(p_side: FranchiseSide.Side, p_enabled: bool) -> CoachCommand:
	return CoachCommand.new(Type.SET_AUTO_SUBS, p_side, "", "", null, p_enabled, false)
