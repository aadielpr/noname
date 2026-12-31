class_name PossessionMath
extends RefCounted

const TRIGGER_NONE: int = 0
const TRIGGER_LIVE_BALL_STEAL: int = 1
const TRIGGER_LONG_REBOUND: int = 2

const RIM_DETERRENCE_SLOT_WEIGHTS: Array[float] = [0.05, 0.05, 0.15, 0.30, 0.45]

# [VERY_TIGHT, TIGHT, OPEN, WIDE_OPEN] baseline openness distributions per zone (Second Spectrum anchored)
const BASE_OPENNESS_DIST: Dictionary = {
	ShotZone.Zone.AT_RIM: [0.30, 0.45, 0.18, 0.07],
	ShotZone.Zone.SHORT_MID: [0.22, 0.46, 0.24, 0.08],
	ShotZone.Zone.LONG_MID: [0.16, 0.44, 0.30, 0.10],
	ShotZone.Zone.CORNER_3: [0.06, 0.24, 0.40, 0.30],
	ShotZone.Zone.ABOVE_BREAK_3: [0.10, 0.34, 0.38, 0.18],
}

const BASE_CATCH_AND_SHOOT_SHARE: Dictionary = {
	ShotZone.Zone.AT_RIM: 0.42,
	ShotZone.Zone.SHORT_MID: 0.32,
	ShotZone.Zone.LONG_MID: 0.38,
	ShotZone.Zone.CORNER_3: 0.90,
	ShotZone.Zone.ABOVE_BREAK_3: 0.62,
}


class PossessionSide extends RefCounted:
	var _lineup: Lineup
	var _roster: Roster
	var _eff: Dictionary = {}
	var _gameplan: Gameplan
	var _points: int
	var _is_b2b: bool
	var _energy_by_id: Dictionary = {}
	var _hot_off_ids: Dictionary = {}
	var _hot_usage_ids: Dictionary = {}

	var lineup: Lineup:
		get:
			return Lineup.new(_lineup.player_ids) if _lineup != null else null

	var roster: Roster:
		get:
			return _roster

	var eff: Dictionary:
		get:
			return _eff.duplicate()

	var gameplan: Gameplan:
		get:
			return _gameplan.clone()

	var points: int:
		get:
			return _points

	var is_b2b: bool:
		get:
			return _is_b2b

	var energy_by_id: Dictionary:
		get:
			return _energy_by_id.duplicate()

	var hot_off_ids: Dictionary:
		get:
			return _hot_off_ids.duplicate()

	var hot_usage_ids: Dictionary:
		get:
			return _hot_usage_ids.duplicate()

	func _init(
		p_lineup: Lineup,
		p_roster: Roster,
		p_eff: Dictionary,
		p_gameplan: Gameplan = null,
		p_points: int = 0,
		p_is_b2b: bool = false,
		p_energy_by_id: Dictionary = {},
		p_hot_off_ids: Dictionary = {},
		p_hot_usage_ids: Dictionary = {}
	) -> void:
		_lineup = Lineup.new(p_lineup.player_ids) if p_lineup != null else null
		_roster = p_roster
		_eff = p_eff.duplicate()
		_gameplan = p_gameplan.clone() if p_gameplan != null else Gameplan.default_gameplan()
		_points = p_points
		_is_b2b = p_is_b2b
		_energy_by_id = p_energy_by_id.duplicate()
		_hot_off_ids = p_hot_off_ids.duplicate()
		_hot_usage_ids = p_hot_usage_ids.duplicate()

	func with_energy(p_energy_by_id: Dictionary) -> PossessionSide:
		return PossessionSide.new(
			_lineup,
			_roster,
			_eff,
			_gameplan,
			_points,
			_is_b2b,
			p_energy_by_id,
			_hot_off_ids,
			_hot_usage_ids
		)


class _TacticsState extends RefCounted:
	var transition_prob_mult: float = 1.0
	var transition_prob_delta: float = 0.0
	var pace_seconds_delta: float = 0.0
	var late_clock_z_delta: float = 0.0

	var usage_exponent_delta: float = 0.0
	var usage_weight_multipliers: Dictionary = {}

	var zone_weight_multipliers: Dictionary = {}
	var rim_deterrence_bonus: float = 0.0

	var openness_shift_by_zone: Dictionary = {}
	var pull_up_perimeter_openness_shift: float = 0.0
	var catch_and_shoot_z_delta: float = 0.0
	var assist_z_delta: float = 0.0

	var live_steal_mult: float = 1.0
	var dead_ball_tov_z_delta: float = 0.0
	var dead_ball_tov_mult: float = 1.0

	var non_shooting_foul_mult: float = 1.0
	var interior_shooting_foul_mult: float = 1.0
	var perimeter_shooting_foul_mult: float = 1.0
	var interior_block_mult: float = 1.0
	var orb_rate_delta: float = 0.0

	var weak_link_hunt_bonus: float = 0.0
	var weak_link_hunt_mult: float = 1.0
	var switch_mismatch_rate: float = 0.0
	var mismatch_exposure_mult: float = 1.0

	var top_scorer_id: String = ""
	var iso_shot_creator_bonus_dz: float = 0.0
	var blitz_star_dz: float = 0.0
	var blitz_rim_dump_openness_shift: float = 0.0
	var pace_vs_pack_dz: float = 0.0

	var active_double_team_target_id: String = ""
	var double_team_target_openness_shift: float = 0.0
	var double_team_target_dz: float = 0.0
	var double_team_teammate_openness_shift: float = 0.0
	var double_team_teammate_cs_z_bonus: float = 0.0

	func add_zone_mult(zone: ShotZone.Zone, mult: float) -> void:
		zone_weight_multipliers[zone] = float(zone_weight_multipliers.get(zone, 1.0)) * mult

	func add_openness_shift(zone: ShotZone.Zone, delta: float) -> void:
		openness_shift_by_zone[zone] = float(openness_shift_by_zone.get(zone, 0.0)) + delta

	func add_openness_shift_all(delta: float) -> void:
		for z in ShotZone.all():
			add_openness_shift(z, delta)

	func multiply_usage(player_id: String, mult: float) -> void:
		if player_id.is_empty():
			return
		usage_weight_multipliers[player_id] = float(usage_weight_multipliers.get(player_id, 1.0)) * mult

	func get_zone_mult(zone: ShotZone.Zone) -> float:
		return float(zone_weight_multipliers.get(zone, 1.0))

	func get_openness_shift(zone: ShotZone.Zone) -> float:
		return float(openness_shift_by_zone.get(zone, 0.0))


class _DerivedPossessionState extends RefCounted:
	var endgame_action: Gameplan.EndgameAction
	var is_clutch: bool
	var top_scorer_id: String
	var primary_handler_id: String
	var tactics: _TacticsState

	func _init(
		p_endgame_action: Gameplan.EndgameAction,
		p_is_clutch: bool,
		p_top_scorer_id: String,
		p_primary_handler_id: String,
		p_tactics: _TacticsState
	) -> void:
		endgame_action = p_endgame_action
		is_clutch = p_is_clutch
		top_scorer_id = p_top_scorer_id
		primary_handler_id = p_primary_handler_id
		tactics = p_tactics


class PossessionContext extends RefCounted:
	var _off: PossessionSide
	var _def: PossessionSide
	var _tuning: SimulationTuningConfig
	var _period: int
	var _regulation_periods: int
	var _clock_before: int
	var _clock_after: int
	var _shot_clock_remaining: int
	var _is_putback: bool
	var _prev_off_glass_active: bool
	var _prev_off_glass_dial: Gameplan.OffensiveGlassDial
	var _used_ato_bonus: bool
	var _foul_rate_multiplier: float
	var _home_court_shooting_delta_z: float
	var _derived: _DerivedPossessionState

	var off: PossessionSide:
		get:
			return _off

	var def: PossessionSide:
		get:
			return _def

	var tuning: SimulationTuningConfig:
		get:
			return _tuning

	var period: int:
		get:
			return _period

	var regulation_periods: int:
		get:
			return _regulation_periods

	var clock_before: int:
		get:
			return _clock_before

	var clock_after: int:
		get:
			return _clock_after

	var shot_clock_remaining: int:
		get:
			return _shot_clock_remaining

	var is_putback: bool:
		get:
			return _is_putback

	var score_margin: int:
		get:
			return _off._points - _def._points

	var is_clutch: bool:
		get:
			return _derived.is_clutch

	var used_ato_bonus: bool:
		get:
			return _used_ato_bonus

	var foul_rate_multiplier: float:
		get:
			return _foul_rate_multiplier

	var home_court_shooting_delta_z: float:
		get:
			return _home_court_shooting_delta_z

	var endgame_action: Gameplan.EndgameAction:
		get:
			return _derived.endgame_action

	var top_scorer_id: String:
		get:
			return _derived.top_scorer_id

	var primary_handler_id: String:
		get:
			return _derived.primary_handler_id

	var active_double_team_target_id: String:
		get:
			return _derived.tactics.active_double_team_target_id

	func _init(
		p_off: PossessionSide,
		p_def: PossessionSide,
		p_tuning: SimulationTuningConfig,
		p_period: int = 1,
		p_regulation_periods: int = 4,
		p_clock_before: int = 720,
		p_clock_after: int = -1,
		p_shot_clock_remaining: int = 24,
		p_is_putback: bool = false,
		p_prev_off_glass_active: bool = false,
		p_prev_off_glass_dial: Gameplan.OffensiveGlassDial = Gameplan.OffensiveGlassDial.BALANCED,
		p_used_ato_bonus: bool = false,
		p_foul_rate_multiplier: float = 1.0,
		p_home_court_shooting_delta_z: float = 0.0,
		p_precomputed_derived: _DerivedPossessionState = null
	) -> void:
		_off = p_off
		_def = p_def
		_tuning = p_tuning
		_period = p_period
		_regulation_periods = p_regulation_periods
		_clock_before = p_clock_before
		_clock_after = p_clock_before if p_clock_after < 0 else p_clock_after
		_shot_clock_remaining = p_shot_clock_remaining
		_is_putback = p_is_putback
		_prev_off_glass_active = p_prev_off_glass_active
		_prev_off_glass_dial = p_prev_off_glass_dial
		_used_ato_bonus = p_used_ato_bonus
		_foul_rate_multiplier = p_foul_rate_multiplier
		_home_court_shooting_delta_z = p_home_court_shooting_delta_z
		if p_precomputed_derived != null:
			_derived = p_precomputed_derived
		else:
			var eg_action: Gameplan.EndgameAction = PossessionMath.evaluate_endgame_action(
				_period,
				_regulation_periods,
				_clock_before,
				_shot_clock_remaining,
				_off._points,
				_def._points,
				_is_putback,
				_off._gameplan,
				_def._gameplan,
				_tuning
			)
			var clutch: bool = PossessionMath.is_clutch_time(
				_period,
				_regulation_periods,
				_clock_before,
				_off._points,
				_def._points
			)
			var top_id: String = PossessionMath._pick_top_scorer_id(_off._gameplan, _off._lineup, _off._eff)
			var handler_id: String = PossessionMath._pick_highest_rating_id(_off._lineup, _off._eff, "ball_handling", 0, _off._lineup.player_ids.size())
			var roll_id: String = PossessionMath._pick_highest_rating_id(_off._lineup, _off._eff, "inside_finishing", 3, _off._lineup.player_ids.size())
			var tactics_state: _TacticsState = PossessionMath._build_tactics_state(
				_off._gameplan,
				_def._gameplan,
				_off._lineup,
				_off._eff,
				_off._hot_off_ids,
				_prev_off_glass_active,
				_prev_off_glass_dial,
				eg_action,
				top_id,
				handler_id,
				roll_id,
				_tuning
			)
			_derived = _DerivedPossessionState.new(eg_action, clutch, top_id, handler_id, tactics_state)

	func with_post_clock_state(
		p_clock_after: int,
		p_off_energy_by_id: Dictionary,
		p_def_energy_by_id: Dictionary
	) -> PossessionContext:
		return PossessionContext.new(
			_off.with_energy(p_off_energy_by_id),
			_def.with_energy(p_def_energy_by_id),
			_tuning,
			_period,
			_regulation_periods,
			_clock_before,
			p_clock_after,
			_shot_clock_remaining,
			_is_putback,
			_prev_off_glass_active,
			_prev_off_glass_dial,
			_used_ato_bonus,
			_foul_rate_multiplier,
			_home_court_shooting_delta_z,
			_derived
		)

	func player_drain_multiplier(player_id: String, is_on_offense: bool) -> float:
		var own_gp: Gameplan = _off._gameplan if is_on_offense else _def._gameplan
		if own_gp == null:
			return 1.0
		var mult: float = 1.0
		match own_gp.pace:
			Gameplan.PaceDial.FAST:
				mult *= float(_tuning.get_value("tactics.dials.fast_pace_drain_multiplier"))
			Gameplan.PaceDial.SLOW:
				mult *= float(_tuning.get_value("tactics.dials.slow_pace_drain_multiplier"))
			_:
				pass

		if not is_on_offense:
			match own_gp.defensive_pressure:
				Gameplan.DefensivePressureDial.CONSERVATIVE:
					mult *= float(_tuning.get_value("tactics.dials.conservative_pressure_drain_multiplier"))
				Gameplan.DefensivePressureDial.AGGRESSIVE:
					mult *= float(_tuning.get_value("tactics.dials.aggressive_pressure_drain_multiplier"))
				_:
					pass
		else:
			if own_gp.offensive_scheme == OffensiveScheme.Scheme.PICK_AND_ROLL:
				if player_id == _derived.primary_handler_id:
					mult *= float(_tuning.get_value("tactics.offensive_schemes.pick_and_roll.handler_drain_mult"))
			elif own_gp.offensive_scheme == OffensiveScheme.Scheme.ISO_STAR:
				if player_id == _derived.top_scorer_id:
					mult *= float(_tuning.get_value("tactics.offensive_schemes.iso_star.star_drain_mult"))

		return mult


