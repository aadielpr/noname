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
# Strong-Link Power-Law Usage & Concave Overload
# ---------------------------------------------------------------------------

static func compute_creation_score(eff: EffectiveRatings) -> float:
	return (
		0.24 * eff.get_by_key("inside_finishing")
		+ 0.20 * eff.get_by_key("mid_range")
		+ 0.22 * eff.get_by_key("three_point")
		+ 0.18 * eff.get_by_key("ball_handling")
		+ 0.10 * eff.get_by_key("offensive_iq")
		+ 0.06 * eff.get_by_key("speed")
	)


static func compute_usage_shares(
	lineup: Lineup,
	eff_by_id: Dictionary,
	tuning: SimulationTuningConfig,
	hot_player_ids: Dictionary = {},
	tactics: TacticsMath.TacticsContext = null
) -> Dictionary:
	var exponent: float = float(tuning.get_value("usage.power_law_exponent"))
	if tactics != null:
		exponent = maxf(0.50, exponent + tactics.usage_exponent_delta)
	var floor_val: float = float(tuning.get_value("usage.min_usage_floor"))
	var hot_pull: float = float(tuning.get_value("rhythm.hot_usage_pull"))
	var ids: PackedStringArray = lineup.player_ids
	var n: int = ids.size()
	var raw: Array[float] = []
	raw.resize(n)
	for i in range(n):
		var eff: EffectiveRatings = eff_by_id[ids[i]]
		var w: float = pow(maxf(1.0, compute_creation_score(eff) - 35.0), exponent)
		if hot_player_ids.has(ids[i]):
			w *= (1.0 + hot_pull)
		if tactics != null:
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
# Shot-Clock Phase & Transition Triggers
# ---------------------------------------------------------------------------

static func compute_transition_probability(
	off_lineup: Lineup,
	off_eff: Dictionary,
	def_lineup: Lineup,
	def_eff: Dictionary,
	trigger: int,
	tuning: SimulationTuningConfig,
	off_is_b2b: bool = false,
	def_is_b2b: bool = false,
	tactics: TacticsMath.TacticsContext = null
) -> float:
	var p0: float = 0.140
	if trigger == TRIGGER_LIVE_BALL_STEAL:
		p0 += float(tuning.get_value("shot_clock.transition_steal_boost"))
	elif trigger == TRIGGER_LONG_REBOUND:
		p0 += float(tuning.get_value("shot_clock.transition_long_rebound_boost"))
	if tactics != null:
		p0 = clampf((p0 + tactics.transition_prob_delta) * tactics.transition_prob_mult, 0.02, 0.85)
	var off_pace: float = 0.85 * _avg_rating(off_lineup, off_eff, "speed") + 0.15 * _avg_rating(off_lineup, off_eff, "stamina")
	var def_pace: float = 0.65 * _avg_rating(def_lineup, def_eff, "speed") + 0.25 * _avg_rating(def_lineup, def_eff, "defensive_iq") + 0.10 * _avg_rating(def_lineup, def_eff, "stamina")
	var b2b_drag: float = float(tuning.get_value("fatigue.b2b_other_drag")) * 4.0
	var b2b_z: float = (-b2b_drag if off_is_b2b else 0.0) + (b2b_drag if def_is_b2b else 0.0)
	return clampf(sigmoid(logit(p0) + 0.003 * (off_pace - def_pace) + b2b_z), 0.04, 0.78)


static func compute_late_clock_probabilities(
	off_lineup: Lineup,
	off_eff: Dictionary,
	def_lineup: Lineup,
	def_eff: Dictionary,
	tuning: SimulationTuningConfig,
	tactics: TacticsMath.TacticsContext = null
) -> Dictionary:
	var def_pressure: float = 0.55 * _avg_rating(def_lineup, def_eff, "perimeter_defense") + 0.45 * _avg_rating(def_lineup, def_eff, "defensive_iq")
	var off_flow: float = 0.40 * _avg_rating(off_lineup, off_eff, "ball_handling") + 0.35 * _avg_rating(off_lineup, off_eff, "passing") + 0.25 * _avg_rating(off_lineup, off_eff, "offensive_iq")
	var diff: float = def_pressure - off_flow
	var late_dz: float = tactics.late_clock_z_delta if tactics != null else 0.0
	var late_or_desp: float = clampf(sigmoid(logit(0.19) + 0.004 * diff + late_dz), 0.06, 0.55)
	var desp_given_late: float = clampf(sigmoid(logit(0.32) + 0.003 * diff), 0.12, 0.55)
	var v_base: float = float(tuning.get_value("shot_clock.violation_24s_base_rate"))
	var p_cond_base: float = clampf(v_base / 0.06, 0.01, 0.50)
	var violation_24s_given_desp: float = clampf(sigmoid(logit(p_cond_base) + 0.004 * diff), 0.02, 0.40)
	return {
		"late_or_desp": late_or_desp,
		"desp_given_late": desp_given_late,
		"violation_24s_given_desp": violation_24s_given_desp,
	}


