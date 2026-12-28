extends GutTest


func test_player_attributes_defaults_to_mirror_72_and_validates_all_16_keys() -> void:
	assert_eq(PlayerAttributes.ALL_KEYS.size(), 16)
	var attrs: PlayerAttributes = PlayerAttributes.neutral_mirror_72()
	for key in PlayerAttributes.ALL_KEYS:
		assert_eq(attrs.get_by_key(key), 72, "Expected default 72 for %s" % key)

	var clamped := PlayerAttributes.new(0, 100, 72, 72, 72, 72, 72, 72, 72, 72, 72, 72, 72, 72, 72, 72)
	assert_push_error("inside_finishing")
	assert_push_error("mid_range")
	assert_eq(clamped.inside_finishing, 1)
	assert_eq(clamped.mid_range, 99)


func test_player_attributes_dict_round_trip_and_overall_calculation() -> void:
	var source: Dictionary = {
		"inside_finishing": 88,
		"mid_range": 74,
		"three_point": 86,
		"free_throw": 84,
		"ball_handling": 91,
		"passing": 93,
		"offensive_iq": 89,
		"perimeter_defense": 78,
		"interior_defense": 52,
		"rebounding": 56,
		"defensive_iq": 77,
		"speed": 87,
		"strength": 62,
		"vertical": 79,
		"stamina": 85,
		"durability": 80,
	}
	var attrs: PlayerAttributes = PlayerAttributes.from_dict(source)
	var dumped: Dictionary = attrs.to_dict()
	for key in PlayerAttributes.ALL_KEYS:
		assert_eq(dumped[key], source[key], "Round-trip mismatch for %s" % key)

	var mirror: PlayerAttributes = PlayerAttributes.neutral_mirror_72()
	for pos in PrimaryPosition.all():
		assert_eq(PlayerAttributes.calculate_overall(pos, mirror), 72, "Mirror-72 OVR must be 72 for %s" % PrimaryPosition.to_code(pos))

	# Guard specialist should rate noticeably higher at PG than C
	var pg_ovr: int = PlayerAttributes.calculate_overall(PrimaryPosition.Position.PG, attrs)
	var c_ovr: int = PlayerAttributes.calculate_overall(PrimaryPosition.Position.C, attrs)
	assert_gt(pg_ovr, c_ovr + 6)


func test_primary_position_helpers() -> void:
	assert_eq(PrimaryPosition.all().size(), 5)
	assert_eq(PrimaryPosition.from_code("SF"), PrimaryPosition.Position.SF)
	assert_eq(PrimaryPosition.from_code("pg"), PrimaryPosition.Position.PG)
	assert_true(PrimaryPosition.are_adjacent(PrimaryPosition.Position.PG, PrimaryPosition.Position.SG))
	assert_true(PrimaryPosition.are_adjacent(PrimaryPosition.Position.PF, PrimaryPosition.Position.C))
	assert_false(PrimaryPosition.are_adjacent(PrimaryPosition.Position.PG, PrimaryPosition.Position.SF))
	assert_false(PrimaryPosition.are_adjacent(PrimaryPosition.Position.PG, PrimaryPosition.Position.PG))
	assert_eq(PrimaryPosition.slot_position(0), PrimaryPosition.Position.PG)
	assert_eq(PrimaryPosition.slot_position(4), PrimaryPosition.Position.C)
	assert_eq(PrimaryPosition.default_height_inches(PrimaryPosition.Position.PG), 75)
	assert_eq(PrimaryPosition.default_height_inches(PrimaryPosition.Position.C), 83)
	assert_eq(PrimaryPosition.default_weight_lbs(PrimaryPosition.Position.PG), 195)
	assert_eq(PrimaryPosition.default_weight_lbs(PrimaryPosition.Position.C), 252)


func test_injury_status_labels() -> void:
	assert_eq(InjuryStatus.to_label(InjuryStatus.Status.HEALTHY), "Healthy")
	assert_eq(InjuryStatus.to_label(InjuryStatus.Status.DAY_TO_DAY), "Day-to-Day")
	assert_eq(InjuryStatus.to_label(InjuryStatus.Status.OUT), "Out")