static func logit(p: float) -> float:
	var c: float = clampf(p, 1e-6, 1.0 - 1e-6)
	return log(c / (1.0 - c))


static func sigmoid(z: float) -> float:
	return 1.0 / (1.0 + exp(-clampf(z, -30.0, 30.0)))


static func is_clutch_time(
	period: int,
	regulation_periods: int,
	clock_seconds: int,
	home_score: int,
	away_score: int
) -> bool:
	return period >= regulation_periods and clock_seconds <= 120 and absi(home_score - away_score) <= 5


# ---------------------------------------------------------------------------
# Endgame Decision & Strong-Link Power-Law Usage
# ---------------------------------------------------------------------------

static func evaluate_endgame_action(
	period: int,
	regulation_periods: int,
	clock_before: int,
	shot_clock_remaining: int,
	off_points: int,
	def_points: int,
	is_putback: bool,
	off_gp: Gameplan,
	def_gp: Gameplan,
	tuning: SimulationTuningConfig
) -> Gameplan.EndgameAction:
	if period < regulation_periods or clock_before > 120:
		return Gameplan.EndgameAction.NONE

	var e_off: Gameplan = off_gp if off_gp != null else Gameplan.default_gameplan()
	var e_def: Gameplan = def_gp if def_gp != null else Gameplan.default_gameplan()
	var off_margin: int = off_points - def_points
	var def_margin: int = -off_margin
	var foul_up_3_max: int = int(tuning.get_value("tactics.endgame.foul_up_three_max_clock_seconds"))

	if e_def.foul_up_three != Gameplan.EndgameToggle.FORCE_OFF \
		and def_margin == 3 \
		and clock_before <= foul_up_3_max \
		and clock_before > 1:
		return Gameplan.EndgameAction.FOUL_UP_THREE

	if e_def.intentional_foul != Gameplan.EndgameToggle.FORCE_OFF and clock_before > 1:
		var force_foul: bool = e_def.intentional_foul == Gameplan.EndgameToggle.FORCE_ON and def_margin < 0
		var auto_foul: bool = (
			e_def.intentional_foul == Gameplan.EndgameToggle.AUTO
			and def_margin < 0
			and def_margin >= -8
			and shot_clock_remaining > clock_before
		)
		if force_foul or auto_foul:
			return Gameplan.EndgameAction.INTENTIONAL_FOUL

	if not is_putback and clock_before > 6 and e_off.bleed_clock != Gameplan.EndgameToggle.FORCE_OFF:
		var force_bleed: bool = e_off.bleed_clock == Gameplan.EndgameToggle.FORCE_ON
		var auto_bleed: bool = e_off.bleed_clock == Gameplan.EndgameToggle.AUTO and off_margin > 0 and off_margin <= 8
		if force_bleed or auto_bleed:
			return Gameplan.EndgameAction.BLEED_CLOCK

	if not is_putback and e_off.hurry_up_three != Gameplan.EndgameToggle.FORCE_OFF:
		var force_hurry: bool = e_off.hurry_up_three == Gameplan.EndgameToggle.FORCE_ON
		var auto_hurry: bool = e_off.hurry_up_three == Gameplan.EndgameToggle.AUTO and off_margin <= -3 and off_margin >= -12
		if force_hurry or auto_hurry:
			return Gameplan.EndgameAction.HURRY_UP_THREE

	return Gameplan.EndgameAction.NONE


static func pick_weakest_ft_shooter(lineup: Lineup, eff_by_id: Dictionary) -> String:
	var weakest_id: String = lineup.player_ids[0]
	var weakest_ft: float = (eff_by_id[weakest_id] as EffectiveRatings).get_by_key("free_throw")
	for i in range(1, lineup.player_ids.size()):
		var pid: String = lineup.player_ids[i]
		var ft: float = (eff_by_id[pid] as EffectiveRatings).get_by_key("free_throw")
		if ft < weakest_ft:
			weakest_ft = ft
			weakest_id = pid
	return weakest_id


static func compute_creation_score(eff: EffectiveRatings) -> float:
	return (
		0.24 * eff.get_by_key("inside_finishing")
		+ 0.20 * eff.get_by_key("mid_range")
		+ 0.22 * eff.get_by_key("three_point")
		+ 0.18 * eff.get_by_key("ball_handling")
		+ 0.10 * eff.get_by_key("offensive_iq")
		+ 0.06 * eff.get_by_key("speed")
	)


static func compute_usage_shares(ctx: PossessionContext, include_hot_usage: bool = true) -> Dictionary:
	var tactics: _TacticsState = ctx._derived.tactics
	var exponent: float = maxf(0.50, float(ctx._tuning.get_value("usage.power_law_exponent")) + tactics.usage_exponent_delta)
	var floor_val: float = float(ctx._tuning.get_value("usage.min_usage_floor"))
	var hot_pull: float = float(ctx._tuning.get_value("rhythm.hot_usage_pull"))
	var hot_ids: Dictionary = ctx._off._hot_usage_ids if include_hot_usage else {}
	var ids: PackedStringArray = ctx._off._lineup.player_ids
	var n: int = ids.size()
	var raw: Array[float] = []
	raw.resize(n)
	for i in range(n):
		var eff: EffectiveRatings = ctx._off._eff[ids[i]]
		var w: float = pow(maxf(1.0, compute_creation_score(eff) - 35.0), exponent)
		if hot_ids.has(ids[i]):
			w *= (1.0 + hot_pull)
		w *= float(tactics.usage_weight_multipliers.get(ids[i], 1.0))
		raw[i] = w

	var shares: Array[float] = []
	shares.resize(n)
	var locked: Array[bool] = []
	locked.resize(n)
	for i in range(n):
		locked[i] = false

	# Iteratively clamp below floor and renormalize remaining mass so sum == 1.0 and all >= floor.
	var remaining_mass: float = 1.0
	for _iter in range(n):
		var free_raw_sum: float = 0.0
		for i in range(n):
			if not locked[i]:
				free_raw_sum += raw[i]
		var newly_locked: bool = false
		if free_raw_sum <= 0.0:
			var free_count: int = 0
			for i in range(n):
				if not locked[i]:
					free_count += 1
			for i in range(n):
				if not locked[i]:
					shares[i] = remaining_mass / maxf(1.0, float(free_count))
			break
		for i in range(n):
			if locked[i]:
				continue
			var s: float = remaining_mass * (raw[i] / free_raw_sum)
			if s < floor_val:
				shares[i] = floor_val
				locked[i] = true
				remaining_mass -= floor_val
				newly_locked = true
			else:
				shares[i] = s
		if not newly_locked:
			break

	var result: Dictionary = {}
	for i in range(n):
		result[ids[i]] = shares[i]
	return result


static func compute_role_baseline_usage(eff: EffectiveRatings, tuning: SimulationTuningConfig) -> float:
	return clampf(0.20 + 0.006 * (compute_creation_score(eff) - tuning.rating_anchor), 0.12, 0.34)


static func compute_usage_overload_delta_z(
	usage_share: float,
	role_baseline: float,
	zone: ShotZone.Zone,
	tuning: SimulationTuningConfig
) -> float:
	var overload_pct: float = maxf(0.0, (usage_share - role_baseline) * 100.0)
	var slope: float = float(tuning.get_value("usage.overload_slope_per_pct"))
	var mult: float = float(tuning.get_value("usage.overload_interior_multiplier")) if ShotZone.is_interior(zone) else 1.0
	var curved: float = overload_pct * (1.0 + 0.03 * overload_pct)
	return slope * curved * mult


# ---------------------------------------------------------------------------
# Shot-Clock Phase, Pace & Transition Triggers
# ---------------------------------------------------------------------------

static func compute_transition_probability(trigger: int, ctx: PossessionContext) -> float:
	var tactics: _TacticsState = ctx._derived.tactics
	var p0: float = 0.140
	if trigger == TRIGGER_LIVE_BALL_STEAL:
		p0 += float(ctx._tuning.get_value("shot_clock.transition_steal_boost"))
	elif trigger == TRIGGER_LONG_REBOUND:
		p0 += float(ctx._tuning.get_value("shot_clock.transition_long_rebound_boost"))
	p0 = clampf((p0 + tactics.transition_prob_delta) * tactics.transition_prob_mult, 0.02, 0.85)
	var off_pace: float = 0.85 * _avg_rating(ctx._off._lineup, ctx._off._eff, "speed") + 0.15 * _avg_rating(ctx._off._lineup, ctx._off._eff, "stamina")
	var def_pace: float = 0.65 * _avg_rating(ctx._def._lineup, ctx._def._eff, "speed") + 0.25 * _avg_rating(ctx._def._lineup, ctx._def._eff, "defensive_iq") + 0.10 * _avg_rating(ctx._def._lineup, ctx._def._eff, "stamina")
	var b2b_drag: float = float(ctx._tuning.get_value("fatigue.b2b_other_drag")) * 4.0
	var b2b_z: float = (-b2b_drag if ctx._off._is_b2b else 0.0) + (b2b_drag if ctx._def._is_b2b else 0.0)
	return clampf(sigmoid(logit(p0) + 0.003 * (off_pace - def_pace) + b2b_z), 0.04, 0.78)


static func compute_late_clock_probabilities(ctx: PossessionContext) -> Dictionary:
	var def_pressure: float = 0.55 * _avg_rating(ctx._def._lineup, ctx._def._eff, "perimeter_defense") + 0.45 * _avg_rating(ctx._def._lineup, ctx._def._eff, "defensive_iq")
	var off_flow: float = 0.40 * _avg_rating(ctx._off._lineup, ctx._off._eff, "ball_handling") + 0.35 * _avg_rating(ctx._off._lineup, ctx._off._eff, "passing") + 0.25 * _avg_rating(ctx._off._lineup, ctx._off._eff, "offensive_iq")
	var diff: float = def_pressure - off_flow
	var late_dz: float = ctx._derived.tactics.late_clock_z_delta
	var late_or_desp: float = clampf(sigmoid(logit(0.19) + 0.004 * diff + late_dz), 0.06, 0.55)
	var desp_given_late: float = clampf(sigmoid(logit(0.32) + 0.003 * diff), 0.12, 0.55)
	var v_base: float = float(ctx._tuning.get_value("shot_clock.violation_24s_base_rate"))
	var p_cond_base: float = clampf(v_base / 0.06, 0.01, 0.50)
	var violation_24s_given_desp: float = clampf(sigmoid(logit(p_cond_base) + 0.004 * diff), 0.02, 0.40)
	return {
		"late_or_desp": late_or_desp,
		"desp_given_late": desp_given_late,
		"violation_24s_given_desp": violation_24s_given_desp,
	}


static func apply_pace_seconds_delta(
	elapsed: int,
	phase: ShotClockPhase.Phase,
	max_allowed: int,
	ctx: PossessionContext,
	rng: Xoshiro256PlusPlus
) -> int:
	var delta_f: float = ctx._derived.tactics.pace_seconds_delta
	if delta_f == 0.0 or phase != ShotClockPhase.Phase.HALF_COURT:
		return elapsed
	var delta_i: int = int(delta_f)
	var frac: float = absf(delta_f - float(delta_i))
	if frac > 0.0 and rng.chance(frac):
		delta_i += 1 if delta_f > 0.0 else -1
	return clampi(elapsed + delta_i, 1, max_allowed)


# ---------------------------------------------------------------------------
# Stage 1: Turnover & Live-Ball Steal
# ---------------------------------------------------------------------------

