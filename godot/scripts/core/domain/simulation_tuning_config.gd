class_name SimulationTuningConfig
extends RefCounted

# Cached typed section snapshots built from `_data` once per config instance
# (and refreshed on mutation via `set_override` / `apply_overrides`).
# Treat section objects as read-only; mutate through `set_override` or `with_overrides`.

class RatingSection extends RefCounted:
	var anchor: float
	var alpha_off: float
	var alpha_def: float

	func _init(d: Dictionary) -> void:
		anchor = float(d["anchor"])
		alpha_off = float(d["alpha_off"])
		alpha_def = float(d["alpha_def"])


class EffectiveRatingsSection extends RefCounted:
	var secondary_position_multiplier: float
	var out_of_position_multiplier: float
	var play_hurt_multiplier: float

	func _init(d: Dictionary) -> void:
		secondary_position_multiplier = float(d["secondary_position_multiplier"])
		out_of_position_multiplier = float(d["out_of_position_multiplier"])
		play_hurt_multiplier = float(d["play_hurt_multiplier"])


class ClampsSection extends RefCounted:
	var shot_prob_min: float
	var shot_prob_max: float

	func _init(d: Dictionary) -> void:
		shot_prob_min = float(d["shot_prob_min"])
		shot_prob_max = float(d["shot_prob_max"])


class ShotZoneSection extends RefCounted:
	var frequency: float
	var base_fg_pct: float
	var block_rate: float
	var shooting_foul_rate: float
	var assist_rate: float
	var missed_orb_rate: float

	func _init(d: Dictionary) -> void:
		frequency = float(d["frequency"])
		base_fg_pct = float(d["base_fg_pct"])
		block_rate = float(d["block_rate"])
		shooting_foul_rate = float(d["shooting_foul_rate"])
		assist_rate = float(d["assist_rate"])
		missed_orb_rate = float(d["missed_orb_rate"])


class ShotZonesSection extends RefCounted:
	var at_rim: ShotZoneSection
	var short_mid: ShotZoneSection
	var long_mid: ShotZoneSection
	var corner_3: ShotZoneSection
	var above_break_3: ShotZoneSection

	func _init(d: Dictionary) -> void:
		at_rim = ShotZoneSection.new(d["at_rim"])
		short_mid = ShotZoneSection.new(d["short_mid"])
		long_mid = ShotZoneSection.new(d["long_mid"])
		corner_3 = ShotZoneSection.new(d["corner_3"])
		above_break_3 = ShotZoneSection.new(d["above_break_3"])

	func for_zone(zone: ShotZone.Zone) -> ShotZoneSection:
		match zone:
			ShotZone.Zone.AT_RIM:
				return at_rim
			ShotZone.Zone.SHORT_MID:
				return short_mid
			ShotZone.Zone.LONG_MID:
				return long_mid
			ShotZone.Zone.CORNER_3:
				return corner_3
			ShotZone.Zone.ABOVE_BREAK_3:
				return above_break_3
			_:
				push_error("Unknown ShotZone %d." % int(zone))
				return at_rim


class OpennessSection extends RefCounted:
	var very_tight_delta_z: float
	var tight_delta_z: float
	var open_delta_z: float
	var wide_open_delta_z: float

	func _init(d: Dictionary) -> void:
		very_tight_delta_z = float(d["very_tight_delta_z"])
		tight_delta_z = float(d["tight_delta_z"])
		open_delta_z = float(d["open_delta_z"])
		wide_open_delta_z = float(d["wide_open_delta_z"])

	func delta_z_for(tier: ShotQuality.Tier) -> float:
		match tier:
			ShotQuality.Tier.VERY_TIGHT:
				return very_tight_delta_z
			ShotQuality.Tier.TIGHT:
				return tight_delta_z
			ShotQuality.Tier.OPEN:
				return open_delta_z
			ShotQuality.Tier.WIDE_OPEN:
				return wide_open_delta_z
			_:
				push_error("Unknown ShotQuality tier %d." % int(tier))
				return tight_delta_z


class CreationSection extends RefCounted:
	var catch_and_shoot_delta_z: float
	var pull_up_delta_z: float

	func _init(d: Dictionary) -> void:
		catch_and_shoot_delta_z = float(d["catch_and_shoot_delta_z"])
		pull_up_delta_z = float(d["pull_up_delta_z"])


class ShotClockSection extends RefCounted:
	var late_clock_delta_z: float
	var desperation_delta_z: float
	var transition_steal_boost: float
	var transition_long_rebound_boost: float
	var violation_24s_base_rate: float

	func _init(d: Dictionary) -> void:
		late_clock_delta_z = float(d["late_clock_delta_z"])
		desperation_delta_z = float(d["desperation_delta_z"])
		transition_steal_boost = float(d["transition_steal_boost"])
		transition_long_rebound_boost = float(d["transition_long_rebound_boost"])
		violation_24s_base_rate = float(d["violation_24s_base_rate"])


class PossessionRatesSection extends RefCounted:
	var base_turnover_rate: float
	var live_ball_steal_share: float
	var non_shooting_foul_rate: float
	var two_point_and_one_share: float
	var three_point_and_one_share: float
	var free_throw_base_pct: float
	var ft_missed_orb_rate: float
	var block_defense_recovery_share: float
	var weak_link_hunt_share: float

	func _init(d: Dictionary) -> void:
		base_turnover_rate = float(d["base_turnover_rate"])
		live_ball_steal_share = float(d["live_ball_steal_share"])
		non_shooting_foul_rate = float(d["non_shooting_foul_rate"])
		two_point_and_one_share = float(d["two_point_and_one_share"])
		three_point_and_one_share = float(d["three_point_and_one_share"])
		free_throw_base_pct = float(d["free_throw_base_pct"])
		ft_missed_orb_rate = float(d["ft_missed_orb_rate"])
		block_defense_recovery_share = float(d["block_defense_recovery_share"])
		weak_link_hunt_share = float(d["weak_link_hunt_share"])


class UsageSection extends RefCounted:
	# Inline audit (PossessionMath):
	# - `compute_usage_overload_delta_z`: curvature term `1.0 + 0.03 * overload_pct` (tunable).
	# - `compute_usage_shares`: power-law shift `-35.0` and floor clamp (structural).
	var power_law_exponent: float
	var min_usage_floor: float
	var overload_slope_per_pct: float
	var overload_interior_multiplier: float

	func _init(d: Dictionary) -> void:
		power_law_exponent = float(d["power_law_exponent"])
		min_usage_floor = float(d["min_usage_floor"])
		overload_slope_per_pct = float(d["overload_slope_per_pct"])
		overload_interior_multiplier = float(d["overload_interior_multiplier"])


