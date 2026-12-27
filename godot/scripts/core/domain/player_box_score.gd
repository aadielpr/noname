class_name PlayerBoxScore
extends RefCounted

var player_id: String
var player_name: String
var jersey_number: int
var primary_position: PrimaryPosition.Position
var seconds_played: int
var field_goals_made: int
var field_goals_attempted: int
var three_pointers_made: int
var three_pointers_attempted: int
var free_throws_made: int
var free_throws_attempted: int
var offensive_rebounds: int
var defensive_rebounds: int
var assists: int
var steals: int
var blocks: int
var turnovers: int
var personal_fouls: int

var points: int:
	get:
		return (2 * (field_goals_made - three_pointers_made)) + (3 * three_pointers_made) + free_throws_made

var total_rebounds: int:
	get:
		return offensive_rebounds + defensive_rebounds


func _init(
	p_player_id: String,
	p_player_name: String,
	p_jersey_number: int,
	p_primary_position: PrimaryPosition.Position,
	p_seconds_played: int,
	p_fgm: int,
	p_fga: int,
	p_tpm: int,
	p_tpa: int,
	p_ftm: int,
	p_fta: int,
	p_orb: int,
	p_drb: int,
	p_ast: int,
	p_stl: int,
	p_blk: int,
	p_tov: int,
	p_pf: int
) -> void:
	player_id = p_player_id
	player_name = p_player_name
	jersey_number = p_jersey_number
	primary_position = p_primary_position
	seconds_played = p_seconds_played
	field_goals_made = p_fgm
	field_goals_attempted = p_fga
	three_pointers_made = p_tpm
	three_pointers_attempted = p_tpa
	free_throws_made = p_ftm
	free_throws_attempted = p_fta
	offensive_rebounds = p_orb
	defensive_rebounds = p_drb
	assists = p_ast
	steals = p_stl
	blocks = p_blk
	turnovers = p_tov
	personal_fouls = p_pf
