class_name ShotZone
extends RefCounted

enum Zone {
	AT_RIM,
	SHORT_MID,
	LONG_MID,
	CORNER_3,
	ABOVE_BREAK_3,
}


static func all() -> Array[Zone]:
	return [
		Zone.AT_RIM,
		Zone.SHORT_MID,
		Zone.LONG_MID,
		Zone.CORNER_3,
		Zone.ABOVE_BREAK_3,
	]


static func config_key(zone: Zone) -> String:
	match zone:
		Zone.AT_RIM:
			return "at_rim"
		Zone.SHORT_MID:
			return "short_mid"
		Zone.LONG_MID:
			return "long_mid"
		Zone.CORNER_3:
			return "corner_3"
		Zone.ABOVE_BREAK_3:
			return "above_break_3"
		_:
			push_error("Unknown ShotZone %d." % int(zone))
			return "at_rim"


static func to_label(zone: Zone) -> String:
	match zone:
		Zone.AT_RIM:
			return "At Rim"
		Zone.SHORT_MID:
			return "Short Mid"
		Zone.LONG_MID:
			return "Long Mid"
		Zone.CORNER_3:
			return "Corner 3"
		Zone.ABOVE_BREAK_3:
			return "Above-the-Break 3"
		_:
			return "At Rim"


static func is_three_pointer(zone: Zone) -> bool:
	return zone == Zone.CORNER_3 or zone == Zone.ABOVE_BREAK_3


static func is_interior(zone: Zone) -> bool:
	return zone == Zone.AT_RIM or zone == Zone.SHORT_MID


static func is_perimeter(zone: Zone) -> bool:
	return zone == Zone.LONG_MID or zone == Zone.CORNER_3 or zone == Zone.ABOVE_BREAK_3
