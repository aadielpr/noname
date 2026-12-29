class_name PendingSubstitution
extends RefCounted

var outgoing_player_id: String
var incoming_player_id: String
var apply_manual_lock: bool


func _init(p_outgoing_player_id: String, p_incoming_player_id: String, p_apply_manual_lock: bool = true) -> void:
	outgoing_player_id = p_outgoing_player_id
	incoming_player_id = p_incoming_player_id
	apply_manual_lock = p_apply_manual_lock


func equals(other: PendingSubstitution) -> bool:
	if other == null:
		return false
	return outgoing_player_id == other.outgoing_player_id and incoming_player_id == other.incoming_player_id
