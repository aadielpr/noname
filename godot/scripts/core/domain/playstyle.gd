class_name Playstyle
extends RefCounted

enum Style {
	# PG (3)
	PLAYMAKER,
	SCORING_GUARD,
	ATHLETIC_GUARD,
	# SG (3)
	PERIMETER_SHOOTER,
	SLASHER,
	TWO_WAY_GUARD,
	# SF (3)
	THREE_AND_D_WING,
	POINT_FORWARD,
	SLASHING_WING,
	# PF (3)
	STRETCH_FOUR,
	POWER_SLASHER,
	DEFENSIVE_FOUR,
	# C (3)
	RIM_PROTECTOR,
	POST_SCORER,
	STRETCH_FIVE,
}


class Definition:
	extends RefCounted

	var style: Style
	var display_name: String
	var primary_position: PrimaryPosition.Position
	var baseline_attributes: Dictionary
	var attribute_caps: Dictionary
	var min_height_inches: int
	var max_height_inches: int
	var min_weight_lbs: int
	var max_weight_lbs: int
	var affinity_traits: Array[Trait.Id]

	func _init(
		p_style: Style,
		p_display_name: String,
		p_primary_position: PrimaryPosition.Position,
		p_baseline_attributes: Dictionary,
		p_attribute_caps: Dictionary,
		p_min_height_inches: int,
		p_max_height_inches: int,
		p_min_weight_lbs: int,
		p_max_weight_lbs: int,
		p_affinity_traits: Array[Trait.Id]
	) -> void:
		style = p_style
		display_name = p_display_name
		primary_position = p_primary_position
		baseline_attributes = p_baseline_attributes
		attribute_caps = p_attribute_caps
		min_height_inches = p_min_height_inches
		max_height_inches = p_max_height_inches
		min_weight_lbs = p_min_weight_lbs
		max_weight_lbs = p_max_weight_lbs
		affinity_traits = p_affinity_traits


static var _registry: Dictionary = {}


static func all() -> Array[Style]:
	return [
		Style.PLAYMAKER,
		Style.SCORING_GUARD,
		Style.ATHLETIC_GUARD,
		Style.PERIMETER_SHOOTER,
		Style.SLASHER,
		Style.TWO_WAY_GUARD,
		Style.THREE_AND_D_WING,
		Style.POINT_FORWARD,
		Style.SLASHING_WING,
		Style.STRETCH_FOUR,
		Style.POWER_SLASHER,
		Style.DEFENSIVE_FOUR,
		Style.RIM_PROTECTOR,
		Style.POST_SCORER,
		Style.STRETCH_FIVE,
	]


static func get_definition(style: Style) -> Definition:
	_ensure_registry()
	if not _registry.has(style):
		push_error("Unknown Playstyle %d." % int(style))
		return null
	return _registry[style] as Definition


static func get_for_position(pos: PrimaryPosition.Position) -> Array[Style]:
	match pos:
		PrimaryPosition.Position.PG:
			return [Style.PLAYMAKER, Style.SCORING_GUARD, Style.ATHLETIC_GUARD]
		PrimaryPosition.Position.SG:
			return [Style.PERIMETER_SHOOTER, Style.SLASHER, Style.TWO_WAY_GUARD]
		PrimaryPosition.Position.SF:
			return [Style.THREE_AND_D_WING, Style.POINT_FORWARD, Style.SLASHING_WING]
		PrimaryPosition.Position.PF:
			return [Style.STRETCH_FOUR, Style.POWER_SLASHER, Style.DEFENSIVE_FOUR]
		PrimaryPosition.Position.C:
			return [Style.RIM_PROTECTOR, Style.POST_SCORER, Style.STRETCH_FIVE]
		_:
			return [Style.POINT_FORWARD]


static func default_for_position(pos: PrimaryPosition.Position) -> Style:
	return get_for_position(pos)[0]


static func is_valid_for_position(style: Style, pos: PrimaryPosition.Position) -> bool:
	var def: Definition = get_definition(style)
	return def != null and def.primary_position == pos


static func to_display_name(style: Style) -> String:
	var def: Definition = get_definition(style)
	return def.display_name if def != null else ""


static func _make_profile(
	ins: int, mid: int, tp: int, ft: int,
	bh: int, pas: int, oiq: int,
	pd: int, idf: int, reb: int, diq: int,
	spd: int, strg: int, vert: int, stam: int, dur: int
) -> Dictionary:
	return {
		"inside_finishing": ins,
		"mid_range": mid,
		"three_point": tp,
		"free_throw": ft,
		"ball_handling": bh,
		"passing": pas,
		"offensive_iq": oiq,
		"perimeter_defense": pd,
		"interior_defense": idf,
		"rebounding": reb,
		"defensive_iq": diq,
		"speed": spd,
		"strength": strg,
		"vertical": vert,
		"stamina": stam,
		"durability": dur,
	}


