class_name InjuryStatus
extends RefCounted

enum Status {
	HEALTHY,
	DAY_TO_DAY,
	OUT,
}


static func to_label(status: Status) -> String:
	match status:
		Status.HEALTHY:
			return "Healthy"
		Status.DAY_TO_DAY:
			return "Day-to-Day"
		Status.OUT:
			return "Out"
		_:
			return "Healthy"
