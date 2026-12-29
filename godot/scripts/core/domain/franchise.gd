class_name Franchise
extends RefCounted

var id: String
var franchise_name: String
var abbreviation: String
var roster: Roster
var starting_lineup: Lineup
var gameplan: Gameplan
var rotation: Rotation


func _init(
	p_id: String,
	p_name: String,
	p_abbreviation: String,
	p_roster: Roster,
	p_starting_lineup: Lineup,
	p_gameplan: Gameplan = null,
	p_rotation: Rotation = null
) -> void:
	if p_id.strip_edges().is_empty():
		push_error("Franchise id cannot be empty.")
	if p_name.strip_edges().is_empty():
		push_error("Franchise name cannot be empty.")
	if p_abbreviation.strip_edges().is_empty():
		push_error("Franchise abbreviation cannot be empty.")
	if p_roster == null:
		push_error("Franchise roster cannot be null.")
	if p_starting_lineup == null:
		push_error("Franchise starting lineup cannot be null.")
	if p_roster != null and p_starting_lineup != null:
		for player_id in p_starting_lineup.player_ids:
			if not p_roster.contains(player_id):
				push_error("Starting Lineup player '%s' is not on Franchise '%s' Roster." % [player_id, p_id])
	id = p_id
	franchise_name = p_name
	abbreviation = p_abbreviation
	roster = p_roster
	starting_lineup = p_starting_lineup
	gameplan = p_gameplan.clone() if p_gameplan != null else Gameplan.default_gameplan()
	if p_rotation != null:
		rotation = p_rotation.clone()
	elif p_roster != null and p_roster.players.size() >= Lineup.REQUIRED_SIZE:
		rotation = Rotation.auto_generate(p_roster, p_starting_lineup)
	else:
		rotation = null