static func _ensure_registry() -> void:
	if not _registry.is_empty():
		return

	# PG Playstyles
	_registry[Style.PLAYMAKER] = Definition.new(
		Style.PLAYMAKER, "Playmaker", PrimaryPosition.Position.PG,
		_make_profile(66, 70, 72, 78, 80, 84, 82, 70, 48, 52, 72, 78, 56, 68, 76, 74),
		_make_profile(82, 86, 88, 92, 95, 98, 96, 84, 65, 68, 86, 91, 72, 82, 90, 88),
		72, 77, 175, 205,
		[Trait.Id.FLOOR_GENERAL]
	)
	_registry[Style.SCORING_GUARD] = Definition.new(
		Style.SCORING_GUARD, "Scoring Guard", PrimaryPosition.Position.PG,
		_make_profile(72, 78, 80, 82, 80, 74, 76, 68, 46, 50, 68, 78, 58, 72, 76, 74),
		_make_profile(88, 93, 96, 95, 94, 88, 92, 82, 62, 66, 82, 91, 74, 85, 90, 88),
		72, 77, 178, 208,
		[Trait.Id.SHARPSHOOTER, Trait.Id.CLUTCH]
	)
	_registry[Style.ATHLETIC_GUARD] = Definition.new(
		Style.ATHLETIC_GUARD, "Athletic Guard", PrimaryPosition.Position.PG,
		_make_profile(78, 66, 66, 72, 78, 74, 72, 74, 52, 58, 70, 84, 66, 84, 80, 76),
		_make_profile(94, 82, 82, 86, 92, 89, 88, 90, 70, 75, 86, 97, 82, 97, 94, 90),
		73, 78, 182, 212,
		[Trait.Id.RIM_FINISHER, Trait.Id.LOCKDOWN_DEFENDER]
	)

	# SG Playstyles
	_registry[Style.PERIMETER_SHOOTER] = Definition.new(
		Style.PERIMETER_SHOOTER, "Perimeter Shooter", PrimaryPosition.Position.SG,
		_make_profile(68, 76, 84, 84, 72, 68, 76, 70, 50, 54, 72, 74, 60, 68, 76, 74),
		_make_profile(84, 92, 98, 96, 86, 83, 91, 84, 66, 70, 85, 88, 76, 82, 90, 88),
		75, 79, 190, 218,
		[Trait.Id.SHARPSHOOTER, Trait.Id.SHOT_CREATOR]
	)
	_registry[Style.SLASHER] = Definition.new(
		Style.SLASHER, "Slasher", PrimaryPosition.Position.SG,
		_make_profile(82, 72, 68, 74, 76, 66, 72, 72, 54, 58, 70, 82, 68, 82, 78, 76),
		_make_profile(96, 88, 84, 88, 90, 82, 88, 87, 70, 74, 84, 95, 84, 96, 92, 90),
		75, 80, 195, 224,
		[Trait.Id.RIM_FINISHER, Trait.Id.SHOT_CREATOR]
	)
	_registry[Style.TWO_WAY_GUARD] = Definition.new(
		Style.TWO_WAY_GUARD, "Two-Way Guard", PrimaryPosition.Position.SG,
		_make_profile(72, 74, 74, 76, 74, 70, 72, 82, 58, 60, 80, 78, 70, 74, 80, 78),
		_make_profile(88, 90, 89, 89, 89, 85, 88, 96, 74, 76, 94, 92, 86, 88, 94, 92),
		75, 80, 198, 225,
		[Trait.Id.LOCKDOWN_DEFENDER, Trait.Id.IRONMAN]
	)

	# SF Playstyles
	_registry[Style.THREE_AND_D_WING] = Definition.new(
		Style.THREE_AND_D_WING, "3-and-D Wing", PrimaryPosition.Position.SF,
		_make_profile(70, 68, 78, 76, 66, 64, 70, 80, 64, 66, 80, 74, 72, 72, 78, 78),
		_make_profile(86, 84, 93, 90, 80, 80, 86, 95, 82, 82, 94, 88, 86, 86, 92, 92),
		77, 81, 205, 234,
		[Trait.Id.TWO_WAY_DISRUPTOR, Trait.Id.SHARPSHOOTER]
	)
	_registry[Style.POINT_FORWARD] = Definition.new(
		Style.POINT_FORWARD, "Point Forward", PrimaryPosition.Position.SF,
		_make_profile(74, 74, 72, 76, 78, 80, 78, 72, 62, 68, 74, 74, 72, 72, 76, 74),
		_make_profile(90, 90, 88, 90, 93, 94, 93, 88, 78, 84, 89, 88, 86, 86, 90, 88),
		78, 82, 210, 240,
		[Trait.Id.CLUTCH, Trait.Id.TWO_WAY_DISRUPTOR]
	)
	_registry[Style.SLASHING_WING] = Definition.new(
		Style.SLASHING_WING, "Slashing Wing", PrimaryPosition.Position.SF,
		_make_profile(82, 70, 66, 72, 72, 64, 72, 74, 64, 68, 72, 80, 76, 82, 78, 76),
		_make_profile(96, 86, 82, 86, 88, 80, 88, 90, 80, 84, 88, 94, 90, 96, 92, 90),
		77, 82, 210, 238,
		[Trait.Id.RIM_FINISHER, Trait.Id.IRONMAN]
	)

	# PF Playstyles
	_registry[Style.STRETCH_FOUR] = Definition.new(
		Style.STRETCH_FOUR, "Stretch Four", PrimaryPosition.Position.PF,
		_make_profile(72, 74, 80, 78, 62, 64, 72, 66, 70, 74, 72, 68, 74, 70, 74, 74),
		_make_profile(88, 90, 94, 91, 76, 80, 88, 82, 85, 89, 88, 82, 88, 84, 88, 88),
		79, 83, 218, 248,
		[Trait.Id.SHARPSHOOTER]
	)
	_registry[Style.POWER_SLASHER] = Definition.new(
		Style.POWER_SLASHER, "Power Slasher", PrimaryPosition.Position.PF,
		_make_profile(84, 68, 60, 68, 64, 62, 70, 66, 74, 80, 72, 74, 82, 80, 78, 76),
		_make_profile(97, 84, 78, 82, 80, 78, 86, 82, 89, 94, 88, 88, 96, 94, 92, 90),
		79, 83, 226, 258,
		[Trait.Id.RIM_FINISHER, Trait.Id.GLASS_CLEANER]
	)
	_registry[Style.DEFENSIVE_FOUR] = Definition.new(
		Style.DEFENSIVE_FOUR, "Defensive Four", PrimaryPosition.Position.PF,
		_make_profile(72, 64, 64, 68, 56, 60, 68, 76, 80, 82, 80, 72, 82, 76, 78, 78),
		_make_profile(88, 80, 82, 82, 72, 76, 84, 91, 94, 96, 94, 86, 96, 90, 92, 92),
		79, 83, 224, 256,
		[Trait.Id.GLASS_CLEANER, Trait.Id.LOCKDOWN_DEFENDER]
	)

	# C Playstyles
	_registry[Style.RIM_PROTECTOR] = Definition.new(
		Style.RIM_PROTECTOR, "Rim Protector", PrimaryPosition.Position.C,
		_make_profile(76, 56, 48, 62, 48, 56, 64, 58, 86, 84, 80, 62, 82, 80, 74, 76),
		_make_profile(91, 72, 68, 78, 64, 72, 82, 74, 98, 97, 94, 78, 96, 94, 90, 92),
		82, 87, 236, 275,
		[Trait.Id.PAINT_ANCHOR, Trait.Id.LOCKDOWN_DEFENDER]
	)
	_registry[Style.POST_SCORER] = Definition.new(
		Style.POST_SCORER, "Post Scorer", PrimaryPosition.Position.C,
		_make_profile(84, 74, 58, 72, 56, 66, 76, 54, 76, 82, 72, 58, 86, 74, 74, 76),
		_make_profile(98, 90, 76, 86, 74, 84, 92, 70, 91, 95, 88, 74, 98, 89, 90, 90),
		82, 86, 245, 285,
		[Trait.Id.RIM_FINISHER, Trait.Id.PAINT_ANCHOR]
	)
	_registry[Style.STRETCH_FIVE] = Definition.new(
		Style.STRETCH_FIVE, "Stretch Five", PrimaryPosition.Position.C,
		_make_profile(74, 74, 78, 78, 58, 68, 74, 60, 74, 78, 74, 64, 78, 72, 74, 74),
		_make_profile(90, 90, 93, 92, 74, 86, 90, 76, 90, 92, 90, 80, 92, 88, 90, 90),
		82, 86, 232, 268,
		[Trait.Id.SHARPSHOOTER, Trait.Id.PAINT_ANCHOR]
	)