class FatigueSection extends RefCounted:
	# Inline audit (PossessionMath):
	# - `_fatigue_curve` divisor `0.45` and exponent `1.6` are structural shape constants.
	# - `compute_fatigue_closeout_penalty` scale `6.0` (and `* 24.0` in openness) are tunable.
	# - `b2b_other_drag` scales inline by `* 4.0` (transition/drain), `* 80.0` (closeout), `* 100.0` (rebound).
	var flat_threshold: float
	var max_delta_z: float
	var drain_per_minute: float
	var bench_recovery_per_minute: float
	var b2b_shooting_delta_z: float
	var b2b_other_drag: float

	func _init(d: Dictionary) -> void:
		flat_threshold = float(d["flat_threshold"])
		max_delta_z = float(d["max_delta_z"])
		drain_per_minute = float(d["drain_per_minute"])
		bench_recovery_per_minute = float(d["bench_recovery_per_minute"])
		b2b_shooting_delta_z = float(d["b2b_shooting_delta_z"])
		b2b_other_drag = float(d["b2b_other_drag"])


class RhythmSection extends RefCounted:
	var match_form_sigma: float
	var hot_streak_makes: int
	var hot_delta_z: float
	var hot_usage_pull: float
	var cold_streak_misses: int
	var cold_delta_z: float

	func _init(d: Dictionary) -> void:
		match_form_sigma = float(d["match_form_sigma"])
		hot_streak_makes = int(d["hot_streak_makes"])
		hot_delta_z = float(d["hot_delta_z"])
		hot_usage_pull = float(d["hot_usage_pull"])
		cold_streak_misses = int(d["cold_streak_misses"])
		cold_delta_z = float(d["cold_delta_z"])


class HomeCourtSection extends RefCounted:
	var foul_rate_tilt: float
	var shooting_delta_z: float

	func _init(d: Dictionary) -> void:
		foul_rate_tilt = float(d["foul_rate_tilt"])
		shooting_delta_z = float(d["shooting_delta_z"])


class TimeoutSection extends RefCounted:
	var stamina_burst: float
	var ato_delta_z: float
	var ato_open_tilt: float

	func _init(d: Dictionary) -> void:
		stamina_burst = float(d["stamina_burst"])
		ato_delta_z = float(d["ato_delta_z"])
		ato_open_tilt = float(d["ato_open_tilt"])


class InjuriesSection extends RefCounted:
	var acute_base_rate_per_min: float
	var play_hurt_aggravation_base_rate: float

	func _init(d: Dictionary) -> void:
		acute_base_rate_per_min = float(d["acute_base_rate_per_min"])
		play_hurt_aggravation_base_rate = float(d["play_hurt_aggravation_base_rate"])


class TraitsSection extends RefCounted:
	var floor_general_aura: float
	var floor_general_tov_multiplier: float
	var shot_creator_contest_factor: float
	var two_way_disruptor_steal_multiplier: float
	var two_way_disruptor_contest_delta_z: float
	var glass_cleaner_rebound_multiplier: float
	var paint_anchor_rim_deterrence_multiplier: float
	var paint_anchor_block_multiplier: float
	var sharpshooter_delta_z: float
	var rim_finisher_delta_z: float
	var clutch_delta_z: float
	var lockdown_defender_delta_z: float
	var ironman_drain_multiplier: float
	var ironman_b2b_injury_multiplier: float

	func _init(d: Dictionary) -> void:
		floor_general_aura = float(d["floor_general_aura"])
		floor_general_tov_multiplier = float(d["floor_general_tov_multiplier"])
		shot_creator_contest_factor = float(d["shot_creator_contest_factor"])
		two_way_disruptor_steal_multiplier = float(d["two_way_disruptor_steal_multiplier"])
		two_way_disruptor_contest_delta_z = float(d["two_way_disruptor_contest_delta_z"])
		glass_cleaner_rebound_multiplier = float(d["glass_cleaner_rebound_multiplier"])
		paint_anchor_rim_deterrence_multiplier = float(d["paint_anchor_rim_deterrence_multiplier"])
		paint_anchor_block_multiplier = float(d["paint_anchor_block_multiplier"])
		sharpshooter_delta_z = float(d["sharpshooter_delta_z"])
		rim_finisher_delta_z = float(d["rim_finisher_delta_z"])
		clutch_delta_z = float(d["clutch_delta_z"])
		lockdown_defender_delta_z = float(d["lockdown_defender_delta_z"])
		ironman_drain_multiplier = float(d["ironman_drain_multiplier"])
		ironman_b2b_injury_multiplier = float(d["ironman_b2b_injury_multiplier"])


class TacticsDialsSection extends RefCounted:
	# Inline audit (PossessionMath._apply_dials):
	# - `GET_BACK` adds a flat `-0.04` transition_prob_delta on top of `get_back_transition_reduction` (tunable).
	var fast_pace_transition_boost: float
	var slow_pace_transition_penalty: float
	var fast_pace_drain_multiplier: float
	var slow_pace_drain_multiplier: float
	var get_back_orb_penalty: float
	var crash_glass_transition_conceded: float
	var conservative_pressure_steal_multiplier: float
	var conservative_pressure_foul_multiplier: float
	var conservative_pressure_openness_shift: float
	var conservative_pressure_drain_multiplier: float
	var aggressive_pressure_steal_multiplier: float
	var aggressive_pressure_foul_multiplier: float
	var aggressive_pressure_openness_shift: float
	var aggressive_pressure_drain_multiplier: float
	var go_to_primary_usage_multiplier: float
	var go_to_secondary_usage_multiplier: float

	func _init(d: Dictionary) -> void:
		fast_pace_transition_boost = float(d["fast_pace_transition_boost"])
		slow_pace_transition_penalty = float(d["slow_pace_transition_penalty"])
		fast_pace_drain_multiplier = float(d["fast_pace_drain_multiplier"])
		slow_pace_drain_multiplier = float(d["slow_pace_drain_multiplier"])
		get_back_orb_penalty = float(d["get_back_orb_penalty"])
		crash_glass_transition_conceded = float(d["crash_glass_transition_conceded"])
		conservative_pressure_steal_multiplier = float(d["conservative_pressure_steal_multiplier"])
		conservative_pressure_foul_multiplier = float(d["conservative_pressure_foul_multiplier"])
		conservative_pressure_openness_shift = float(d["conservative_pressure_openness_shift"])
		conservative_pressure_drain_multiplier = float(d["conservative_pressure_drain_multiplier"])
		aggressive_pressure_steal_multiplier = float(d["aggressive_pressure_steal_multiplier"])
		aggressive_pressure_foul_multiplier = float(d["aggressive_pressure_foul_multiplier"])
		aggressive_pressure_openness_shift = float(d["aggressive_pressure_openness_shift"])
		aggressive_pressure_drain_multiplier = float(d["aggressive_pressure_drain_multiplier"])
		go_to_primary_usage_multiplier = float(d["go_to_primary_usage_multiplier"])
		go_to_secondary_usage_multiplier = float(d["go_to_secondary_usage_multiplier"])


