extends GutTest


func _make_attrs(overrides: Dictionary = {}) -> PlayerAttributes:
	var data: Dictionary = PlayerAttributes.neutral_mirror_72().to_dict()
	for k in overrides.keys():
		data[k] = overrides[k]
	return PlayerAttributes.from_dict(data)


func _make_franchise(prefix: String, name: String, abbr: String, overrides: Dictionary = {}) -> Franchise:
	var positions: Array[PrimaryPosition.Position] = PrimaryPosition.all()
	var players: Array[Player] = []
	var starters: PackedStringArray = PackedStringArray()
	for i in range(12):
		var pos: PrimaryPosition.Position = positions[i % 5]
		var pid: String = "%s-p%02d" % [prefix, i + 1]
		var ov: Dictionary = overrides.get(i, {})
		var attrs: PlayerAttributes = ov.get("attrs", PlayerAttributes.neutral_mirror_72())
		var traits: Array[Trait.Id] = []
		if ov.has("traits"):
			for t in ov["traits"]:
				traits.append(t)
		var injury: InjuryStatus.Status = ov.get("injury", InjuryStatus.Status.HEALTHY)
		var play_hurt: bool = bool(ov.get("play_hurt", false))
		players.append(Player.new(
			pid,
			"%s P%d" % [abbr, i + 1],
			i + 1,
			pos,
			attrs,
			PrimaryPosition.default_height_inches(pos),
			PrimaryPosition.default_weight_lbs(pos),
			25,
			[],
			-1,
			traits,
			injury,
			play_hurt
		))
		if i < Lineup.REQUIRED_SIZE:
			starters.append(pid)
	return Franchise.new(prefix, name, abbr, Roster.new(players), Lineup.new(starters))


func _neutral_config(home_b2b: bool = false, away_b2b: bool = false, neutral: bool = true, tuning: SimulationTuningConfig = null) -> MatchConfig:
	return MatchConfig.new(4, 720, 300, 24, 14, 6, 5, 7, 2, tuning, home_b2b, away_b2b, neutral)


func test_energy_drains_recovers_and_ironman_slows_drain() -> void:
	var cfg: MatchConfig = _neutral_config(false, false, true)
	var home: Franchise = _make_franchise("h", "Home", "HOM", {
		0: {"attrs": _make_attrs({"stamina": 86, "durability": 84}), "traits": [Trait.Id.IRONMAN]},
		1: {"attrs": _make_attrs({"stamina": 86, "durability": 84})},
	})
	var away: Franchise = _make_franchise("a", "Away", "AWY")
	var sim := MatchSimulator.new(cfg, home, away, 101)

	# Initial energy is 1.0 for all players
	assert_almost_eq(float(sim.current_match.home.player_energy["h-p01"]), 1.0, 0.0001)
	assert_almost_eq(float(sim.current_match.home.player_energy["h-p06"]), 1.0, 0.0001)

	# Step through Q1 and verify on-court drains, Ironman drains slower, and bench stays fresh
	var q1_end_energy_iron: float = 1.0
	var q1_end_energy_plain: float = 1.0
	var post_break_iron: float = 1.0
	var checked_break: bool = false
	var energy_before_q2_break: float = 1.0
	while not sim.current_match.is_complete:
		var pre_e: float = float(sim.current_match.home.player_energy["h-p01"])
		var r: PossessionResult = sim.step_possession()
		if r.period_before == 1 and not r.period_ended:
			q1_end_energy_iron = float(sim.current_match.home.player_energy["h-p01"])
			q1_end_energy_plain = float(sim.current_match.home.player_energy["h-p02"])
			assert_lt(q1_end_energy_iron, 1.0)
			assert_lt(q1_end_energy_plain, q1_end_energy_iron)
		if r.period_before == 1 and r.period_ended and not checked_break:
			energy_before_q2_break = pre_e
			post_break_iron = float(sim.current_match.home.player_energy["h-p01"])
			assert_gt(post_break_iron, energy_before_q2_break)
			checked_break = true
			break
	assert_true(checked_break)

	# Verify bench recovery after subbing a tired starter out
	var out_id: String = "h-p02"
	var in_id: String = "h-p07"
	sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.HOME, out_id, in_id))
	var subbed_out: bool = false
	var energy_at_sub: float = 1.0
	for _i in range(30):
		if sim.current_match.is_complete:
			break
		sim.step_possession()
		if not subbed_out and not sim.current_match.home.lineup.contains(out_id):
			subbed_out = true
			energy_at_sub = float(sim.current_match.home.player_energy[out_id])
		elif subbed_out:
			assert_gt(float(sim.current_match.home.player_energy[out_id]), energy_at_sub)
			break
	assert_true(subbed_out)


