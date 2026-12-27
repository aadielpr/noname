class_name FranchiseBoxScore
extends RefCounted

var franchise_id: String
var franchise_name: String
var abbreviation: String
var players: Array[PlayerBoxScore] = []
var total_seconds_played: int
var points: int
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

var total_rebounds: int:
	get:
		return offensive_rebounds + defensive_rebounds


func _init(
	p_franchise_id: String,
	p_franchise_name: String,
	p_abbreviation: String,
	p_players: Array[PlayerBoxScore]
) -> void:
	franchise_id = p_franchise_id
	franchise_name = p_franchise_name
	abbreviation = p_abbreviation
	players = p_players.duplicate()

	var sec: int = 0
	var pts: int = 0
	var fgm: int = 0
	var fga: int = 0
	var tpm: int = 0
	var tpa: int = 0
	var ftm: int = 0
	var fta: int = 0
	var orb: int = 0
	var drb: int = 0
	var ast: int = 0
	var stl: int = 0
	var blk: int = 0
	var tov: int = 0
	var pf: int = 0

	for p in players:
		sec += p.seconds_played
		pts += p.points
		fgm += p.field_goals_made
		fga += p.field_goals_attempted
		tpm += p.three_pointers_made
		tpa += p.three_pointers_attempted
		ftm += p.free_throws_made
		fta += p.free_throws_attempted
		orb += p.offensive_rebounds
		drb += p.defensive_rebounds
		ast += p.assists
		stl += p.steals
		blk += p.blocks
		tov += p.turnovers
		pf += p.personal_fouls

	total_seconds_played = sec
	points = pts
	field_goals_made = fgm
	field_goals_attempted = fga
	three_pointers_made = tpm
	three_pointers_attempted = tpa
	free_throws_made = ftm
	free_throws_attempted = fta
	offensive_rebounds = orb
	defensive_rebounds = drb
	assists = ast
	steals = stl
	blocks = blk
	turnovers = tov
	personal_fouls = pf
