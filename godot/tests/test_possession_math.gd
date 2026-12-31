extends GutTest


func _make_attrs(overrides: Dictionary = {}) -> PlayerAttributes:
	var data: Dictionary = PlayerAttributes.neutral_mirror_72().to_dict()
	for k in overrides.keys():
		data[k] = overrides[k]
	return PlayerAttributes.from_dict(data)


func _make_mirror_side(prefix: String, player_overrides: Dictionary = {}) -> Dictionary:
	var positions: Array[PrimaryPosition.Position] = PrimaryPosition.all()
	var players: Array[Player] = []
	var starters: PackedStringArray = PackedStringArray()
	for i in range(12):
		var pos: PrimaryPosition.Position = positions[i % 5]
		var pid: String = "%s-p%02d" % [prefix, i + 1]
		var ov: Dictionary = player_overrides.get(i, {})
		var attrs: PlayerAttributes = ov.get("attrs", PlayerAttributes.neutral_mirror_72())
		var h: int = int(ov.get("height", PrimaryPosition.default_height_inches(pos)))
		var w: int = int(ov.get("weight", PrimaryPosition.default_weight_lbs(pos)))
		var traits: Array[Trait.Id] = []
		if ov.has("traits"):
			for t in ov["traits"]:
				traits.append(t)
		var sec: Array[PrimaryPosition.Position] = []
		if ov.has("secondary"):
			for s in ov["secondary"]:
				sec.append(s)
		var injury: InjuryStatus.Status = ov.get("injury", InjuryStatus.Status.HEALTHY)
		var hurt: bool = bool(ov.get("play_hurt", false))
		var p := Player.new(pid, "Player %d" % (i + 1), i + 1, pos, attrs, h, w, 25, sec, -1, traits, injury, hurt)
		players.append(p)
		if i < Lineup.REQUIRED_SIZE:
			starters.append(pid)
	var roster := Roster.new(players)
	var lineup := Lineup.new(starters)
	var eff: Dictionary = EffectiveRatings.compute_for_lineup(lineup, roster, SimulationTuningConfig.default_config())
	return {"roster": roster, "lineup": lineup, "eff": eff}


func _make_ctx(
	off_dict: Dictionary,
	def_dict: Dictionary,
	tuning: SimulationTuningConfig,
	off_gp: Gameplan = null,
	def_gp: Gameplan = null,
	period: int = 1,
	clock_before: int = 720,
	clock_after: int = -1,
	off_points: int = 0,
	def_points: int = 0,
	is_putback: bool = false,
	hot_off_ids: Dictionary = {},
	hot_usage_ids: Dictionary = {}
) -> PossessionMath.PossessionContext:
	var off_side := PossessionMath.PossessionSide.new(
		off_dict["lineup"], off_dict["roster"], off_dict["eff"],
		off_gp, off_points, false, {}, hot_off_ids, hot_usage_ids
	)
	var def_side := PossessionMath.PossessionSide.new(
		def_dict["lineup"], def_dict["roster"], def_dict["eff"],
		def_gp, def_points
	)
	return PossessionMath.PossessionContext.new(
		off_side, def_side, tuning, period, 4, clock_before, clock_after, 24, is_putback
	)


func test_logit_sigmoid_and_clutch_time_boundaries() -> void:
	assert_almost_eq(PossessionMath.logit(0.5), 0.0, 0.00001)
	assert_almost_eq(PossessionMath.sigmoid(0.0), 0.5, 0.00001)
	assert_almost_eq(PossessionMath.sigmoid(PossessionMath.logit(0.388)), 0.388, 0.00001)
	assert_almost_eq(PossessionMath.sigmoid(PossessionMath.logit(0.665)), 0.665, 0.00001)
	assert_almost_eq(PossessionMath.sigmoid(PossessionMath.logit(0.413)), 0.413, 0.00001)
	assert_almost_eq(PossessionMath.logit(0.0), PossessionMath.logit(1e-6), 0.0001)
	assert_almost_eq(PossessionMath.logit(1.0), PossessionMath.logit(1.0 - 1e-6), 0.0001)
	assert_gt(PossessionMath.sigmoid(100.0), 0.99999)
	assert_lt(PossessionMath.sigmoid(-100.0), 0.00001)

	# Clutch strictly Q4/OT, <= 2:00, margin <= 5
	assert_false(PossessionMath.is_clutch_time(3, 4, 60, 80, 80))
	assert_false(PossessionMath.is_clutch_time(4, 4, 121, 95, 95))
	assert_false(PossessionMath.is_clutch_time(4, 4, 120, 100, 94))
	assert_true(PossessionMath.is_clutch_time(4, 4, 120, 100, 95))
	assert_true(PossessionMath.is_clutch_time(4, 4, 10, 98, 100))
	assert_true(PossessionMath.is_clutch_time(5, 4, 120, 110, 115))
	assert_false(PossessionMath.is_clutch_time(5, 4, 121, 110, 110))