static func compute_turnover_breakdown(
	handler_eff: EffectiveRatings,
	clock_phase: ShotClockPhase.Phase,
	ctx: PossessionContext
) -> Dictionary:
	var tactics: _TacticsState = ctx._derived.tactics
	var anchor: float = ctx._tuning.rating_anchor
	var base_tov: float = maxf(0.01, float(ctx._tuning.get_value("possession_rates.base_turnover_rate")) - float(ctx._tuning.get_value("shot_clock.violation_24s_base_rate")))
	var off_sec: float = 0.45 * handler_eff.get_by_key("ball_handling") + 0.35 * _avg_rating(ctx._off._lineup, ctx._off._eff, "passing") + 0.20 * _avg_rating(ctx._off._lineup, ctx._off._eff, "offensive_iq")
	var def_dis: float = 0.55 * _avg_rating(ctx._def._lineup, ctx._def._eff, "perimeter_defense") + 0.30 * _avg_rating(ctx._def._lineup, ctx._def._eff, "defensive_iq") + 0.15 * _avg_rating(ctx._def._lineup, ctx._def._eff, "speed")
	var z: float = logit(base_tov) - 0.0020 * (off_sec - anchor) + 0.0015 * (def_dis - anchor)
	if clock_phase == ShotClockPhase.Phase.TRANSITION:
		z += 0.08
	elif clock_phase == ShotClockPhase.Phase.DESPERATION:
		z += 0.15

	var p_tov: float = clampf(sigmoid(z), 0.02, 0.36)
	if _lineup_has_position_trait(ctx._off._lineup, ctx._off._roster, PrimaryPosition.Position.PG, Trait.Id.FLOOR_GENERAL):
		p_tov *= float(ctx._tuning.get_value("traits.floor_general_tov_multiplier"))

	var base_steal_share: float = float(ctx._tuning.get_value("possession_rates.live_ball_steal_share"))
	var steal_edge: float = (0.60 * _avg_rating(ctx._def._lineup, ctx._def._eff, "perimeter_defense") + 0.40 * _avg_rating(ctx._def._lineup, ctx._def._eff, "speed")) - handler_eff.get_by_key("ball_handling")
	var steal_share: float = clampf(sigmoid(logit(base_steal_share) + 0.014 * steal_edge), 0.25, 0.85)

	if _lineup_has_trait(ctx._def._lineup, ctx._def._roster, Trait.Id.TWO_WAY_DISRUPTOR):
		var twd_mult: float = float(ctx._tuning.get_value("traits.two_way_disruptor_steal_multiplier"))
		var live_tov: float = p_tov * steal_share * twd_mult
		var dead_tov: float = p_tov * (1.0 - steal_share)
		var total_tov: float = live_tov + dead_tov
		p_tov = clampf(total_tov, 0.02, 0.42)
		steal_share = live_tov / total_tov if total_tov > 0.0 else base_steal_share

	var live_tov_t: float = p_tov * steal_share * tactics.live_steal_mult
	var dead_tov_t: float = p_tov * (1.0 - steal_share)
	if tactics.dead_ball_tov_z_delta != 0.0:
		dead_tov_t = sigmoid(logit(maxf(0.001, dead_tov_t)) + tactics.dead_ball_tov_z_delta)
	dead_tov_t *= tactics.dead_ball_tov_mult
	var total_tov_t: float = live_tov_t + dead_tov_t
	p_tov = clampf(total_tov_t, 0.02, 0.45)
	steal_share = live_tov_t / total_tov_t if total_tov_t > 0.0 else base_steal_share

	var off_score_margin: int = ctx.score_margin
	if absi(off_score_margin) >= 6:
		var urgency: float = clampf((float(absi(off_score_margin)) - 5.0) / 15.0, 0.0, 1.0)
		var tov_shift: float = 0.022 * urgency
		p_tov = clampf(p_tov + (tov_shift if off_score_margin > 0 else -tov_shift), 0.02, 0.45)

	return {
		"tov_prob": p_tov,
		"steal_share": steal_share,
	}


static func pick_stealer(ctx: PossessionContext, rng: Xoshiro256PlusPlus) -> String:
	var twd_mult: float = float(ctx._tuning.get_value("traits.two_way_disruptor_steal_multiplier"))
	var weights: Array[float] = []
	weights.resize(ctx._def._lineup.player_ids.size())
	for i in range(ctx._def._lineup.player_ids.size()):
		var pid: String = ctx._def._lineup.player_ids[i]
		var eff: EffectiveRatings = ctx._def._eff[pid]
		var player: Player = ctx._def._roster.get_player(pid)
		var score: float = 0.55 * eff.get_by_key("perimeter_defense") + 0.25 * eff.get_by_key("defensive_iq") + 0.20 * eff.get_by_key("speed")
		var w: float = pow(maxf(1.0, score - 30.0), 3.0)
		if player != null and player.has_trait(Trait.Id.TWO_WAY_DISRUPTOR):
			w *= twd_mult
		weights[i] = w
	return ctx._def._lineup.player_ids[_weighted_pick(weights, rng)]


# ---------------------------------------------------------------------------
# Stage 2: Non-Shooting Foul
# ---------------------------------------------------------------------------

static func compute_non_shooting_foul_probability(ctx: PossessionContext) -> float:
	var anchor: float = ctx._tuning.rating_anchor
	var base_nsf: float = float(ctx._tuning.get_value("possession_rates.non_shooting_foul_rate"))
	var off_draw: float = 0.55 * _avg_rating(ctx._off._lineup, ctx._off._eff, "offensive_iq") + 0.45 * _avg_rating(ctx._off._lineup, ctx._off._eff, "ball_handling")
	var def_disc: float = _avg_rating(ctx._def._lineup, ctx._def._eff, "defensive_iq")
	var p: float = clampf(sigmoid(logit(base_nsf) + 0.002 * (off_draw - anchor) - 0.0025 * (def_disc - anchor)), 0.015, 0.16)
	var mult: float = ctx._foul_rate_multiplier * ctx._derived.tactics.non_shooting_foul_mult
	return clampf(p * mult, 0.010, 0.22)


# ---------------------------------------------------------------------------
# Stage 3: Zone Routing (Axis 1 Rim Deterrence), Matchup (60/40 Hunt),
#          Openness Tier & Creation Tag
# ---------------------------------------------------------------------------

static func compute_zone_probabilities(
	shooter_eff: EffectiveRatings,
	clock_phase: ShotClockPhase.Phase,
	ctx: PossessionContext
) -> Dictionary:
	var tactics: _TacticsState = ctx._derived.tactics
	var a: float = ctx._tuning.rating_anchor
	var raw_inside: float = shooter_eff.get_by_key("inside_finishing")
	var raw_mid: float = shooter_eff.get_by_key("mid_range")
	var raw_tp: float = shooter_eff.get_by_key("three_point")
	var skill_mean: float = (raw_inside + raw_mid + raw_tp) / 3.0
	var inside: float = raw_inside - skill_mean
	var mid: float = raw_mid - skill_mean
	var tp: float = raw_tp - skill_mean
	var bh: float = shooter_eff.get_by_key("ball_handling") - skill_mean
	var oiq: float = shooter_eff.get_by_key("offensive_iq") - skill_mean
	var spd: float = shooter_eff.get_by_key("speed") - skill_mean

	var w_rim: float = float(ctx._tuning.get_value("shot_zones.at_rim.frequency")) * exp(0.014 * inside + 0.006 * spd + 0.004 * oiq)
	var w_smid: float = float(ctx._tuning.get_value("shot_zones.short_mid.frequency")) * exp(0.007 * inside + 0.007 * mid)
	var w_lmid: float = float(ctx._tuning.get_value("shot_zones.long_mid.frequency")) * exp(0.012 * mid - 0.006 * oiq)
	var w_c3: float = float(ctx._tuning.get_value("shot_zones.corner_3.frequency")) * exp(0.004 * tp + 0.004 * oiq)
	var w_ab3: float = float(ctx._tuning.get_value("shot_zones.above_break_3.frequency")) * exp(0.004 * tp + 0.004 * bh)

	match clock_phase:
		ShotClockPhase.Phase.TRANSITION:
			w_rim *= 1.45
			w_smid *= 0.65
			w_lmid *= 0.55
			w_c3 *= 1.10
			w_ab3 *= 0.95
		ShotClockPhase.Phase.LATE_CLOCK:
			w_rim *= 0.85
			w_lmid *= 1.15
			w_c3 *= 0.90
			w_ab3 *= 1.15
		ShotClockPhase.Phase.DESPERATION:
			w_rim *= 0.65
			w_smid *= 0.85
			w_lmid *= 1.25
			w_c3 *= 0.80
			w_ab3 *= 1.45

	# Axis 1: Rim Deterrence (Frequency Suppression away from At Rim)
	var weighted_sum: float = 0.0
	for i in range(ctx._def._lineup.player_ids.size()):
		var pid: String = ctx._def._lineup.player_ids[i]
		var d_eff: EffectiveRatings = ctx._def._eff[pid]
		var d: Player = ctx._def._roster.get_player(pid)
		var slot_pos: PrimaryPosition.Position = PrimaryPosition.slot_position(i)
		var h_eq: float = a + float(d.height_inches - PrimaryPosition.default_height_inches(slot_pos)) * 3.0
		var d_score: float = 0.60 * d_eff.get_by_key("interior_defense") + 0.25 * d_eff.get_by_key("defensive_iq") + 0.15 * h_eq
		weighted_sum += d_score * RIM_DETERRENCE_SLOT_WEIGHTS[i]

	var det_diff: float = weighted_sum - a
	if _lineup_has_trait(ctx._def._lineup, ctx._def._roster, Trait.Id.PAINT_ANCHOR):
		var pa_mult: float = float(ctx._tuning.get_value("traits.paint_anchor_rim_deterrence_multiplier"))
		if det_diff >= 0.0:
			det_diff = (det_diff + 5.0) * pa_mult
		else:
			det_diff = det_diff + 5.0 * pa_mult

	var rim_shift: float = clampf(0.016 * det_diff + tactics.rim_deterrence_bonus, -0.35, 0.85)
	w_rim *= exp(-rim_shift)
	w_smid *= exp(0.45 * rim_shift)
	w_lmid *= exp(0.45 * rim_shift)
	w_ab3 *= exp(0.20 * rim_shift)

	w_rim *= tactics.get_zone_mult(ShotZone.Zone.AT_RIM)
	w_smid *= tactics.get_zone_mult(ShotZone.Zone.SHORT_MID)
	w_lmid *= tactics.get_zone_mult(ShotZone.Zone.LONG_MID)
	w_c3 *= tactics.get_zone_mult(ShotZone.Zone.CORNER_3)
	w_ab3 *= tactics.get_zone_mult(ShotZone.Zone.ABOVE_BREAK_3)

	var total: float = w_rim + w_smid + w_lmid + w_c3 + w_ab3
	if total <= 0.0:
		total = 1.0
	var zone_probs: Dictionary = {
		ShotZone.Zone.AT_RIM: w_rim / total,
		ShotZone.Zone.SHORT_MID: w_smid / total,
		ShotZone.Zone.LONG_MID: w_lmid / total,
		ShotZone.Zone.CORNER_3: w_c3 / total,
		ShotZone.Zone.ABOVE_BREAK_3: w_ab3 / total,
	}

	if ctx.is_clutch and ctx._clock_after <= 45 and ctx.score_margin == -2:
		var w_rim_c: float = float(zone_probs[ShotZone.Zone.AT_RIM]) * 1.8
		var w_sm_c: float = float(zone_probs[ShotZone.Zone.SHORT_MID]) * 1.4
		var w_lm_c: float = float(zone_probs[ShotZone.Zone.LONG_MID])
		var w_c3_c: float = float(zone_probs[ShotZone.Zone.CORNER_3]) * 0.4
		var w_ab3_c: float = float(zone_probs[ShotZone.Zone.ABOVE_BREAK_3]) * 0.4
		var tot_c: float = w_rim_c + w_sm_c + w_lm_c + w_c3_c + w_ab3_c
		if tot_c > 0.0:
			zone_probs[ShotZone.Zone.AT_RIM] = w_rim_c / tot_c
			zone_probs[ShotZone.Zone.SHORT_MID] = w_sm_c / tot_c
			zone_probs[ShotZone.Zone.LONG_MID] = w_lm_c / tot_c
			zone_probs[ShotZone.Zone.CORNER_3] = w_c3_c / tot_c
			zone_probs[ShotZone.Zone.ABOVE_BREAK_3] = w_ab3_c / tot_c

	return zone_probs


