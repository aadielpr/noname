class_name Timeout
extends RefCounted

var side: FranchiseSide.Side
var period: int
var clock_seconds_remaining: int


func _init(p_side: FranchiseSide.Side, p_period: int, p_clock_seconds_remaining: int) -> void:
	if p_period < 1:
		push_error("Period must be at least 1.")
	if p_clock_seconds_remaining < 0:
		push_error("Clock seconds cannot be negative.")
	side = p_side
	period = p_period
	clock_seconds_remaining = p_clock_seconds_remaining