class PaceAndSpaceSchemeSection extends RefCounted:
	# Inline audit (PossessionMath._apply_offensive_scheme):
	# - vs `PACK_THE_PAINT`: `spacing_punish = 0.110 * max(0, avg_three - anchor)` (tunable)
	#   and `pace_vs_pack_dz = 0.005 + 0.0038 * max(0, avg_three - anchor)` (tunable).
	var transition_boost: float
	var corner_3_weight_mult: float
	var above_break_3_weight_mult: float
	var short_mid_weight_mult: float
	var long_mid_weight_mult: float
	var openness_shift: float
	var orb_delta: float
	var weak_passing_tov_slope: float

	func _init(d: Dictionary) -> void:
		transition_boost = float(d["transition_boost"])
		corner_3_weight_mult = float(d["corner_3_weight_mult"])
		above_break_3_weight_mult = float(d["above_break_3_weight_mult"])
		short_mid_weight_mult = float(d["short_mid_weight_mult"])
		long_mid_weight_mult = float(d["long_mid_weight_mult"])
		openness_shift = float(d["openness_shift"])
		orb_delta = float(d["orb_delta"])
		weak_passing_tov_slope = float(d["weak_passing_tov_slope"])


class PickAndRollSchemeSection extends RefCounted:
	var handler_roll_usage_mult: float
	var at_rim_weight_mult: float
	var short_mid_weight_mult: float
	var corner_3_weight_mult: float
	var long_mid_weight_mult: float
	var weak_link_hunt_bonus: float
	var vs_blitz_steal_mult: float
	var handler_drain_mult: float

	func _init(d: Dictionary) -> void:
		handler_roll_usage_mult = float(d["handler_roll_usage_mult"])
		at_rim_weight_mult = float(d["at_rim_weight_mult"])
		short_mid_weight_mult = float(d["short_mid_weight_mult"])
		corner_3_weight_mult = float(d["corner_3_weight_mult"])
		long_mid_weight_mult = float(d["long_mid_weight_mult"])
		weak_link_hunt_bonus = float(d["weak_link_hunt_bonus"])
		vs_blitz_steal_mult = float(d["vs_blitz_steal_mult"])
		handler_drain_mult = float(d["handler_drain_mult"])


class MotionSchemeSection extends RefCounted:
	var usage_exponent_delta: float
	var catch_and_shoot_z_bonus: float
	var assist_z_bonus: float
	var openness_shift: float
	var bad_pass_tov_base_z: float
	var weak_passing_tov_slope: float
	var vs_switch_late_clock_z: float

	func _init(d: Dictionary) -> void:
		usage_exponent_delta = float(d["usage_exponent_delta"])
		catch_and_shoot_z_bonus = float(d["catch_and_shoot_z_bonus"])
		assist_z_bonus = float(d["assist_z_bonus"])
		openness_shift = float(d["openness_shift"])
		bad_pass_tov_base_z = float(d["bad_pass_tov_base_z"])
		weak_passing_tov_slope = float(d["weak_passing_tov_slope"])
		vs_switch_late_clock_z = float(d["vs_switch_late_clock_z"])


class PaintPostSchemeSection extends RefCounted:
	var at_rim_weight_mult: float
	var short_mid_weight_mult: float
	var corner_3_weight_mult: float
	var above_break_3_weight_mult: float
	var shooting_foul_mult: float
	var orb_delta: float
	var openness_shift: float
	var transition_penalty: float
	var pace_seconds_delta: float

	func _init(d: Dictionary) -> void:
		at_rim_weight_mult = float(d["at_rim_weight_mult"])
		short_mid_weight_mult = float(d["short_mid_weight_mult"])
		corner_3_weight_mult = float(d["corner_3_weight_mult"])
		above_break_3_weight_mult = float(d["above_break_3_weight_mult"])
		shooting_foul_mult = float(d["shooting_foul_mult"])
		orb_delta = float(d["orb_delta"])
		openness_shift = float(d["openness_shift"])
		transition_penalty = float(d["transition_penalty"])
		pace_seconds_delta = float(d["pace_seconds_delta"])


class IsoStarSchemeSection extends RefCounted:
	var top_scorer_usage_mult: float
	var dead_ball_tov_mult: float
	var shot_creator_bonus_dz: float
	var weak_link_hunt_bonus: float
	var catch_and_shoot_z_penalty: float
	var assist_z_penalty: float
	var star_drain_mult: float

	func _init(d: Dictionary) -> void:
		top_scorer_usage_mult = float(d["top_scorer_usage_mult"])
		dead_ball_tov_mult = float(d["dead_ball_tov_mult"])
		shot_creator_bonus_dz = float(d["shot_creator_bonus_dz"])
		weak_link_hunt_bonus = float(d["weak_link_hunt_bonus"])
		catch_and_shoot_z_penalty = float(d["catch_and_shoot_z_penalty"])
		assist_z_penalty = float(d["assist_z_penalty"])
		star_drain_mult = float(d["star_drain_mult"])


class OffensiveSchemesSection extends RefCounted:
	var pace_and_space: PaceAndSpaceSchemeSection
	var pick_and_roll: PickAndRollSchemeSection
	var motion: MotionSchemeSection
	var paint_post: PaintPostSchemeSection
	var iso_star: IsoStarSchemeSection

	func _init(d: Dictionary) -> void:
		pace_and_space = PaceAndSpaceSchemeSection.new(d["pace_and_space"])
		pick_and_roll = PickAndRollSchemeSection.new(d["pick_and_roll"])
		motion = MotionSchemeSection.new(d["motion"])
		paint_post = PaintPostSchemeSection.new(d["paint_post"])
		iso_star = IsoStarSchemeSection.new(d["iso_star"])


