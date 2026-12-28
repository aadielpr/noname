class_name ShotClockPhase
extends RefCounted

enum Phase {
	TRANSITION,
	HALF_COURT,
	LATE_CLOCK,
	DESPERATION,
}


static func all() -> Array[Phase]:
	return [
		Phase.TRANSITION,
		Phase.HALF_COURT,
		Phase.LATE_CLOCK,
		Phase.DESPERATION,
	]


static func to_label(phase: Phase) -> String:
	match phase:
		Phase.TRANSITION:
			return "Transition"
		Phase.HALF_COURT:
			return "Half-Court"
		Phase.LATE_CLOCK:
			return "Late Clock"
		Phase.DESPERATION:
			return "Desperation"
		_:
			return "Half-Court"
