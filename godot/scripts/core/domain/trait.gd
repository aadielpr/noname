class_name Trait
extends RefCounted

const MAX_TRAITS_PER_PLAYER: int = 2

enum Id {
	FLOOR_GENERAL,
	SHOT_CREATOR,
	TWO_WAY_DISRUPTOR,
	GLASS_CLEANER,
	PAINT_ANCHOR,
	SHARPSHOOTER,
	RIM_FINISHER,
	CLUTCH,
	LOCKDOWN_DEFENDER,
	IRONMAN,
}


class Definition:
	extends RefCounted

	var id: Id
	var display_name: String
	var is_position_locked: bool
	var required_primary_position: PrimaryPosition.Position

	func _init(
		p_id: Id,
		p_display_name: String,
		p_is_position_locked: bool = false,
		p_required_primary_position: PrimaryPosition.Position = PrimaryPosition.Position.PG
	) -> void:
		id = p_id
		display_name = p_display_name
		is_position_locked = p_is_position_locked
		required_primary_position = p_required_primary_position


static func all() -> Array[Id]:
	return [
		Id.FLOOR_GENERAL,
		Id.SHOT_CREATOR,
		Id.TWO_WAY_DISRUPTOR,
		Id.GLASS_CLEANER,
		Id.PAINT_ANCHOR,
		Id.SHARPSHOOTER,
		Id.RIM_FINISHER,
		Id.CLUTCH,
		Id.LOCKDOWN_DEFENDER,
		Id.IRONMAN,
	]


static func get_definition(trait_id: Id) -> Definition:
	match trait_id:
		Id.FLOOR_GENERAL:
			return Definition.new(Id.FLOOR_GENERAL, "Floor General", true, PrimaryPosition.Position.PG)
		Id.SHOT_CREATOR:
			return Definition.new(Id.SHOT_CREATOR, "Shot Creator", true, PrimaryPosition.Position.SG)
		Id.TWO_WAY_DISRUPTOR:
			return Definition.new(Id.TWO_WAY_DISRUPTOR, "Two-Way Disruptor", true, PrimaryPosition.Position.SF)
		Id.GLASS_CLEANER:
			return Definition.new(Id.GLASS_CLEANER, "Glass Cleaner", true, PrimaryPosition.Position.PF)
		Id.PAINT_ANCHOR:
			return Definition.new(Id.PAINT_ANCHOR, "Paint Anchor", true, PrimaryPosition.Position.C)
		Id.SHARPSHOOTER:
			return Definition.new(Id.SHARPSHOOTER, "Sharpshooter")
		Id.RIM_FINISHER:
			return Definition.new(Id.RIM_FINISHER, "Rim Finisher")
		Id.CLUTCH:
			return Definition.new(Id.CLUTCH, "Clutch")
		Id.LOCKDOWN_DEFENDER:
			return Definition.new(Id.LOCKDOWN_DEFENDER, "Lockdown Defender")
		Id.IRONMAN:
			return Definition.new(Id.IRONMAN, "Ironman")
		_:
			push_error("Unknown Trait Id %d." % int(trait_id))
			return null


static func is_position_locked(trait_id: Id) -> bool:
	var def: Definition = get_definition(trait_id)
	return def != null and def.is_position_locked


static func meets_prerequisites(
	trait_id: Id,
	primary_position: PrimaryPosition.Position,
	attributes: PlayerAttributes
) -> bool:
	return validate_prerequisite_reason(trait_id, primary_position, attributes).is_empty()


static func validate_prerequisite_reason(
	trait_id: Id,
	primary_position: PrimaryPosition.Position,
	attributes: PlayerAttributes
) -> String:
	if attributes == null:
		return "Attributes cannot be null."
	var def: Definition = get_definition(trait_id)
	if def == null:
		return "Unknown Trait Id %d." % int(trait_id)
	if def.is_position_locked and primary_position != def.required_primary_position:
		return "Trait '%s' requires Primary Position %s (got %s); Secondary Positions do not qualify." % [
			def.display_name,
			PrimaryPosition.to_code(def.required_primary_position),
			PrimaryPosition.to_code(primary_position),
		]

	match trait_id:
		Id.FLOOR_GENERAL:
			if attributes.passing < 85 or attributes.offensive_iq < 80:
				return "Trait 'Floor General' requires Passing >= 85 and Offensive IQ >= 80."
		Id.SHOT_CREATOR:
			if attributes.mid_range < 85 or attributes.ball_handling < 80:
				return "Trait 'Shot Creator' requires Mid-Range >= 85 and Ball Handling >= 80."
		Id.TWO_WAY_DISRUPTOR:
			if attributes.perimeter_defense < 85 or attributes.defensive_iq < 80:
				return "Trait 'Two-Way Disruptor' requires Perimeter Defense >= 85 and Defensive IQ >= 80."
		Id.GLASS_CLEANER:
			if attributes.rebounding < 85 or attributes.strength < 80:
				return "Trait 'Glass Cleaner' requires Rebounding >= 85 and Strength >= 80."
		Id.PAINT_ANCHOR:
			if attributes.interior_defense < 85 or attributes.vertical < 78:
				return "Trait 'Paint Anchor' requires Interior Defense >= 85 and Vertical >= 78."
		Id.SHARPSHOOTER:
			if attributes.three_point < 85:
				return "Trait 'Sharpshooter' requires Three-Point >= 85."
		Id.RIM_FINISHER:
			if attributes.inside_finishing < 85 or attributes.vertical < 80:
				return "Trait 'Rim Finisher' requires Inside Finishing >= 85 and Vertical >= 80."
		Id.CLUTCH:
			var has_scoring: bool = (
				attributes.inside_finishing >= 82
				or attributes.mid_range >= 82
				or attributes.three_point >= 82
				or attributes.free_throw >= 82
			)
			if attributes.offensive_iq < 80 or not has_scoring:
				return "Trait 'Clutch' requires Offensive IQ >= 80 and at least one Scoring Attribute >= 82."
		Id.LOCKDOWN_DEFENDER:
			if attributes.perimeter_defense < 85 and attributes.interior_defense < 85:
				return "Trait 'Lockdown Defender' requires Perimeter Defense >= 85 or Interior Defense >= 85."
		Id.IRONMAN:
			if attributes.stamina < 85 or attributes.durability < 82:
				return "Trait 'Ironman' requires Stamina >= 85 and Durability >= 82."
	return ""


static func validate_player_traits(
	player_traits: Array[Id],
	primary_position: PrimaryPosition.Position,
	attributes: PlayerAttributes
) -> Array[Id]:
	var validated: Array[Id] = []
	var seen: Dictionary = {}
	for trait_id in player_traits:
		var def: Definition = get_definition(trait_id)
		if def == null:
			continue
		if seen.has(trait_id):
			push_error("Duplicate Trait '%s' is not allowed on a Player." % def.display_name)
			continue
		if validated.size() >= MAX_TRAITS_PER_PLAYER:
			push_error("Player cannot hold more than %d Traits." % MAX_TRAITS_PER_PLAYER)
			continue
		var reason: String = validate_prerequisite_reason(trait_id, primary_position, attributes)
		if not reason.is_empty():
			push_error(reason)
			continue
		seen[trait_id] = true
		validated.append(trait_id)
	return validated