func test_trait_catalog_enforces_all_10_prerequisites_and_primary_position_locks() -> void:
	assert_eq(Trait.all().size(), 10)
	var locked_count: int = 0
	var universal_count: int = 0
	for trait_id in Trait.all():
		if Trait.is_position_locked(trait_id):
			locked_count += 1
		else:
			universal_count += 1
	assert_eq(locked_count, 5)
	assert_eq(universal_count, 5)

	# 1. Floor General (PG: passing >= 85, offensive_iq >= 80)
	var fg_pass := _attrs_with({"passing": 85, "offensive_iq": 80})
	assert_true(Trait.meets_prerequisites(Trait.Id.FLOOR_GENERAL, PrimaryPosition.Position.PG, fg_pass))
	assert_false(Trait.meets_prerequisites(Trait.Id.FLOOR_GENERAL, PrimaryPosition.Position.SG, fg_pass))
	assert_false(Trait.meets_prerequisites(Trait.Id.FLOOR_GENERAL, PrimaryPosition.Position.PG, _attrs_with({"passing": 84, "offensive_iq": 80})))
	assert_false(Trait.meets_prerequisites(Trait.Id.FLOOR_GENERAL, PrimaryPosition.Position.PG, _attrs_with({"passing": 85, "offensive_iq": 79})))

	# 2. Shot Creator (SG: mid_range >= 85, ball_handling >= 80)
	var sc_pass := _attrs_with({"mid_range": 85, "ball_handling": 80})
	assert_true(Trait.meets_prerequisites(Trait.Id.SHOT_CREATOR, PrimaryPosition.Position.SG, sc_pass))
	assert_false(Trait.meets_prerequisites(Trait.Id.SHOT_CREATOR, PrimaryPosition.Position.PG, sc_pass))
	assert_false(Trait.meets_prerequisites(Trait.Id.SHOT_CREATOR, PrimaryPosition.Position.SG, _attrs_with({"mid_range": 84, "ball_handling": 80})))
	assert_false(Trait.meets_prerequisites(Trait.Id.SHOT_CREATOR, PrimaryPosition.Position.SG, _attrs_with({"mid_range": 85, "ball_handling": 79})))

	# 3. Two-Way Disruptor (SF: perimeter_defense >= 85, defensive_iq >= 80)
	var twd_pass := _attrs_with({"perimeter_defense": 85, "defensive_iq": 80})
	assert_true(Trait.meets_prerequisites(Trait.Id.TWO_WAY_DISRUPTOR, PrimaryPosition.Position.SF, twd_pass))
	assert_false(Trait.meets_prerequisites(Trait.Id.TWO_WAY_DISRUPTOR, PrimaryPosition.Position.SG, twd_pass))
	assert_false(Trait.meets_prerequisites(Trait.Id.TWO_WAY_DISRUPTOR, PrimaryPosition.Position.SF, _attrs_with({"perimeter_defense": 84, "defensive_iq": 80})))
	assert_false(Trait.meets_prerequisites(Trait.Id.TWO_WAY_DISRUPTOR, PrimaryPosition.Position.SF, _attrs_with({"perimeter_defense": 85, "defensive_iq": 79})))

	# 4. Glass Cleaner (PF: rebounding >= 85, strength >= 80)
	var gc_pass := _attrs_with({"rebounding": 85, "strength": 80})
	assert_true(Trait.meets_prerequisites(Trait.Id.GLASS_CLEANER, PrimaryPosition.Position.PF, gc_pass))
	assert_false(Trait.meets_prerequisites(Trait.Id.GLASS_CLEANER, PrimaryPosition.Position.C, gc_pass))
	assert_false(Trait.meets_prerequisites(Trait.Id.GLASS_CLEANER, PrimaryPosition.Position.PF, _attrs_with({"rebounding": 84, "strength": 80})))
	assert_false(Trait.meets_prerequisites(Trait.Id.GLASS_CLEANER, PrimaryPosition.Position.PF, _attrs_with({"rebounding": 85, "strength": 79})))

	# 5. Paint Anchor (C: interior_defense >= 85, vertical >= 78)
	var pa_pass := _attrs_with({"interior_defense": 85, "vertical": 78})
	assert_true(Trait.meets_prerequisites(Trait.Id.PAINT_ANCHOR, PrimaryPosition.Position.C, pa_pass))
	assert_false(Trait.meets_prerequisites(Trait.Id.PAINT_ANCHOR, PrimaryPosition.Position.PF, pa_pass))
	assert_false(Trait.meets_prerequisites(Trait.Id.PAINT_ANCHOR, PrimaryPosition.Position.C, _attrs_with({"interior_defense": 84, "vertical": 78})))
	assert_false(Trait.meets_prerequisites(Trait.Id.PAINT_ANCHOR, PrimaryPosition.Position.C, _attrs_with({"interior_defense": 85, "vertical": 77})))

	# 6. Sharpshooter (Universal: three_point >= 85)
	assert_true(Trait.meets_prerequisites(Trait.Id.SHARPSHOOTER, PrimaryPosition.Position.C, _attrs_with({"three_point": 85})))
	assert_false(Trait.meets_prerequisites(Trait.Id.SHARPSHOOTER, PrimaryPosition.Position.SG, _attrs_with({"three_point": 84})))

	# 7. Rim Finisher (Universal: inside_finishing >= 85, vertical >= 80)
	assert_true(Trait.meets_prerequisites(Trait.Id.RIM_FINISHER, PrimaryPosition.Position.PG, _attrs_with({"inside_finishing": 85, "vertical": 80})))
	assert_false(Trait.meets_prerequisites(Trait.Id.RIM_FINISHER, PrimaryPosition.Position.PF, _attrs_with({"inside_finishing": 84, "vertical": 80})))
	assert_false(Trait.meets_prerequisites(Trait.Id.RIM_FINISHER, PrimaryPosition.Position.PF, _attrs_with({"inside_finishing": 85, "vertical": 79})))

	# 8. Clutch (Universal: offensive_iq >= 80 AND any scoring >= 82)
	assert_true(Trait.meets_prerequisites(Trait.Id.CLUTCH, PrimaryPosition.Position.SF, _attrs_with({"offensive_iq": 80, "free_throw": 82})))
	assert_true(Trait.meets_prerequisites(Trait.Id.CLUTCH, PrimaryPosition.Position.PG, _attrs_with({"offensive_iq": 80, "inside_finishing": 82})))
	assert_false(Trait.meets_prerequisites(Trait.Id.CLUTCH, PrimaryPosition.Position.SF, _attrs_with({"offensive_iq": 79, "three_point": 95})))
	assert_false(Trait.meets_prerequisites(Trait.Id.CLUTCH, PrimaryPosition.Position.SF, _attrs_with({"offensive_iq": 85, "inside_finishing": 81, "mid_range": 81, "three_point": 81, "free_throw": 81})))

	# 9. Lockdown Defender (Universal: perimeter_defense >= 85 OR interior_defense >= 85)
	assert_true(Trait.meets_prerequisites(Trait.Id.LOCKDOWN_DEFENDER, PrimaryPosition.Position.PG, _attrs_with({"perimeter_defense": 85})))
	assert_true(Trait.meets_prerequisites(Trait.Id.LOCKDOWN_DEFENDER, PrimaryPosition.Position.C, _attrs_with({"interior_defense": 85})))
	assert_false(Trait.meets_prerequisites(Trait.Id.LOCKDOWN_DEFENDER, PrimaryPosition.Position.SF, _attrs_with({"perimeter_defense": 84, "interior_defense": 84})))

	# 10. Ironman (Universal: stamina >= 85, durability >= 82)
	assert_true(Trait.meets_prerequisites(Trait.Id.IRONMAN, PrimaryPosition.Position.PF, _attrs_with({"stamina": 85, "durability": 82})))
	assert_false(Trait.meets_prerequisites(Trait.Id.IRONMAN, PrimaryPosition.Position.PF, _attrs_with({"stamina": 84, "durability": 82})))
	assert_false(Trait.meets_prerequisites(Trait.Id.IRONMAN, PrimaryPosition.Position.PF, _attrs_with({"stamina": 85, "durability": 81})))