static func select_primary_defender(
	shooter_slot: int,
	zone: ShotZone.Zone,
	shooter_id: String,
	ctx: PossessionContext,
	rng: Xoshiro256PlusPlus
) -> Dictionary:
	var def_lineup: Lineup = ctx._def._lineup
	var def_roster: Roster = ctx._def._roster
	var def_eff: Dictionary = ctx._def._eff
	var def_gameplan: Gameplan = ctx._def._gameplan
	var tactics: _TacticsState = ctx._derived.tactics
	var lineup_size: int = def_lineup.player_ids.size()
	var natural_slot: int = clampi(shooter_slot, 0, lineup_size - 1)

	# Step 1: Explicit key-matchup defender override (zero positional penalty)
	if def_gameplan != null and not shooter_id.is_empty():
		var override_def_id: String = def_gameplan.find_defender_override_for_target(shooter_id)
		if not override_def_id.is_empty() and def_lineup.contains(override_def_id):
			var ov_slot: int = _slot_index_in_lineup(def_lineup, override_def_id)
			return {
				"defender_id": override_def_id,
				"defender_slot": ov_slot,
				"was_weak_link_hunted": false,
				"is_rim_help": false,
				"was_key_matchup_override": true,
				"was_switched": false,
			}

	# Step 2: If natural defender is assigned elsewhere by override, swap into the vacated slot
	var assigned_slot: int = natural_slot
	var has_override_swap: bool = false
	if def_gameplan != null:
		var nat_def_id: String = def_lineup.player_ids[natural_slot]
		var busy_target_id: String = def_gameplan.find_target_override_for_defender(nat_def_id)
		if not busy_target_id.is_empty() and busy_target_id != shooter_id:
			for i in range(lineup_size):
				var cand_id: String = def_lineup.player_ids[i]
				if def_gameplan.find_target_override_for_defender(cand_id).is_empty():
					assigned_slot = i
					has_override_swap = true
					break

	# Step 3: Perimeter weak-link hunting (respecting schemes & Lockdown Defender)
	if ShotZone.is_perimeter(zone):
		var weakest_slot: int = assigned_slot
		var weakest_score: float = _perimeter_def_score(def_eff[def_lineup.player_ids[assigned_slot]])
		var assigned_score: float = weakest_score
		for i in range(lineup_size):
			var score: float = _perimeter_def_score(def_eff[def_lineup.player_ids[i]])
			if score < weakest_score:
				weakest_score = score
				weakest_slot = i
		var hunt_share: float = float(ctx._tuning.get_value("possession_rates.weak_link_hunt_share"))
		hunt_share = clampf((hunt_share + tactics.weak_link_hunt_bonus) * tactics.weak_link_hunt_mult, 0.0, 0.85)
		var assigned_defender: Player = def_roster.get_player(def_lineup.player_ids[assigned_slot])
		if assigned_defender != null and assigned_defender.has_trait(Trait.Id.LOCKDOWN_DEFENDER):
			hunt_share *= 0.50
		if weakest_slot != assigned_slot and weakest_score < assigned_score - 0.01 and rng.chance(hunt_share):
			return {
				"defender_id": def_lineup.player_ids[weakest_slot],
				"defender_slot": weakest_slot,
				"was_weak_link_hunted": true,
				"is_rim_help": false,
				"was_key_matchup_override": false,
				"was_switched": false,
			}

	# Step 4: Switch Everything exposes random non-natural matchups (Height/Weight mismatch)
	if tactics.switch_mismatch_rate > 0.0 and lineup_size > 1 and rng.chance(tactics.switch_mismatch_rate):
		var offset: int = rng.next_int(1, lineup_size)
		var switch_slot: int = (assigned_slot + offset) % lineup_size
		return {
			"defender_id": def_lineup.player_ids[switch_slot],
			"defender_slot": switch_slot,
			"was_weak_link_hunted": false,
			"is_rim_help": false,
			"was_key_matchup_override": false,
			"was_switched": true,
		}

	if ShotZone.is_perimeter(zone):
		return {
			"defender_id": def_lineup.player_ids[assigned_slot],
			"defender_slot": assigned_slot,
			"was_weak_link_hunted": false,
			"is_rim_help": false,
			"was_key_matchup_override": false,
			"was_switched": false,
		}

	# Step 5: Interior center rim help 40% of the time when shooter is not slot 4 and no override swap
	if not has_override_swap and assigned_slot != 4 and rng.chance(0.40):
		return {
			"defender_id": def_lineup.player_ids[4],
			"defender_slot": 4,
			"was_weak_link_hunted": false,
			"is_rim_help": true,
			"was_key_matchup_override": false,
			"was_switched": false,
		}
	return {
		"defender_id": def_lineup.player_ids[assigned_slot],
		"defender_slot": assigned_slot,
		"was_weak_link_hunted": false,
		"is_rim_help": false,
		"was_key_matchup_override": false,
		"was_switched": false,
	}


static func compute_height_mismatch_inches(
	shooter: Player,
	shooter_slot: int,
	defender: Player,
	defender_slot: int,
	is_rim_help: bool,
	was_switched: bool = false,
	ctx: PossessionContext = null
) -> float:
	var mm: float
	if is_rim_help:
		var def_rel: float = float(defender.height_inches - PrimaryPosition.default_height_inches(PrimaryPosition.slot_position(defender_slot)))
		var off_rel: float = float(shooter.height_inches - PrimaryPosition.default_height_inches(PrimaryPosition.slot_position(shooter_slot)))
		mm = def_rel - off_rel
	else:
		mm = float(defender.height_inches - shooter.height_inches)
	return _apply_switch_mismatch_mult(mm, was_switched, ctx)


static func compute_weight_mismatch_lbs(
	shooter: Player,
	shooter_slot: int,
	defender: Player,
	defender_slot: int,
	is_rim_help: bool,
	was_switched: bool = false,
	ctx: PossessionContext = null
) -> float:
	var mm: float
	if is_rim_help:
		var def_rel: float = float(defender.weight_lbs - PrimaryPosition.default_weight_lbs(PrimaryPosition.slot_position(defender_slot)))
		var off_rel: float = float(shooter.weight_lbs - PrimaryPosition.default_weight_lbs(PrimaryPosition.slot_position(shooter_slot)))
		mm = def_rel - off_rel
	else:
		mm = float(defender.weight_lbs - shooter.weight_lbs)
	return _apply_switch_mismatch_mult(mm, was_switched, ctx)


static func _apply_switch_mismatch_mult(mm: float, was_switched: bool, ctx: PossessionContext) -> float:
	if was_switched and ctx != null and ctx._derived.tactics.mismatch_exposure_mult != 1.0:
		return mm * ctx._derived.tactics.mismatch_exposure_mult
	return mm


static func _is_clutch_trailing(ctx: PossessionContext) -> bool:
	return ctx.is_clutch and ctx._clock_after <= 45 and ctx.score_margin < 0 and ctx.score_margin >= -3


static func compute_openness_probabilities(
	zone: ShotZone.Zone,
	clock_phase: ShotClockPhase.Phase,
	shooter_id: String,
	defender_id: String,
	ctx: PossessionContext
) -> Array[float]:
	var tactics: _TacticsState = ctx._derived.tactics
	var off_lineup: Lineup = ctx._off._lineup
	var off_eff: Dictionary = ctx._off._eff
	var shooter_eff: EffectiveRatings = off_eff[shooter_id]
	var def_lineup: Lineup = ctx._def._lineup
	var def_eff: Dictionary = ctx._def._eff
	var defender_eff: EffectiveRatings = def_eff[defender_id]
	var def_energy_by_id: Dictionary = ctx._def._energy_by_id
	var tuning: SimulationTuningConfig = ctx._tuning
	var base: Array = BASE_OPENNESS_DIST[zone]

	var teammate_3pt: float = _avg_teammate_rating(off_lineup, off_eff, shooter_id, "three_point")
	var off_spacing: float = (
		0.40 * teammate_3pt
		+ 0.25 * _avg_rating(off_lineup, off_eff, "passing")
		+ 0.20 * _avg_rating(off_lineup, off_eff, "offensive_iq")
		+ 0.15 * shooter_eff.get_by_key("speed")
	)
	var primary_def_skill: float = defender_eff.get_by_key("interior_defense") if ShotZone.is_interior(zone) else defender_eff.get_by_key("perimeter_defense")
	var def_closeout: float = (
		0.40 * _avg_rating(def_lineup, def_eff, "defensive_iq")
		+ 0.25 * _avg_rating(def_lineup, def_eff, "speed")
		+ 0.35 * primary_def_skill
	)
	if tuning != null:
		if not def_energy_by_id.is_empty():
			var fat_pen_sum: float = 0.0
			for dpid in def_lineup.player_ids:
				var d_energy: float = float(def_energy_by_id.get(dpid, 1.0))
				fat_pen_sum += compute_fatigue_closeout_penalty(d_energy, tuning)
			def_closeout -= (fat_pen_sum / maxf(1.0, float(def_lineup.player_ids.size()))) * 24.0
		if ctx._def._is_b2b:
			def_closeout -= float(tuning.get_value("fatigue.b2b_other_drag")) * 80.0
	var max_tm_creation: float = 0.0
	for opid in off_lineup.player_ids:
		if opid != shooter_id:
			max_tm_creation = maxf(max_tm_creation, compute_creation_score(off_eff[opid]))
	var star_gravity: float = maxf(0.0, max_tm_creation - 84.0) * 0.240
	var ato_open_tilt: float = float(tuning.get_value("timeout.ato_open_tilt")) if ctx._used_ato_bonus else 0.0
	if _is_clutch_trailing(ctx):
		ato_open_tilt += 0.45
	var shift: float = 0.0025 * (off_spacing - def_closeout) + star_gravity + ato_open_tilt * 1.5
	shift += tactics.get_openness_shift(zone)
	if zone == ShotZone.Zone.AT_RIM and tactics.blitz_rim_dump_openness_shift != 0.0 and shooter_id != tactics.top_scorer_id:
		shift += tactics.blitz_rim_dump_openness_shift
	if not tactics.active_double_team_target_id.is_empty():
		if shooter_id == tactics.active_double_team_target_id:
			shift += tactics.double_team_target_openness_shift
		else:
			shift += tactics.double_team_teammate_openness_shift
	if clock_phase == ShotClockPhase.Phase.TRANSITION:
		shift += 0.35
	elif clock_phase == ShotClockPhase.Phase.LATE_CLOCK:
		shift -= 0.30
	elif clock_phase == ShotClockPhase.Phase.DESPERATION:
		shift -= 0.65
	if ctx._is_putback:
		shift -= 0.50

	var weights: Array[float] = []
	weights.resize(4)
	var total: float = 0.0
	for t in range(4):
		var w: float = float(base[t]) * exp(shift * (float(t) - 1.5))
		weights[t] = w
		total += w
	if total <= 0.0:
		total = 1.0
	for t in range(4):
		weights[t] /= total
	return weights


static func apply_pull_up_openness_shift(
	zone: ShotZone.Zone,
	creation: ShotCreation.Tag,
	openness: ShotQuality.Tier,
	ctx: PossessionContext,
	rng: Xoshiro256PlusPlus
) -> ShotQuality.Tier:
	var pull_up_shift: float = ctx._derived.tactics.pull_up_perimeter_openness_shift
	if pull_up_shift == 0.0 or creation != ShotCreation.Tag.PULL_UP:
		return openness
	if zone != ShotZone.Zone.ABOVE_BREAK_3 and zone != ShotZone.Zone.LONG_MID:
		return openness
	var shift_prob: float = clampf(absf(pull_up_shift) * 2.0, 0.0, 0.8)
	if pull_up_shift > 0.0 and openness < ShotQuality.Tier.WIDE_OPEN:
		if rng.chance(shift_prob):
			return (int(openness) + 1) as ShotQuality.Tier
	elif pull_up_shift < 0.0 and openness > ShotQuality.Tier.VERY_TIGHT:
		if rng.chance(shift_prob):
			return (int(openness) - 1) as ShotQuality.Tier
	return openness


static func compute_catch_and_shoot_probability(
	zone: ShotZone.Zone,
	openness: ShotQuality.Tier,
	clock_phase: ShotClockPhase.Phase,
	shooter_id: String,
	ctx: PossessionContext
) -> float:
	if ctx._is_putback:
		return 0.0
	var tactics: _TacticsState = ctx._derived.tactics
	var shooter_eff: EffectiveRatings = ctx._off._eff[shooter_id]
	var a: float = ctx._tuning.rating_anchor
	var base_cs: float = float(BASE_CATCH_AND_SHOOT_SHARE[zone])
	var avg_tm_pass: float = _avg_teammate_rating(ctx._off._lineup, ctx._off._eff, shooter_id, "passing")
	var z: float = logit(base_cs) + 0.015 * (avg_tm_pass - a) - 0.010 * (shooter_eff.get_by_key("ball_handling") - a)
	match openness:
		ShotQuality.Tier.WIDE_OPEN:
			z += 0.45
		ShotQuality.Tier.OPEN:
			z += 0.20
		ShotQuality.Tier.TIGHT:
			z -= 0.25
		ShotQuality.Tier.VERY_TIGHT:
			z -= 0.55
	if clock_phase == ShotClockPhase.Phase.LATE_CLOCK:
		z -= 0.45
	elif clock_phase == ShotClockPhase.Phase.DESPERATION:
		z -= 0.95
	z += tactics.catch_and_shoot_z_delta
	if not tactics.active_double_team_target_id.is_empty() and shooter_id != tactics.active_double_team_target_id:
		z += tactics.double_team_teammate_cs_z_bonus
	return clampf(sigmoid(z), 0.03, 0.98)


static func baseline_context_z(zone: ShotZone.Zone, tuning: SimulationTuningConfig) -> float:
	var base_open: Array = BASE_OPENNESS_DIST[zone]
	var open_z: float = 0.0
	var tiers: Array[ShotQuality.Tier] = ShotQuality.all()
	for i in range(tiers.size()):
		open_z += float(base_open[i]) * float(tuning.get_value("openness.%s" % ShotQuality.config_key(tiers[i])))
	var base_cs: float = float(BASE_CATCH_AND_SHOOT_SHARE[zone])
	var cs_dz: float = float(tuning.get_value("creation.catch_and_shoot_delta_z"))
	var pu_dz: float = float(tuning.get_value("creation.pull_up_delta_z"))
	var late_dz: float = float(tuning.get_value("shot_clock.late_clock_delta_z"))
	var desp_dz: float = float(tuning.get_value("shot_clock.desperation_delta_z"))
	return open_z + base_cs * cs_dz + (1.0 - base_cs) * pu_dz + 0.13 * late_dz + 0.06 * desp_dz


