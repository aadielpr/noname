class_name Player
extends RefCounted

const MIN_HEIGHT_INCHES: int = 66
const MAX_HEIGHT_INCHES: int = 90
const MIN_WEIGHT_LBS: int = 140
const MAX_WEIGHT_LBS: int = 360
const MIN_AGE: int = 18
const MAX_AGE: int = 45
const DEFAULT_AGE: int = 25
const MAX_SECONDARY_POSITIONS: int = 4

var id: String
var player_name: String
var jersey_number: int
var primary_position: PrimaryPosition.Position
var attributes: PlayerAttributes
var height_inches: int
var weight_lbs: int
var age: int
var secondary_positions: Array[PrimaryPosition.Position] = []
var playstyle: Playstyle.Style
var traits: Array[Trait.Id] = []
var injury_status: InjuryStatus.Status
var play_hurt: bool

var overall: int:
	get:
		return PlayerAttributes.calculate_overall(primary_position, attributes)


func _init(
	p_id: String,
	p_name: String,
	p_jersey_number: int,
	p_primary_position: PrimaryPosition.Position,
	p_attributes: PlayerAttributes,
	p_height_inches: int = -1,
	p_weight_lbs: int = -1,
	p_age: int = DEFAULT_AGE,
	p_secondary_positions: Array[PrimaryPosition.Position] = [],
	p_playstyle: int = -1,
	p_traits: Array[Trait.Id] = [],
	p_injury_status: InjuryStatus.Status = InjuryStatus.Status.HEALTHY,
	p_play_hurt: bool = false
) -> void:
	if p_id.strip_edges().is_empty():
		push_error("Player id cannot be empty.")
	if p_name.strip_edges().is_empty():
		push_error("Player name cannot be empty.")
	if p_jersey_number < 0 or p_jersey_number > 99:
		push_error("Jersey number must be between 0 and 99 (got %d)." % p_jersey_number)
	if p_attributes == null:
		push_error("Player attributes cannot be null.")

	id = p_id
	player_name = p_name
	jersey_number = p_jersey_number
	primary_position = p_primary_position
	attributes = p_attributes

	var resolved_height: int = PrimaryPosition.default_height_inches(p_primary_position) if p_height_inches == -1 else p_height_inches
	if resolved_height < MIN_HEIGHT_INCHES or resolved_height > MAX_HEIGHT_INCHES:
		push_error("Player height_inches must be between %d and %d (got %d)." % [MIN_HEIGHT_INCHES, MAX_HEIGHT_INCHES, resolved_height])
		resolved_height = clampi(resolved_height, MIN_HEIGHT_INCHES, MAX_HEIGHT_INCHES)
	height_inches = resolved_height

	var resolved_weight: int = PrimaryPosition.default_weight_lbs(p_primary_position) if p_weight_lbs == -1 else p_weight_lbs
	if resolved_weight < MIN_WEIGHT_LBS or resolved_weight > MAX_WEIGHT_LBS:
		push_error("Player weight_lbs must be between %d and %d (got %d)." % [MIN_WEIGHT_LBS, MAX_WEIGHT_LBS, resolved_weight])
		resolved_weight = clampi(resolved_weight, MIN_WEIGHT_LBS, MAX_WEIGHT_LBS)
	weight_lbs = resolved_weight

	if p_age < MIN_AGE or p_age > MAX_AGE:
		push_error("Player age must be between %d and %d (got %d)." % [MIN_AGE, MAX_AGE, p_age])
	age = clampi(p_age, MIN_AGE, MAX_AGE)

	secondary_positions = _validate_secondary_positions(p_secondary_positions, p_primary_position)

	if p_playstyle == -1:
		playstyle = Playstyle.default_for_position(p_primary_position)
	elif Playstyle.is_valid_for_position(p_playstyle as Playstyle.Style, p_primary_position):
		playstyle = p_playstyle as Playstyle.Style
	else:
		push_error("Playstyle %d does not match Primary Position %s; using default." % [p_playstyle, PrimaryPosition.to_code(p_primary_position)])
		playstyle = Playstyle.default_for_position(p_primary_position)

	if p_attributes != null and not p_traits.is_empty():
		traits = Trait.validate_player_traits(p_traits, p_primary_position, p_attributes)
	else:
		traits = []

	injury_status = p_injury_status
	if p_play_hurt and p_injury_status != InjuryStatus.Status.DAY_TO_DAY:
		push_error("play_hurt can only be true when Injury Status is Day-to-Day (got %s)." % InjuryStatus.to_label(p_injury_status))
		play_hurt = false
	else:
		play_hurt = p_play_hurt


func has_secondary_position(pos: PrimaryPosition.Position) -> bool:
	return secondary_positions.has(pos)


func has_trait(trait_id: Trait.Id) -> bool:
	return traits.has(trait_id)


func is_out() -> bool:
	return injury_status == InjuryStatus.Status.OUT


func is_playing_hurt() -> bool:
	return injury_status == InjuryStatus.Status.DAY_TO_DAY and play_hurt


static func _validate_secondary_positions(
	positions: Array[PrimaryPosition.Position],
	p_primary_position: PrimaryPosition.Position
) -> Array[PrimaryPosition.Position]:
	var result: Array[PrimaryPosition.Position] = []
	var seen: Dictionary = {}
	for pos in positions:
		if pos == p_primary_position:
			push_error("Secondary Position cannot equal Primary Position %s." % PrimaryPosition.to_code(p_primary_position))
			continue
		if seen.has(pos):
			push_error("Duplicate Secondary Position %s is not allowed." % PrimaryPosition.to_code(pos))
			continue
		if result.size() >= MAX_SECONDARY_POSITIONS:
			push_error("Player cannot have more than %d Secondary Positions." % MAX_SECONDARY_POSITIONS)
			continue
		seen[pos] = true
		result.append(pos)
	return result
