extends GutTest


func _make_franchise(prefix: String, name: String, abbr: String, overrides: Dictionary = {}, gameplan: Gameplan = null) -> Franchise:
	var positions: Array[PrimaryPosition.Position] = PrimaryPosition.all()
	var players: Array[Player] = []
	var starters: PackedStringArray = PackedStringArray()
	for i in range(12):
		var pos: PrimaryPosition.Position = positions[i % 5]
		var pid: String = "%s-p%02d" % [prefix, i + 1]
		var ov: Dictionary = overrides.get(i, {})
		var attrs: PlayerAttributes = ov.get("attrs", PlayerAttributes.neutral_mirror_72())
		var h: int = int(ov.get("height", PrimaryPosition.default_height_inches(pos)))
		var w: int = int(ov.get("weight", PrimaryPosition.default_weight_lbs(pos)))
		var traits: Array[Trait.Id] = []
		if ov.has("traits"):
			for t in ov["traits"]:
				traits.append(t)
		var inj: InjuryStatus.Status = ov.get("injury", InjuryStatus.Status.HEALTHY)
		players.append(Player.new(
			pid,
			"%s P%d" % [abbr, i + 1],
			i + 1,
			pos,
			attrs,
			h,
			w,
			25,
			[],
			-1,
			traits,
			inj
		))
		if i < Lineup.REQUIRED_SIZE:
			starters.append(pid)
	return Franchise.new(prefix, name, abbr, Roster.new(players), Lineup.new(starters), gameplan)


func _neutral_config(tuning: SimulationTuningConfig = null) -> MatchConfig:
	return MatchConfig.new(4, 720, 300, 24, 14, 6, 5, 7, 2, tuning, false, false, true)


func test_update_gameplan_command_applies_immediately_without_rng_mutation_and_validates() -> void:
	var cfg: MatchConfig = _neutral_config()
	var home: Franchise = _make_franchise("h", "Home", "HOM")
	var away: Franchise = _make_franchise("a", "Away", "AWY")
	var sim := MatchSimulator.new(cfg, home, away, 42)
	var rng_before: Xoshiro256PlusPlusState = sim.current_match.rng_state

	var gp := Gameplan.new(
		OffensiveScheme.Scheme.PACE_AND_SPACE,
		DefensiveScheme.Scheme.SWITCH_EVERYTHING,
		Gameplan.PaceDial.FAST,
		Gameplan.OffensiveGlassDial.CRASH_GLASS,
		Gameplan.DefensivePressureDial.AGGRESSIVE,
		PackedStringArray(["h-p01"]),
		[Gameplan.KeyMatchupOverride.new("h-p03", "a-p01")],
		Gameplan.DoubleTeamMode.ALWAYS,
		"a-p01"
	)
	var res: CoachCommandResult = sim.submit_command(CoachCommand.update_gameplan(FranchiseSide.Side.HOME, gp))
	assert_true(res.accepted)
	assert_true(res.applied_immediately)
	assert_true(rng_before.equals(sim.current_match.rng_state))

	# Mutate caller object after submit -> simulator state remains isolated
	gp.offensive_scheme = OffensiveScheme.Scheme.PAINT_POST
	gp.key_matchups.clear()
	assert_eq(sim.current_match.home.gameplan.offensive_scheme, OffensiveScheme.Scheme.PACE_AND_SPACE)
	assert_eq(sim.current_match.home.gameplan.key_matchups.size(), 1)

	# Very next possession reflects new scheme with zero delay
	var saw_home: bool = false
	var saw_away: bool = false
	for _i in range(6):
		var pr: PossessionResult = sim.step_possession()
		if pr.offense_side == FranchiseSide.Side.HOME:
			assert_eq(pr.offensive_scheme, OffensiveScheme.Scheme.PACE_AND_SPACE)
			saw_home = true
		else:
			assert_eq(pr.defensive_scheme, DefensiveScheme.Scheme.SWITCH_EVERYTHING)
			saw_away = true
		if saw_home and saw_away:
			break
	assert_true(saw_home and saw_away)

	# Rejection checks
	assert_false(sim.submit_command(CoachCommand.update_gameplan(FranchiseSide.Side.HOME, null)).accepted)

	var bad_km := Gameplan.default_gameplan()
	bad_km.key_matchups = [
		Gameplan.KeyMatchupOverride.new("h-p01", "a-p01"),
		Gameplan.KeyMatchupOverride.new("h-p02", "a-p02"),
		Gameplan.KeyMatchupOverride.new("h-p03", "a-p03"),
	]
	assert_false(sim.submit_command(CoachCommand.update_gameplan(FranchiseSide.Side.HOME, bad_km)).accepted)

	var bad_dt := Gameplan.default_gameplan()
	bad_dt.double_team_target_id = "nope-p99"
	assert_false(sim.submit_command(CoachCommand.update_gameplan(FranchiseSide.Side.HOME, bad_dt)).accepted)

	# Rejected after match completes
	sim.simulate_to_end()
	assert_false(sim.submit_command(CoachCommand.update_gameplan(FranchiseSide.Side.HOME, Gameplan.default_gameplan())).accepted)

	# Initial invalid Gameplan rejected in try_create
	var bad_away_gp := Gameplan.default_gameplan()
	bad_away_gp.go_to_scorer_ids = PackedStringArray(["h-p01"])
	var bad_away: Franchise = _make_franchise("a", "Away", "AWY", {}, bad_away_gp)
	assert_null(MatchSimulator.try_create(cfg, home, bad_away, 9))
	assert_push_error("not on the Roster")


