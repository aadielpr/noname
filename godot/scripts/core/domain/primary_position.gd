class_name PrimaryPosition
extends RefCounted

enum Position {
	PG,
	SG,
	SF,
	PF,
	C,
}


static func all() -> Array[Position]:
	return [
		Position.PG,
		Position.SG,
		Position.SF,
		Position.PF,
		Position.C,
	]


static func to_code(pos: Position) -> String:
	match pos:
		Position.PG:
			return "PG"
		Position.SG:
			return "SG"
		Position.SF:
			return "SF"
		Position.PF:
			return "PF"
		Position.C:
			return "C"
		_:
			return "PG"


static func from_code(code: String) -> Position:
	match code.strip_edges().to_upper():
		"PG":
			return Position.PG
		"SG":
			return Position.SG
		"SF":
			return Position.SF
		"PF":
			return Position.PF
		"C":
			return Position.C
		_:
			push_error("Unknown position code '%s'." % code)
			return Position.PG


static func are_adjacent(a: Position, b: Position) -> bool:
	return absi(int(a) - int(b)) == 1


static func slot_position(slot_index: int) -> Position:
	match slot_index:
		0:
			return Position.PG
		1:
			return Position.SG
		2:
			return Position.SF
		3:
			return Position.PF
		4:
			return Position.C
		_:
			push_error("Invalid Lineup slot index %d (expected 0..4)." % slot_index)
			return Position.PG


static func default_height_inches(pos: Position) -> int:
	match pos:
		Position.PG:
			return 75
		Position.SG:
			return 77
		Position.SF:
			return 79
		Position.PF:
			return 81
		Position.C:
			return 83
		_:
			return 79


static func default_weight_lbs(pos: Position) -> int:
	match pos:
		Position.PG:
			return 195
		Position.SG:
			return 210
		Position.SF:
			return 222
		Position.PF:
			return 238
		Position.C:
			return 252
		_:
			return 222