func test_power_law_usage_floor_and_concave_overload_drag() -> void:
	var tuning: SimulationTuningConfig = SimulationTuningConfig.default_config()
	var mirror: Dictionary = _make_mirror_side("m")
	var mirror_usage: Dictionary = PossessionMath.compute_usage_shares(_make_ctx(mirror, mirror, tuning))
	var mirror_sum: float = 0.0
	for pid in mirror["lineup"].player_ids:
		assert_almost_eq(float(mirror_usage[pid]), 0.20, 0.0001)
		mirror_sum += float(mirror_usage[pid])
	assert_almost_eq(mirror_sum, 1.0, 0.0001)

	# Exact 0.0 overload on Mirror-72
	var m_eff: EffectiveRatings = mirror["eff"]["m-p01"]
	assert_almost_eq(PossessionMath.compute_role_baseline_usage(m_eff, tuning), 0.20, 0.0001)
	assert_almost_eq(PossessionMath.compute_usage_overload_delta_z(0.20, 0.20, ShotZone.Zone.AT_RIM, tuning), 0.0, 0.0001)

	# 92-creation star + four 72 teammates -> ~33-35% Usage
	var star_attrs: PlayerAttributes = _make_attrs({
		"inside_finishing": 92,
		"mid_range": 92,
		"three_point": 92,
		"ball_handling": 92,
		"offensive_iq": 92,
		"speed": 92,
	})
	var star_side: Dictionary = _make_mirror_side("s", {0: {"attrs": star_attrs}})
	var star_usage: Dictionary = PossessionMath.compute_usage_shares(_make_ctx(star_side, mirror, tuning))
	assert_between(float(star_usage["s-p01"]), 0.30, 0.38)

	# Extreme weak player still respects 5% floor and total sums to 1.0
	var weak_attrs: PlayerAttributes = _make_attrs({
		"inside_finishing": 25,
		"mid_range": 25,
		"three_point": 25,
		"ball_handling": 25,
		"offensive_iq": 25,
		"speed": 25,
	})
	var floor_side: Dictionary = _make_mirror_side("f", {
		0: {"attrs": star_attrs},
		4: {"attrs": weak_attrs},
	})
	var floor_usage: Dictionary = PossessionMath.compute_usage_shares(_make_ctx(floor_side, mirror, tuning))
	var floor_sum: float = 0.0
	for pid in floor_side["lineup"].player_ids:
		assert_gte(float(floor_usage[pid]), 0.05 - 0.00001)
		floor_sum += float(floor_usage[pid])
	assert_almost_eq(floor_sum, 1.0, 0.0001)

	# include_hot_usage=false ignores hot_usage_ids (used on 24s violations)
	var hot_ctx: PossessionMath.PossessionContext = _make_ctx(mirror, mirror, tuning, null, null, 1, 720, -1, 0, 0, false, {}, {"m-p01": true})
	var hot_on: Dictionary = PossessionMath.compute_usage_shares(hot_ctx, true)
	var hot_off: Dictionary = PossessionMath.compute_usage_shares(hot_ctx, false)
	assert_gt(float(hot_on["m-p01"]), float(hot_off["m-p01"]))
	assert_almost_eq(float(hot_off["m-p01"]), 0.20, 0.0001)

	# Overload drag is concave (curves steeper under heavy overload) and steeper interior
	var perim_drag: float = PossessionMath.compute_usage_overload_delta_z(0.32, 0.22, ShotZone.Zone.ABOVE_BREAK_3, tuning)
	var perim_drag_2x: float = PossessionMath.compute_usage_overload_delta_z(0.42, 0.22, ShotZone.Zone.ABOVE_BREAK_3, tuning)
	var rim_drag: float = PossessionMath.compute_usage_overload_delta_z(0.32, 0.22, ShotZone.Zone.AT_RIM, tuning)
	assert_lt(perim_drag, -0.10)
	assert_lt(rim_drag, perim_drag)
	assert_lt(perim_drag_2x - perim_drag, perim_drag)