# ---------------------------------------------------------------------------
# Stage 1: Turnover & Live-Ball Steal
# ---------------------------------------------------------------------------

static func compute_turnover_breakdown(
	handler_eff: EffectiveRatings,
	off_lineup: Lineup,
	off_roster: Roster,
	off_eff: Dictionary,
	def_lineup: Lineup,
	def_roster: Roster,
	def_eff: Dictionary,
	clock_phase: ShotClockPhase.Phase,
	tuning: SimulationTuningConfig,
	tactics: TacticsMath.TacticsContext = null
) -> Dictionary:
	var anchor: float = tuning.rating_anchor
	var base_tov: float = maxf(0.01, float(tuning.get_value("possession_rates.base_turnover_rate")) - float(tuning.get_value("shot_clock.violation_24s_base_rate")))
	var off_sec: float = 0.45 * handler_eff.get_by_key("ball_handling") + 0.35 * _avg_rating(off_lineup, off_eff, "passing") + 0.20 * _avg_rating(off_lineup, off_eff, "offensive_iq")
	var def_dis: float = 0.55 * _avg_rating(def_lineup, def_eff, "perimeter_defense") + 0.30 * _avg_rating(def_lineup, def_eff, "defensive_iq") + 0.15 * _avg_rating(def_lineup, def_eff, "speed")
	var z: float = logit(base_tov) - 0.0020 * (off_sec - anchor) + 0.0015 * (def_dis - anchor)
	if clock_phase == ShotClockPhase.Phase.TRANSITION:
		z += 0.08
	elif clock_phase == ShotClockPhase.Phase.DESPERATION:
		z += 0.15

	var p_tov: float = clampf(sigmoid(z), 0.02, 0.36)
	if _lineup_has_position_trait(off_lineup, off_roster, PrimaryPosition.Position.PG, Trait.Id.FLOOR_GENERAL):
		p_tov *= float(tuning.get_value("traits.floor_general_tov_multiplier"))

	var base_steal_share: float = float(tuning.get_value("possession_rates.live_ball_steal_share"))
	var steal_edge: float = (0.60 * _avg_rating(def_lineup, def_eff, "perimeter_defense") + 0.40 * _avg_rating(def_lineup, def_eff, "speed")) - handler_eff.get_by_key("ball_handling")
	var steal_share: float = clampf(sigmoid(logit(base_steal_share) + 0.014 * steal_edge), 0.25, 0.85)

	if _lineup_has_trait(def_lineup, def_roster, Trait.Id.TWO_WAY_DISRUPTOR):
		var twd_mult: float = float(tuning.get_value("traits.two_way_disruptor_steal_multiplier"))
		var live_tov: float = p_tov * steal_share * twd_mult
		var dead_tov: float = p_tov * (1.0 - steal_share)
		var total_tov: float = live_tov + dead_tov
		p_tov = clampf(total_tov, 0.02, 0.42)
		steal_share = live_tov / total_tov if total_tov > 0.0 else base_steal_share

	if tactics != null:
		var live_tov_t: float = p_tov * steal_share * tactics.live_steal_mult
		var dead_tov_t: float = p_tov * (1.0 - steal_share)
		if tactics.dead_ball_tov_z_delta != 0.0:
			dead_tov_t = sigmoid(logit(maxf(0.001, dead_tov_t)) + tactics.dead_ball_tov_z_delta)
		dead_tov_t *= tactics.dead_ball_tov_mult
		var total_tov_t: float = live_tov_t + dead_tov_t
		p_tov = clampf(total_tov_t, 0.02, 0.45)
		steal_share = live_tov_t / total_tov_t if total_tov_t > 0.0 else base_steal_share

	return {
		"tov_prob": p_tov,
		"steal_share": steal_share,
	}


