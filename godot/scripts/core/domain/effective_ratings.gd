class_name EffectiveRatings
extends RefCounted

const OFFENSIVE_AURA_KEYS: PackedStringArray = [
	"inside_finishing",
	"mid_range",
	"three_point",
	"ball_handling",
	"passing",
	"offensive_iq",
]

var assigned_position: PrimaryPosition.Position
var positional_multiplier: float
var play_hurt_multiplier: float
var floor_general_aura: float
var _ratings: Dictionary = {}


func _init(
	p_assigned_position: PrimaryPosition.Position,
	p_positional_multiplier: float,
	p_play_hurt_multiplier: float,
	p_floor_general_aura: float,
	p_ratings: Dictionary
) -> void:
	assigned_position = p_assigned_position
	positional_multiplier = p_positional_multiplier
	play_hurt_multiplier = p_play_hurt_multiplier
	floor_general_aura = p_floor_general_aura
	_ratings = p_ratings.duplicate()


func get_by_key(key: String) -> float:
	if not _ratings.has(key):
		push_error("Unknown EffectiveRatings key '%s'." % key)
		return float(PlayerAttributes.NEUTRAL_RATING)
	return float(_ratings[key])


static func compute_for_player(
	player: Player,
	p_assigned_position: PrimaryPosition.Position,
	has_teammate_floor_general: bool = false,
	tuning: SimulationTuningConfig = null
) -> EffectiveRatings:
	if player == null or player.attributes == null:
		push_error("Player and attributes cannot be null when computing EffectiveRatings.")
		return null
	var cfg: SimulationTuningConfig = tuning if tuning != null else SimulationTuningConfig.default_config()

	var pos_mult: float = 1.0
	if p_assigned_position == player.primary_position:
		pos_mult = 1.0
	elif player.has_secondary_position(p_assigned_position):
		pos_mult = cfg.secondary_position_multiplier
	else:
		pos_mult = cfg.out_of_position_multiplier

	var hurt_mult: float = cfg.play_hurt_multiplier if player.is_playing_hurt() else 1.0
	var fg_aura: float = cfg.trait_floor_general_aura if has_teammate_floor_general else 0.0

	var computed: Dictionary = {}
	for key in PlayerAttributes.ALL_KEYS:
		var raw: float = float(player.attributes.get_by_key(key))
		var aura: float = fg_aura if OFFENSIVE_AURA_KEYS.has(key) else 0.0
		computed[key] = clampf(raw * pos_mult * hurt_mult + aura, float(PlayerAttributes.MIN_RATING), float(PlayerAttributes.MAX_RATING))

	return EffectiveRatings.new(p_assigned_position, pos_mult, hurt_mult, fg_aura, computed)


static func compute_for_lineup(
	lineup: Lineup,
	roster: Roster,
	tuning: SimulationTuningConfig = null
) -> Dictionary:
	if lineup == null or roster == null:
		push_error("Lineup and Roster cannot be null when computing EffectiveRatings.")
		return {}
	var cfg: SimulationTuningConfig = tuning if tuning != null else SimulationTuningConfig.default_config()

	var floor_general_count: int = 0
	var fg_holder_ids: Dictionary = {}
	for pid in lineup.player_ids:
		var p: Player = roster.get_player(pid)
		if p != null and not p.is_out() and p.primary_position == PrimaryPosition.Position.PG and p.has_trait(Trait.Id.FLOOR_GENERAL):
			floor_general_count += 1
			fg_holder_ids[pid] = true

	var result: Dictionary = {}
	for i in range(lineup.player_ids.size()):
		var pid: String = lineup.player_ids[i]
		var p: Player = roster.get_player(pid)
		if p == null:
			continue
		var slot_pos: PrimaryPosition.Position = PrimaryPosition.slot_position(i)
		var other_fg_count: int = floor_general_count - (1 if fg_holder_ids.has(pid) else 0)
		var gets_aura: bool = other_fg_count > 0
		result[pid] = compute_for_player(p, slot_pos, gets_aura, cfg)
	return result