func test_worked_long_mid_example_and_mirror_72_anchors() -> void:
	var tuning: SimulationTuningConfig = SimulationTuningConfig.default_config()
	var off: Dictionary = _make_mirror_side("o", {
		1: {"attrs": _make_attrs({"mid_range": 90, "ball_handling": 85, "offensive_iq": 85, "inside_finishing": 85, "three_point": 85})},
	})
	var def: Dictionary = _make_mirror_side("d", {
		1: {"attrs": _make_attrs({"perimeter_defense": 85})},
	})
	var shooter_eff: EffectiveRatings = off["eff"]["o-p02"]

	# Plain 90 Mid-Range vs 85 Perimeter Defense, Tight Pull-Up
	var p_base: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID, ShotQuality.Tier.TIGHT, ShotCreation.Tag.PULL_UP, ShotClockPhase.Phase.HALF_COURT,
		"o-p02", PossessionMath.compute_role_baseline_usage(shooter_eff, tuning),
		"d-p02", 0.0, 0.0, _make_ctx(off, def, tuning)
	)

	# With Shot Creator -> halves defender contest penalty
	var sc_side: Dictionary = _make_mirror_side("sc", {
		1: {
			"attrs": _make_attrs({"mid_range": 90, "ball_handling": 85, "offensive_iq": 85, "inside_finishing": 85, "three_point": 85}),
			"traits": [Trait.Id.SHOT_CREATOR],
		},
	})
	var sc_eff: EffectiveRatings = sc_side["eff"]["sc-p02"]
	var p_sc: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID, ShotQuality.Tier.TIGHT, ShotCreation.Tag.PULL_UP, ShotClockPhase.Phase.HALF_COURT,
		"sc-p02", PossessionMath.compute_role_baseline_usage(sc_eff, tuning),
		"d-p02", 0.0, 0.0, _make_ctx(sc_side, def, tuning)
	)
	assert_gt(p_sc, p_base + 0.002)

	# With Clutch added in clutch time
	var cl_side: Dictionary = _make_mirror_side("cl", {
		1: {
			"attrs": _make_attrs({"mid_range": 90, "ball_handling": 85, "offensive_iq": 85, "inside_finishing": 85, "three_point": 85}),
			"traits": [Trait.Id.SHOT_CREATOR, Trait.Id.CLUTCH],
		},
	})
	var cl_eff: EffectiveRatings = cl_side["eff"]["cl-p02"]
	var p_cl_off: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID, ShotQuality.Tier.TIGHT, ShotCreation.Tag.PULL_UP, ShotClockPhase.Phase.HALF_COURT,
		"cl-p02", PossessionMath.compute_role_baseline_usage(cl_eff, tuning),
		"d-p02", 0.0, 0.0, _make_ctx(cl_side, def, tuning)
	)
	var p_cl_on: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID, ShotQuality.Tier.TIGHT, ShotCreation.Tag.PULL_UP, ShotClockPhase.Phase.HALF_COURT,
		"cl-p02", PossessionMath.compute_role_baseline_usage(cl_eff, tuning),
		"d-p02", 0.0, 0.0, _make_ctx(cl_side, def, tuning, null, null, 4, 90, 75, 100, 100)
	)
	assert_almost_eq(p_cl_off, p_sc, 0.0001)
	assert_gt(p_cl_on, p_cl_off + 0.025)

	# Play Hurt (x0.87) reduces effective make probability meaningfully
	var hurt_side: Dictionary = _make_mirror_side("ht", {
		1: {
			"attrs": _make_attrs({"mid_range": 90, "ball_handling": 85, "offensive_iq": 85, "inside_finishing": 85, "three_point": 85}),
			"injury": InjuryStatus.Status.DAY_TO_DAY,
			"play_hurt": true,
		},
	})
	var ht_eff: EffectiveRatings = hurt_side["eff"]["ht-p02"]
	var p_hurt: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID, ShotQuality.Tier.TIGHT, ShotCreation.Tag.PULL_UP, ShotClockPhase.Phase.HALF_COURT,
		"ht-p02", PossessionMath.compute_role_baseline_usage(ht_eff, tuning),
		"d-p02", 0.0, 0.0, _make_ctx(hurt_side, def, tuning)
	)
	assert_lt(p_hurt, p_base - 0.04)


