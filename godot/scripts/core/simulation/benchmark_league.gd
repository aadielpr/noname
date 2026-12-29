class_name BenchmarkLeague
extends RefCounted

const CONFERENCE_EAST: String = "East"
const CONFERENCE_WEST: String = "West"

const TIER_CONTENDER: String = "Contender"
const TIER_PLAYOFF_BUBBLE: String = "PlayoffBubble"
const TIER_REBUILDING: String = "Rebuilding"

var seed_value: int
var franchises: Array[Franchise] = []
var conferences: Dictionary = {}
var tiers: Dictionary = {}
var _franchises_by_id: Dictionary = {}


func _init(
	p_seed_value: int,
	p_franchises: Array[Franchise],
	p_conferences: Dictionary,
	p_tiers: Dictionary
) -> void:
	seed_value = p_seed_value
	franchises = p_franchises.duplicate()
	conferences = p_conferences.duplicate()
	tiers = p_tiers.duplicate()
	for f in franchises:
		if f != null:
			_franchises_by_id[f.id] = f


func get_east_franchises() -> Array[Franchise]:
	return _get_conference_franchises(CONFERENCE_EAST)


func get_west_franchises() -> Array[Franchise]:
	return _get_conference_franchises(CONFERENCE_WEST)


func get_franchise_by_id(id: String) -> Franchise:
	if not _franchises_by_id.has(id):
		return null
	return _franchises_by_id[id] as Franchise


func compute_mean_rotation_overall() -> float:
	var total_overall: float = 0.0
	var count: int = 0
	for f in franchises:
		if f == null or f.roster == null or f.rotation == null:
			continue
		for p in f.roster.players:
			if f.rotation.get_target_minutes(p.id) > 0:
				total_overall += float(p.overall)
				count += 1
	if count == 0:
		return 0.0
	return total_overall / float(count)


func count_players_by_overall_band() -> Dictionary:
	var stars: int = 0
	var starters: int = 0
	var bench: int = 0
	for f in franchises:
		if f == null or f.roster == null:
			continue
		for p in f.roster.players:
			var ovr: int = p.overall
			if ovr >= 84 and ovr <= 95:
				stars += 1
			elif ovr >= 72 and ovr <= 82:
				starters += 1
			elif ovr >= 60 and ovr <= 71:
				bench += 1
	return {
		"stars": stars,
		"starters": starters,
		"bench": bench,
	}


func get_represented_playstyles() -> Array[Playstyle.Style]:
	var seen: Dictionary = {}
	for f in franchises:
		if f == null or f.roster == null:
			continue
		for p in f.roster.players:
			seen[p.playstyle] = true
	var result: Array[Playstyle.Style] = []
	for style in Playstyle.all():
		if seen.has(style):
			result.append(style)
	return result


func _get_conference_franchises(conference_name: String) -> Array[Franchise]:
	var result: Array[Franchise] = []
	for f in franchises:
		if f != null and str(conferences.get(f.id, "")) == conference_name:
			result.append(f)
	return result