func test_playstyle_registry_has_15_valid_playstyles_with_caps_and_affinities() -> void:
	var styles: Array[Playstyle.Style] = Playstyle.all()
	assert_eq(styles.size(), 15)

	for pos in PrimaryPosition.all():
		var pos_styles: Array[Playstyle.Style] = Playstyle.get_for_position(pos)
		assert_eq(pos_styles.size(), 3, "Expected 3 Playstyles for %s" % PrimaryPosition.to_code(pos))
		assert_true(Playstyle.is_valid_for_position(Playstyle.default_for_position(pos), pos))

	for style in styles:
		var def: Playstyle.Definition = Playstyle.get_definition(style)
		assert_not_null(def)
		assert_false(def.display_name.is_empty())
		assert_eq(def.baseline_attributes.size(), 16)
		assert_eq(def.attribute_caps.size(), 16)
		assert_between(def.min_height_inches, 66, 90)
		assert_between(def.max_height_inches, def.min_height_inches, 90)
		assert_between(def.min_weight_lbs, 140, 360)
		assert_between(def.max_weight_lbs, def.min_weight_lbs, 360)

		for key in PlayerAttributes.ALL_KEYS:
			assert_true(def.baseline_attributes.has(key))
			assert_true(def.attribute_caps.has(key))
			var base_val: int = int(def.baseline_attributes[key])
			var cap_val: int = int(def.attribute_caps[key])
			assert_between(base_val, 1, 99)
			assert_between(cap_val, base_val, 99)

		assert_between(def.affinity_traits.size(), 1, 2)
		var cap_attrs: PlayerAttributes = PlayerAttributes.from_dict(def.attribute_caps)
		for trait_id in def.affinity_traits:
			assert_true(
				Trait.meets_prerequisites(trait_id, def.primary_position, cap_attrs),
				"Playstyle %s caps must unlock affinity trait %s" % [def.display_name, Trait.get_definition(trait_id).display_name]
			)


