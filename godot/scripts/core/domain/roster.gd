class_name Roster
extends RefCounted

const MIN_SIZE: int = 12
const MAX_SIZE: int = 15

var players: Array[Player] = []
var _players_by_id: Dictionary = {}


func _init(p_players: Array[Player]) -> void:
	if p_players.size() < MIN_SIZE or p_players.size() > MAX_SIZE:
		push_error("Roster must contain between %d and %d players (got %d)." % [MIN_SIZE, MAX_SIZE, p_players.size()])
	for p in p_players:
		if p == null:
			push_error("Roster cannot contain null players.")
			continue
		if _players_by_id.has(p.id):
			push_error("Duplicate player id '%s' in Roster." % p.id)
			continue
		_players_by_id[p.id] = p
		players.append(p)


func contains(player_id: String) -> bool:
	return _players_by_id.has(player_id)


func get_player(player_id: String) -> Player:
	if not _players_by_id.has(player_id):
		push_error("Player '%s' is not on this Roster." % player_id)
		return null
	return _players_by_id[player_id] as Player
