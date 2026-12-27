class_name WalCheckpointResult
extends RefCounted

var busy: int
var log_frames: int
var checkpointed_frames: int

var has_no_uncheckpointed_frames: bool:
	get:
		return busy == 0 and log_frames >= 0 and log_frames == checkpointed_frames


func _init(p_busy: int = 0, p_log_frames: int = 0, p_checkpointed_frames: int = 0) -> void:
	busy = p_busy
	log_frames = p_log_frames
	checkpointed_frames = p_checkpointed_frames


func equals(other: WalCheckpointResult) -> bool:
	if other == null:
		return false
	return busy == other.busy and log_frames == other.log_frames and checkpointed_frames == other.checkpointed_frames
