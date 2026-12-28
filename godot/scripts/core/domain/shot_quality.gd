class_name ShotQuality
extends RefCounted

enum Tier {
	VERY_TIGHT,
	TIGHT,
	OPEN,
	WIDE_OPEN,
}


static func all() -> Array[Tier]:
	return [
		Tier.VERY_TIGHT,
		Tier.TIGHT,
		Tier.OPEN,
		Tier.WIDE_OPEN,
	]


static func config_key(tier: Tier) -> String:
	match tier:
		Tier.VERY_TIGHT:
			return "very_tight_delta_z"
		Tier.TIGHT:
			return "tight_delta_z"
		Tier.OPEN:
			return "open_delta_z"
		Tier.WIDE_OPEN:
			return "wide_open_delta_z"
		_:
			push_error("Unknown ShotQuality tier %d." % int(tier))
			return "tight_delta_z"


static func to_label(tier: Tier) -> String:
	match tier:
		Tier.VERY_TIGHT:
			return "Very Tight"
		Tier.TIGHT:
			return "Tight"
		Tier.OPEN:
			return "Open"
		Tier.WIDE_OPEN:
			return "Wide Open"
		_:
			return "Tight"


static func is_contested(tier: Tier) -> bool:
	return tier == Tier.VERY_TIGHT or tier == Tier.TIGHT


static func is_open(tier: Tier) -> bool:
	return tier == Tier.OPEN or tier == Tier.WIDE_OPEN
