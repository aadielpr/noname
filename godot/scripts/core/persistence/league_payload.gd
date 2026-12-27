class_name LeaguePayload
extends RefCounted

var schema_version: int
var home_franchise_id: String
var away_franchise_id: String
var quarter_length_seconds: int
var overtime_length_seconds: int
var tags: PackedStringArray


func _init(
	p_schema_version: int,
	p_home_franchise_id: String,
	p_away_franchise_id: String,
	p_quarter_length_seconds: int,
	p_overtime_length_seconds: int,
	p_tags: PackedStringArray = PackedStringArray()
) -> void:
	if p_schema_version < 1:
		push_error("Schema version must be at least 1.")
	if p_home_franchise_id.strip_edges().is_empty():
		push_error("Home franchise ID cannot be empty.")
	if p_away_franchise_id.strip_edges().is_empty():
		push_error("Away franchise ID cannot be empty.")
	if p_quarter_length_seconds <= 0:
		push_error("Quarter length must be positive.")
	if p_overtime_length_seconds <= 0:
		push_error("Overtime length must be positive.")
	schema_version = p_schema_version
	home_franchise_id = p_home_franchise_id
	away_franchise_id = p_away_franchise_id
	quarter_length_seconds = p_quarter_length_seconds
	overtime_length_seconds = p_overtime_length_seconds
	tags = p_tags.duplicate()


func to_dict() -> Dictionary:
	var tag_array: Array[String] = []
	for t in tags:
		tag_array.append(t)
	return {
		"schemaVersion": schema_version,
		"homeFranchiseId": home_franchise_id,
		"awayFranchiseId": away_franchise_id,
		"quarterLengthSeconds": quarter_length_seconds,
		"overtimeLengthSeconds": overtime_length_seconds,
		"tags": tag_array,
	}


static func from_dict(data: Dictionary) -> LeaguePayload:
	if data.is_empty():
		return null
	var raw_tags: Array = data.get("tags", [])
	var parsed_tags := PackedStringArray()
	for t in raw_tags:
		parsed_tags.append(str(t))
	return LeaguePayload.new(
		int(data.get("schemaVersion", 0)),
		str(data.get("homeFranchiseId", "")),
		str(data.get("awayFranchiseId", "")),
		int(data.get("quarterLengthSeconds", 0)),
		int(data.get("overtimeLengthSeconds", 0)),
		parsed_tags
	)


func equals(other: LeaguePayload) -> bool:
	if other == null:
		return false
	if schema_version != other.schema_version \
		or home_franchise_id != other.home_franchise_id \
		or away_franchise_id != other.away_franchise_id \
		or quarter_length_seconds != other.quarter_length_seconds \
		or overtime_length_seconds != other.overtime_length_seconds \
		or tags.size() != other.tags.size():
		return false
	for i in range(tags.size()):
		if tags[i] != other.tags[i]:
			return false
	return true