func _attrs_with(overrides: Dictionary) -> PlayerAttributes:
	var data: Dictionary = PlayerAttributes.neutral_mirror_72().to_dict()
	for k in overrides.keys():
		data[k] = overrides[k]
	return PlayerAttributes.from_dict(data)


func test_player_defaults_remain_backward_compatible_with_milestone_0() -> void:
	var p := Player.new("p1", "Marcus Cole", 1, PrimaryPosition.Position.PG, PlayerAttributes.neutral_mirror_72())
	assert_eq(p.height_inches, 75)
	assert_eq(p.weight_lbs, 195)
	assert_eq(p.age, 25)
	assert_eq(p.secondary_positions.size(), 0)
	assert_eq(p.playstyle, Playstyle.Style.PLAYMAKER)
	assert_eq(p.overall, 72)
	assert_eq(p.traits.size(), 0)
	assert_eq(p.injury_status, InjuryStatus.Status.HEALTHY)
	assert_false(p.play_hurt)
	assert_false(p.is_out())
	assert_false(p.is_playing_hurt())


func test_player_full_construction_and_validation_rules() -> void:
	var star_attrs := _attrs_with({
		"passing": 90,
		"offensive_iq": 86,
		"three_point": 88,
		"mid_range": 86,
		"ball_handling": 85,
	})
	var sec: Array[PrimaryPosition.Position] = [PrimaryPosition.Position.SG]
	var valid_traits: Array[Trait.Id] = [Trait.Id.FLOOR_GENERAL, Trait.Id.SHARPSHOOTER]
	var star := Player.new(
		"star-1",
		"Alex Rivera",
		10,
		PrimaryPosition.Position.PG,
		star_attrs,
		74,
		192,
		26,
		sec,
		Playstyle.Style.PLAYMAKER,
		valid_traits,
		InjuryStatus.Status.DAY_TO_DAY,
		true
	)
	assert_eq(star.height_inches, 74)
	assert_eq(star.weight_lbs, 192)
	assert_eq(star.age, 26)
	assert_true(star.has_secondary_position(PrimaryPosition.Position.SG))
	assert_false(star.has_secondary_position(PrimaryPosition.Position.C))
	assert_true(star.has_trait(Trait.Id.FLOOR_GENERAL))
	assert_true(star.has_trait(Trait.Id.SHARPSHOOTER))
	assert_eq(star.overall, PlayerAttributes.calculate_overall(PrimaryPosition.Position.PG, star_attrs))
	assert_true(star.is_playing_hurt())
	assert_false(star.is_out())

	# Secondary Position SG must NEVER qualify for position-locked Shot Creator
	var bad_sec: Array[PrimaryPosition.Position] = [PrimaryPosition.Position.PG, PrimaryPosition.Position.SG, PrimaryPosition.Position.SG]
	var bad_traits: Array[Trait.Id] = [Trait.Id.SHOT_CREATOR, Trait.Id.FLOOR_GENERAL, Trait.Id.FLOOR_GENERAL, Trait.Id.SHARPSHOOTER, Trait.Id.CLUTCH]
	var invalid_p := Player.new(
		"bad-1",
		"Invalid Case",
		99,
		PrimaryPosition.Position.PG,
		star_attrs,
		75,
		195,
		24,
		bad_sec,
		Playstyle.Style.RIM_PROTECTOR,
		bad_traits,
		InjuryStatus.Status.OUT,
		true
	)
	assert_push_error("Primary Position")
	assert_push_error("Duplicate Secondary Position")
	assert_push_error("Playstyle")
	assert_push_error("Shot Creator")
	assert_push_error("Duplicate Trait")
	assert_push_error("more than 2 Traits")
	assert_push_error("play_hurt")
	assert_eq(invalid_p.secondary_positions.size(), 1)
	assert_eq(invalid_p.secondary_positions[0], PrimaryPosition.Position.SG)
	assert_eq(invalid_p.playstyle, Playstyle.Style.PLAYMAKER)
	assert_eq(invalid_p.traits.size(), 2)
	assert_true(invalid_p.has_trait(Trait.Id.FLOOR_GENERAL))
	assert_true(invalid_p.has_trait(Trait.Id.SHARPSHOOTER))
	assert_false(invalid_p.has_trait(Trait.Id.SHOT_CREATOR))
	assert_true(invalid_p.is_out())
	assert_false(invalid_p.play_hurt)
	assert_false(invalid_p.is_playing_hurt())


