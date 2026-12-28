class_name ShotCreation
extends RefCounted

enum Tag {
	CATCH_AND_SHOOT,
	PULL_UP,
}


static func to_label(tag: Tag) -> String:
	match tag:
		Tag.CATCH_AND_SHOOT:
			return "Catch-and-Shoot"
		Tag.PULL_UP:
			return "Pull-Up"
		_:
			return "Pull-Up"