static func pick_stealer(
	def_lineup: Lineup,
	def_roster: Roster,
	def_eff: Dictionary,
	tuning: SimulationTuningConfig,
	rng: Xoshiro256PlusPlus
) -> String:
	var twd_mult: float = float(tuning.get_value("traits.two_way_disruptor_steal_multiplier"))
	var weights: Array[float] = []
	weights.resize(def_lineup.player_ids.size())
	for i in range(def_lineup.player_ids.size()):
		var pid: String = def_lineup.player_ids[i]
		var eff: EffectiveRatings = def_eff[pid]
		var player: Player = def_roster.get_player(pid)
		var score: float = 0.55 * eff.get_by_key("perimeter_defense") + 0.25 * eff.get_by_key("defensive_iq") + 0.20 * eff.get_by_key("speed")
		var w: float = pow(maxf(1.0, score - 30.0), 3.0)
		if player != null and player.has_trait(Trait.Id.TWO_WAY_DISRUPTOR):
			w *= twd_mult
		weights[i] = w
	return def_lineup.player_ids[_weighted_pick(weights, rng)]


# ---------------------------------------------------------------------------
# Stage 2: Non-Shooting Foul
# ---------------------------------------------------------------------------

static func compute_non_shooting_foul_probability(
	off_lineup: Lineup,
	off_eff: Dictionary,
	def_lineup: Lineup,
	def_eff: Dictionary,
	tuning: SimulationTuningConfig,
	foul_rate_multiplier: float = 1.0,
	tactics: TacticsMath.TacticsContext = null
) -> float:
	var anchor: float = tuning.rating_anchor
	var base_nsf: float = float(tuning.get_value("possession_rates.non_shooting_foul_rate"))
	var off_draw: float = 0.55 * _avg_rating(off_lineup, off_eff, "offensive_iq") + 0.45 * _avg_rating(off_lineup, off_eff, "ball_handling")
	var def_disc: float = _avg_rating(def_lineup, def_eff, "defensive_iq")
	var p: float = clampf(sigmoid(logit(base_nsf) + 0.002 * (off_draw - anchor) - 0.0025 * (def_disc - anchor)), 0.015, 0.16)
	var mult: float = foul_rate_multiplier * (tactics.non_shooting_foul_mult if tactics != null else 1.0)
	return clampf(p * mult, 0.010, 0.22)


# ---------------------------------------------------------------------------
# Stage 3: Zone Routing (Axis 1 Rim Deterrence), Matchup (60/40 Hunt),
#          Openness Tier & Creation Tag
# ---------------------------------------------------------------------------

