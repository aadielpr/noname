class_name TimeoutBudget
extends RefCounted

var remaining: int
var used: int
var total_granted: int
var used_in_q4: int
var used_in_final_3min: int
var max_in_q4: int
var max_in_final_3min: int


func _init(
	p_remaining: int = 0,
	p_used: int = 0,
	p_total_granted: int = 0,
	p_used_in_q4: int = 0,
	p_used_in_final_3min: int = 0,
	p_max_in_q4: int = 4,
	p_max_in_final_3min: int = 2
) -> void:
	remaining = p_remaining
	used = p_used
	total_granted = p_total_granted
	used_in_q4 = p_used_in_q4
	used_in_final_3min = p_used_in_final_3min
	max_in_q4 = p_max_in_q4
	max_in_final_3min = p_max_in_final_3min


static func create(initial: int, p_max_in_q4: int = 4, p_max_in_final_3min: int = 2) -> TimeoutBudget:
	if initial < 0:
		push_error("Initial timeout count cannot be negative.")
		return TimeoutBudget.new(0, 0, 0, 0, 0, p_max_in_q4, p_max_in_final_3min)
	return TimeoutBudget.new(initial, 0, initial, 0, 0, p_max_in_q4, p_max_in_final_3min)


func grant_additional(count: int) -> TimeoutBudget:
	if count < 0:
		push_error("Additional timeout count cannot be negative.")
		return self
	return TimeoutBudget.new(remaining + count, used, total_granted + count, used_in_q4, 0, max_in_q4, max_in_final_3min)


func rejection_reason(period: int, regulation_periods: int, clock_seconds: int) -> String:
	if remaining <= 0:
		return "No remaining Timeouts available."
	if period == regulation_periods and used_in_q4 >= max_in_q4:
		return "Franchise has reached the Q4 Timeout limit (%d)." % max_in_q4
	if period >= regulation_periods and clock_seconds <= 180 and used_in_final_3min >= max_in_final_3min:
		return "Franchise has reached the final 3:00 Timeout limit (%d)." % max_in_final_3min
	return ""


func can_call(period: int, regulation_periods: int, clock_seconds: int) -> bool:
	return rejection_reason(period, regulation_periods, clock_seconds).is_empty()


func consume() -> TimeoutBudget:
	if remaining <= 0:
		push_error("No remaining Timeouts available.")
		return self
	return TimeoutBudget.new(remaining - 1, used + 1, total_granted, used_in_q4, used_in_final_3min, max_in_q4, max_in_final_3min)


func consume_for_context(period: int, regulation_periods: int, clock_seconds: int) -> TimeoutBudget:
	var reason: String = rejection_reason(period, regulation_periods, clock_seconds)
	if not reason.is_empty():
		push_error(reason)
		return self
	var next_q4: int = used_in_q4 + (1 if period == regulation_periods else 0)
	var next_3min: int = used_in_final_3min + (1 if (period >= regulation_periods and clock_seconds <= 180) else 0)
	return TimeoutBudget.new(remaining - 1, used + 1, total_granted, next_q4, next_3min, max_in_q4, max_in_final_3min)


func equals(other: TimeoutBudget) -> bool:
	if other == null:
		return false
	return (
		remaining == other.remaining
		and used == other.used
		and total_granted == other.total_granted
		and used_in_q4 == other.used_in_q4
		and used_in_final_3min == other.used_in_final_3min
		and max_in_q4 == other.max_in_q4
		and max_in_final_3min == other.max_in_final_3min
	)