# ---------------------------------------------------------------------------
# Stage 4: Block Check
# ---------------------------------------------------------------------------

static func compute_block_probability(
	zone: ShotZone.Zone,
	openness: ShotQuality.Tier,
	shooter_id: String,
	defender_id: String,
	height_mismatch_inches: float,
	ctx: PossessionContext
) -> float:
	var shooter_eff: EffectiveRatings = ctx._off._eff[shooter_id]
	var defender: Player = ctx._def._roster.get_player(defender_id)
	var defender_eff: EffectiveRatings = ctx._def._eff[defender_id]
	var a: float = ctx._tuning.rating_anchor
	var base_blk: float = float(ctx._tuning.get_value("shot_zones.%s.block_rate" % ShotZone.config_key(zone)))
	var def_blk: float
	if ShotZone.is_interior(zone):
		def_blk = (
			0.55 * defender_eff.get_by_key("interior_defense")
			+ 0.30 * defender_eff.get_by_key("vertical")
			+ 0.15 * defender_eff.get_by_key("defensive_iq")
			+ 2.0 * height_mismatch_inches
		)
	else:
		def_blk = (
			0.45 * defender_eff.get_by_key("perimeter_defense")
			+ 0.35 * defender_eff.get_by_key("vertical")
			+ 0.20 * defender_eff.get_by_key("speed")
			+ 1.5 * height_mismatch_inches
		)
	var off_avoid: float = 0.55 * shooter_eff.get_by_key("vertical") + 0.45 * shooter_eff.get_by_key("offensive_iq")
	var z: float = logit(base_blk) + 0.0035 * (def_blk - a) - 0.0018 * (off_avoid - a)
	match openness:
		ShotQuality.Tier.VERY_TIGHT:
			z += 0.30
		ShotQuality.Tier.OPEN:
			z -= 0.45
		ShotQuality.Tier.WIDE_OPEN:
			z -= 0.90
	var p: float = clampf(sigmoid(z), 0.001, 0.45)
	if ShotZone.is_interior(zone):
		var has_anchor: bool = (defender != null and defender.has_trait(Trait.Id.PAINT_ANCHOR)) or _lineup_has_trait(ctx._def._lineup, ctx._def._roster, Trait.Id.PAINT_ANCHOR)
		if has_anchor:
			p = clampf(p * float(ctx._tuning.get_value("traits.paint_anchor_block_multiplier")), 0.001, 0.50)
		p = clampf(p * ctx._derived.tactics.interior_block_mult, 0.001, 0.55)
	return p


static func pick_blocker(
	zone: ShotZone.Zone,
	primary_defender_id: String,
	ctx: PossessionContext,
	rng: Xoshiro256PlusPlus
) -> String:
	var is_int: bool = ShotZone.is_interior(zone)
	var def_lineup: Lineup = ctx._def._lineup
	var weights: Array[float] = []
	weights.resize(def_lineup.player_ids.size())
	for i in range(def_lineup.player_ids.size()):
		var pid: String = def_lineup.player_ids[i]
		var eff: EffectiveRatings = ctx._def._eff[pid]
		var d: Player = ctx._def._roster.get_player(pid)
		var def_key: String = "interior_defense" if is_int else "perimeter_defense"
		var score: float = 0.60 * eff.get_by_key(def_key) + 0.40 * eff.get_by_key("vertical")
		var w: float = maxf(1.0, score - 20.0)
		if pid == primary_defender_id:
			w *= 3.0
		if is_int and d != null and d.has_trait(Trait.Id.PAINT_ANCHOR):
			w *= 1.35
		weights[i] = w
	return def_lineup.player_ids[_weighted_pick(weights, rng)]


# ---------------------------------------------------------------------------
# Stage 5: Shooting Foul, And-1, Free Throw & Decomposed Make Check
# ---------------------------------------------------------------------------

static func compute_shooting_foul_probability(
	zone: ShotZone.Zone,
	openness: ShotQuality.Tier,
	shooter_id: String,
	defender_id: String,
	weight_mismatch_lbs: float,
	ctx: PossessionContext
) -> float:
	var shooter: Player = ctx._off._roster.get_player(shooter_id)
	var shooter_eff: EffectiveRatings = ctx._off._eff[shooter_id]
	var defender_eff: EffectiveRatings = ctx._def._eff[defender_id]
	var a: float = ctx._tuning.rating_anchor
	var base_sf: float = float(ctx._tuning.get_value("shot_zones.%s.shooting_foul_rate" % ShotZone.config_key(zone)))
	var skill_key: String = "inside_finishing" if ShotZone.is_interior(zone) else "ball_handling"
	var off_fd: float = (
		0.45 * shooter_eff.get_by_key("offensive_iq")
		+ 0.30 * shooter_eff.get_by_key("strength")
		+ 0.25 * shooter_eff.get_by_key(skill_key)
		- 0.06 * weight_mismatch_lbs
	)
	var z: float = logit(base_sf) + 0.003 * (off_fd - a) - 0.003 * (defender_eff.get_by_key("defensive_iq") - a)
	match openness:
		ShotQuality.Tier.VERY_TIGHT:
			z += 0.25
		ShotQuality.Tier.OPEN:
			z -= 0.40
		ShotQuality.Tier.WIDE_OPEN:
			z -= 0.85
	if zone == ShotZone.Zone.AT_RIM and shooter != null and shooter.has_trait(Trait.Id.RIM_FINISHER):
		z += 0.18
	var p: float = clampf(sigmoid(z), 0.002, 0.55)
	var tac_mult: float = ctx._derived.tactics.interior_shooting_foul_mult if ShotZone.is_interior(zone) else ctx._derived.tactics.perimeter_shooting_foul_mult
	return clampf(p * ctx._foul_rate_multiplier * tac_mult, 0.002, 0.65)


static func compute_and_one_probability(
	zone: ShotZone.Zone,
	shooter: Player,
	shooter_eff: EffectiveRatings,
	defender_eff: EffectiveRatings,
	weight_mismatch_lbs: float,
	is_clutch: bool,
	tuning: SimulationTuningConfig
) -> float:
	var a: float = tuning.rating_anchor
	var is_3pt: bool = ShotZone.is_three_pointer(zone)
	var base_ao: float = float(tuning.get_value("possession_rates.three_point_and_one_share")) if is_3pt else float(tuning.get_value("possession_rates.two_point_and_one_share"))
	var off_finish: float
	var def_skill: float
	if is_3pt:
		off_finish = shooter_eff.get_by_key("three_point")
		def_skill = defender_eff.get_by_key("perimeter_defense")
	else:
		off_finish = (
			0.45 * shooter_eff.get_by_key("inside_finishing")
			+ 0.30 * shooter_eff.get_by_key("strength")
			+ 0.15 * shooter_eff.get_by_key("vertical")
			+ 0.10 * shooter_eff.get_by_key("durability")
		)
		def_skill = defender_eff.get_by_key("interior_defense")
	var z: float = logit(base_ao) + 0.018 * (off_finish - a) - 0.010 * (def_skill - a) - 0.002 * weight_mismatch_lbs
	if zone == ShotZone.Zone.AT_RIM and shooter != null and shooter.has_trait(Trait.Id.RIM_FINISHER):
		z += 0.22
	if is_clutch and shooter != null and shooter.has_trait(Trait.Id.CLUTCH):
		z += float(tuning.get_value("traits.clutch_delta_z"))
	return clampf(sigmoid(z), 0.03, 0.65)


static func compute_free_throw_probability(
	shooter: Player,
	shooter_eff: EffectiveRatings,
	is_clutch: bool,
	tuning: SimulationTuningConfig
) -> float:
	var a: float = tuning.rating_anchor
	var base_ft: float = float(tuning.get_value("possession_rates.free_throw_base_pct"))
	var z: float = logit(base_ft) + 0.011 * (shooter_eff.get_by_key("free_throw") - a)
	if is_clutch and shooter != null and shooter.has_trait(Trait.Id.CLUTCH):
		z += float(tuning.get_value("traits.clutch_delta_z"))
	return clampf(sigmoid(z), 0.35, 0.98)


static func compute_shot_make_probability(
	zone: ShotZone.Zone,
	openness: ShotQuality.Tier,
	creation: ShotCreation.Tag,
	clock_phase: ShotClockPhase.Phase,
	shooter_id: String,
	usage_share: float,
	defender_id: String,
	height_mismatch_inches: float,
	weight_mismatch_lbs: float,
	ctx: PossessionContext,
	rhythm_delta_z: float = 0.0
) -> float:
	var shooter: Player = ctx._off._roster.get_player(shooter_id)
	var shooter_eff: EffectiveRatings = ctx._off._eff[shooter_id]
	var defender: Player = ctx._def._roster.get_player(defender_id)
	var defender_eff: EffectiveRatings = ctx._def._eff[defender_id]
	var tuning: SimulationTuningConfig = ctx._tuning
	var a: float = tuning.rating_anchor
	var zkey: String = ShotZone.config_key(zone)
	var base_fg: float = float(tuning.get_value("shot_zones.%s.base_fg_pct" % zkey))
	var base_blk: float = float(tuning.get_value("shot_zones.%s.block_rate" % zkey))
	var p_unblocked: float = clampf(base_fg / maxf(0.10, 1.0 - base_blk), 0.05, 0.95)
	var z_base: float = logit(p_unblocked) - baseline_context_z(zone, tuning)

	var dz_open: float = float(tuning.get_value("openness.%s" % ShotQuality.config_key(openness)))
	var dz_creation: float = float(tuning.get_value("creation.catch_and_shoot_delta_z")) if creation == ShotCreation.Tag.CATCH_AND_SHOOT else float(tuning.get_value("creation.pull_up_delta_z"))
	var dz_clock: float = 0.0
	if clock_phase == ShotClockPhase.Phase.LATE_CLOCK:
		dz_clock = float(tuning.get_value("shot_clock.late_clock_delta_z"))
	elif clock_phase == ShotClockPhase.Phase.DESPERATION:
		dz_clock = float(tuning.get_value("shot_clock.desperation_delta_z"))

	var r_shooter: float = _zone_shooter_rating(zone, shooter_eff)
	var r_defender: float = _zone_defender_rating(zone, defender_eff)
	var off_diff: float = r_shooter - a
	var eff_off_diff: float = off_diff * 0.15 if off_diff < 0.0 else (off_diff + maxf(0.0, off_diff - 12.0) * 3.0)
	var dz_off: float = tuning.alpha_off * eff_off_diff
	var dz_def: float = -tuning.alpha_def * (r_defender - a) - 0.022 * height_mismatch_inches
	if ShotZone.is_interior(zone):
		dz_def -= 0.0020 * weight_mismatch_lbs

	var role_base: float = compute_role_baseline_usage(shooter_eff, tuning)
	var dz_usage: float = compute_usage_overload_delta_z(usage_share, role_base, zone, tuning)

	var dz_traits: float = 0.0
	if shooter_eff.positional_multiplier < 0.85:
		dz_traits -= (1.0 - shooter_eff.positional_multiplier) * 3.60
	elif shooter_eff.positional_multiplier < 0.99:
		dz_traits -= (1.0 - shooter_eff.positional_multiplier) * 2.20
	if shooter != null:
		if shooter.is_playing_hurt():
			dz_traits -= 0.125 + 0.045 * clampf((78.0 - r_shooter) / 15.0, 0.0, 1.0)
		if shooter.has_trait(Trait.Id.SHOT_CREATOR) and creation == ShotCreation.Tag.PULL_UP and zone != ShotZone.Zone.AT_RIM:
			var relief: float = 1.0 - float(tuning.get_value("traits.shot_creator_contest_factor"))
			dz_traits += 0.160
			if dz_open < 0.0:
				dz_traits += -dz_open * relief
			if ShotQuality.is_contested(openness) and dz_def < 0.0:
				dz_traits += -dz_def * relief
			if clock_phase == ShotClockPhase.Phase.LATE_CLOCK and dz_clock < 0.0:
				dz_traits += -dz_clock * relief
		if shooter.has_trait(Trait.Id.SHARPSHOOTER) and ShotZone.is_three_pointer(zone) and (creation == ShotCreation.Tag.CATCH_AND_SHOOT or ShotQuality.is_open(openness)):
			dz_traits += float(tuning.get_value("traits.sharpshooter_delta_z"))
		if shooter.has_trait(Trait.Id.RIM_FINISHER) and zone == ShotZone.Zone.AT_RIM and ShotQuality.is_contested(openness):
			dz_traits += float(tuning.get_value("traits.rim_finisher_delta_z"))
		if shooter.has_trait(Trait.Id.GLASS_CLEANER) and ctx._is_putback:
			dz_traits += 0.10
		if ctx.is_clutch and shooter.has_trait(Trait.Id.CLUTCH):
			dz_traits += float(tuning.get_value("traits.clutch_delta_z"))

	if defender != null:
		if defender.has_trait(Trait.Id.TWO_WAY_DISRUPTOR) and ShotZone.is_perimeter(zone):
			dz_traits += float(tuning.get_value("traits.two_way_disruptor_contest_delta_z"))
		if defender.has_trait(Trait.Id.LOCKDOWN_DEFENDER):
			dz_traits += float(tuning.get_value("traits.lockdown_defender_delta_z"))
		if defender.has_trait(Trait.Id.PAINT_ANCHOR) and zone == ShotZone.Zone.AT_RIM:
			dz_traits -= 0.08

	var shooter_energy: float = float(ctx._off._energy_by_id.get(shooter_id, 1.0))
	var defender_energy: float = float(ctx._def._energy_by_id.get(defender_id, 1.0))
	var shooter_fatigue_dz: float = compute_fatigue_delta_z(shooter_energy, tuning)
	var defender_fatigue_relief_dz: float = -0.35 * compute_fatigue_delta_z(defender_energy, tuning)
	var b2b_dz: float = float(tuning.get_value("fatigue.b2b_shooting_delta_z")) if ctx._off._is_b2b else 0.0
	var hca_dz: float = ctx._home_court_shooting_delta_z
	var ato_dz: float = float(tuning.get_value("timeout.ato_delta_z")) if ctx._used_ato_bonus else 0.0
	var tactics_dz: float = _compute_tactics_delta_z(shooter_id, shooter, ctx._derived.tactics)
	var extra_dz: float = shooter_fatigue_dz + defender_fatigue_relief_dz + rhythm_delta_z + b2b_dz + hca_dz + ato_dz + tactics_dz
	if _is_clutch_trailing(ctx):
		extra_dz += 0.56

	var p_min: float = float(tuning.get_value("clamps.shot_prob_min"))
	var p_max: float = float(tuning.get_value("clamps.shot_prob_max"))
	return clampf(sigmoid(z_base + dz_open + dz_creation + dz_clock + dz_off + dz_def + dz_usage + dz_traits + extra_dz), p_min, p_max)


