class_name CoachCommandResult
extends RefCounted

var accepted: bool
var rejection_reason: String
var timeout_recorded: Timeout
var applied_immediately: bool


func _init(
	p_accepted: bool,
	p_rejection_reason: String = "",
	p_timeout_recorded: Timeout = null,
	p_applied_immediately: bool = false
) -> void:
	accepted = p_accepted
	rejection_reason = p_rejection_reason
	timeout_recorded = p_timeout_recorded
	applied_immediately = p_applied_immediately


static func accept(p_timeout_recorded: Timeout = null, p_applied_immediately: bool = true) -> CoachCommandResult:
	return CoachCommandResult.new(true, "", p_timeout_recorded, p_applied_immediately)


static func reject(reason: String) -> CoachCommandResult:
	if reason.strip_edges().is_empty():
		push_error("Rejection reason cannot be empty.")
	return CoachCommandResult.new(false, reason, null, false)
