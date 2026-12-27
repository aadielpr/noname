class_name Lineup
extends RefCounted

const REQUIRED_SIZE: int = 5

var player_ids: PackedStringArray = PackedStringArray()


func _init(p_player_ids: PackedStringArray) -> void:
	if p_player_ids.size() != REQUIRED_SIZE:
		push_error("Lineup must contain exactly %d players (got %d)." % [REQUIRED_SIZE, p_player_ids.size()])
	var seen: Dictionary = {}
	for id in p_player_ids:
		if id.strip_edges().is_empty():
			push_error("Lineup cannot contain empty player ids.")
		if seen.has(id):
			push_error("Duplicate player id '%s' in Lineup." % id)
		seen[id] = true
	player_ids = p_player_ids.duplicate()


func contains(player_id: String) -> bool:
	for id in player_ids:
		if id == player_id:
			return true
	return false


func replace(outgoing_player_id: String, incoming_player_id: String) -> Lineup:
	if incoming_player_id.strip_edges().is_empty():
		push_error("Incoming player id cannot be empty.")
		return null
	var updated: PackedStringArray = player_ids.duplicate()
	var found_index: int = -1
	for i in range(updated.size()):
		var current: String = updated[i]
		if current == outgoing_player_id:
			found_index = i
			updated[i] = incoming_player_id
		elif current == incoming_player_id:
			push_error("Incoming player '%s' is already in the Lineup." % incoming_player_id)
			return null
	if found_index < 0:
		push_error("Outgoing player '%s' is not in the Lineup." % outgoing_player_id)
		return null
	return Lineup.new(updated)