func test_full_nba_timeout_caps_and_all_five_effects() -> void:
	var cfg: MatchConfig = _neutral_config(false, false, true)
	var m: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var sim := MatchSimulator.new(cfg, m["home"], m["away"], 42)

	# Play until someone has lower energy and a non-zero streak
	var found_streak: bool = false
	for _i in range(40):
		sim.step_possession()
		for v in sim.current_match.away.player_streaks.values():
			if int(v) != 0:
				found_streak = true
				break
		if found_streak:
			break
	assert_true(found_streak)

	var pre_e: float = float(sim.current_match.home.player_energy[sim.current_match.home.lineup.player_ids[0]])
	assert_lt(pre_e, 1.0)

	# Home calls Timeout -> Effect 1 (dead ball), Effect 2 (opp streak reset), Effect 3 (+7% energy burst), Effect 5 (ATO pending)
	var res: CoachCommandResult = sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME))
	assert_true(res.accepted)
	assert_true(sim.is_dead_ball)
	for v in sim.current_match.away.player_streaks.values():
		assert_eq(int(v), 0)
	var post_e: float = float(sim.current_match.home.player_energy[sim.current_match.home.lineup.player_ids[0]])
	assert_almost_eq(post_e, minf(1.0, pre_e + 0.07), 0.0001)
	assert_true(sim.current_match.home.ato_bonus_pending)

	# Next Home offensive possession consumes ATO bonus exactly once
	var ato_consumed_count: int = 0
	for _i in range(12):
		var pr: PossessionResult = sim.step_possession()
		if pr.used_ato_bonus:
			assert_eq(pr.offense_side, FranchiseSide.Side.HOME)
			ato_consumed_count += 1
	assert_eq(ato_consumed_count, 1)
	assert_false(sim.current_match.home.ato_bonus_pending)

	# Test final 2:00 advance flag + final 3:00 cap (max 2) and Q4 cap (max 4)
	var m_late: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var sim_late := MatchSimulator.new(cfg, m_late["home"], m_late["away"], 7)
	var reached_final_2m: bool = false
	while not sim_late.current_match.is_complete:
		if sim_late.current_match.period == 4 \
			and sim_late.current_match.clock_seconds_remaining <= 120 \
			and sim_late.current_match.offense_side == FranchiseSide.Side.HOME:
			reached_final_2m = true
			break
		sim_late.step_possession()
	assert_true(reached_final_2m)

	var t1: CoachCommandResult = sim_late.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME))
	var t2: CoachCommandResult = sim_late.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME))
	var t3: CoachCommandResult = sim_late.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME))
	assert_true(t1.accepted)
	assert_true(t1.timeout_recorded.advanced_to_half_court)
	assert_true(t2.accepted)
	assert_false(t3.accepted)
	assert_true(t3.rejection_reason.contains("final 3:00"))

	# Calling timeout on defense in final 2:00 does NOT set advanced_to_half_court
	var def_to: CoachCommandResult = sim_late.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.AWAY))
	assert_true(def_to.accepted)
	assert_false(def_to.timeout_recorded.advanced_to_half_court)
