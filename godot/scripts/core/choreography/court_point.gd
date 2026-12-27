class_name CourtPoint
extends RefCounted

var x: float
var y: float


func _init(p_x: float = 0.0, p_y: float = 0.0) -> void:
	x = p_x
	y = p_y


func clamp_01() -> CourtPoint:
	return CourtPoint.new(clampf(x, 0.0, 1.0), clampf(y, 0.0, 1.0))


func clamp_court_margin() -> CourtPoint:
	return CourtPoint.new(clampf(x, 0.02, 0.98), clampf(y, 0.04, 0.96))


func equals(other: CourtPoint) -> bool:
	if other == null:
		return false
	return x == other.x and y == other.y


func _to_string() -> String:
	return "(%.3f, %.3f)" % [x, y]
