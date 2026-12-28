extends GutTest


func _make_roster(prefix: String, out_indices: Array[int] = []) -> Roster:
	var positions: Array[PrimaryPosition.Position] = PrimaryPosition.all()
	var players: Array[Player] = []
	for i in range(12):
		var pos: PrimaryPosition.Position = positions[i % 5]
		var pid: String = "%s-p%02d" % [prefix, i + 1]
		var inj: InjuryStatus.Status = InjuryStatus.Status.OUT if out_indices.has(i) else InjuryStatus.Status.HEALTHY
		players.append(Player.new(
			pid,
			"%s P%d" % [prefix.to_upper(), i + 1],
			i + 1,
			pos,
			PlayerAttributes.neutral_mirror_72(),
			PrimaryPosition.default_height_inches(pos),
			PrimaryPosition.default_weight_lbs(pos),
			25,
			[],
			-1,
			[],
			inj
		))
	return Roster.new(players)


func test_offensive_and_defensive_scheme_catalogs() -> void:
	var off_all: Array[OffensiveScheme.Scheme] = OffensiveScheme.all()
	assert_eq(off_all.size(), 6)
	var def_all: Array[DefensiveScheme.Scheme] = DefensiveScheme.all()
	assert_eq(def_all.size(), 6)

	var seen_off: Dictionary = {}
	for s in off_all:
		var key: String = OffensiveScheme.config_key(s)
		assert_false(key.is_empty())
		assert_false(seen_off.has(key))
		seen_off[key] = true
		assert_false(OffensiveScheme.to_label(s).is_empty())

	var seen_def: Dictionary = {}
	for s in def_all:
		var key: String = DefensiveScheme.config_key(s)
		assert_false(key.is_empty())
		assert_false(seen_def.has(key))
		seen_def[key] = true
		assert_false(DefensiveScheme.to_label(s).is_empty())


func test_gameplan_defaults_and_clone_isolation() -> void:
	var gp: Gameplan = Gameplan.default_gameplan()
	assert_eq(gp.offensive_scheme, OffensiveScheme.Scheme.BALANCED)
	assert_eq(gp.defensive_scheme, DefensiveScheme.Scheme.BALANCED_MAN)
	assert_eq(gp.pace, Gameplan.PaceDial.NORMAL)
	assert_eq(gp.offensive_glass, Gameplan.OffensiveGlassDial.BALANCED)
	assert_eq(gp.defensive_pressure, Gameplan.DefensivePressureDial.NORMAL)
	assert_eq(gp.go_to_scorer_ids.size(), 0)
	assert_eq(gp.key_matchups.size(), 0)
	assert_eq(gp.double_team_mode, Gameplan.DoubleTeamMode.OFF)
	assert_eq(gp.double_team_target_id, "")
	assert_eq(gp.bleed_clock, Gameplan.EndgameToggle.AUTO)
	assert_eq(gp.hurry_up_three, Gameplan.EndgameToggle.AUTO)
	assert_eq(gp.intentional_foul, Gameplan.EndgameToggle.AUTO)
	assert_eq(gp.foul_up_three, Gameplan.EndgameToggle.AUTO)

	gp.go_to_scorer_ids = PackedStringArray(["h-p01", "h-p02"])
	gp.key_matchups = [Gameplan.KeyMatchupOverride.new("h-p03", "a-p01")]
	var copy: Gameplan = gp.clone()
	copy.go_to_scorer_ids[0] = "h-p05"
	copy.key_matchups[0].defender_player_id = "h-p04"
	copy.key_matchups.append(Gameplan.KeyMatchupOverride.new("h-p02", "a-p02"))
	copy.offensive_scheme = OffensiveScheme.Scheme.PACE_AND_SPACE

	assert_eq(gp.offensive_scheme, OffensiveScheme.Scheme.BALANCED)
	assert_eq(gp.go_to_scorer_ids[0], "h-p01")
	assert_eq(gp.key_matchups.size(), 1)
	assert_eq(gp.key_matchups[0].defender_player_id, "h-p03")
	assert_eq(gp.go_to_priority_rank("h-p01"), 1)
	assert_eq(gp.go_to_priority_rank("h-p02"), 2)
	assert_eq(gp.go_to_priority_rank("h-p03"), 0)
	assert_eq(gp.find_defender_override_for_target("a-p01"), "h-p03")
	assert_eq(gp.find_target_override_for_defender("h-p03"), "a-p01")


