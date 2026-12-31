class_name MatchSideState
extends RefCounted

var _franchise: Franchise
var _lineup: Lineup
var _period_fouls: int
var _timeouts: TimeoutBudget
var _player_energy: Dictionary = {}
var _player_streaks: Dictionary = {}
var _player_form: Dictionary = {}
var _ato_bonus_pending: bool
var _gameplan: Gameplan
var _rotation: Rotation
var _auto_subs_enabled: bool
var _manual_locks: Dictionary = {}
var _injured_out_ids: Dictionary = {}

var franchise: Franchise:
	get:
		return _franchise

var lineup: Lineup:
	get:
		return _clone_lineup(_lineup)

var period_fouls: int:
	get:
		return _period_fouls

var timeouts: TimeoutBudget:
	get:
		return _clone_timeouts(_timeouts)

var player_energy: Dictionary:
	get:
		return _player_energy.duplicate()

var player_streaks: Dictionary:
	get:
		return _player_streaks.duplicate()

var player_form: Dictionary:
	get:
		return _player_form.duplicate()

var ato_bonus_pending: bool:
	get:
		return _ato_bonus_pending

var gameplan: Gameplan:
	get:
		return _gameplan.clone()

var rotation: Rotation:
	get:
		return _rotation.clone() if _rotation != null else null

var auto_subs_enabled: bool:
	get:
		return _auto_subs_enabled

var manual_locks: Dictionary:
	get:
		return _manual_locks.duplicate()

var injured_out_ids: Dictionary:
	get:
		return _injured_out_ids.duplicate()


func _init(
	p_franchise: Franchise,
	p_lineup: Lineup,
	p_period_fouls: int,
	p_timeouts: TimeoutBudget,
	p_player_energy: Dictionary = {},
	p_player_streaks: Dictionary = {},
	p_player_form: Dictionary = {},
	p_ato_bonus_pending: bool = false,
	p_gameplan: Gameplan = null,
	p_rotation: Rotation = null,
	p_auto_subs_enabled: bool = true,
	p_manual_locks: Dictionary = {},
	p_injured_out_ids: Dictionary = {}
) -> void:
	_franchise = p_franchise
	_lineup = _clone_lineup(p_lineup)
	_period_fouls = p_period_fouls
	_timeouts = _clone_timeouts(p_timeouts)
	_player_energy = p_player_energy.duplicate()
	_player_streaks = p_player_streaks.duplicate()
	_player_form = p_player_form.duplicate()
	_ato_bonus_pending = p_ato_bonus_pending
	_gameplan = p_gameplan.clone() if p_gameplan != null else Gameplan.default_gameplan()
	_rotation = p_rotation.clone() if p_rotation != null else null
	_auto_subs_enabled = p_auto_subs_enabled
	_manual_locks = p_manual_locks.duplicate()
	_injured_out_ids = p_injured_out_ids.duplicate()


static func _clone_lineup(src: Lineup) -> Lineup:
	return Lineup.new(src.player_ids) if src != null else null


static func _clone_timeouts(src: TimeoutBudget) -> TimeoutBudget:
	if src == null:
		return null
	return TimeoutBudget.new(
		src.remaining,
		src.used,
		src.total_granted,
		src.used_in_q4,
		src.used_in_final_3min,
		src.max_in_q4,
		src.max_in_final_3min
	)
