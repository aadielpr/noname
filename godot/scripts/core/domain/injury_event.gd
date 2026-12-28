class_name InjuryEvent
extends RefCounted

enum Severity {
	MINOR,
	MODERATE,
	SEVERE,
}

enum Cause {
	ACUTE_IN_MATCH,
	PLAY_HURT_AGGRAVATION,
}

var player_id: String
var side: FranchiseSide.Side
var severity: Severity
var cause: Cause
var period: int
var clock_seconds_remaining: int
var resulting_status: InjuryStatus.Status
var replacement_player_id: String


func _init(
	p_player_id: String,
	p_side: FranchiseSide.Side,
	p_severity: Severity,
	p_cause: Cause,
	p_period: int,
	p_clock_seconds_remaining: int,
	p_resulting_status: InjuryStatus.Status,
	p_replacement_player_id: String = ""
) -> void:
	player_id = p_player_id
	side = p_side
	severity = p_severity
	cause = p_cause
	period = p_period
	clock_seconds_remaining = maxi(0, p_clock_seconds_remaining)
	resulting_status = p_resulting_status
	replacement_player_id = p_replacement_player_id


static func severity_label(s: Severity) -> String:
	match s:
		Severity.MINOR:
			return "Minor"
		Severity.MODERATE:
			return "Moderate"
		Severity.SEVERE:
			return "Severe"
		_:
			return "Minor"


static func cause_label(c: Cause) -> String:
	match c:
		Cause.ACUTE_IN_MATCH:
			return "Acute In-Match"
		Cause.PLAY_HURT_AGGRAVATION:
			return "Play-Hurt Aggravation"
		_:
			return "Acute In-Match"
