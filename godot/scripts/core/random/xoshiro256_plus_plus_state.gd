class_name Xoshiro256PlusPlusState
extends RefCounted

var s0: int
var s1: int
var s2: int
var s3: int


func _init(p_s0: int = 0, p_s1: int = 0, p_s2: int = 0, p_s3: int = 0) -> void:
	s0 = p_s0
	s1 = p_s1
	s2 = p_s2
	s3 = p_s3


func is_zero() -> bool:
	return (s0 | s1 | s2 | s3) == 0


func equals(other: Xoshiro256PlusPlusState) -> bool:
	if other == null:
		return false
	return s0 == other.s0 and s1 == other.s1 and s2 == other.s2 and s3 == other.s3


func to_hex_string() -> String:
	return "%s-%s-%s-%s" % [
		format_u64_hex(s0),
		format_u64_hex(s1),
		format_u64_hex(s2),
		format_u64_hex(s3),
	]


func _to_string() -> String:
	return to_hex_string()


static func format_u64_hex(x: int) -> String:
	var hi: int = ((x >> 32) & 0xFFFFFFFF)
	var lo: int = (x & 0xFFFFFFFF)
	return "%08X%08X" % [hi, lo]


static func parse_u64_hex(segment: String) -> Dictionary:
	var trimmed: String = segment.strip_edges()
	if trimmed.is_empty() or trimmed.length() > 16:
		return {"ok": false, "value": 0, "error": "Hex segment must be 1 to 16 chars."}
	for i in range(trimmed.length()):
		var ch: String = trimmed.substr(i, 1).to_upper()
		if "0123456789ABCDEF".find(ch) == -1:
			return {"ok": false, "value": 0, "error": "Invalid hex char '%s'." % ch}
	var padded: String = trimmed.lpad(16, "0")
	var hi: int = ("0x" + padded.substr(0, 8)).hex_to_int()
	var lo: int = ("0x" + padded.substr(8, 8)).hex_to_int()
	return {"ok": true, "value": (hi << 32) | (lo & 0xFFFFFFFF), "error": ""}


static func parse(serialized: String) -> Xoshiro256PlusPlusState:
	if serialized.strip_edges().is_empty():
		push_error("Serialized xoshiro256++ state cannot be empty.")
		return null
	var parts: PackedStringArray = serialized.split("-")
	if parts.size() != 4:
		push_error("Expected 4 hex segments separated by '-', got %d." % parts.size())
		return null
	var values: Array[int] = []
	for i in range(4):
		var parsed: Dictionary = parse_u64_hex(parts[i])
		if not parsed["ok"]:
			push_error("Invalid xoshiro256++ segment %d: %s" % [i, parsed["error"]])
			return null
		values.append(parsed["value"])
	return Xoshiro256PlusPlusState.new(values[0], values[1], values[2], values[3])