# ---------------------------------------------------------------------------
# Stage 6: Assists & Rebounds
# ---------------------------------------------------------------------------

static func compute_assist_probability(
	zone: ShotZone.Zone,
	creation: ShotCreation.Tag,
	shooter_id: String,
	ctx: PossessionContext
) -> float:
	if ctx._is_putback:
		return 0.0
	var a: float = ctx._tuning.rating_anchor
	var base_ast: float = float(ctx._tuning.get_value("shot_zones.%s.assist_rate" % ShotZone.config_key(zone)))
	var base_cs: float = float(BASE_CATCH_AND_SHOOT_SHARE[zone])
	var creation_delta: float = (0.75 * (1.0 - base_cs)) if creation == ShotCreation.Tag.CATCH_AND_SHOOT else (-0.75 * base_cs)
	var avg_tm_pass: float = _avg_teammate_rating(ctx._off._lineup, ctx._off._eff, shooter_id, "passing")
	var ast_tactics_dz: float = ctx._derived.tactics.assist_z_delta
	return clampf(sigmoid(logit(base_ast) + 0.018 * (avg_tm_pass - a) + creation_delta + ast_tactics_dz), 0.05, 0.99)


static func pick_assister(
	shooter_id: String,
	off_lineup: Lineup,
	off_eff: Dictionary,
	rng: Xoshiro256PlusPlus
) -> String:
	var candidate_ids: Array[String] = []
	var weights: Array[float] = []
	for pid in off_lineup.player_ids:
		if pid == shooter_id:
			continue
		var eff: EffectiveRatings = off_eff[pid]
		candidate_ids.append(pid)
		weights.append(pow(maxf(1.0, eff.get_by_key("passing") - 30.0), 3.4))
	if candidate_ids.is_empty():
		return off_lineup.player_ids[0]
	return candidate_ids[_weighted_pick(weights, rng)]


static func compute_orb_probability(base_orb_rate: float, ctx: PossessionContext) -> float:
	return _compute_orb_probability_impl(base_orb_rate, ctx, true)


static func compute_ft_orb_probability(ctx: PossessionContext) -> float:
	var base_ft_orb: float = float(ctx._tuning.get_value("possession_rates.ft_missed_orb_rate"))
	return _compute_orb_probability_impl(base_ft_orb, ctx, false)


static func _compute_orb_probability_impl(
	base_orb_rate: float,
	ctx: PossessionContext,
	apply_tactics_and_margin: bool
) -> float:
	var off_lineup: Lineup = ctx._off._lineup
	var off_roster: Roster = ctx._off._roster
	var off_eff: Dictionary = ctx._off._eff
	var def_lineup: Lineup = ctx._def._lineup
	var def_roster: Roster = ctx._def._roster
	var def_eff: Dictionary = ctx._def._eff
	var tuning: SimulationTuningConfig = ctx._tuning
	var off_sum: float = 0.0
	var def_sum: float = 0.0
	for i in range(off_lineup.player_ids.size()):
		var opid: String = off_lineup.player_ids[i]
		off_sum += _rebound_score(off_roster.get_player(opid), i, off_eff[opid], tuning.rating_anchor)
	for i in range(def_lineup.player_ids.size()):
		var dpid: String = def_lineup.player_ids[i]
		def_sum += _rebound_score(def_roster.get_player(dpid), i, def_eff[dpid], tuning.rating_anchor)
	var b2b_reb_drag: float = float(tuning.get_value("fatigue.b2b_other_drag")) * 100.0
	var avg_off: float = off_sum / maxf(1.0, float(off_lineup.player_ids.size())) - (b2b_reb_drag if ctx._off._is_b2b else 0.0)
	var avg_def: float = def_sum / maxf(1.0, float(def_lineup.player_ids.size())) - (b2b_reb_drag if ctx._def._is_b2b else 0.0)
	var tactics_orb_delta: float = ctx._derived.tactics.orb_rate_delta if apply_tactics_and_margin else 0.0
	var adj_base: float = clampf(base_orb_rate + tactics_orb_delta, 0.04, 0.65)
	var orb_prob: float = clampf(sigmoid(logit(adj_base) + 0.0022 * (avg_off - avg_def)), 0.05, 0.65)
	if apply_tactics_and_margin:
		var reb_margin: int = ctx.score_margin
		if absi(reb_margin) >= 6:
			var reb_urg: float = clampf((float(absi(reb_margin)) - 5.0) / 15.0, 0.0, 1.0)
			var orb_shift: float = 0.036 * reb_urg
			orb_prob = clampf(orb_prob + (-orb_shift if reb_margin > 0 else orb_shift), 0.05, 0.65)
	return orb_prob


static func pick_rebounder(
	lineup: Lineup,
	roster: Roster,
	eff_by_id: Dictionary,
	is_offensive: bool,
	tuning: SimulationTuningConfig,
	rng: Xoshiro256PlusPlus
) -> String:
	var exp_val: float = 1.50 if is_offensive else 1.25
	var gc_mult: float = float(tuning.get_value("traits.glass_cleaner_rebound_multiplier"))
	var weights: Array[float] = []
	weights.resize(lineup.player_ids.size())
	for i in range(lineup.player_ids.size()):
		var pid: String = lineup.player_ids[i]
		var player: Player = roster.get_player(pid)
		var eff: EffectiveRatings = eff_by_id[pid]
		var score: float = _rebound_score(player, i, eff, tuning.rating_anchor)
		var w: float = pow(maxf(1.0, score - 35.0), exp_val)
		if player != null and player.has_trait(Trait.Id.GLASS_CLEANER):
			w *= gc_mult
		weights[i] = w
	return lineup.player_ids[_weighted_pick(weights, rng)]


static func compute_putback_probability(
	rebounder: Player,
	rebounder_eff: EffectiveRatings,
	prev_zone: ShotZone.Zone,
	tuning: SimulationTuningConfig
) -> float:
	var a: float = tuning.rating_anchor
	var base_pb: float = 0.28 if ShotZone.is_interior(prev_zone) else 0.12
	var z: float = logit(base_pb) + 0.015 * (rebounder_eff.get_by_key("inside_finishing") - a) + 0.010 * (rebounder_eff.get_by_key("vertical") - a)
	if rebounder != null and rebounder.has_trait(Trait.Id.GLASS_CLEANER):
		z += 0.25
	return clampf(sigmoid(z), 0.03, 0.65)


# ---------------------------------------------------------------------------
# Dynamic Match Modifiers: Fatigue, Rhythm/Streaks, Form & Injuries (#26)
# ---------------------------------------------------------------------------

static func _fatigue_curve(energy: float, tuning: SimulationTuningConfig) -> float:
	var flat: float = float(tuning.get_value("fatigue.flat_threshold"))
	if energy >= flat:
		return 0.0
	var x: float = clampf((flat - energy) / 0.45, 0.0, 1.0)
	return pow(x, 1.6)


static func compute_fatigue_delta_z(energy: float, tuning: SimulationTuningConfig) -> float:
	return float(tuning.get_value("fatigue.max_delta_z")) * _fatigue_curve(energy, tuning)


static func compute_fatigue_closeout_penalty(energy: float, tuning: SimulationTuningConfig) -> float:
	return 6.0 * _fatigue_curve(energy, tuning)


static func compute_energy_drain(
	elapsed_seconds: int,
	stamina_eff: float,
	has_ironman: bool,
	is_b2b: bool,
	tuning: SimulationTuningConfig,
	tactics_drain_mult: float = 1.0
) -> float:
	var minutes: float = float(elapsed_seconds) / 60.0
	var stamina_factor: float = clampf(1.0 - 0.0025 * (stamina_eff - tuning.rating_anchor), 0.70, 1.35)
	var ironman_mult: float = float(tuning.get_value("traits.ironman_drain_multiplier")) if has_ironman else 1.0
	var b2b_mult: float = (1.0 + float(tuning.get_value("fatigue.b2b_other_drag")) * 4.0) if is_b2b else 1.0
	return float(tuning.get_value("fatigue.drain_per_minute")) * minutes * stamina_factor * ironman_mult * b2b_mult * tactics_drain_mult


static func compute_bench_recovery(
	elapsed_seconds: int,
	raw_stamina: float,
	tuning: SimulationTuningConfig
) -> float:
	var minutes: float = float(elapsed_seconds) / 60.0
	var rec_factor: float = clampf(1.0 + 0.0025 * (raw_stamina - tuning.rating_anchor), 0.75, 1.30)
	return float(tuning.get_value("fatigue.bench_recovery_per_minute")) * minutes * rec_factor


static func compute_streak_delta_z(
	consecutive_makes: int,
	consecutive_misses: int,
	tuning: SimulationTuningConfig
) -> float:
	var hot_makes: int = int(tuning.get_value("rhythm.hot_streak_makes"))
	var cold_misses: int = int(tuning.get_value("rhythm.cold_streak_misses"))
	if consecutive_makes >= hot_makes:
		return float(tuning.get_value("rhythm.hot_delta_z"))
	if consecutive_misses >= cold_misses:
		return float(tuning.get_value("rhythm.cold_delta_z"))
	return 0.0


static func sample_match_form_delta_z(rng: Xoshiro256PlusPlus, tuning: SimulationTuningConfig) -> float:
	var sigma: float = float(tuning.get_value("rhythm.match_form_sigma"))
	var u1: float = maxf(1e-12, rng.next_double())
	var u2: float = rng.next_double()
	var z: float = sqrt(-2.0 * log(u1)) * cos(2.0 * PI * u2)
	return clampf(z * sigma, -3.0 * sigma, 3.0 * sigma)


static func compute_acute_injury_probability(
	elapsed_seconds: int,
	durability: float,
	energy: float,
	is_b2b: bool,
	has_ironman: bool,
	is_playing_hurt: bool,
	tuning: SimulationTuningConfig
) -> float:
	var base_rate: float = float(tuning.get_value("injuries.acute_base_rate_per_min")) * (float(elapsed_seconds) / 60.0)
	var dur_scale: float = exp(-0.025 * (durability - tuning.rating_anchor))
	var flat: float = maxf(0.01, float(tuning.get_value("fatigue.flat_threshold")))
	var fat_scale: float = 1.0 + 2.0 * maxf(0.0, (flat - energy) / flat)
	var b2b_scale: float = (1.60 * (float(tuning.get_value("traits.ironman_b2b_injury_multiplier")) if has_ironman else 1.0)) if is_b2b else 1.0
	var hurt_scale: float = 1.35 if is_playing_hurt else 1.0
	return clampf(base_rate * dur_scale * fat_scale * b2b_scale * hurt_scale, 0.0, 0.50)


static func compute_play_hurt_aggravation_probability(
	seconds_played: int,
	durability: float,
	is_b2b: bool,
	has_ironman: bool,
	tuning: SimulationTuningConfig
) -> float:
	if seconds_played <= 0:
		return 0.0
	var base: float = float(tuning.get_value("injuries.play_hurt_aggravation_base_rate"))
	var min_scale: float = clampf((float(seconds_played) / 60.0) / 30.0, 0.15, 1.60)
	var dur_scale: float = exp(-0.030 * (durability - tuning.rating_anchor))
	var b2b_scale: float = (1.50 * (float(tuning.get_value("traits.ironman_b2b_injury_multiplier")) if has_ironman else 1.0)) if is_b2b else 1.0
	return clampf(base * min_scale * dur_scale * b2b_scale, 0.01, 0.65)