func test_zone_frequencies_rim_deterrence_and_mismatch_helpers() -> void:
	var tuning: SimulationTuningConfig = SimulationTuningConfig.default_config()
	var off: Dictionary = _make_mirror_side("o")
	var def_plain: Dictionary = _make_mirror_side("dp")
	var def_anchor: Dictionary = _make_mirror_side("da", {
		4: {
			"attrs": _make_attrs({"interior_defense": 92, "defensive_iq": 88, "vertical": 85}),
			"height": 87,
			"traits": [Trait.Id.PAINT_ANCHOR],
		},
	})

	var z_plain: Dictionary = PossessionMath.compute_zone_probabilities(
		off["eff"]["o-p01"], ShotClockPhase.Phase.HALF_COURT, _make_ctx(off, def_plain, tuning)
	)
	var z_anchor: Dictionary = PossessionMath.compute_zone_probabilities(
		off["eff"]["o-p01"], ShotClockPhase.Phase.HALF_COURT, _make_ctx(off, def_anchor, tuning)
	)

	var plain_sum: float = 0.0
	var anchor_sum: float = 0.0
	for z in ShotZone.all():
		assert_almost_eq(float(z_plain[z]), float(tuning.get_value("shot_zones.%s.frequency" % ShotZone.config_key(z))), 0.0001)
		plain_sum += float(z_plain[z])
		anchor_sum += float(z_anchor[z])
	assert_almost_eq(plain_sum, 1.0, 0.0001)
	assert_almost_eq(anchor_sum, 1.0, 0.0001)
	assert_lt(float(z_anchor[ShotZone.Zone.AT_RIM]), float(z_plain[ShotZone.Zone.AT_RIM]) - 0.03)

	# Mismatch helpers return 0.0 on Mirror-72 (natural and rim help) and raw diff on switches
	var pg: Player = off["roster"].get_player("o-p01")
	var d_pg: Player = def_plain["roster"].get_player("dp-p01")
	var d_c: Player = def_plain["roster"].get_player("dp-p05")
	assert_almost_eq(PossessionMath.compute_height_mismatch_inches(pg, 0, d_pg, 0, false), 0.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_height_mismatch_inches(pg, 0, d_c, 4, true), 0.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_height_mismatch_inches(pg, 0, d_c, 4, false), 8.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_weight_mismatch_lbs(pg, 0, d_c, 4, true), 0.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_weight_mismatch_lbs(pg, 0, d_c, 4, false), 57.0, 0.0001)

	# Switch Everything mismatch exposure multiplier scales switched mismatches inside math seam
	var sw_gp := Gameplan.default_gameplan()
	sw_gp.defensive_scheme = DefensiveScheme.Scheme.SWITCH_EVERYTHING
	var sw_ctx: PossessionMath.PossessionContext = _make_ctx(off, def_plain, tuning, null, sw_gp)
	var exp_mult: float = float(tuning.get_value("tactics.defensive_schemes.switch_everything.mismatch_exposure_mult"))
	assert_almost_eq(PossessionMath.compute_height_mismatch_inches(pg, 0, d_c, 4, false, true, sw_ctx), 8.0 * exp_mult, 0.0001)
	assert_almost_eq(PossessionMath.compute_weight_mismatch_lbs(pg, 0, d_c, 4, false, true, sw_ctx), 57.0 * exp_mult, 0.0001)