func test_effective_ratings_single_pass_penalties_and_floor_general_aura() -> void:
	var tuning: SimulationTuningConfig = SimulationTuningConfig.default_config()
	var base_attrs: PlayerAttributes = _attrs_with({"mid_range": 90, "passing": 90, "offensive_iq": 85, "three_point": 80, "perimeter_defense": 80})
	var sec_sg: Array[PrimaryPosition.Position] = [PrimaryPosition.Position.SG]

	# Primary (x1.00)
	var p_healthy := Player.new("e1", "Healthy PG", 1, PrimaryPosition.Position.PG, base_attrs, 75, 195, 25, sec_sg, Playstyle.Style.PLAYMAKER, [Trait.Id.FLOOR_GENERAL], InjuryStatus.Status.HEALTHY, false)
	var eff_primary: EffectiveRatings = EffectiveRatings.compute_for_player(p_healthy, PrimaryPosition.Position.PG, false, tuning)
	assert_almost_eq(eff_primary.positional_multiplier, 1.0, 0.0001)
	assert_almost_eq(eff_primary.play_hurt_multiplier, 1.0, 0.0001)
	assert_almost_eq(eff_primary.get_by_key("mid_range"), 90.0, 0.0001)

	# Secondary (x0.95)
	var eff_sec: EffectiveRatings = EffectiveRatings.compute_for_player(p_healthy, PrimaryPosition.Position.SG, false, tuning)
	assert_almost_eq(eff_sec.positional_multiplier, 0.95, 0.0001)
	assert_almost_eq(eff_sec.get_by_key("mid_range"), 85.5, 0.0001)

	# Out-of-Position (x0.75)
	var eff_oop: EffectiveRatings = EffectiveRatings.compute_for_player(p_healthy, PrimaryPosition.Position.C, false, tuning)
	assert_almost_eq(eff_oop.positional_multiplier, 0.75, 0.0001)
	assert_almost_eq(eff_oop.get_by_key("mid_range"), 67.5, 0.0001)

	# Day-to-Day Play Hurt (x0.87 -> 90 * 0.87 = 78.3)
	var p_hurt := Player.new("e2", "Hurt PG", 2, PrimaryPosition.Position.PG, base_attrs, 75, 195, 25, sec_sg, Playstyle.Style.PLAYMAKER, [], InjuryStatus.Status.DAY_TO_DAY, true)
	var eff_hurt: EffectiveRatings = EffectiveRatings.compute_for_player(p_hurt, PrimaryPosition.Position.PG, false, tuning)
	assert_almost_eq(eff_hurt.play_hurt_multiplier, 0.87, 0.0001)
	assert_almost_eq(eff_hurt.get_by_key("mid_range"), 78.3, 0.0001)

	# Day-to-Day Rested (play_hurt = false -> x1.00)
	var p_rested := Player.new("e3", "Rested PG", 3, PrimaryPosition.Position.PG, base_attrs, 75, 195, 25, sec_sg, Playstyle.Style.PLAYMAKER, [], InjuryStatus.Status.DAY_TO_DAY, false)
	var eff_rested: EffectiveRatings = EffectiveRatings.compute_for_player(p_rested, PrimaryPosition.Position.PG, false, tuning)
	assert_almost_eq(eff_rested.get_by_key("mid_range"), 90.0, 0.0001)

	# Combined Secondary + Play Hurt (90 * 0.95 * 0.87 = 74.385)
	var eff_combo: EffectiveRatings = EffectiveRatings.compute_for_player(p_hurt, PrimaryPosition.Position.SG, false, tuning)
	assert_almost_eq(eff_combo.get_by_key("mid_range"), 90.0 * 0.95 * 0.87, 0.0001)

	# Raw PlayerAttributes remain untouched
	assert_eq(p_hurt.attributes.mid_range, 90)

	# Lineup Floor General aura: +2.5 offensive only, no self-buff, no double-stack with 2 Floor Generals
	var roster_players: Array[Player] = []
	var fg_pg_1 := Player.new("fg-1", "FG One", 1, PrimaryPosition.Position.PG, base_attrs, 75, 195, 25, [], Playstyle.Style.PLAYMAKER, [Trait.Id.FLOOR_GENERAL])
	var fg_pg_2 := Player.new("fg-2", "FG Two", 2, PrimaryPosition.Position.PG, base_attrs, 75, 195, 25, [PrimaryPosition.Position.SG], Playstyle.Style.PLAYMAKER, [Trait.Id.FLOOR_GENERAL])
	var sf := Player.new("sf-1", "Wing", 3, PrimaryPosition.Position.SF, PlayerAttributes.neutral_mirror_72())
	var pf := Player.new("pf-1", "Big Four", 4, PrimaryPosition.Position.PF, PlayerAttributes.neutral_mirror_72())
	var center := Player.new("c-1", "Center", 5, PrimaryPosition.Position.C, PlayerAttributes.neutral_mirror_72())
	roster_players.append_array([fg_pg_1, fg_pg_2, sf, pf, center])
	for i in range(7):
		roster_players.append(Player.new("b-%d" % i, "Bench %d" % i, 10 + i, PrimaryPosition.Position.SF, PlayerAttributes.neutral_mirror_72()))
	var lineup := Lineup.new(PackedStringArray(["fg-1", "fg-2", "sf-1", "pf-1", "c-1"]))
	var roster := Roster.new(roster_players)

	var eff_map: Dictionary = EffectiveRatings.compute_for_lineup(lineup, roster, tuning)
	var sf_eff: EffectiveRatings = eff_map["sf-1"] as EffectiveRatings
	assert_almost_eq(sf_eff.floor_general_aura, 2.5, 0.0001)
	assert_almost_eq(sf_eff.get_by_key("three_point"), 74.5, 0.0001)
	assert_almost_eq(sf_eff.get_by_key("inside_finishing"), 74.5, 0.0001)
	assert_almost_eq(sf_eff.get_by_key("passing"), 74.5, 0.0001)
	assert_almost_eq(sf_eff.get_by_key("free_throw"), 72.0, 0.0001)
	assert_almost_eq(sf_eff.get_by_key("perimeter_defense"), 72.0, 0.0001)

	# Single Floor General does not self-buff
	var solo_players: Array[Player] = roster_players.duplicate()
	solo_players[1] = Player.new("sg-plain", "Plain SG", 22, PrimaryPosition.Position.SG, PlayerAttributes.neutral_mirror_72())
	var solo_lineup := Lineup.new(PackedStringArray(["fg-1", "sg-plain", "sf-1", "pf-1", "c-1"]))
	var solo_map: Dictionary = EffectiveRatings.compute_for_lineup(solo_lineup, Roster.new(solo_players), tuning)
	var fg_solo_eff: EffectiveRatings = solo_map["fg-1"] as EffectiveRatings
	assert_almost_eq(fg_solo_eff.floor_general_aura, 0.0, 0.0001)
	assert_almost_eq(fg_solo_eff.get_by_key("three_point"), 80.0, 0.0001)
	var sg_plain_eff: EffectiveRatings = solo_map["sg-plain"] as EffectiveRatings
	assert_almost_eq(sg_plain_eff.get_by_key("three_point"), 74.5, 0.0001)