# ---------------------------------------------------------------------------
# Internal Tactics Assembly
# ---------------------------------------------------------------------------

static func _build_tactics_state(
	off_gp: Gameplan,
	def_gp: Gameplan,
	off_lineup: Lineup,
	off_eff: Dictionary,
	hot_off_ids: Dictionary,
	prev_off_glass_active: bool,
	prev_off_glass_dial: Gameplan.OffensiveGlassDial,
	endgame_action: Gameplan.EndgameAction,
	top_scorer_id: String,
	pnr_handler_id: String,
	pnr_roll_id: String,
	tuning: SimulationTuningConfig
) -> _TacticsState:
	var ctx := _TacticsState.new()
	var effective_off_gp: Gameplan = off_gp if off_gp != null else Gameplan.default_gameplan()
	var effective_def_gp: Gameplan = def_gp if def_gp != null else Gameplan.default_gameplan()
	ctx.top_scorer_id = top_scorer_id

	var anchor: float = tuning.rating_anchor
	var avg_passing: float = _avg_rating(off_lineup, off_eff, "passing")
	var avg_oiq: float = _avg_rating(off_lineup, off_eff, "offensive_iq")
	var avg_three: float = _avg_rating(off_lineup, off_eff, "three_point")

	_apply_offensive_scheme(ctx, effective_off_gp.offensive_scheme, effective_def_gp.defensive_scheme, top_scorer_id, pnr_handler_id, pnr_roll_id, avg_passing, avg_oiq, avg_three, anchor, tuning)
	_apply_defensive_scheme(ctx, effective_def_gp.defensive_scheme, top_scorer_id, avg_passing, anchor, tuning)
	_apply_dials(ctx, effective_off_gp, effective_def_gp, off_lineup, prev_off_glass_active, prev_off_glass_dial, tuning)
	_apply_double_team(ctx, effective_def_gp, off_lineup, top_scorer_id, hot_off_ids, tuning)

	if endgame_action == Gameplan.EndgameAction.HURRY_UP_THREE:
		var hu_mult: float = float(tuning.get_value("tactics.endgame.hurry_up_three_weight_mult"))
		ctx.add_zone_mult(ShotZone.Zone.CORNER_3, hu_mult)
		ctx.add_zone_mult(ShotZone.Zone.ABOVE_BREAK_3, hu_mult)

	return ctx


static func _compute_tactics_delta_z(shooter_id: String, shooter: Player, tactics: _TacticsState) -> float:
	var tactics_dz: float = 0.0
	if tactics.iso_shot_creator_bonus_dz != 0.0 and shooter != null and shooter.has_trait(Trait.Id.SHOT_CREATOR) and shooter_id == tactics.top_scorer_id:
		tactics_dz += tactics.iso_shot_creator_bonus_dz
	if tactics.blitz_star_dz != 0.0 and shooter_id == tactics.top_scorer_id:
		tactics_dz += tactics.blitz_star_dz
	if not tactics.active_double_team_target_id.is_empty() and shooter_id == tactics.active_double_team_target_id:
		tactics_dz += tactics.double_team_target_dz
	if tactics.pace_vs_pack_dz != 0.0:
		tactics_dz += tactics.pace_vs_pack_dz
	return tactics_dz


static func _apply_offensive_scheme(
	ctx: _TacticsState,
	off_scheme: OffensiveScheme.Scheme,
	def_scheme: DefensiveScheme.Scheme,
	top_scorer_id: String,
	pnr_handler_id: String,
	pnr_roll_id: String,
	avg_passing: float,
	avg_oiq: float,
	avg_three: float,
	anchor: float,
	tuning: SimulationTuningConfig
) -> void:
	match off_scheme:
		OffensiveScheme.Scheme.PACE_AND_SPACE:
			var p: String = "tactics.offensive_schemes.pace_and_space."
			ctx.transition_prob_delta += float(tuning.get_value(p + "transition_boost"))
			ctx.add_zone_mult(ShotZone.Zone.CORNER_3, float(tuning.get_value(p + "corner_3_weight_mult")))
			ctx.add_zone_mult(ShotZone.Zone.ABOVE_BREAK_3, float(tuning.get_value(p + "above_break_3_weight_mult")))
			ctx.add_zone_mult(ShotZone.Zone.SHORT_MID, float(tuning.get_value(p + "short_mid_weight_mult")))
			ctx.add_zone_mult(ShotZone.Zone.LONG_MID, float(tuning.get_value(p + "long_mid_weight_mult")))
			ctx.add_openness_shift_all(float(tuning.get_value(p + "openness_shift")))
			if def_scheme == DefensiveScheme.Scheme.PACK_THE_PAINT:
				var spacing_punish: float = 0.110 * maxf(0.0, avg_three - anchor)
				ctx.add_openness_shift(ShotZone.Zone.CORNER_3, spacing_punish)
				ctx.add_openness_shift(ShotZone.Zone.ABOVE_BREAK_3, spacing_punish)
				ctx.pace_vs_pack_dz = 0.005 + 0.0038 * maxf(0.0, avg_three - anchor)
			ctx.orb_rate_delta += float(tuning.get_value(p + "orb_delta"))
			ctx.dead_ball_tov_z_delta += float(tuning.get_value(p + "weak_passing_tov_slope")) * maxf(0.0, anchor - avg_passing)
		OffensiveScheme.Scheme.PICK_AND_ROLL:
			var p: String = "tactics.offensive_schemes.pick_and_roll."
			var mult: float = float(tuning.get_value(p + "handler_roll_usage_mult"))
			ctx.multiply_usage(pnr_handler_id, mult)
			if pnr_roll_id != pnr_handler_id:
				ctx.multiply_usage(pnr_roll_id, mult)
			ctx.add_zone_mult(ShotZone.Zone.AT_RIM, float(tuning.get_value(p + "at_rim_weight_mult")))
			ctx.add_zone_mult(ShotZone.Zone.SHORT_MID, float(tuning.get_value(p + "short_mid_weight_mult")))
			ctx.add_zone_mult(ShotZone.Zone.CORNER_3, float(tuning.get_value(p + "corner_3_weight_mult")))
			ctx.add_zone_mult(ShotZone.Zone.LONG_MID, float(tuning.get_value(p + "long_mid_weight_mult")))
			ctx.weak_link_hunt_bonus += float(tuning.get_value(p + "weak_link_hunt_bonus"))
			if def_scheme == DefensiveScheme.Scheme.BLITZ_TRAP:
				ctx.live_steal_mult *= float(tuning.get_value(p + "vs_blitz_steal_mult"))
		OffensiveScheme.Scheme.MOTION:
			var p: String = "tactics.offensive_schemes.motion."
			ctx.usage_exponent_delta += float(tuning.get_value(p + "usage_exponent_delta"))
			ctx.catch_and_shoot_z_delta += float(tuning.get_value(p + "catch_and_shoot_z_bonus"))
			ctx.assist_z_delta += float(tuning.get_value(p + "assist_z_bonus"))
			ctx.add_openness_shift_all(float(tuning.get_value(p + "openness_shift")))
			var avg_pass_oiq: float = 0.5 * (avg_passing + avg_oiq)
			ctx.dead_ball_tov_z_delta += float(tuning.get_value(p + "bad_pass_tov_base_z")) + float(tuning.get_value(p + "weak_passing_tov_slope")) * maxf(0.0, anchor - avg_pass_oiq)
			if def_scheme == DefensiveScheme.Scheme.SWITCH_EVERYTHING:
				ctx.late_clock_z_delta += float(tuning.get_value(p + "vs_switch_late_clock_z"))
		OffensiveScheme.Scheme.PAINT_POST:
			var p: String = "tactics.offensive_schemes.paint_post."
			ctx.add_zone_mult(ShotZone.Zone.AT_RIM, float(tuning.get_value(p + "at_rim_weight_mult")))
			ctx.add_zone_mult(ShotZone.Zone.SHORT_MID, float(tuning.get_value(p + "short_mid_weight_mult")))
			ctx.add_zone_mult(ShotZone.Zone.CORNER_3, float(tuning.get_value(p + "corner_3_weight_mult")))
			ctx.add_zone_mult(ShotZone.Zone.ABOVE_BREAK_3, float(tuning.get_value(p + "above_break_3_weight_mult")))
			var sf_mult: float = float(tuning.get_value(p + "shooting_foul_mult"))
			ctx.interior_shooting_foul_mult *= sf_mult
			ctx.orb_rate_delta += float(tuning.get_value(p + "orb_delta"))
			ctx.add_openness_shift_all(float(tuning.get_value(p + "openness_shift")))
			ctx.transition_prob_delta += float(tuning.get_value(p + "transition_penalty"))
			ctx.pace_seconds_delta += float(tuning.get_value(p + "pace_seconds_delta"))
		OffensiveScheme.Scheme.ISO_STAR:
			var p: String = "tactics.offensive_schemes.iso_star."
			ctx.multiply_usage(top_scorer_id, float(tuning.get_value(p + "top_scorer_usage_mult")))
			ctx.dead_ball_tov_mult *= float(tuning.get_value(p + "dead_ball_tov_mult"))
			ctx.iso_shot_creator_bonus_dz = float(tuning.get_value(p + "shot_creator_bonus_dz"))
			ctx.weak_link_hunt_bonus += float(tuning.get_value(p + "weak_link_hunt_bonus"))
			ctx.catch_and_shoot_z_delta += float(tuning.get_value(p + "catch_and_shoot_z_penalty"))
			ctx.assist_z_delta += float(tuning.get_value(p + "assist_z_penalty"))
		_:
			pass


static func _apply_defensive_scheme(
	ctx: _TacticsState,
	def_scheme: DefensiveScheme.Scheme,
	top_scorer_id: String,
	avg_passing: float,
	anchor: float,
	tuning: SimulationTuningConfig
) -> void:
	match def_scheme:
		DefensiveScheme.Scheme.DROP_COVERAGE:
			var p: String = "tactics.defensive_schemes.drop_coverage."
			ctx.rim_deterrence_bonus += float(tuning.get_value(p + "rim_deterrence_bonus"))
			ctx.orb_rate_delta -= float(tuning.get_value(p + "drb_bonus"))
			ctx.add_zone_mult(ShotZone.Zone.ABOVE_BREAK_3, float(tuning.get_value(p + "above_break_3_weight_mult")))
			ctx.add_zone_mult(ShotZone.Zone.LONG_MID, float(tuning.get_value(p + "long_mid_weight_mult")))
			ctx.pull_up_perimeter_openness_shift += float(tuning.get_value(p + "pull_up_perimeter_openness_shift"))
		DefensiveScheme.Scheme.SWITCH_EVERYTHING:
			var p: String = "tactics.defensive_schemes.switch_everything."
			ctx.weak_link_hunt_mult *= float(tuning.get_value(p + "weak_link_hunt_mult"))
			ctx.catch_and_shoot_z_delta += float(tuning.get_value(p + "catch_and_shoot_z_penalty"))
			ctx.add_openness_shift_all(float(tuning.get_value(p + "openness_shift")))
			ctx.late_clock_z_delta += float(tuning.get_value(p + "late_clock_z_bonus"))
			ctx.switch_mismatch_rate = float(tuning.get_value(p + "switch_mismatch_rate"))
			ctx.mismatch_exposure_mult = float(tuning.get_value(p + "mismatch_exposure_mult"))
		DefensiveScheme.Scheme.BLITZ_TRAP:
			var p: String = "tactics.defensive_schemes.blitz_trap."
			ctx.live_steal_mult *= float(tuning.get_value(p + "steal_mult"))
			ctx.multiply_usage(top_scorer_id, float(tuning.get_value(p + "star_usage_mult")))
			ctx.blitz_star_dz = float(tuning.get_value(p + "star_efficiency_dz"))
			ctx.add_zone_mult(ShotZone.Zone.CORNER_3, float(tuning.get_value(p + "corner_3_weight_mult")))
			var pass_bonus: float = 0.008 * maxf(0.0, avg_passing - anchor)
			ctx.add_openness_shift(ShotZone.Zone.CORNER_3, float(tuning.get_value(p + "corner_3_openness_shift")) + pass_bonus)
			ctx.blitz_rim_dump_openness_shift = float(tuning.get_value(p + "rim_dump_openness_shift")) + pass_bonus
		DefensiveScheme.Scheme.PACK_THE_PAINT:
			var p: String = "tactics.defensive_schemes.pack_the_paint."
			ctx.rim_deterrence_bonus += float(tuning.get_value(p + "rim_deterrence_bonus"))
			ctx.interior_block_mult *= float(tuning.get_value(p + "block_mult"))
			ctx.orb_rate_delta -= float(tuning.get_value(p + "drb_bonus"))
			ctx.add_openness_shift(ShotZone.Zone.AT_RIM, -0.21)
			ctx.add_openness_shift(ShotZone.Zone.SHORT_MID, -0.14)
			var tp_mult: float = float(tuning.get_value(p + "three_point_weight_mult"))
			ctx.add_zone_mult(ShotZone.Zone.CORNER_3, tp_mult)
			ctx.add_zone_mult(ShotZone.Zone.ABOVE_BREAK_3, tp_mult)
			var tp_open: float = float(tuning.get_value(p + "three_point_openness_shift"))
			ctx.add_openness_shift(ShotZone.Zone.CORNER_3, tp_open)
			ctx.add_openness_shift(ShotZone.Zone.ABOVE_BREAK_3, tp_open)
		DefensiveScheme.Scheme.ZONE_2_3:
			var p: String = "tactics.defensive_schemes.zone_2_3."
			ctx.weak_link_hunt_mult *= float(tuning.get_value(p + "weak_link_hunt_mult"))
			var f_mult: float = float(tuning.get_value(p + "foul_mult"))
			ctx.non_shooting_foul_mult *= f_mult
			ctx.interior_shooting_foul_mult *= f_mult
			ctx.perimeter_shooting_foul_mult *= f_mult
			ctx.add_zone_mult(ShotZone.Zone.ABOVE_BREAK_3, float(tuning.get_value(p + "above_break_3_weight_mult")))
			ctx.add_zone_mult(ShotZone.Zone.SHORT_MID, float(tuning.get_value(p + "short_mid_weight_mult")))
			var p_open: float = float(tuning.get_value(p + "perimeter_openness_shift"))
			ctx.add_openness_shift(ShotZone.Zone.ABOVE_BREAK_3, p_open)
			ctx.add_openness_shift(ShotZone.Zone.CORNER_3, 0.5 * p_open)
			ctx.add_openness_shift(ShotZone.Zone.SHORT_MID, 0.5 * p_open)
			ctx.orb_rate_delta -= float(tuning.get_value(p + "drb_penalty"))
		_:
			pass


