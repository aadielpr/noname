class_name DefensiveScheme
extends RefCounted

enum Scheme {
	BALANCED_MAN,
	DROP_COVERAGE,
	SWITCH_EVERYTHING,
	BLITZ_TRAP,
	PACK_THE_PAINT,
	ZONE_2_3,
}


static func all() -> Array[Scheme]:
	return [
		Scheme.BALANCED_MAN,
		Scheme.DROP_COVERAGE,
		Scheme.SWITCH_EVERYTHING,
		Scheme.BLITZ_TRAP,
		Scheme.PACK_THE_PAINT,
		Scheme.ZONE_2_3,
	]


static func config_key(scheme: Scheme) -> String:
	match scheme:
		Scheme.BALANCED_MAN:
			return "balanced_man"
		Scheme.DROP_COVERAGE:
			return "drop_coverage"
		Scheme.SWITCH_EVERYTHING:
			return "switch_everything"
		Scheme.BLITZ_TRAP:
			return "blitz_trap"
		Scheme.PACK_THE_PAINT:
			return "pack_the_paint"
		Scheme.ZONE_2_3:
			return "zone_2_3"
		_:
			push_error("Unknown DefensiveScheme %d." % int(scheme))
			return "balanced_man"


static func to_label(scheme: Scheme) -> String:
	match scheme:
		Scheme.BALANCED_MAN:
			return "Balanced Man-to-Man"
		Scheme.DROP_COVERAGE:
			return "Drop Coverage"
		Scheme.SWITCH_EVERYTHING:
			return "Switch Everything"
		Scheme.BLITZ_TRAP:
			return "Blitz / Trap"
		Scheme.PACK_THE_PAINT:
			return "Pack the Paint"
		Scheme.ZONE_2_3:
			return "2-3 Zone"
		_:
			return "Balanced Man-to-Man"
