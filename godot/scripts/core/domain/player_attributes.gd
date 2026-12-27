class_name PlayerAttributes
extends RefCounted

const MIN_RATING: int = 1
const MAX_RATING: int = 99
const NEUTRAL_RATING: int = 72

var two_point_shooting: int
var three_point_shooting: int
var free_throw_shooting: int
var playmaking: int
var rebounding: int
var defense: int


func _init(
	p_two_point: int = NEUTRAL_RATING,
	p_three_point: int = NEUTRAL_RATING,
	p_free_throw: int = NEUTRAL_RATING,
	p_playmaking: int = NEUTRAL_RATING,
	p_rebounding: int = NEUTRAL_RATING,
	p_defense: int = NEUTRAL_RATING
) -> void:
	two_point_shooting = _validate(p_two_point, "two_point_shooting")
	three_point_shooting = _validate(p_three_point, "three_point_shooting")
	free_throw_shooting = _validate(p_free_throw, "free_throw_shooting")
	playmaking = _validate(p_playmaking, "playmaking")
	rebounding = _validate(p_rebounding, "rebounding")
	defense = _validate(p_defense, "defense")


static func neutral_mirror_72() -> PlayerAttributes:
	return PlayerAttributes.new(
		NEUTRAL_RATING,
		NEUTRAL_RATING,
		NEUTRAL_RATING,
		NEUTRAL_RATING,
		NEUTRAL_RATING,
		NEUTRAL_RATING
	)


static func _validate(value: int, param_name: String) -> int:
	if value < MIN_RATING or value > MAX_RATING:
		push_error("Attribute rating '%s' must be between %d and %d (got %d)." % [param_name, MIN_RATING, MAX_RATING, value])
		return clampi(value, MIN_RATING, MAX_RATING)
	return value