func test_gameplan_validation_rules() -> void:
	var own: Roster = _make_roster("h", [11])
	var opp: Roster = _make_roster("a", [10])

	var valid_gp := Gameplan.new(
		OffensiveScheme.Scheme.MOTION,
		DefensiveScheme.Scheme.BLITZ_TRAP,
		Gameplan.PaceDial.FAST,
		Gameplan.OffensiveGlassDial.CRASH_GLASS,
		Gameplan.DefensivePressureDial.AGGRESSIVE,
		PackedStringArray(["h-p01", "h-p02"]),
		[
			Gameplan.KeyMatchupOverride.new("h-p03", "a-p01"),
			Gameplan.KeyMatchupOverride.new("h-p04", "a-p02"),
		],
		Gameplan.DoubleTeamMode.ALWAYS,
		"a-p01"
	)
	assert_eq(valid_gp.validate(own, opp), "")

	# Too many Go-To Scorers
	var gp_3_goto: Gameplan = valid_gp.clone()
	gp_3_goto.go_to_scorer_ids = PackedStringArray(["h-p01", "h-p02", "h-p03"])
	assert_false(gp_3_goto.validate(own, opp).is_empty())

	# Duplicate / wrong-roster / Out Go-To Scorer
	var gp_dup_goto: Gameplan = Gameplan.default_gameplan()
	gp_dup_goto.go_to_scorer_ids = PackedStringArray(["h-p01", "h-p01"])
	assert_false(gp_dup_goto.validate(own, opp).is_empty())

	var gp_foreign_goto: Gameplan = Gameplan.default_gameplan()
	gp_foreign_goto.go_to_scorer_ids = PackedStringArray(["a-p01"])
	assert_false(gp_foreign_goto.validate(own, opp).is_empty())

	var gp_out_goto: Gameplan = Gameplan.default_gameplan()
	gp_out_goto.go_to_scorer_ids = PackedStringArray(["h-p12"])
	assert_false(gp_out_goto.validate(own, opp).is_empty())

	# > 2 key matchups
	var gp_3_km: Gameplan = Gameplan.default_gameplan()
	gp_3_km.key_matchups = [
		Gameplan.KeyMatchupOverride.new("h-p01", "a-p01"),
		Gameplan.KeyMatchupOverride.new("h-p02", "a-p02"),
		Gameplan.KeyMatchupOverride.new("h-p03", "a-p03"),
	]
	assert_false(gp_3_km.validate(own, opp).is_empty())

	# Duplicate defender or duplicate target
	var gp_dup_def: Gameplan = Gameplan.default_gameplan()
	gp_dup_def.key_matchups = [
		Gameplan.KeyMatchupOverride.new("h-p03", "a-p01"),
		Gameplan.KeyMatchupOverride.new("h-p03", "a-p02"),
	]
	assert_false(gp_dup_def.validate(own, opp).is_empty())

	var gp_dup_tgt: Gameplan = Gameplan.default_gameplan()
	gp_dup_tgt.key_matchups = [
		Gameplan.KeyMatchupOverride.new("h-p03", "a-p01"),
		Gameplan.KeyMatchupOverride.new("h-p04", "a-p01"),
	]
	assert_false(gp_dup_tgt.validate(own, opp).is_empty())

	# Out defender / Out target / wrong-roster target
	var gp_out_def: Gameplan = Gameplan.default_gameplan()
	gp_out_def.key_matchups = [Gameplan.KeyMatchupOverride.new("h-p12", "a-p01")]
	assert_false(gp_out_def.validate(own, opp).is_empty())

	var gp_out_tgt: Gameplan = Gameplan.default_gameplan()
	gp_out_tgt.key_matchups = [Gameplan.KeyMatchupOverride.new("h-p03", "a-p11")]
	assert_false(gp_out_tgt.validate(own, opp).is_empty())

	var gp_wrong_tgt: Gameplan = Gameplan.default_gameplan()
	gp_wrong_tgt.key_matchups = [Gameplan.KeyMatchupOverride.new("h-p03", "h-p01")]
	assert_false(gp_wrong_tgt.validate(own, opp).is_empty())

	# Double-team invalid target
	var gp_dt_ws: Gameplan = Gameplan.default_gameplan()
	gp_dt_ws.double_team_target_id = "   "
	assert_false(gp_dt_ws.validate(own, opp).is_empty())

	var gp_dt_out: Gameplan = Gameplan.default_gameplan()
	gp_dt_out.double_team_target_id = "a-p11"
	assert_false(gp_dt_out.validate(own, opp).is_empty())

	var gp_dt_injured_map: Gameplan = Gameplan.default_gameplan()
	gp_dt_injured_map.double_team_target_id = "a-p01"
	assert_false(gp_dt_injured_map.validate(own, opp, {}, {"a-p01": true}).is_empty())


func test_tuning_config_contains_tactics_sections_and_round_trips() -> void:
	var cfg: SimulationTuningConfig = SimulationTuningConfig.default_config()
	for key in [
		"tactics.fast_pace_seconds_delta",
		"tactics.slow_pace_seconds_delta",
		"tactics.crash_glass_orb_bonus",
		"tactics.get_back_transition_reduction",
		"tactics.dials.go_to_primary_usage_multiplier",
		"tactics.offensive_schemes.pace_and_space.above_break_3_weight_mult",
		"tactics.offensive_schemes.pick_and_roll.vs_blitz_steal_mult",
		"tactics.offensive_schemes.motion.assist_z_bonus",
		"tactics.offensive_schemes.paint_post.at_rim_weight_mult",
		"tactics.offensive_schemes.iso_star.top_scorer_usage_mult",
		"tactics.defensive_schemes.drop_coverage.rim_deterrence_bonus",
		"tactics.defensive_schemes.switch_everything.weak_link_hunt_mult",
		"tactics.defensive_schemes.blitz_trap.steal_mult",
		"tactics.defensive_schemes.pack_the_paint.rim_deterrence_bonus",
		"tactics.defensive_schemes.zone_2_3.foul_mult",
		"tactics.targeting.double_team_target_openness_shift",
		"tactics.endgame.foul_up_three_max_clock_seconds",
	]:
		assert_true(cfg.has_key(key), "Missing tuning key: %s" % key)

	var modified: SimulationTuningConfig = cfg.with_overrides({
		"tactics.defensive_schemes.blitz_trap.steal_mult": 1.42,
		"tactics.endgame.bleed_clock_min_seconds": 19,
	})
	assert_not_null(modified)
	assert_almost_eq(float(modified.get_value("tactics.defensive_schemes.blitz_trap.steal_mult")), 1.42, 0.0001)
	assert_eq(int(modified.get_value("tactics.endgame.bleed_clock_min_seconds")), 19)

	var round_tripped: SimulationTuningConfig = SimulationTuningConfig.from_json(modified.to_json())
	assert_not_null(round_tripped)
	assert_true(modified.equals(round_tripped))