static func compute_zone_probabilities(
	shooter_eff: EffectiveRatings,
	def_lineup: Lineup,
	def_roster: Roster,
	def_eff: Dictionary,
	clock_phase: ShotClockPhase.Phase,
	tuning: SimulationTuningConfig,
	tactics: TacticsMath.TacticsContext = null
) -> Dictionary:
	var a: float = tuning.rating_anchor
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

	var w_rim: float = float(tuning.get_value("shot_zones.at_rim.frequency")) * exp(0.014 * inside + 0.006 * spd + 0.004 * oiq)
	var w_smid: float = float(tuning.get_value("shot_zones.short_mid.frequency")) * exp(0.007 * inside + 0.007 * mid)
	var w_lmid: float = float(tuning.get_value("shot_zones.long_mid.frequency")) * exp(0.012 * mid - 0.006 * oiq)
	var w_c3: float = float(tuning.get_value("shot_zones.corner_3.frequency")) * exp(0.004 * tp + 0.004 * oiq)
	var w_ab3: float = float(tuning.get_value("shot_zones.above_break_3.frequency")) * exp(0.004 * tp + 0.004 * bh)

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
	for i in range(def_lineup.player_ids.size()):
		var pid: String = def_lineup.player_ids[i]
		var d_eff: EffectiveRatings = def_eff[pid]
		var d: Player = def_roster.get_player(pid)
		var slot_pos: PrimaryPosition.Position = PrimaryPosition.slot_position(i)
		var h_eq: float = a + float(d.height_inches - PrimaryPosition.default_height_inches(slot_pos)) * 3.0
		var d_score: float = 0.60 * d_eff.get_by_key("interior_defense") + 0.25 * d_eff.get_by_key("defensive_iq") + 0.15 * h_eq
		weighted_sum += d_score * RIM_DETERRENCE_SLOT_WEIGHTS[i]

	var det_diff: float = weighted_sum - a
	if _lineup_has_trait(def_lineup, def_roster, Trait.Id.PAINT_ANCHOR):
		var pa_mult: float = float(tuning.get_value("traits.paint_anchor_rim_deterrence_multiplier"))
		if det_diff >= 0.0:
			det_diff = (det_diff + 5.0) * pa_mult
		else:
			det_diff = det_diff + 5.0 * pa_mult

	var rim_shift: float = clampf(0.016 * det_diff + (tactics.rim_deterrence_bonus if tactics != null else 0.0), -0.35, 0.85)
	w_rim *= exp(-rim_shift)
	w_smid *= exp(0.45 * rim_shift)
	w_lmid *= exp(0.45 * rim_shift)
	w_ab3 *= exp(0.20 * rim_shift)

	if tactics != null:
		w_rim *= tactics.get_zone_mult(ShotZone.Zone.AT_RIM)
		w_smid *= tactics.get_zone_mult(ShotZone.Zone.SHORT_MID)
		w_lmid *= tactics.get_zone_mult(ShotZone.Zone.LONG_MID)
		w_c3 *= tactics.get_zone_mult(ShotZone.Zone.CORNER_3)
		w_ab3 *= tactics.get_zone_mult(ShotZone.Zone.ABOVE_BREAK_3)

	var total: float = w_rim + w_smid + w_lmid + w_c3 + w_ab3
	if total <= 0.0:
		total = 1.0
	return {
		ShotZone.Zone.AT_RIM: w_rim / total,
		ShotZone.Zone.SHORT_MID: w_smid / total,
		ShotZone.Zone.LONG_MID: w_lmid / total,
		ShotZone.Zone.CORNER_3: w_c3 / total,
		ShotZone.Zone.ABOVE_BREAK_3: w_ab3 / total,
	}


static func select_primary_defender(
	shooter_slot: int,
	zone: ShotZone.Zone,
	def_lineup: Lineup,
	def_roster: Roster,
	def_eff: Dictionary,
	tuning: SimulationTuningConfig,
	rng: Xoshiro256PlusPlus,
	shooter_id: String = "",
	def_gameplan: Gameplan = null,
	tactics: TacticsMath.TacticsContext = null
) -> Dictionary:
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
		var hunt_share: float = float(tuning.get_value("possession_rates.weak_link_hunt_share"))
		if tactics != null:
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
	if tactics != null and tactics.switch_mismatch_rate > 0.0 and lineup_size > 1 and rng.chance(tactics.switch_mismatch_rate):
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
	_was_weak_link_hunted: bool,
	is_rim_help: bool
) -> float:
	if is_rim_help:
		var def_rel: float = float(defender.height_inches - PrimaryPosition.default_height_inches(PrimaryPosition.slot_position(defender_slot)))
		var off_rel: float = float(shooter.height_inches - PrimaryPosition.default_height_inches(PrimaryPosition.slot_position(shooter_slot)))
		return def_rel - off_rel
	return float(defender.height_inches - shooter.height_inches)


static func compute_weight_mismatch_lbs(
	shooter: Player,
	shooter_slot: int,
	defender: Player,
	defender_slot: int,
	_was_weak_link_hunted: bool,
	is_rim_help: bool
) -> float:
	if is_rim_help:
		var def_rel: float = float(defender.weight_lbs - PrimaryPosition.default_weight_lbs(PrimaryPosition.slot_position(defender_slot)))
		var off_rel: float = float(shooter.weight_lbs - PrimaryPosition.default_weight_lbs(PrimaryPosition.slot_position(shooter_slot)))
		return def_rel - off_rel
	return float(defender.weight_lbs - shooter.weight_lbs)


