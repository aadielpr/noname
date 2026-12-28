class_name OffensiveScheme
extends RefCounted

enum Scheme {
	BALANCED,
	PACE_AND_SPACE,
	PICK_AND_ROLL,
	MOTION,
	PAINT_POST,
	ISO_STAR,
}


static func all() -> Array[Scheme]:
	return [
		Scheme.BALANCED,
		Scheme.PACE_AND_SPACE,
		Scheme.PICK_AND_ROLL,
		Scheme.MOTION,
		Scheme.PAINT_POST,
		Scheme.ISO_STAR,
	]


static func config_key(scheme: Scheme) -> String:
	match scheme:
		Scheme.BALANCED:
			return "balanced"
		Scheme.PACE_AND_SPACE:
			return "pace_and_space"
		Scheme.PICK_AND_ROLL:
			return "pick_and_roll"
		Scheme.MOTION:
			return "motion"
		Scheme.PAINT_POST:
			return "paint_post"
		Scheme.ISO_STAR:
			return "iso_star"
		_:
			push_error("Unknown OffensiveScheme %d." % int(scheme))
			return "balanced"


static func to_label(scheme: Scheme) -> String:
	match scheme:
		Scheme.BALANCED:
			return "Balanced"
		Scheme.PACE_AND_SPACE:
			return "Pace & Space"
		Scheme.PICK_AND_ROLL:
			return "Pick & Roll Heavy"
		Scheme.MOTION:
			return "Motion"
		Scheme.PAINT_POST:
			return "Paint / Post Attack"
		Scheme.ISO_STAR:
			return "Iso / Star-Heavy"
		_:
			return "Balanced"
