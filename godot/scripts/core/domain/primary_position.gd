class_name PrimaryPosition
extends RefCounted

enum Position {
	PG,
	SG,
	SF,
	PF,
	C,
}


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