static func compute_openness_probabilities(
	zone: ShotZone.Zone,
	clock_phase: ShotClockPhase.Phase,
	is_putback: bool,
	shooter_id: String,
	shooter_eff: EffectiveRatings,
	off_lineup: Lineup,
	off_eff: Dictionary,
	defender_eff: EffectiveRatings,
	def_lineup: Lineup,
	def_eff: Dictionary,
	def_energy_by_id: Dictionary = {},
	def_is_b2b: bool = false,
	ato_open_tilt: float = 0.0,
	tuning: SimulationTuningConfig = null,
	tactics: TacticsMath.TacticsContext = null
) -> Array[float]:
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
		if def_is_b2b:
			def_closeout -= float(tuning.get_value("fatigue.b2b_other_drag")) * 80.0
	var max_tm_creation: float = 0.0
	for opid in off_lineup.player_ids:
		if opid != shooter_id:
			max_tm_creation = maxf(max_tm_creation, compute_creation_score(off_eff[opid]))
	var star_gravity: float = maxf(0.0, max_tm_creation - 84.0) * 0.240
	var shift: float = 0.0025 * (off_spacing - def_closeout) + star_gravity + ato_open_tilt * 1.5
	if tactics != null:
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
	if is_putback:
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


static func compute_catch_and_shoot_probability(
	zone: ShotZone.Zone,
	openness: ShotQuality.Tier,
	clock_phase: ShotClockPhase.Phase,
	is_putback: bool,
	shooter_id: String,
	shooter_eff: EffectiveRatings,
	off_lineup: Lineup,
	off_eff: Dictionary,
	tuning: SimulationTuningConfig,
	tactics: TacticsMath.TacticsContext = null
) -> float:
	if is_putback:
		return 0.0
	var a: float = tuning.rating_anchor
	var base_cs: float = float(BASE_CATCH_AND_SHOOT_SHARE[zone])
	var avg_tm_pass: float = _avg_teammate_rating(off_lineup, off_eff, shooter_id, "passing")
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
	if tactics != null:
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
	shooter_eff: EffectiveRatings,
	defender: Player,
	defender_eff: EffectiveRatings,
	def_lineup: Lineup,
	def_roster: Roster,
	height_mismatch_inches: float,
	tuning: SimulationTuningConfig,
	tactics: TacticsMath.TacticsContext = null
) -> float:
	var a: float = tuning.rating_anchor
	var base_blk: float = float(tuning.get_value("shot_zones.%s.block_rate" % ShotZone.config_key(zone)))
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
		var has_anchor: bool = (defender != null and defender.has_trait(Trait.Id.PAINT_ANCHOR)) or _lineup_has_trait(def_lineup, def_roster, Trait.Id.PAINT_ANCHOR)
		if has_anchor:
			p = clampf(p * float(tuning.get_value("traits.paint_anchor_block_multiplier")), 0.001, 0.50)
		if tactics != null:
			p = clampf(p * tactics.interior_block_mult, 0.001, 0.55)
	return p


static func pick_blocker(
	zone: ShotZone.Zone,
	primary_defender_id: String,
	def_lineup: Lineup,
	def_roster: Roster,
	def_eff: Dictionary,
	_tuning: SimulationTuningConfig,
	rng: Xoshiro256PlusPlus
) -> String:
	var is_int: bool = ShotZone.is_interior(zone)
	var weights: Array[float] = []
	weights.resize(def_lineup.player_ids.size())
	for i in range(def_lineup.player_ids.size()):
		var pid: String = def_lineup.player_ids[i]
		var eff: EffectiveRatings = def_eff[pid]
		var d: Player = def_roster.get_player(pid)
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
	shooter: Player,
	shooter_eff: EffectiveRatings,
	defender_eff: EffectiveRatings,
	weight_mismatch_lbs: float,
	tuning: SimulationTuningConfig,
	foul_rate_multiplier: float = 1.0,
	tactics: TacticsMath.TacticsContext = null
) -> float:
	var a: float = tuning.rating_anchor
	var base_sf: float = float(tuning.get_value("shot_zones.%s.shooting_foul_rate" % ShotZone.config_key(zone)))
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
	var tac_mult: float = 1.0
	if tactics != null:
		tac_mult = tactics.interior_shooting_foul_mult if ShotZone.is_interior(zone) else tactics.perimeter_shooting_foul_mult
	return clampf(p * foul_rate_multiplier * tac_mult, 0.002, 0.65)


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
	is_putback: bool,
	is_clutch: bool,
	shooter: Player,
	shooter_eff: EffectiveRatings,
	usage_share: float,
	defender: Player,
	defender_eff: EffectiveRatings,
	height_mismatch_inches: float,
	weight_mismatch_lbs: float,
	tuning: SimulationTuningConfig,
	extra_delta_z: float = 0.0
) -> float:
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
		if shooter.has_trait(Trait.Id.GLASS_CLEANER) and is_putback:
			dz_traits += 0.10
		if is_clutch and shooter.has_trait(Trait.Id.CLUTCH):
			dz_traits += float(tuning.get_value("traits.clutch_delta_z"))

	if defender != null:
		if defender.has_trait(Trait.Id.TWO_WAY_DISRUPTOR) and ShotZone.is_perimeter(zone):
			dz_traits += float(tuning.get_value("traits.two_way_disruptor_contest_delta_z"))
		if defender.has_trait(Trait.Id.LOCKDOWN_DEFENDER):
			dz_traits += float(tuning.get_value("traits.lockdown_defender_delta_z"))
		if defender.has_trait(Trait.Id.PAINT_ANCHOR) and zone == ShotZone.Zone.AT_RIM:
			dz_traits -= 0.08

	var p_min: float = float(tuning.get_value("clamps.shot_prob_min"))
	var p_max: float = float(tuning.get_value("clamps.shot_prob_max"))
	return clampf(sigmoid(z_base + dz_open + dz_creation + dz_clock + dz_off + dz_def + dz_usage + dz_traits + extra_delta_z), p_min, p_max)