class DropCoverageSchemeSection extends RefCounted:
	# Inline audit (PossessionMath.apply_pull_up_openness_shift):
	# - `shift_prob = clampf(absf(pull_up_shift) * 2.0, 0.0, 0.8)` is a structural tier-step mapping.
	var rim_deterrence_bonus: float
	var drb_bonus: float
	var above_break_3_weight_mult: float
	var long_mid_weight_mult: float
	var pull_up_perimeter_openness_shift: float

	func _init(d: Dictionary) -> void:
		rim_deterrence_bonus = float(d["rim_deterrence_bonus"])
		drb_bonus = float(d["drb_bonus"])
		above_break_3_weight_mult = float(d["above_break_3_weight_mult"])
		long_mid_weight_mult = float(d["long_mid_weight_mult"])
		pull_up_perimeter_openness_shift = float(d["pull_up_perimeter_openness_shift"])


class SwitchEverythingSchemeSection extends RefCounted:
	var weak_link_hunt_mult: float
	var catch_and_shoot_z_penalty: float
	var openness_shift: float
	var late_clock_z_bonus: float
	var switch_mismatch_rate: float
	var mismatch_exposure_mult: float

	func _init(d: Dictionary) -> void:
		weak_link_hunt_mult = float(d["weak_link_hunt_mult"])
		catch_and_shoot_z_penalty = float(d["catch_and_shoot_z_penalty"])
		openness_shift = float(d["openness_shift"])
		late_clock_z_bonus = float(d["late_clock_z_bonus"])
		switch_mismatch_rate = float(d["switch_mismatch_rate"])
		mismatch_exposure_mult = float(d["mismatch_exposure_mult"])


class BlitzTrapSchemeSection extends RefCounted:
	# Inline audit (PossessionMath._apply_defensive_scheme):
	# - `pass_bonus = 0.008 * maxf(0.0, avg_passing - anchor)` is a tunable passing-escape slope.
	var steal_mult: float
	var star_usage_mult: float
	var star_efficiency_dz: float
	var corner_3_weight_mult: float
	var corner_3_openness_shift: float
	var rim_dump_openness_shift: float

	func _init(d: Dictionary) -> void:
		steal_mult = float(d["steal_mult"])
		star_usage_mult = float(d["star_usage_mult"])
		star_efficiency_dz = float(d["star_efficiency_dz"])
		corner_3_weight_mult = float(d["corner_3_weight_mult"])
		corner_3_openness_shift = float(d["corner_3_openness_shift"])
		rim_dump_openness_shift = float(d["rim_dump_openness_shift"])


class PackThePaintSchemeSection extends RefCounted:
	# Inline audit (PossessionMath._apply_defensive_scheme):
	# - Interior openness shifts `AT_RIM: -0.21` and `SHORT_MID: -0.14` are inline tunable constants.
	var rim_deterrence_bonus: float
	var block_mult: float
	var drb_bonus: float
	var three_point_weight_mult: float
	var three_point_openness_shift: float

	func _init(d: Dictionary) -> void:
		rim_deterrence_bonus = float(d["rim_deterrence_bonus"])
		block_mult = float(d["block_mult"])
		drb_bonus = float(d["drb_bonus"])
		three_point_weight_mult = float(d["three_point_weight_mult"])
		three_point_openness_shift = float(d["three_point_openness_shift"])


class Zone23SchemeSection extends RefCounted:
	# Inline audit (PossessionMath._apply_defensive_scheme):
	# - `CORNER_3` and `SHORT_MID` receive `0.5 * perimeter_openness_shift` (structural relative weighting).
	var weak_link_hunt_mult: float
	var foul_mult: float
	var above_break_3_weight_mult: float
	var short_mid_weight_mult: float
	var perimeter_openness_shift: float
	var drb_penalty: float

	func _init(d: Dictionary) -> void:
		weak_link_hunt_mult = float(d["weak_link_hunt_mult"])
		foul_mult = float(d["foul_mult"])
		above_break_3_weight_mult = float(d["above_break_3_weight_mult"])
		short_mid_weight_mult = float(d["short_mid_weight_mult"])
		perimeter_openness_shift = float(d["perimeter_openness_shift"])
		drb_penalty = float(d["drb_penalty"])


class DefensiveSchemesSection extends RefCounted:
	var drop_coverage: DropCoverageSchemeSection
	var switch_everything: SwitchEverythingSchemeSection
	var blitz_trap: BlitzTrapSchemeSection
	var pack_the_paint: PackThePaintSchemeSection
	var zone_2_3: Zone23SchemeSection

	func _init(d: Dictionary) -> void:
		drop_coverage = DropCoverageSchemeSection.new(d["drop_coverage"])
		switch_everything = SwitchEverythingSchemeSection.new(d["switch_everything"])
		blitz_trap = BlitzTrapSchemeSection.new(d["blitz_trap"])
		pack_the_paint = PackThePaintSchemeSection.new(d["pack_the_paint"])
		zone_2_3 = Zone23SchemeSection.new(d["zone_2_3"])


class TacticsTargetingSection extends RefCounted:
	var double_team_usage_mult: float
	var double_team_target_openness_shift: float
	var double_team_target_dz: float
	var double_team_teammate_openness_shift: float
	var double_team_teammate_cs_z_bonus: float

	func _init(d: Dictionary) -> void:
		double_team_usage_mult = float(d["double_team_usage_mult"])
		double_team_target_openness_shift = float(d["double_team_target_openness_shift"])
		double_team_target_dz = float(d["double_team_target_dz"])
		double_team_teammate_openness_shift = float(d["double_team_teammate_openness_shift"])
		double_team_teammate_cs_z_bonus = float(d["double_team_teammate_cs_z_bonus"])


