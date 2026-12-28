class_name PlayerAttributes
extends RefCounted

const MIN_RATING: int = 1
const MAX_RATING: int = 99
const NEUTRAL_RATING: int = 72

const ALL_KEYS: PackedStringArray = [
	"inside_finishing",
	"mid_range",
	"three_point",
	"free_throw",
	"ball_handling",
	"passing",
	"offensive_iq",
	"perimeter_defense",
	"interior_defense",
	"rebounding",
	"defensive_iq",
	"speed",
	"strength",
	"vertical",
	"stamina",
	"durability",
]

# Weights sum strictly to 1.00 for every Primary Position.
const OVERALL_WEIGHTS: Dictionary = {
	PrimaryPosition.Position.PG: {
		"inside_finishing": 0.06,
		"mid_range": 0.06,
		"three_point": 0.10,
		"free_throw": 0.05,
		"ball_handling": 0.14,
		"passing": 0.14,
		"offensive_iq": 0.10,
		"perimeter_defense": 0.08,
		"interior_defense": 0.02,
		"rebounding": 0.02,
		"defensive_iq": 0.05,
		"speed": 0.08,
		"strength": 0.02,
		"vertical": 0.03,
		"stamina": 0.03,
		"durability": 0.02,
	},
	PrimaryPosition.Position.SG: {
		"inside_finishing": 0.08,
		"mid_range": 0.09,
		"three_point": 0.12,
		"free_throw": 0.06,
		"ball_handling": 0.09,
		"passing": 0.06,
		"offensive_iq": 0.08,
		"perimeter_defense": 0.10,
		"interior_defense": 0.02,
		"rebounding": 0.03,
		"defensive_iq": 0.06,
		"speed": 0.07,
		"strength": 0.03,
		"vertical": 0.05,
		"stamina": 0.04,
		"durability": 0.02,
	},
	PrimaryPosition.Position.SF: {
		"inside_finishing": 0.08,
		"mid_range": 0.07,
		"three_point": 0.10,
		"free_throw": 0.04,
		"ball_handling": 0.06,
		"passing": 0.06,
		"offensive_iq": 0.07,
		"perimeter_defense": 0.11,
		"interior_defense": 0.05,
		"rebounding": 0.06,
		"defensive_iq": 0.08,
		"speed": 0.06,
		"strength": 0.05,
		"vertical": 0.05,
		"stamina": 0.04,
		"durability": 0.02,
	},
	PrimaryPosition.Position.PF: {
		"inside_finishing": 0.10,
		"mid_range": 0.06,
		"three_point": 0.06,
		"free_throw": 0.03,
		"ball_handling": 0.03,
		"passing": 0.04,
		"offensive_iq": 0.06,
		"perimeter_defense": 0.05,
		"interior_defense": 0.11,
		"rebounding": 0.13,
		"defensive_iq": 0.08,
		"speed": 0.04,
		"strength": 0.09,
		"vertical": 0.06,
		"stamina": 0.04,
		"durability": 0.02,
	},
	PrimaryPosition.Position.C: {
		"inside_finishing": 0.12,
		"mid_range": 0.04,
		"three_point": 0.03,
		"free_throw": 0.03,
		"ball_handling": 0.02,
		"passing": 0.04,
		"offensive_iq": 0.05,
		"perimeter_defense": 0.02,
		"interior_defense": 0.15,
		"rebounding": 0.16,
		"defensive_iq": 0.08,
		"speed": 0.03,
		"strength": 0.10,
		"vertical": 0.07,
		"stamina": 0.04,
		"durability": 0.02,
	},
}

# Scoring (4)
var inside_finishing: int
var mid_range: int
var three_point: int
var free_throw: int

# Playmaking (3)
var ball_handling: int
var passing: int
var offensive_iq: int

# Defense & Boards (4)
var perimeter_defense: int
var interior_defense: int
var rebounding: int
var defensive_iq: int

# Physical (5)
var speed: int
var strength: int
var vertical: int
var stamina: int
var durability: int