func test_turnover_block_foul_assist_and_rebound_math_respond_to_skills_and_traits() -> void:
	var tuning: SimulationTuningConfig = SimulationTuningConfig.default_config()
	var plain: Dictionary = _make_mirror_side("p")
	var fg_off: Dictionary = _make_mirror_side("fg", {
		0: {"attrs": _make_attrs({"passing": 90, "offensive_iq": 85}), "traits": [Trait.Id.FLOOR_GENERAL]},
	})
	var twd_def: Dictionary = _make_mirror_side("twd", {
		2: {"attrs": _make_attrs({"perimeter_defense": 90, "defensive_iq": 85}), "traits": [Trait.Id.TWO_WAY_DISRUPTOR]},
	})

	var tov_plain: Dictionary = PossessionMath.compute_turnover_breakdown(
		plain["eff"]["p-p01"], ShotClockPhase.Phase.HALF_COURT, _make_ctx(plain, plain, tuning)
	)
	var tov_fg: Dictionary = PossessionMath.compute_turnover_breakdown(
		fg_off["eff"]["fg-p01"], ShotClockPhase.Phase.HALF_COURT, _make_ctx(fg_off, plain, tuning)
	)
	var tov_twd: Dictionary = PossessionMath.compute_turnover_breakdown(
		plain["eff"]["p-p01"], ShotClockPhase.Phase.HALF_COURT, _make_ctx(plain, twd_def, tuning)
	)
	assert_lt(float(tov_fg["tov_prob"]), float(tov_plain["tov_prob"]))
	assert_gt(float(tov_twd["steal_share"]), float(tov_plain["steal_share"]))

	# Transition trigger boosts transition probability
	var plain_ctx: PossessionMath.PossessionContext = _make_ctx(plain, plain, tuning)
	var tr_none: float = PossessionMath.compute_transition_probability(0, plain_ctx)
	var tr_lreb: float = PossessionMath.compute_transition_probability(2, plain_ctx)
	var tr_stl: float = PossessionMath.compute_transition_probability(1, plain_ctx)
	assert_lt(tr_none, tr_lreb)
	assert_lt(tr_lreb, tr_stl)

	# Block rate higher with Paint Anchor
	var pa_def: Dictionary = _make_mirror_side("pa", {
		4: {"attrs": _make_attrs({"interior_defense": 90, "vertical": 85}), "traits": [Trait.Id.PAINT_ANCHOR]},
	})
	var blk_plain: float = PossessionMath.compute_block_probability(
		ShotZone.Zone.AT_RIM, ShotQuality.Tier.TIGHT, "p-p05", "p-p05", 0.0, plain_ctx
	)
	var blk_pa: float = PossessionMath.compute_block_probability(
		ShotZone.Zone.AT_RIM, ShotQuality.Tier.TIGHT, "p-p05", "pa-p05", 0.0, _make_ctx(plain, pa_def, tuning)
	)
	assert_gt(blk_pa, blk_plain)

	# Glass Cleaner boosts ORB% and putback probability
	var gc_off: Dictionary = _make_mirror_side("gc", {
		3: {"attrs": _make_attrs({"rebounding": 90, "strength": 85}), "traits": [Trait.Id.GLASS_CLEANER]},
	})
	var orb_plain: float = PossessionMath.compute_orb_probability(0.382, plain_ctx)
	var orb_gc: float = PossessionMath.compute_orb_probability(0.382, _make_ctx(gc_off, plain, tuning))
	assert_gt(orb_gc, orb_plain)

	var pb_plain: float = PossessionMath.compute_putback_probability(
		plain["roster"].get_player("p-p04"), plain["eff"]["p-p04"], ShotZone.Zone.AT_RIM, tuning
	)
	var pb_gc: float = PossessionMath.compute_putback_probability(
		gc_off["roster"].get_player("gc-p04"), gc_off["eff"]["gc-p04"], ShotZone.Zone.AT_RIM, tuning
	)
	assert_gt(pb_gc, pb_plain)

	# Assist probability strictly 0.0 on putbacks, positive on normal shots
	var pb_ctx: PossessionMath.PossessionContext = _make_ctx(plain, plain, tuning, null, null, 1, 720, -1, 0, 0, true)
	assert_almost_eq(PossessionMath.compute_assist_probability(ShotZone.Zone.AT_RIM, ShotCreation.Tag.PULL_UP, "p-p05", pb_ctx), 0.0, 0.0001)
	assert_gt(PossessionMath.compute_assist_probability(ShotZone.Zone.CORNER_3, ShotCreation.Tag.CATCH_AND_SHOOT, "p-p02", plain_ctx), 0.90)

	# Free throw scales with free_throw attribute and Clutch
	var ft_72: float = PossessionMath.compute_free_throw_probability(plain["roster"].get_player("p-p01"), plain["eff"]["p-p01"], false, tuning)
	assert_almost_eq(ft_72, 0.780, 0.0001)
	var cl_ft_side: Dictionary = _make_mirror_side("clft", {
		0: {"attrs": _make_attrs({"free_throw": 90, "offensive_iq": 85}), "traits": [Trait.Id.CLUTCH]},
	})
	var ft_cl_off: float = PossessionMath.compute_free_throw_probability(cl_ft_side["roster"].get_player("clft-p01"), cl_ft_side["eff"]["clft-p01"], false, tuning)
	var ft_cl_on: float = PossessionMath.compute_free_throw_probability(cl_ft_side["roster"].get_player("clft-p01"), cl_ft_side["eff"]["clft-p01"], true, tuning)
	assert_gt(ft_cl_off, ft_72)
	assert_gt(ft_cl_on, ft_cl_off)

	# Lockdown Defender resists weak-link switch hunting
	var def_hunt_plain: Dictionary = _make_mirror_side("dhp", {
		0: {"attrs": _make_attrs({"perimeter_defense": 86, "defensive_iq": 82})},
		1: {"attrs": _make_attrs({"perimeter_defense": 52, "defensive_iq": 55, "speed": 60})},
	})
	var def_hunt_ld: Dictionary = _make_mirror_side("dhl", {
		0: {"attrs": _make_attrs({"perimeter_defense": 86, "defensive_iq": 82}), "traits": [Trait.Id.LOCKDOWN_DEFENDER]},
		1: {"attrs": _make_attrs({"perimeter_defense": 52, "defensive_iq": 55, "speed": 60})},
	})
	var ctx_hunt_plain: PossessionMath.PossessionContext = _make_ctx(plain, def_hunt_plain, tuning)
	var ctx_hunt_ld: PossessionMath.PossessionContext = _make_ctx(plain, def_hunt_ld, tuning)
	var rng_a := Xoshiro256PlusPlus.new(12345)
	var rng_b := Xoshiro256PlusPlus.new(12345)
	var hunts_plain: int = 0
	var hunts_ld: int = 0
	for _i in range(400):
		if bool(PossessionMath.select_primary_defender(0, ShotZone.Zone.ABOVE_BREAK_3, "p-p01", ctx_hunt_plain, rng_a)["was_weak_link_hunted"]):
			hunts_plain += 1
		if bool(PossessionMath.select_primary_defender(0, ShotZone.Zone.ABOVE_BREAK_3, "p-p01", ctx_hunt_ld, rng_b)["was_weak_link_hunted"]):
			hunts_ld += 1
	assert_lt(hunts_ld, hunts_plain)