class TacticsEndgameSection extends RefCounted:
	# Inline audit of clutch & endgame rules in PossessionMath (not yet parameterized):
	# - Structural windows:
	#   - `is_clutch_time`: `period >= regulation_periods and clock <= 120 and abs(margin) <= 5`
	#   - `_is_clutch_trailing`: `is_clutch and clock_after <= 45 and margin in [-3, -1]`
	#   - `evaluate_endgame_action`: clock gates (`> 120`, `> 1`, `> 6`) and auto margin windows
	#     (foul `[-8, -1]`, bleed `[1, 8]`, hurry-up `[-12, -3]`)
	# - Tunable slopes:
	#   - Turnover margin urgency: `abs(margin) >= 6`, ramp `(abs - 5) / 15`, `tov_shift = 0.022 * urgency`
	#   - ORB margin urgency: `abs(margin) >= 6`, ramp `(abs - 5) / 15`, `orb_shift = 0.036 * urgency`
	#   - Clutch trailing-by-2 (`clock_after <= 45, margin == -2`) zone multipliers:
	#     AT_RIM `1.8`, SHORT_MID `1.4`, LONG_MID `1.0`, CORNER_3 `0.4`, ABOVE_BREAK_3 `0.4`
	#   - Clutch trailing openness tilt: `ato_open_tilt += 0.45` (effective shift `+0.675` via `* 1.5`)
	#   - Clutch trailing shot-make boost: `extra_dz += 0.56`
	var bleed_clock_min_seconds: int
	var bleed_clock_max_seconds: int
	var hurry_up_min_seconds: int
	var hurry_up_max_seconds: int
	var hurry_up_three_weight_mult: float
	var intentional_foul_min_seconds: int
	var intentional_foul_max_seconds: int
	var foul_up_three_max_clock_seconds: int

	func _init(d: Dictionary) -> void:
		bleed_clock_min_seconds = int(d["bleed_clock_min_seconds"])
		bleed_clock_max_seconds = int(d["bleed_clock_max_seconds"])
		hurry_up_min_seconds = int(d["hurry_up_min_seconds"])
		hurry_up_max_seconds = int(d["hurry_up_max_seconds"])
		hurry_up_three_weight_mult = float(d["hurry_up_three_weight_mult"])
		intentional_foul_min_seconds = int(d["intentional_foul_min_seconds"])
		intentional_foul_max_seconds = int(d["intentional_foul_max_seconds"])
		foul_up_three_max_clock_seconds = int(d["foul_up_three_max_clock_seconds"])


class TacticsSection extends RefCounted:
	var fast_pace_seconds_delta: float
	var slow_pace_seconds_delta: float
	var crash_glass_orb_bonus: float
	var get_back_transition_reduction: float
	var dials: TacticsDialsSection
	var offensive_schemes: OffensiveSchemesSection
	var defensive_schemes: DefensiveSchemesSection
	var targeting: TacticsTargetingSection
	var endgame: TacticsEndgameSection

	func _init(d: Dictionary) -> void:
		fast_pace_seconds_delta = float(d["fast_pace_seconds_delta"])
		slow_pace_seconds_delta = float(d["slow_pace_seconds_delta"])
		crash_glass_orb_bonus = float(d["crash_glass_orb_bonus"])
		get_back_transition_reduction = float(d["get_back_transition_reduction"])
		dials = TacticsDialsSection.new(d["dials"])
		offensive_schemes = OffensiveSchemesSection.new(d["offensive_schemes"])
		defensive_schemes = DefensiveSchemesSection.new(d["defensive_schemes"])
		targeting = TacticsTargetingSection.new(d["targeting"])
		endgame = TacticsEndgameSection.new(d["endgame"])


class AutoCoachSection extends RefCounted:
	var energy_sub_out_threshold: float
	var energy_reenter_threshold: float
	var manual_lock_seconds: int
	var manual_lock_critical_energy: float
	var closing_lineup_clock_seconds: int
	var closing_lineup_max_margin: int
	var garbage_time_early_clock_seconds: int
	var garbage_time_early_margin: int
	var garbage_time_late_clock_seconds: int
	var garbage_time_late_margin: int
	var run_timeout_threshold: int

	func _init(d: Dictionary) -> void:
		energy_sub_out_threshold = float(d["energy_sub_out_threshold"])
		energy_reenter_threshold = float(d["energy_reenter_threshold"])
		manual_lock_seconds = int(d["manual_lock_seconds"])
		manual_lock_critical_energy = float(d["manual_lock_critical_energy"])
		closing_lineup_clock_seconds = int(d["closing_lineup_clock_seconds"])
		closing_lineup_max_margin = int(d["closing_lineup_max_margin"])
		garbage_time_early_clock_seconds = int(d["garbage_time_early_clock_seconds"])
		garbage_time_early_margin = int(d["garbage_time_early_margin"])
		garbage_time_late_clock_seconds = int(d["garbage_time_late_clock_seconds"])
		garbage_time_late_margin = int(d["garbage_time_late_margin"])
		run_timeout_threshold = int(d["run_timeout_threshold"])


var _data: Dictionary = {}
var _rating: RatingSection
var _effective_ratings: EffectiveRatingsSection
var _clamps: ClampsSection
var _shot_zones: ShotZonesSection
var _openness: OpennessSection
var _creation: CreationSection
var _shot_clock: ShotClockSection
var _possession_rates: PossessionRatesSection
var _usage: UsageSection
var _fatigue: FatigueSection
var _rhythm: RhythmSection
var _home_court: HomeCourtSection
var _timeout: TimeoutSection
var _injuries: InjuriesSection
var _traits: TraitsSection
var _tactics: TacticsSection
var _auto_coach: AutoCoachSection

var rating: RatingSection:
	get:
		return _rating

var effective_ratings: EffectiveRatingsSection:
	get:
		return _effective_ratings

var clamps: ClampsSection:
	get:
		return _clamps

var shot_zones: ShotZonesSection:
	get:
		return _shot_zones

var openness: OpennessSection:
	get:
		return _openness

var creation: CreationSection:
	get:
		return _creation

var shot_clock: ShotClockSection:
	get:
		return _shot_clock

var possession_rates: PossessionRatesSection:
	get:
		return _possession_rates

var usage: UsageSection:
	get:
		return _usage

var fatigue: FatigueSection:
	get:
		return _fatigue

var rhythm: RhythmSection:
	get:
		return _rhythm

var home_court: HomeCourtSection:
	get:
		return _home_court

var timeout: TimeoutSection:
	get:
		return _timeout

var injuries: InjuriesSection:
	get:
		return _injuries

var traits: TraitsSection:
	get:
		return _traits

var tactics: TacticsSection:
	get:
		return _tactics

var auto_coach: AutoCoachSection:
	get:
		return _auto_coach

var rating_anchor: float:
	get:
		return _rating.anchor

var alpha_off: float:
	get:
		return _rating.alpha_off

