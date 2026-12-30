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
	var mirror_usage: Dictionary = PossessionMath.compute_usage_shares(mirror["lineup"], mirror["eff"], tuning)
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
	var star_usage: Dictionary = PossessionMath.compute_usage_shares(star_side["lineup"], star_side["eff"], tuning)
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
	var floor_usage: Dictionary = PossessionMath.compute_usage_shares(floor_side["lineup"], floor_side["eff"], tuning)
	var floor_sum: float = 0.0
	for pid in floor_side["lineup"].player_ids:
		assert_gte(float(floor_usage[pid]), 0.05 - 0.00001)
		floor_sum += float(floor_usage[pid])
	assert_almost_eq(floor_sum, 1.0, 0.0001)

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
	var shooter: Player = off["roster"].get_player("o-p02")
	var shooter_eff: EffectiveRatings = off["eff"]["o-p02"]
	var defender: Player = def["roster"].get_player("d-p02")
	var defender_eff: EffectiveRatings = def["eff"]["d-p02"]

	# Plain 90 Mid-Range vs 85 Perimeter Defense, Tight Pull-Up
	var p_base: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID,
		ShotQuality.Tier.TIGHT,
		ShotCreation.Tag.PULL_UP,
		ShotClockPhase.Phase.HALF_COURT,
		false,
		false,
		shooter,
		shooter_eff,
		PossessionMath.compute_role_baseline_usage(shooter_eff, tuning),
		defender,
		defender_eff,
		0.0,
		0.0,
		tuning
	)

	# With Shot Creator -> halves defender contest penalty
	var sc_side: Dictionary = _make_mirror_side("sc", {
		1: {
			"attrs": _make_attrs({"mid_range": 90, "ball_handling": 85, "offensive_iq": 85, "inside_finishing": 85, "three_point": 85}),
			"traits": [Trait.Id.SHOT_CREATOR],
		},
	})
	var sc_shooter: Player = sc_side["roster"].get_player("sc-p02")
	var sc_eff: EffectiveRatings = sc_side["eff"]["sc-p02"]
	var p_sc: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID,
		ShotQuality.Tier.TIGHT,
		ShotCreation.Tag.PULL_UP,
		ShotClockPhase.Phase.HALF_COURT,
		false,
		false,
		sc_shooter,
		sc_eff,
		PossessionMath.compute_role_baseline_usage(sc_eff, tuning),
		defender,
		defender_eff,
		0.0,
		0.0,
		tuning
	)
	assert_gt(p_sc, p_base + 0.002)

	# With Clutch added in clutch time
	var cl_side: Dictionary = _make_mirror_side("cl", {
		1: {
			"attrs": _make_attrs({"mid_range": 90, "ball_handling": 85, "offensive_iq": 85, "inside_finishing": 85, "three_point": 85}),
			"traits": [Trait.Id.SHOT_CREATOR, Trait.Id.CLUTCH],
		},
	})
	var cl_shooter: Player = cl_side["roster"].get_player("cl-p02")
	var cl_eff: EffectiveRatings = cl_side["eff"]["cl-p02"]
	var p_cl_off: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID, ShotQuality.Tier.TIGHT, ShotCreation.Tag.PULL_UP, ShotClockPhase.Phase.HALF_COURT,
		false, false, cl_shooter, cl_eff, PossessionMath.compute_role_baseline_usage(cl_eff, tuning),
		defender, defender_eff, 0.0, 0.0, tuning
	)
	var p_cl_on: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID, ShotQuality.Tier.TIGHT, ShotCreation.Tag.PULL_UP, ShotClockPhase.Phase.HALF_COURT,
		false, true, cl_shooter, cl_eff, PossessionMath.compute_role_baseline_usage(cl_eff, tuning),
		defender, defender_eff, 0.0, 0.0, tuning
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
	var ht_shooter: Player = hurt_side["roster"].get_player("ht-p02")
	var ht_eff: EffectiveRatings = hurt_side["eff"]["ht-p02"]
	var p_hurt: float = PossessionMath.compute_shot_make_probability(
		ShotZone.Zone.LONG_MID, ShotQuality.Tier.TIGHT, ShotCreation.Tag.PULL_UP, ShotClockPhase.Phase.HALF_COURT,
		false, false, ht_shooter, ht_eff, PossessionMath.compute_role_baseline_usage(ht_eff, tuning),
		defender, defender_eff, 0.0, 0.0, tuning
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
		off["eff"]["o-p01"], def_plain["lineup"], def_plain["roster"], def_plain["eff"], ShotClockPhase.Phase.HALF_COURT, tuning
	)
	var z_anchor: Dictionary = PossessionMath.compute_zone_probabilities(
		off["eff"]["o-p01"], def_anchor["lineup"], def_anchor["roster"], def_anchor["eff"], ShotClockPhase.Phase.HALF_COURT, tuning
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
	assert_almost_eq(PossessionMath.compute_height_mismatch_inches(pg, 0, d_pg, 0, false, false), 0.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_height_mismatch_inches(pg, 0, d_c, 4, false, true), 0.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_height_mismatch_inches(pg, 0, d_c, 4, true, false), 8.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_weight_mismatch_lbs(pg, 0, d_c, 4, false, true), 0.0, 0.0001)
	assert_almost_eq(PossessionMath.compute_weight_mismatch_lbs(pg, 0, d_c, 4, true, false), 57.0, 0.0001)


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
		plain["eff"]["p-p01"], plain["lineup"], plain["roster"], plain["eff"],
		plain["lineup"], plain["roster"], plain["eff"], ShotClockPhase.Phase.HALF_COURT, tuning
	)
	var tov_fg: Dictionary = PossessionMath.compute_turnover_breakdown(
		fg_off["eff"]["fg-p01"], fg_off["lineup"], fg_off["roster"], fg_off["eff"],
		plain["lineup"], plain["roster"], plain["eff"], ShotClockPhase.Phase.HALF_COURT, tuning
	)
	var tov_twd: Dictionary = PossessionMath.compute_turnover_breakdown(
		plain["eff"]["p-p01"], plain["lineup"], plain["roster"], plain["eff"],
		twd_def["lineup"], twd_def["roster"], twd_def["eff"], ShotClockPhase.Phase.HALF_COURT, tuning
	)
	assert_lt(float(tov_fg["tov_prob"]), float(tov_plain["tov_prob"]))
	assert_gt(float(tov_twd["steal_share"]), float(tov_plain["steal_share"]))

	# Transition trigger boosts transition probability
	var tr_none: float = PossessionMath.compute_transition_probability(plain["lineup"], plain["eff"], plain["lineup"], plain["eff"], 0, tuning)
	var tr_lreb: float = PossessionMath.compute_transition_probability(plain["lineup"], plain["eff"], plain["lineup"], plain["eff"], 2, tuning)
	var tr_stl: float = PossessionMath.compute_transition_probability(plain["lineup"], plain["eff"], plain["lineup"], plain["eff"], 1, tuning)
	assert_lt(tr_none, tr_lreb)
	assert_lt(tr_lreb, tr_stl)

	# Block rate higher with Paint Anchor
	var pa_def: Dictionary = _make_mirror_side("pa", {
		4: {"attrs": _make_attrs({"interior_defense": 90, "vertical": 85}), "traits": [Trait.Id.PAINT_ANCHOR]},
	})
	var blk_plain: float = PossessionMath.compute_block_probability(
		ShotZone.Zone.AT_RIM, ShotQuality.Tier.TIGHT, plain["eff"]["p-p05"],
		plain["roster"].get_player("p-p05"), plain["eff"]["p-p05"],
		plain["lineup"], plain["roster"], 0.0, tuning
	)
	var blk_pa: float = PossessionMath.compute_block_probability(
		ShotZone.Zone.AT_RIM, ShotQuality.Tier.TIGHT, plain["eff"]["p-p05"],
		pa_def["roster"].get_player("pa-p05"), pa_def["eff"]["pa-p05"],
		pa_def["lineup"], pa_def["roster"], 0.0, tuning
	)
	assert_gt(blk_pa, blk_plain)

	# Glass Cleaner boosts ORB% and putback probability
	var gc_off: Dictionary = _make_mirror_side("gc", {
		3: {"attrs": _make_attrs({"rebounding": 90, "strength": 85}), "traits": [Trait.Id.GLASS_CLEANER]},
	})
	var orb_plain: float = PossessionMath.compute_orb_probability(
		0.382, plain["lineup"], plain["roster"], plain["eff"], plain["lineup"], plain["roster"], plain["eff"], tuning
	)
	var orb_gc: float = PossessionMath.compute_orb_probability(
		0.382, gc_off["lineup"], gc_off["roster"], gc_off["eff"], plain["lineup"], plain["roster"], plain["eff"], tuning
	)
	assert_gt(orb_gc, orb_plain)

	var pb_plain: float = PossessionMath.compute_putback_probability(
		plain["roster"].get_player("p-p04"), plain["eff"]["p-p04"], ShotZone.Zone.AT_RIM, tuning
	)
	var pb_gc: float = PossessionMath.compute_putback_probability(
		gc_off["roster"].get_player("gc-p04"), gc_off["eff"]["gc-p04"], ShotZone.Zone.AT_RIM, tuning
	)
	assert_gt(pb_gc, pb_plain)

	# Assist probability strictly 0.0 on putbacks, positive on normal shots
	assert_almost_eq(PossessionMath.compute_assist_probability(ShotZone.Zone.AT_RIM, ShotCreation.Tag.PULL_UP, true, "p-p05", plain["lineup"], plain["eff"], tuning), 0.0, 0.0001)
	assert_gt(PossessionMath.compute_assist_probability(ShotZone.Zone.CORNER_3, ShotCreation.Tag.CATCH_AND_SHOOT, false, "p-p02", plain["lineup"], plain["eff"], tuning), 0.90)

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
	var rng_a := Xoshiro256PlusPlus.new(12345)
	var rng_b := Xoshiro256PlusPlus.new(12345)
	var hunts_plain: int = 0
	var hunts_ld: int = 0
	for _i in range(400):
		if bool(PossessionMath.select_primary_defender(0, ShotZone.Zone.ABOVE_BREAK_3, def_hunt_plain["lineup"], def_hunt_plain["roster"], def_hunt_plain["eff"], tuning, rng_a)["was_weak_link_hunted"]):
			hunts_plain += 1
		if bool(PossessionMath.select_primary_defender(0, ShotZone.Zone.ABOVE_BREAK_3, def_hunt_ld["lineup"], def_hunt_ld["roster"], def_hunt_ld["eff"], tuning, rng_b)["was_weak_link_hunted"]):
			hunts_ld += 1
	assert_lt(hunts_ld, hunts_plain)