static func _apply_dials(
	ctx: _TacticsState,
	off_gp: Gameplan,
	def_gp: Gameplan,
	off_lineup: Lineup,
	prev_off_glass_active: bool,
	prev_off_glass_dial: Gameplan.OffensiveGlassDial,
	tuning: SimulationTuningConfig
) -> void:
	match off_gp.pace:
		Gameplan.PaceDial.FAST:
			ctx.pace_seconds_delta += float(tuning.get_value("tactics.fast_pace_seconds_delta"))
			ctx.transition_prob_delta += float(tuning.get_value("tactics.dials.fast_pace_transition_boost"))
		Gameplan.PaceDial.SLOW:
			ctx.pace_seconds_delta += float(tuning.get_value("tactics.slow_pace_seconds_delta"))
			ctx.transition_prob_delta += float(tuning.get_value("tactics.dials.slow_pace_transition_penalty"))
		_:
			pass

	match off_gp.offensive_glass:
		Gameplan.OffensiveGlassDial.GET_BACK:
			ctx.orb_rate_delta += float(tuning.get_value("tactics.dials.get_back_orb_penalty"))
		Gameplan.OffensiveGlassDial.CRASH_GLASS:
			ctx.orb_rate_delta += float(tuning.get_value("tactics.crash_glass_orb_bonus"))
		_:
			pass

	if prev_off_glass_active:
		match prev_off_glass_dial:
			Gameplan.OffensiveGlassDial.GET_BACK:
				ctx.transition_prob_mult *= maxf(0.1, 1.0 - float(tuning.get_value("tactics.get_back_transition_reduction")))
				ctx.transition_prob_delta -= 0.04
			Gameplan.OffensiveGlassDial.CRASH_GLASS:
				ctx.transition_prob_delta += float(tuning.get_value("tactics.dials.crash_glass_transition_conceded"))
			_:
				pass

	if def_gp.defensive_pressure != Gameplan.DefensivePressureDial.NORMAL:
		var dp_prefix: String = "tactics.dials.conservative_pressure_" if def_gp.defensive_pressure == Gameplan.DefensivePressureDial.CONSERVATIVE else "tactics.dials.aggressive_pressure_"
		var f_mult: float = float(tuning.get_value(dp_prefix + "foul_multiplier"))
		ctx.live_steal_mult *= float(tuning.get_value(dp_prefix + "steal_multiplier"))
		ctx.non_shooting_foul_mult *= f_mult
		ctx.interior_shooting_foul_mult *= f_mult
		ctx.perimeter_shooting_foul_mult *= f_mult
		ctx.add_openness_shift_all(float(tuning.get_value(dp_prefix + "openness_shift")))

	if not off_gp.go_to_scorer_ids.is_empty():
		var primary_id: String = off_gp.go_to_scorer_ids[0]
		if off_lineup.contains(primary_id):
			ctx.multiply_usage(primary_id, float(tuning.get_value("tactics.dials.go_to_primary_usage_multiplier")))
		if off_gp.go_to_scorer_ids.size() >= 2:
			var secondary_id: String = off_gp.go_to_scorer_ids[1]
			if off_lineup.contains(secondary_id):
				ctx.multiply_usage(secondary_id, float(tuning.get_value("tactics.dials.go_to_secondary_usage_multiplier")))


static func _apply_double_team(
	ctx: _TacticsState,
	def_gp: Gameplan,
	off_lineup: Lineup,
	top_scorer_id: String,
	hot_off_ids: Dictionary,
	tuning: SimulationTuningConfig
) -> void:
	if def_gp.double_team_mode == Gameplan.DoubleTeamMode.OFF:
		return
	var candidate_id: String = def_gp.double_team_target_id if not def_gp.double_team_target_id.is_empty() else top_scorer_id
	if candidate_id.is_empty() or not off_lineup.contains(candidate_id):
		return
	if def_gp.double_team_mode == Gameplan.DoubleTeamMode.AUTO_ON_HOT_STAR and not hot_off_ids.has(candidate_id):
		return

	var p: String = "tactics.targeting."
	ctx.active_double_team_target_id = candidate_id
	ctx.multiply_usage(candidate_id, float(tuning.get_value(p + "double_team_usage_mult")))
	ctx.double_team_target_openness_shift = float(tuning.get_value(p + "double_team_target_openness_shift"))
	ctx.double_team_target_dz = float(tuning.get_value(p + "double_team_target_dz"))
	ctx.double_team_teammate_openness_shift = float(tuning.get_value(p + "double_team_teammate_openness_shift"))
	ctx.double_team_teammate_cs_z_bonus = float(tuning.get_value(p + "double_team_teammate_cs_z_bonus"))


# ---------------------------------------------------------------------------
# Internal Helpers
# ---------------------------------------------------------------------------

static func _pick_top_scorer_id(off_gp: Gameplan, lineup: Lineup, eff_by_id: Dictionary) -> String:
	if off_gp != null and not off_gp.go_to_scorer_ids.is_empty():
		var pinned: String = off_gp.go_to_scorer_ids[0]
		if lineup.contains(pinned):
			return pinned
	var best_id: String = lineup.player_ids[0]
	var best_score: float = compute_creation_score(eff_by_id[best_id])
	for i in range(1, lineup.player_ids.size()):
		var pid: String = lineup.player_ids[i]
		var score: float = compute_creation_score(eff_by_id[pid])
		if score > best_score:
			best_score = score
			best_id = pid
	return best_id


static func _pick_highest_rating_id(
	lineup: Lineup,
	eff_by_id: Dictionary,
	key: String,
	start_slot: int,
	end_slot: int
) -> String:
	var lo: int = clampi(start_slot, 0, lineup.player_ids.size() - 1)
	var hi: int = clampi(end_slot, lo + 1, lineup.player_ids.size())
	var best_id: String = lineup.player_ids[lo]
	var best_val: float = (eff_by_id[best_id] as EffectiveRatings).get_by_key(key)
	for i in range(lo + 1, hi):
		var pid: String = lineup.player_ids[i]
		var val: float = (eff_by_id[pid] as EffectiveRatings).get_by_key(key)
		if val > best_val:
			best_val = val
			best_id = pid
	return best_id


static func _zone_shooter_rating(zone: ShotZone.Zone, eff: EffectiveRatings) -> float:
	match zone:
		ShotZone.Zone.AT_RIM:
			return (
				0.65 * eff.get_by_key("inside_finishing")
				+ 0.15 * eff.get_by_key("vertical")
				+ 0.12 * eff.get_by_key("strength")
				+ 0.05 * eff.get_by_key("offensive_iq")
				+ 0.03 * eff.get_by_key("durability")
			)
		ShotZone.Zone.SHORT_MID:
			return 0.50 * eff.get_by_key("inside_finishing") + 0.50 * eff.get_by_key("mid_range")
		ShotZone.Zone.LONG_MID:
			return 0.85 * eff.get_by_key("mid_range") + 0.15 * eff.get_by_key("offensive_iq")
		ShotZone.Zone.CORNER_3:
			return 0.90 * eff.get_by_key("three_point") + 0.10 * eff.get_by_key("offensive_iq")
		ShotZone.Zone.ABOVE_BREAK_3:
			return 0.85 * eff.get_by_key("three_point") + 0.10 * eff.get_by_key("ball_handling") + 0.05 * eff.get_by_key("offensive_iq")
		_:
			return eff.get_by_key("mid_range")


static func _zone_defender_rating(zone: ShotZone.Zone, eff: EffectiveRatings) -> float:
	if ShotZone.is_interior(zone):
		return (
			0.55 * eff.get_by_key("interior_defense")
			+ 0.20 * eff.get_by_key("vertical")
			+ 0.15 * eff.get_by_key("strength")
			+ 0.10 * eff.get_by_key("defensive_iq")
		)
	return (
		0.65 * eff.get_by_key("perimeter_defense")
		+ 0.15 * eff.get_by_key("vertical")
		+ 0.10 * eff.get_by_key("speed")
		+ 0.10 * eff.get_by_key("defensive_iq")
	)


static func _perimeter_def_score(eff: EffectiveRatings) -> float:
	return 0.60 * eff.get_by_key("perimeter_defense") + 0.25 * eff.get_by_key("defensive_iq") + 0.15 * eff.get_by_key("speed")


static func _rebound_score(player: Player, slot_index: int, eff: EffectiveRatings, anchor: float) -> float:
	var slot_pos: PrimaryPosition.Position = PrimaryPosition.slot_position(slot_index)
	var h_diff: float = float(player.height_inches - PrimaryPosition.default_height_inches(slot_pos)) if player != null else 0.0
	var w_diff: float = float(player.weight_lbs - PrimaryPosition.default_weight_lbs(slot_pos)) if player != null else 0.0
	var phys_eq: float = anchor + h_diff * 2.5 + w_diff * 0.25
	var score: float = (
		0.55 * eff.get_by_key("rebounding")
		+ 0.18 * eff.get_by_key("strength")
		+ 0.15 * eff.get_by_key("vertical")
		+ 0.12 * phys_eq
	)
	if player != null and player.has_trait(Trait.Id.GLASS_CLEANER):
		score += 3.5
	return score


static func _avg_rating(lineup: Lineup, eff_by_id: Dictionary, key: String) -> float:
	var total: float = 0.0
	for pid in lineup.player_ids:
		var eff: EffectiveRatings = eff_by_id[pid]
		total += eff.get_by_key(key)
	return total / maxf(1.0, float(lineup.player_ids.size()))


static func _avg_teammate_rating(lineup: Lineup, eff_by_id: Dictionary, excluded_id: String, key: String) -> float:
	var total: float = 0.0
	var count: int = 0
	for pid in lineup.player_ids:
		if pid == excluded_id:
			continue
		var eff: EffectiveRatings = eff_by_id[pid]
		total += eff.get_by_key(key)
		count += 1
	return total / maxf(1.0, float(count))


static func _lineup_has_trait(lineup: Lineup, roster: Roster, trait_id: Trait.Id) -> bool:
	for pid in lineup.player_ids:
		var p: Player = roster.get_player(pid)
		if p != null and p.has_trait(trait_id):
			return true
	return false


static func _lineup_has_position_trait(
	lineup: Lineup,
	roster: Roster,
	required_pos: PrimaryPosition.Position,
	trait_id: Trait.Id
) -> bool:
	for pid in lineup.player_ids:
		var p: Player = roster.get_player(pid)
		if p != null and p.primary_position == required_pos and p.has_trait(trait_id):
			return true
	return false


static func _slot_index_in_lineup(lineup: Lineup, player_id: String) -> int:
	for i in range(lineup.player_ids.size()):
		if lineup.player_ids[i] == player_id:
			return i
	return 0


static func _weighted_pick(weights: Array[float], rng: Xoshiro256PlusPlus) -> int:
	var total: float = 0.0
	for w in weights:
		total += maxf(0.0, w)
	if total <= 0.0:
		return rng.next_int_max(weights.size())
	var target: float = rng.next_double() * total
	var acc: float = 0.0
	for i in range(weights.size()):
		acc += maxf(0.0, weights[i])
		if target < acc:
			return i
	return weights.size() - 1