var alpha_def: float:
	get:
		return _rating.alpha_def

var secondary_position_multiplier: float:
	get:
		return _effective_ratings.secondary_position_multiplier

var out_of_position_multiplier: float:
	get:
		return _effective_ratings.out_of_position_multiplier

var play_hurt_multiplier: float:
	get:
		return _effective_ratings.play_hurt_multiplier

var trait_floor_general_aura: float:
	get:
		return _traits.floor_general_aura


func _init(p_data: Dictionary = {}, p_build_cache: bool = true) -> void:
	_data = _default_data()
	if not p_data.is_empty():
		_merge_into(_data, p_data, "")
	if p_build_cache:
		_rebuild_cache()


func _rebuild_cache() -> void:
	_rating = RatingSection.new(_data["rating"])
	_effective_ratings = EffectiveRatingsSection.new(_data["effective_ratings"])
	_clamps = ClampsSection.new(_data["clamps"])
	_shot_zones = ShotZonesSection.new(_data["shot_zones"])
	_openness = OpennessSection.new(_data["openness"])
	_creation = CreationSection.new(_data["creation"])
	_shot_clock = ShotClockSection.new(_data["shot_clock"])
	_possession_rates = PossessionRatesSection.new(_data["possession_rates"])
	_usage = UsageSection.new(_data["usage"])
	_fatigue = FatigueSection.new(_data["fatigue"])
	_rhythm = RhythmSection.new(_data["rhythm"])
	_home_court = HomeCourtSection.new(_data["home_court"])
	_timeout = TimeoutSection.new(_data["timeout"])
	_injuries = InjuriesSection.new(_data["injuries"])
	_traits = TraitsSection.new(_data["traits"])
	_tactics = TacticsSection.new(_data["tactics"])
	_auto_coach = AutoCoachSection.new(_data["auto_coach"])


static func default_config() -> SimulationTuningConfig:
	return SimulationTuningConfig.new()


func to_dict() -> Dictionary:
	return _data.duplicate(true)


static func from_dict(data: Dictionary) -> SimulationTuningConfig:
	var cfg := SimulationTuningConfig.new({}, false)
	if not _merge_into(cfg._data, data, ""):
		return null
	cfg._rebuild_cache()
	return cfg


func to_json() -> String:
	return JSON.stringify(_data, "\t")


static func from_json(json_text: String) -> SimulationTuningConfig:
	var parser := JSON.new()
	var err: Error = parser.parse(json_text)
	if err != OK or not (parser.data is Dictionary):
		push_error("Invalid JSON for SimulationTuningConfig: %s" % parser.get_error_message())
		return null
	return from_dict(parser.data as Dictionary)


func has_key(dotted_key: String) -> bool:
	var parts: PackedStringArray = dotted_key.split(".", false)
	if parts.is_empty():
		return false
	var cursor: Variant = _data
	for i in range(parts.size()):
		if not (cursor is Dictionary):
			return false
		var d: Dictionary = cursor
		if not d.has(parts[i]):
			return false
		cursor = d[parts[i]]
	return not (cursor is Dictionary)


func get_value(dotted_key: String, default_value: Variant = null) -> Variant:
	var parts: PackedStringArray = dotted_key.split(".", false)
	if parts.is_empty():
		return default_value
	var cursor: Variant = _data
	for part in parts:
		if not (cursor is Dictionary):
			return default_value
		var d: Dictionary = cursor
		if not d.has(part):
			return default_value
		cursor = d[part]
	if cursor is Dictionary:
		return default_value
	return cursor


func set_override(dotted_key: String, value: Variant) -> bool:
	if not _set_override_raw(dotted_key, value):
		return false
	_rebuild_cache()
	return true


func apply_overrides(overrides: Dictionary) -> bool:
	var ok: bool = true
	var changed: bool = false
	for key in overrides.keys():
		if _set_override_raw(str(key), overrides[key]):
			changed = true
		else:
			ok = false
	if changed:
		_rebuild_cache()
	return ok


func _set_override_raw(dotted_key: String, value: Variant) -> bool:
	var parts: PackedStringArray = dotted_key.split(".", false)
	if parts.is_empty():
		push_error("Unknown SimulationTuningConfig key '%s'." % dotted_key)
		return false
	var cursor: Dictionary = _data
	for i in range(parts.size() - 1):
		var seg: String = parts[i]
		if not cursor.has(seg) or not (cursor[seg] is Dictionary):
			push_error("Unknown SimulationTuningConfig key '%s'." % dotted_key)
			return false
		cursor = cursor[seg] as Dictionary
	var leaf: String = parts[parts.size() - 1]
	if not cursor.has(leaf):
		push_error("Unknown SimulationTuningConfig key '%s'." % dotted_key)
		return false
	var existing: Variant = cursor[leaf]
	if existing is Dictionary:
		push_error("Cannot override section '%s' with a scalar value." % dotted_key)
		return false
	var coerced: Variant = _coerce_like(existing, value, dotted_key)
	if coerced == null:
		return false
	cursor[leaf] = coerced
	return true


func with_overrides(overrides: Dictionary) -> SimulationTuningConfig:
	var copy := SimulationTuningConfig.new({}, false)
	if not _merge_into(copy._data, _data, ""):
		return null
	for key in overrides.keys():
		if not copy._set_override_raw(str(key), overrides[key]):
			return null
	copy._rebuild_cache()
	return copy


func all_dotted_keys() -> PackedStringArray:
	var keys: PackedStringArray = PackedStringArray()
	_collect_dotted_keys(_data, "", keys)
	keys.sort()
	return keys


func equals(other: SimulationTuningConfig) -> bool:
	if other == null:
		return false
	var keys: PackedStringArray = all_dotted_keys()
	var other_keys: PackedStringArray = other.all_dotted_keys()
	if keys.size() != other_keys.size():
		return false
	for key in keys:
		var a: Variant = get_value(key)
		var b: Variant = other.get_value(key)
		if typeof(a) == TYPE_FLOAT or typeof(a) == TYPE_INT:
			if typeof(b) != TYPE_FLOAT and typeof(b) != TYPE_INT:
				return false
			if not is_equal_approx(float(a), float(b)):
				return false
		elif a != b:
			return false
	return true