func _init(
	p_inside_finishing: int = NEUTRAL_RATING,
	p_mid_range: int = NEUTRAL_RATING,
	p_three_point: int = NEUTRAL_RATING,
	p_free_throw: int = NEUTRAL_RATING,
	p_ball_handling: int = NEUTRAL_RATING,
	p_passing: int = NEUTRAL_RATING,
	p_offensive_iq: int = NEUTRAL_RATING,
	p_perimeter_defense: int = NEUTRAL_RATING,
	p_interior_defense: int = NEUTRAL_RATING,
	p_rebounding: int = NEUTRAL_RATING,
	p_defensive_iq: int = NEUTRAL_RATING,
	p_speed: int = NEUTRAL_RATING,
	p_strength: int = NEUTRAL_RATING,
	p_vertical: int = NEUTRAL_RATING,
	p_stamina: int = NEUTRAL_RATING,
	p_durability: int = NEUTRAL_RATING
) -> void:
	inside_finishing = _validate(p_inside_finishing, "inside_finishing")
	mid_range = _validate(p_mid_range, "mid_range")
	three_point = _validate(p_three_point, "three_point")
	free_throw = _validate(p_free_throw, "free_throw")
	ball_handling = _validate(p_ball_handling, "ball_handling")
	passing = _validate(p_passing, "passing")
	offensive_iq = _validate(p_offensive_iq, "offensive_iq")
	perimeter_defense = _validate(p_perimeter_defense, "perimeter_defense")
	interior_defense = _validate(p_interior_defense, "interior_defense")
	rebounding = _validate(p_rebounding, "rebounding")
	defensive_iq = _validate(p_defensive_iq, "defensive_iq")
	speed = _validate(p_speed, "speed")
	strength = _validate(p_strength, "strength")
	vertical = _validate(p_vertical, "vertical")
	stamina = _validate(p_stamina, "stamina")
	durability = _validate(p_durability, "durability")


static func neutral_mirror_72() -> PlayerAttributes:
	return PlayerAttributes.new()


static func from_dict(data: Dictionary) -> PlayerAttributes:
	return PlayerAttributes.new(
		int(data.get("inside_finishing", NEUTRAL_RATING)),
		int(data.get("mid_range", NEUTRAL_RATING)),
		int(data.get("three_point", NEUTRAL_RATING)),
		int(data.get("free_throw", NEUTRAL_RATING)),
		int(data.get("ball_handling", NEUTRAL_RATING)),
		int(data.get("passing", NEUTRAL_RATING)),
		int(data.get("offensive_iq", NEUTRAL_RATING)),
		int(data.get("perimeter_defense", NEUTRAL_RATING)),
		int(data.get("interior_defense", NEUTRAL_RATING)),
		int(data.get("rebounding", NEUTRAL_RATING)),
		int(data.get("defensive_iq", NEUTRAL_RATING)),
		int(data.get("speed", NEUTRAL_RATING)),
		int(data.get("strength", NEUTRAL_RATING)),
		int(data.get("vertical", NEUTRAL_RATING)),
		int(data.get("stamina", NEUTRAL_RATING)),
		int(data.get("durability", NEUTRAL_RATING))
	)


func to_dict() -> Dictionary:
	return {
		"inside_finishing": inside_finishing,
		"mid_range": mid_range,
		"three_point": three_point,
		"free_throw": free_throw,
		"ball_handling": ball_handling,
		"passing": passing,
		"offensive_iq": offensive_iq,
		"perimeter_defense": perimeter_defense,
		"interior_defense": interior_defense,
		"rebounding": rebounding,
		"defensive_iq": defensive_iq,
		"speed": speed,
		"strength": strength,
		"vertical": vertical,
		"stamina": stamina,
		"durability": durability,
	}


func get_by_key(key: String) -> int:
	match key:
		"inside_finishing":
			return inside_finishing
		"mid_range":
			return mid_range
		"three_point":
			return three_point
		"free_throw":
			return free_throw
		"ball_handling":
			return ball_handling
		"passing":
			return passing
		"offensive_iq":
			return offensive_iq
		"perimeter_defense":
			return perimeter_defense
		"interior_defense":
			return interior_defense
		"rebounding":
			return rebounding
		"defensive_iq":
			return defensive_iq
		"speed":
			return speed
		"strength":
			return strength
		"vertical":
			return vertical
		"stamina":
			return stamina
		"durability":
			return durability
		_:
			push_error("Unknown PlayerAttributes key '%s'." % key)
			return NEUTRAL_RATING


static func calculate_overall(primary_position: PrimaryPosition.Position, attributes: PlayerAttributes) -> int:
	if attributes == null:
		push_error("PlayerAttributes cannot be null when calculating Overall.")
		return NEUTRAL_RATING
	var weights: Dictionary = OVERALL_WEIGHTS.get(primary_position, OVERALL_WEIGHTS[PrimaryPosition.Position.SF])
	var total: float = 0.0
	for key in ALL_KEYS:
		total += float(attributes.get_by_key(key)) * float(weights[key])
	return clampi(int(roundf(total)), MIN_RATING, MAX_RATING)


static func _validate(value: int, param_name: String) -> int:
	if value < MIN_RATING or value > MAX_RATING:
		push_error("Attribute rating '%s' must be between %d and %d (got %d)." % [param_name, MIN_RATING, MAX_RATING, value])
		return clampi(value, MIN_RATING, MAX_RATING)
	return value