func test_endgame_action_math_evaluates_toggles_correctly() -> void:
	var tuning: SimulationTuningConfig = SimulationTuningConfig.default_config()
	var gp_auto := Gameplan.default_gameplan()
	var gp_off := Gameplan.default_gameplan()
	gp_off.bleed_clock = Gameplan.EndgameToggle.FORCE_OFF
	gp_off.hurry_up_three = Gameplan.EndgameToggle.FORCE_OFF
	gp_off.intentional_foul = Gameplan.EndgameToggle.FORCE_OFF
	gp_off.foul_up_three = Gameplan.EndgameToggle.FORCE_OFF

	assert_eq(PossessionMath.evaluate_endgame_action(4, 4, 121, 24, 100, 96, false, gp_auto, gp_auto, tuning), Gameplan.EndgameAction.NONE)
	assert_eq(PossessionMath.evaluate_endgame_action(4, 4, 90, 24, 100, 96, false, gp_auto, gp_auto, tuning), Gameplan.EndgameAction.BLEED_CLOCK)
	assert_eq(PossessionMath.evaluate_endgame_action(4, 4, 90, 24, 100, 96, false, gp_off, gp_auto, tuning), Gameplan.EndgameAction.NONE)
	assert_eq(PossessionMath.evaluate_endgame_action(4, 4, 90, 24, 94, 100, false, gp_auto, gp_auto, tuning), Gameplan.EndgameAction.HURRY_UP_THREE)
	assert_eq(PossessionMath.evaluate_endgame_action(4, 4, 90, 24, 94, 100, false, gp_off, gp_auto, tuning), Gameplan.EndgameAction.NONE)
	assert_eq(PossessionMath.evaluate_endgame_action(4, 4, 18, 24, 102, 98, false, gp_auto, gp_auto, tuning), Gameplan.EndgameAction.INTENTIONAL_FOUL)
	assert_eq(PossessionMath.evaluate_endgame_action(4, 4, 18, 24, 102, 98, false, gp_off, gp_off, tuning), Gameplan.EndgameAction.NONE)
	assert_eq(PossessionMath.evaluate_endgame_action(4, 4, 18, 24, 102, 98, false, gp_auto, gp_off, tuning), Gameplan.EndgameAction.BLEED_CLOCK)
	assert_eq(PossessionMath.evaluate_endgame_action(4, 4, 9, 24, 97, 100, false, gp_auto, gp_auto, tuning), Gameplan.EndgameAction.FOUL_UP_THREE)
	assert_eq(PossessionMath.evaluate_endgame_action(4, 4, 9, 24, 97, 100, false, gp_off, gp_off, tuning), Gameplan.EndgameAction.NONE)
	assert_eq(PossessionMath.evaluate_endgame_action(4, 4, 9, 24, 97, 100, false, gp_auto, gp_off, tuning), Gameplan.EndgameAction.HURRY_UP_THREE)