func test_inline_adjustments_live_behind_possession_math_seam() -> void:
	var tuning: SimulationTuningConfig = SimulationTuningConfig.default_config()
	var plain: Dictionary = _make_mirror_side("p")

	# 1. Score-margin turnover shift (leading >= 6 raises TOV, trailing >= 6 lowers TOV)
	var even_tov: float = float(PossessionMath.compute_turnover_breakdown(
		plain["eff"]["p-p01"], ShotClockPhase.Phase.HALF_COURT, _make_ctx(plain, plain, tuning, null, null, 2, 400, -1, 50, 50)
	)["tov_prob"])
	var lead_tov: float = float(PossessionMath.compute_turnover_breakdown(
		plain["eff"]["p-p01"], ShotClockPhase.Phase.HALF_COURT, _make_ctx(plain, plain, tuning, null, null, 2, 400, -1, 70, 50)
	)["tov_prob"])
	var trail_tov: float = float(PossessionMath.compute_turnover_breakdown(
		plain["eff"]["p-p01"], ShotClockPhase.Phase.HALF_COURT, _make_ctx(plain, plain, tuning, null, null, 2, 400, -1, 50, 70)
	)["tov_prob"])
	assert_gt(lead_tov, even_tov)
	assert_lt(trail_tov, even_tov)

	# 2. Score-margin ORB shift applies to live misses but NOT missed free throws
	var even_ctx: PossessionMath.PossessionContext = _make_ctx(plain, plain, tuning, null, null, 2, 400, -1, 50, 50)
	var lead_ctx: PossessionMath.PossessionContext = _make_ctx(plain, plain, tuning, null, null, 2, 400, -1, 70, 50)
	var trail_ctx: PossessionMath.PossessionContext = _make_ctx(plain, plain, tuning, null, null, 2, 400, -1, 50, 70)
	assert_lt(PossessionMath.compute_orb_probability(0.28, lead_ctx), PossessionMath.compute_orb_probability(0.28, even_ctx))
	assert_gt(PossessionMath.compute_orb_probability(0.28, trail_ctx), PossessionMath.compute_orb_probability(0.28, even_ctx))
	var crash_gp := Gameplan.default_gameplan()
	crash_gp.offensive_glass = Gameplan.OffensiveGlassDial.CRASH_GLASS
	var crash_lead_ctx: PossessionMath.PossessionContext = _make_ctx(plain, plain, tuning, crash_gp, null, 2, 400, -1, 70, 50)
	assert_almost_eq(PossessionMath.compute_ft_orb_probability(crash_lead_ctx), PossessionMath.compute_ft_orb_probability(even_ctx), 0.0001)

	# 3. Down-2 clutch zone re-weighting (<= 45s remaining shifts away from 3PT toward rim/short-mid)
	var tied_clutch: Dictionary = PossessionMath.compute_zone_probabilities(
		plain["eff"]["p-p01"], ShotClockPhase.Phase.HALF_COURT, _make_ctx(plain, plain, tuning, null, null, 4, 40, 30, 100, 100)
	)
	var down2_clutch: Dictionary = PossessionMath.compute_zone_probabilities(
		plain["eff"]["p-p01"], ShotClockPhase.Phase.HALF_COURT, _make_ctx(plain, plain, tuning, null, null, 4, 40, 30, 98, 100)
	)
	assert_gt(float(down2_clutch[ShotZone.Zone.AT_RIM]), float(tied_clutch[ShotZone.Zone.AT_RIM]) + 0.10)
	assert_lt(float(down2_clutch[ShotZone.Zone.ABOVE_BREAK_3]), float(tied_clutch[ShotZone.Zone.ABOVE_BREAK_3]) - 0.10)

	# 4. Clutch trailing bonus (<= 45s, down 1..3) boosts both openness and make probability
	var p_even_clutch: Array[float] = PossessionMath.compute_openness_probabilities(
		ShotZone.Zone.ABOVE_BREAK_3, ShotClockPhase.Phase.HALF_COURT, "p-p01", "p-p01", _clutch_ctx(plain, tuning, 0)
	)
	var p_trail_clutch: Array[float] = PossessionMath.compute_openness_probabilities(
		ShotZone.Zone.ABOVE_BREAK_3, ShotClockPhase.Phase.HALF_COURT, "p-p01", "p-p01", _clutch_ctx(plain, tuning, -2)
	)
	assert_gt(p_trail_clutch[ShotQuality.Tier.WIDE_OPEN], p_even_clutch[ShotQuality.Tier.WIDE_OPEN])
	var make_even: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.ABOVE_BREAK_3, ShotQuality.Tier.TIGHT, ShotCreation.Tag.CATCH_AND_SHOOT, ShotClockPhase.Phase.HALF_COURT,
		"p-p01", 0.20, "p-p01", 0.0, 0.0, _clutch_ctx(plain, tuning, 0)
	)
	var make_trail: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.ABOVE_BREAK_3, ShotQuality.Tier.TIGHT, ShotCreation.Tag.CATCH_AND_SHOOT, ShotClockPhase.Phase.HALF_COURT,
		"p-p01", 0.20, "p-p01", 0.0, 0.0, _clutch_ctx(plain, tuning, -2)
	)
	assert_gt(make_trail, make_even + 0.10)

	# 5. Tactics delta-z dispatch (double-team penalty, blitz star penalty, iso shot creator bonus)
	var dt_gp := Gameplan.default_gameplan()
	dt_gp.double_team_mode = Gameplan.DoubleTeamMode.ALWAYS
	dt_gp.double_team_target_id = "p-p01"
	var dt_ctx: PossessionMath.PossessionContext = _make_ctx(plain, plain, tuning, null, dt_gp)
	assert_eq(dt_ctx.active_double_team_target_id, "p-p01")
	var make_plain: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID, ShotQuality.Tier.TIGHT, ShotCreation.Tag.PULL_UP, ShotClockPhase.Phase.HALF_COURT,
		"p-p01", 0.20, "p-p01", 0.0, 0.0, _make_ctx(plain, plain, tuning)
	)
	var make_dt: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID, ShotQuality.Tier.TIGHT, ShotCreation.Tag.PULL_UP, ShotClockPhase.Phase.HALF_COURT,
		"p-p01", 0.20, "p-p01", 0.0, 0.0, dt_ctx
	)
	assert_lt(make_dt, make_plain)

	var blitz_gp := Gameplan.default_gameplan()
	blitz_gp.defensive_scheme = DefensiveScheme.Scheme.BLITZ_TRAP
	var blitz_ctx: PossessionMath.PossessionContext = _make_ctx(plain, plain, tuning, null, blitz_gp)
	var make_blitz_star: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID, ShotQuality.Tier.TIGHT, ShotCreation.Tag.PULL_UP, ShotClockPhase.Phase.HALF_COURT,
		"p-p01", 0.20, "p-p01", 0.0, 0.0, blitz_ctx
	)
	assert_lt(make_blitz_star, make_plain)

	var sc_star_side: Dictionary = _make_mirror_side("scs", {1: {"attrs": _make_attrs({"mid_range": 86, "ball_handling": 82}), "traits": [Trait.Id.SHOT_CREATOR]}})
	var iso_gp := Gameplan.default_gameplan()
	iso_gp.offensive_scheme = OffensiveScheme.Scheme.ISO_STAR
	iso_gp.go_to_scorer_ids = PackedStringArray(["scs-p02"])
	var make_sc_plain: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID, ShotQuality.Tier.TIGHT, ShotCreation.Tag.PULL_UP, ShotClockPhase.Phase.HALF_COURT,
		"scs-p02", 0.20, "p-p02", 0.0, 0.0, _make_ctx(sc_star_side, plain, tuning)
	)
	var make_sc_iso: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID, ShotQuality.Tier.TIGHT, ShotCreation.Tag.PULL_UP, ShotClockPhase.Phase.HALF_COURT,
		"scs-p02", 0.20, "p-p02", 0.0, 0.0, _make_ctx(sc_star_side, plain, tuning, iso_gp)
	)
	assert_gt(make_sc_iso, make_sc_plain)

	# 6. Pull-up perimeter openness shift (Drop Coverage raises pull-up ABOVE_BREAK_3/LONG_MID openness tier)
	var drop_gp := Gameplan.default_gameplan()
	drop_gp.defensive_scheme = DefensiveScheme.Scheme.DROP_COVERAGE
	var drop_ctx: PossessionMath.PossessionContext = _make_ctx(plain, plain, tuning, null, drop_gp)
	var rng := Xoshiro256PlusPlus.new(42)
	var raised: int = 0
	for _i in range(200):
		var tier: ShotQuality.Tier = PossessionMath.apply_pull_up_openness_shift(
			ShotZone.Zone.ABOVE_BREAK_3, ShotCreation.Tag.PULL_UP, ShotQuality.Tier.TIGHT, drop_ctx, rng
		)
		if tier == ShotQuality.Tier.OPEN:
			raised += 1
	assert_gt(raised, 0)
	assert_eq(
		PossessionMath.apply_pull_up_openness_shift(
			ShotZone.Zone.AT_RIM, ShotCreation.Tag.PULL_UP, ShotQuality.Tier.TIGHT, drop_ctx, rng
		),
		ShotQuality.Tier.TIGHT
	)

	# 7. Precomputed handler/star drain multipliers match expected roles without recomputing
	var pnr_gp := Gameplan.default_gameplan()
	pnr_gp.offensive_scheme = OffensiveScheme.Scheme.PICK_AND_ROLL
	var bh_side: Dictionary = _make_mirror_side("bh", {1: {"attrs": _make_attrs({"ball_handling": 95})}})
	var pnr_ctx: PossessionMath.PossessionContext = _make_ctx(bh_side, plain, tuning, pnr_gp)
	assert_eq(pnr_ctx.primary_handler_id, "bh-p02")
	var expected_pnr_mult: float = float(tuning.get_value("tactics.offensive_schemes.pick_and_roll.handler_drain_mult"))
	assert_almost_eq(pnr_ctx.player_drain_multiplier("bh-p02", true), expected_pnr_mult, 0.0001)
	assert_almost_eq(pnr_ctx.player_drain_multiplier("bh-p01", true), 1.0, 0.0001)


func _clutch_ctx(plain: Dictionary, tuning: SimulationTuningConfig, margin: int) -> PossessionMath.PossessionContext:
	return _make_ctx(plain, plain, tuning, null, null, 4, 40, 30, 100 + margin, 100)