static func _default_data() -> Dictionary:
	return {
		"rating": {
			"anchor": 72.0,
			"alpha_off": 0.0042,
			"alpha_def": 0.0020,
		},
		"effective_ratings": {
			"secondary_position_multiplier": 0.95,
			"out_of_position_multiplier": 0.75,
			"play_hurt_multiplier": 0.87,
		},
		"clamps": {
			"shot_prob_min": 0.05,
			"shot_prob_max": 0.92,
		},
		"shot_zones": {
			"at_rim": {
				"frequency": 0.276,
				"base_fg_pct": 0.633,
				"block_rate": 0.114,
				"shooting_foul_rate": 0.232,
				"assist_rate": 0.632,
				"missed_orb_rate": 0.322,
			},
			"short_mid": {
				"frequency": 0.239,
				"base_fg_pct": 0.428,
				"block_rate": 0.118,
				"shooting_foul_rate": 0.122,
				"assist_rate": 0.542,
				"missed_orb_rate": 0.262,
			},
			"long_mid": {
				"frequency": 0.073,
				"base_fg_pct": 0.404,
				"block_rate": 0.022,
				"shooting_foul_rate": 0.078,
				"assist_rate": 0.502,
				"missed_orb_rate": 0.188,
			},
			"corner_3": {
				"frequency": 0.107,
				"base_fg_pct": 0.392,
				"block_rate": 0.014,
				"shooting_foul_rate": 0.013,
				"assist_rate": 0.968,
				"missed_orb_rate": 0.222,
			},
			"above_break_3": {
				"frequency": 0.305,
				"base_fg_pct": 0.354,
				"block_rate": 0.011,
				"shooting_foul_rate": 0.013,
				"assist_rate": 0.828,
				"missed_orb_rate": 0.202,
			},
		},
		"openness": {
			"very_tight_delta_z": -0.24,
			"tight_delta_z": 0.00,
			"open_delta_z": 0.16,
			"wide_open_delta_z": 0.31,
		},
		"creation": {
			"catch_and_shoot_delta_z": 0.19,
			"pull_up_delta_z": 0.00,
		},
		"shot_clock": {
			"late_clock_delta_z": -0.10,
			"desperation_delta_z": -0.25,
			"transition_steal_boost": 0.22,
			"transition_long_rebound_boost": 0.12,
			"violation_24s_base_rate": 0.008,
		},
		"possession_rates": {
			"base_turnover_rate": 0.119,
			"live_ball_steal_share": 0.58,
			"non_shooting_foul_rate": 0.069,
			"two_point_and_one_share": 0.25,
			"three_point_and_one_share": 0.15,
			"free_throw_base_pct": 0.780,
			"ft_missed_orb_rate": 0.130,
			"block_defense_recovery_share": 0.583,
			"weak_link_hunt_share": 0.40,
		},
		"usage": {
			"power_law_exponent": 1.28,
			"min_usage_floor": 0.05,
			"overload_slope_per_pct": -0.008,
			"overload_interior_multiplier": 1.25,
		},
		"fatigue": {
			"flat_threshold": 0.75,
			"max_delta_z": -0.22,
			"drain_per_minute": 0.0275,
			"bench_recovery_per_minute": 0.072,
			"b2b_shooting_delta_z": -0.02,
			"b2b_other_drag": 0.015,
		},
		"rhythm": {
			"match_form_sigma": 0.076,
			"hot_streak_makes": 3,
			"hot_delta_z": 0.07,
			"hot_usage_pull": 0.65,
			"cold_streak_misses": 4,
			"cold_delta_z": -0.05,
		},
		"home_court": {
			"foul_rate_tilt": 0.040,
			"shooting_delta_z": 0.039,
		},
		"timeout": {
			"stamina_burst": 0.035,
			"ato_delta_z": 0.08,
			"ato_open_tilt": 0.10,
		},
		"injuries": {
			"acute_base_rate_per_min": 0.00010,
			"play_hurt_aggravation_base_rate": 0.12,
		},
		"traits": {
			"floor_general_aura": 2.5,
			"floor_general_tov_multiplier": 0.92,
			"shot_creator_contest_factor": 0.50,
			"two_way_disruptor_steal_multiplier": 1.20,
			"two_way_disruptor_contest_delta_z": -0.08,
			"glass_cleaner_rebound_multiplier": 1.15,
			"paint_anchor_rim_deterrence_multiplier": 1.45,
			"paint_anchor_block_multiplier": 1.20,
			"sharpshooter_delta_z": 0.16,
			"rim_finisher_delta_z": 0.32,
			"clutch_delta_z": 0.15,
			"lockdown_defender_delta_z": -0.26,
			"ironman_drain_multiplier": 0.75,
			"ironman_b2b_injury_multiplier": 0.60,
		},
		"tactics": {
			"fast_pace_seconds_delta": -0.35,
			"slow_pace_seconds_delta": 0.35,
			"crash_glass_orb_bonus": 0.024,
			"get_back_transition_reduction": 0.06,
			"dials": {
				"fast_pace_transition_boost": 0.020,
				"slow_pace_transition_penalty": -0.020,
				"fast_pace_drain_multiplier": 1.12,
				"slow_pace_drain_multiplier": 0.90,
				"get_back_orb_penalty": -0.024,
				"crash_glass_transition_conceded": 0.036,
				"conservative_pressure_steal_multiplier": 0.82,
				"conservative_pressure_foul_multiplier": 0.82,
				"conservative_pressure_openness_shift": 0.06,
				"conservative_pressure_drain_multiplier": 0.92,
				"aggressive_pressure_steal_multiplier": 1.28,
				"aggressive_pressure_foul_multiplier": 1.24,
				"aggressive_pressure_openness_shift": -0.06,
				"aggressive_pressure_drain_multiplier": 1.14,
				"go_to_primary_usage_multiplier": 1.15,
				"go_to_secondary_usage_multiplier": 1.08,
			},
			"offensive_schemes": {
				"pace_and_space": {
					"transition_boost": 0.04,
					"corner_3_weight_mult": 1.15,
					"above_break_3_weight_mult": 1.15,
					"short_mid_weight_mult": 0.86,
					"long_mid_weight_mult": 0.82,
					"openness_shift": 0.28,
					"orb_delta": -0.025,
					"weak_passing_tov_slope": 0.008,
				},
				"pick_and_roll": {
					"handler_roll_usage_mult": 1.25,
					"at_rim_weight_mult": 1.12,
					"short_mid_weight_mult": 1.00,
					"corner_3_weight_mult": 1.34,
					"long_mid_weight_mult": 0.78,
					"weak_link_hunt_bonus": 0.12,
					"vs_blitz_steal_mult": 1.22,
					"handler_drain_mult": 1.12,
				},
				"motion": {
					"usage_exponent_delta": -0.45,
					"catch_and_shoot_z_bonus": 0.35,
					"assist_z_bonus": 0.38,
					"openness_shift": 0.14,
					"bad_pass_tov_base_z": 0.12,
					"weak_passing_tov_slope": 0.012,
					"vs_switch_late_clock_z": 0.28,
				},
				"paint_post": {
					"at_rim_weight_mult": 1.22,
					"short_mid_weight_mult": 1.16,
					"corner_3_weight_mult": 0.80,
					"above_break_3_weight_mult": 0.80,
					"shooting_foul_mult": 1.14,
					"orb_delta": 0.022,
					"openness_shift": -0.06,
					"transition_penalty": -0.03,
					"pace_seconds_delta": 0.2,
				},
				"iso_star": {
					"top_scorer_usage_mult": 1.12,
					"dead_ball_tov_mult": 0.86,
					"shot_creator_bonus_dz": 0.07,
					"weak_link_hunt_bonus": 0.14,
					"catch_and_shoot_z_penalty": -0.35,
					"assist_z_penalty": -0.18,
					"star_drain_mult": 1.15,
				},
			},
			"defensive_schemes": {
				"drop_coverage": {
					"rim_deterrence_bonus": 0.24,
					"drb_bonus": 0.030,
					"above_break_3_weight_mult": 1.44,
					"long_mid_weight_mult": 1.22,
					"pull_up_perimeter_openness_shift": 0.24,
				},
				"switch_everything": {
					"weak_link_hunt_mult": 0.25,
					"catch_and_shoot_z_penalty": -0.35,
					"openness_shift": -0.16,
					"late_clock_z_bonus": 0.24,
					"switch_mismatch_rate": 0.35,
					"mismatch_exposure_mult": 1.40,
				},
				"blitz_trap": {
					"steal_mult": 1.35,
					"star_usage_mult": 0.78,
					"star_efficiency_dz": -0.14,
					"corner_3_weight_mult": 1.22,
					"corner_3_openness_shift": 0.42,
					"rim_dump_openness_shift": 0.24,
				},
				"pack_the_paint": {
					"rim_deterrence_bonus": 0.34,
					"block_mult": 1.24,
					"drb_bonus": 0.035,
					"three_point_weight_mult": 1.00,
					"three_point_openness_shift": 0.34,
				},
				"zone_2_3": {
					"weak_link_hunt_mult": 0.10,
					"foul_mult": 0.84,
					"above_break_3_weight_mult": 1.48,
					"short_mid_weight_mult": 1.18,
					"perimeter_openness_shift": 0.24,
					"drb_penalty": -0.025,
				},
			},
			"targeting": {
				"double_team_usage_mult": 0.65,
				"double_team_target_openness_shift": -0.85,
				"double_team_target_dz": -0.10,
				"double_team_teammate_openness_shift": 0.45,
				"double_team_teammate_cs_z_bonus": 0.40,
			},
			"endgame": {
				"bleed_clock_min_seconds": 18,
				"bleed_clock_max_seconds": 22,
				"hurry_up_min_seconds": 5,
				"hurry_up_max_seconds": 9,
				"hurry_up_three_weight_mult": 1.85,
				"intentional_foul_min_seconds": 1,
				"intentional_foul_max_seconds": 3,
				"foul_up_three_max_clock_seconds": 10,
			},
		},
		"auto_coach": {
			"energy_sub_out_threshold": 0.66,
			"energy_reenter_threshold": 0.85,
			"manual_lock_seconds": 210,
			"manual_lock_critical_energy": 0.60,
			"closing_lineup_clock_seconds": 330,
			"closing_lineup_max_margin": 15,
			"garbage_time_early_clock_seconds": 300,
			"garbage_time_early_margin": 20,
			"garbage_time_late_clock_seconds": 180,
			"garbage_time_late_margin": 15,
			"run_timeout_threshold": 8,
		},
	}


