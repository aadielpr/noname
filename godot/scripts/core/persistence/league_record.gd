class_name LeagueRecord
extends RefCounted

var league_id: String
var league_name: String
var season_number: int
var rng_state: Xoshiro256PlusPlusState
var payload: LeaguePayload


func _init(
	p_league_id: String,
	p_league_name: String,
	p_season_number: int,
	p_rng_state: Xoshiro256PlusPlusState,
	p_payload: LeaguePayload
) -> void:
	if p_league_id.strip_edges().is_empty():
		push_error("League ID cannot be empty.")
	if p_league_name.strip_edges().is_empty():
		push_error("League name cannot be empty.")
	if p_season_number < 1:
		push_error("Season number must be at least 1.")
	if p_rng_state == null:
		push_error("RNG state cannot be null.")
	if p_payload == null:
		push_error("Payload cannot be null.")
	league_id = p_league_id
	league_name = p_league_name
	season_number = p_season_number
	rng_state = p_rng_state
	payload = p_payload


func equals(other: LeagueRecord) -> bool:
	if other == null:
		return false
	return league_id == other.league_id \
		and league_name == other.league_name \
		and season_number == other.season_number \
		and rng_state != null and rng_state.equals(other.rng_state) \
		and payload != null and payload.equals(other.payload)
