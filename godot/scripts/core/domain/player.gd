class_name Player
extends RefCounted

var id: String
var player_name: String
var jersey_number: int
var primary_position: PrimaryPosition.Position
var attributes: PlayerAttributes


func _init(
	p_id: String,
	p_name: String,
	p_jersey_number: int,
	p_primary_position: PrimaryPosition.Position,
	p_attributes: PlayerAttributes
) -> void:
	if p_id.strip_edges().is_empty():
		push_error("Player id cannot be empty.")
	if p_name.strip_edges().is_empty():
		push_error("Player name cannot be empty.")
	if p_jersey_number < 0 or p_jersey_number > 99:
		push_error("Jersey number must be between 0 and 99 (got %d)." % p_jersey_number)
	if p_attributes == null:
		push_error("Player attributes cannot be null.")
	id = p_id
	player_name = p_name
	jersey_number = p_jersey_number
	primary_position = p_primary_position
	attributes = p_attributes