static func _merge_into(target: Dictionary, source: Dictionary, prefix: String) -> bool:
	var ok: bool = true
	for raw_key in source.keys():
		var key: String = str(raw_key)
		var full_key: String = key if prefix.is_empty() else "%s.%s" % [prefix, key]
		if not target.has(key):
			push_error("Unknown SimulationTuningConfig key '%s'." % full_key)
			ok = false
			continue
		var target_val: Variant = target[key]
		var source_val: Variant = source[raw_key]
		if target_val is Dictionary:
			if not (source_val is Dictionary):
				push_error("SimulationTuningConfig key '%s' expects a Dictionary section." % full_key)
				ok = false
				continue
			if not _merge_into(target_val as Dictionary, source_val as Dictionary, full_key):
				ok = false
		else:
			var coerced: Variant = _coerce_like(target_val, source_val, full_key)
			if coerced == null:
				ok = false
				continue
			target[key] = coerced
	return ok


static func _coerce_like(existing: Variant, incoming: Variant, dotted_key: String) -> Variant:
	var t_existing: int = typeof(existing)
	var t_incoming: int = typeof(incoming)
	if t_existing == TYPE_FLOAT:
		if t_incoming == TYPE_FLOAT or t_incoming == TYPE_INT:
			return float(incoming)
		push_error("SimulationTuningConfig key '%s' requires a numeric value." % dotted_key)
		return null
	if t_existing == TYPE_INT:
		if t_incoming == TYPE_INT or t_incoming == TYPE_FLOAT:
			return int(roundf(float(incoming)))
		push_error("SimulationTuningConfig key '%s' requires a numeric value." % dotted_key)
		return null
	if t_existing == TYPE_BOOL and t_incoming == TYPE_BOOL:
		return incoming
	if t_existing == TYPE_STRING and t_incoming == TYPE_STRING:
		return incoming
	push_error("SimulationTuningConfig key '%s' received incompatible value type." % dotted_key)
	return null


static func _collect_dotted_keys(node: Dictionary, prefix: String, out_keys: PackedStringArray) -> void:
	for raw_key in node.keys():
		var key: String = str(raw_key)
		var full_key: String = key if prefix.is_empty() else "%s.%s" % [prefix, key]
		var val: Variant = node[raw_key]
		if val is Dictionary:
			_collect_dotted_keys(val as Dictionary, full_key, out_keys)
		else:
			out_keys.append(full_key)