# ---------------------------------------------------------------------------
# Stage 6: Assists & Rebounds
# ---------------------------------------------------------------------------

static func compute_assist_probability(
	zone: ShotZone.Zone,
	creation: ShotCreation.Tag,
	is_putback: bool,
	shooter_id: String,
	off_lineup: Lineup,
	off_eff: Dictionary,
	tuning: SimulationTuningConfig,
	tactics: TacticsMath.TacticsContext = null
) -> float:
	if is_putback:
		return 0.0
	var a: float = tuning.rating_anchor
	var base_ast: float = float(tuning.get_value("shot_zones.%s.assist_rate" % ShotZone.config_key(zone)))
	var base_cs: float = float(BASE_CATCH_AND_SHOOT_SHARE[zone])
	var creation_delta: float = (0.75 * (1.0 - base_cs)) if creation == ShotCreation.Tag.CATCH_AND_SHOOT else (-0.75 * base_cs)
	var avg_tm_pass: float = _avg_teammate_rating(off_lineup, off_eff, shooter_id, "passing")
	var ast_tactics_dz: float = tactics.assist_z_delta if tactics != null else 0.0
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


static func compute_orb_probability(
	base_orb_rate: float,
	off_lineup: Lineup,
	off_roster: Roster,
	off_eff: Dictionary,
	def_lineup: Lineup,
	def_roster: Roster,
	def_eff: Dictionary,
	tuning: SimulationTuningConfig,
	off_is_b2b: bool = false,
	def_is_b2b: bool = false,
	tactics: TacticsMath.TacticsContext = null
) -> float:
	var off_sum: float = 0.0
	var def_sum: float = 0.0
	for i in range(off_lineup.player_ids.size()):
		var opid: String = off_lineup.player_ids[i]
		off_sum += _rebound_score(off_roster.get_player(opid), i, off_eff[opid], tuning.rating_anchor)
	for i in range(def_lineup.player_ids.size()):
		var dpid: String = def_lineup.player_ids[i]
		def_sum += _rebound_score(def_roster.get_player(dpid), i, def_eff[dpid], tuning.rating_anchor)
	var b2b_reb_drag: float = float(tuning.get_value("fatigue.b2b_other_drag")) * 100.0
	var avg_off: float = off_sum / maxf(1.0, float(off_lineup.player_ids.size())) - (b2b_reb_drag if off_is_b2b else 0.0)
	var avg_def: float = def_sum / maxf(1.0, float(def_lineup.player_ids.size())) - (b2b_reb_drag if def_is_b2b else 0.0)
	var adj_base: float = clampf(base_orb_rate + (tactics.orb_rate_delta if tactics != null else 0.0), 0.04, 0.65)
	return clampf(sigmoid(logit(adj_base) + 0.0022 * (avg_off - avg_def)), 0.05, 0.65)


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
# Internal Helpers
# ---------------------------------------------------------------------------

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
