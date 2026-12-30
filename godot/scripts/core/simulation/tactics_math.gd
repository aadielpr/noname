class_name TacticsMath
extends RefCounted


class TacticsContext extends RefCounted:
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


static func build_context(
	off_gp: Gameplan,
	def_gp: Gameplan,
	off_lineup: Lineup,
	off_eff: Dictionary,
	hot_off_ids: Dictionary,
	prev_off_glass_active: bool,
	prev_off_glass_dial: Gameplan.OffensiveGlassDial,
	endgame_action: Gameplan.EndgameAction,
	tuning: SimulationTuningConfig
) -> TacticsContext:
	var ctx := TacticsContext.new()
	var effective_off_gp: Gameplan = off_gp if off_gp != null else Gameplan.default_gameplan()
	var effective_def_gp: Gameplan = def_gp if def_gp != null else Gameplan.default_gameplan()

	var top_scorer_id: String = _pick_top_scorer_id(effective_off_gp, off_lineup, off_eff)
	var pnr_handler_id: String = _pick_highest_rating_id(off_lineup, off_eff, "ball_handling", 0, off_lineup.player_ids.size())
	var pnr_roll_id: String = _pick_highest_rating_id(off_lineup, off_eff, "inside_finishing", 3, off_lineup.player_ids.size())
	ctx.top_scorer_id = top_scorer_id

	var anchor: float = tuning.rating_anchor
	var avg_passing: float = _avg_lineup_rating(off_lineup, off_eff, "passing")
	var avg_oiq: float = _avg_lineup_rating(off_lineup, off_eff, "offensive_iq")
	var avg_three: float = _avg_lineup_rating(off_lineup, off_eff, "three_point")

	_apply_offensive_scheme(ctx, effective_off_gp.offensive_scheme, effective_def_gp.defensive_scheme, top_scorer_id, pnr_handler_id, pnr_roll_id, avg_passing, avg_oiq, avg_three, anchor, tuning)
	_apply_defensive_scheme(ctx, effective_def_gp.defensive_scheme, top_scorer_id, avg_passing, anchor, tuning)
	_apply_dials(ctx, effective_off_gp, effective_def_gp, off_lineup, prev_off_glass_active, prev_off_glass_dial, tuning)
	_apply_double_team(ctx, effective_def_gp, off_lineup, top_scorer_id, hot_off_ids, tuning)

	if endgame_action == Gameplan.EndgameAction.HURRY_UP_THREE:
		var hu_mult: float = float(tuning.get_value("tactics.endgame.hurry_up_three_weight_mult"))
		ctx.add_zone_mult(ShotZone.Zone.CORNER_3, hu_mult)
		ctx.add_zone_mult(ShotZone.Zone.ABOVE_BREAK_3, hu_mult)

	return ctx


static func compute_player_drain_multiplier(
	player_id: String,
	is_on_offense: bool,
	own_gp: Gameplan,
	own_lineup: Lineup,
	own_eff: Dictionary,
	tuning: SimulationTuningConfig
) -> float:
	if own_gp == null:
		return 1.0
	var mult: float = 1.0
	match own_gp.pace:
		Gameplan.PaceDial.FAST:
			mult *= float(tuning.get_value("tactics.dials.fast_pace_drain_multiplier"))
		Gameplan.PaceDial.SLOW:
			mult *= float(tuning.get_value("tactics.dials.slow_pace_drain_multiplier"))
		_:
			pass

	if not is_on_offense:
		match own_gp.defensive_pressure:
			Gameplan.DefensivePressureDial.CONSERVATIVE:
				mult *= float(tuning.get_value("tactics.dials.conservative_pressure_drain_multiplier"))
			Gameplan.DefensivePressureDial.AGGRESSIVE:
				mult *= float(tuning.get_value("tactics.dials.aggressive_pressure_drain_multiplier"))
			_:
				pass
	else:
		if own_gp.offensive_scheme == OffensiveScheme.Scheme.PICK_AND_ROLL:
			var handler_id: String = _pick_highest_rating_id(own_lineup, own_eff, "ball_handling", 0, own_lineup.player_ids.size())
			if player_id == handler_id:
				mult *= float(tuning.get_value("tactics.offensive_schemes.pick_and_roll.handler_drain_mult"))
		elif own_gp.offensive_scheme == OffensiveScheme.Scheme.ISO_STAR:
			var star_id: String = _pick_top_scorer_id(own_gp, own_lineup, own_eff)
			if player_id == star_id:
				mult *= float(tuning.get_value("tactics.offensive_schemes.iso_star.star_drain_mult"))

	return mult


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


static func _apply_offensive_scheme(
	ctx: TacticsContext,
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
	ctx: TacticsContext,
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
	ctx: TacticsContext,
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
	ctx: TacticsContext,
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


static func _pick_top_scorer_id(off_gp: Gameplan, lineup: Lineup, eff_by_id: Dictionary) -> String:
	if off_gp != null and not off_gp.go_to_scorer_ids.is_empty():
		var pinned: String = off_gp.go_to_scorer_ids[0]
		if lineup.contains(pinned):
			return pinned
	var best_id: String = lineup.player_ids[0]
	var best_score: float = PossessionMath.compute_creation_score(eff_by_id[best_id])
	for i in range(1, lineup.player_ids.size()):
		var pid: String = lineup.player_ids[i]
		var score: float = PossessionMath.compute_creation_score(eff_by_id[pid])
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


static func _avg_lineup_rating(lineup: Lineup, eff_by_id: Dictionary, key: String) -> float:
	var total: float = 0.0
	for pid in lineup.player_ids:
		total += (eff_by_id[pid] as EffectiveRatings).get_by_key(key)
	return total / maxf(1.0, float(lineup.player_ids.size()))
