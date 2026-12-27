class_name TimeoutBudget
extends RefCounted

var remaining: int
var used: int
var total_granted: int


func _init(p_remaining: int = 0, p_used: int = 0, p_total_granted: int = 0) -> void:
	remaining = p_remaining
	used = p_used
	total_granted = p_total_granted


static func create(initial: int) -> TimeoutBudget:
	if initial < 0:
		push_error("Initial timeout count cannot be negative.")
		return TimeoutBudget.new(0, 0, 0)
	return TimeoutBudget.new(initial, 0, initial)


func grant_additional(count: int) -> TimeoutBudget:
	if count < 0:
		push_error("Additional timeout count cannot be negative.")
		return self
	return TimeoutBudget.new(remaining + count, used, total_granted + count)


func consume() -> TimeoutBudget:
	if remaining <= 0:
		push_error("No remaining Timeouts available.")
		return self
	return TimeoutBudget.new(remaining - 1, used + 1, total_granted)


func equals(other: TimeoutBudget) -> bool:
	if other == null:
		return false
	return remaining == other.remaining and used == other.used and total_granted == other.total_granted
