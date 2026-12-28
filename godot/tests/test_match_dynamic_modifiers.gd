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
	assert_almost_eq(float(sim.current_match.home_player_energy["h-p01"]), 1.0, 0.0001)
	assert_almost_eq(float(sim.current_match.home_player_energy["h-p06"]), 1.0, 0.0001)

	# Step through Q1 and verify on-court drains, Ironman drains slower, and bench stays fresh
	var q1_end_energy_iron: float = 1.0
	var q1_end_energy_plain: float = 1.0
	var post_break_iron: float = 1.0
	var checked_break: bool = false
	var energy_before_q2_break: float = 1.0
	while not sim.current_match.is_complete:
		var pre_e: float = float(sim.current_match.home_player_energy["h-p01"])
		var r: PossessionResult = sim.step_possession()
		if r.period_before == 1 and not r.period_ended:
			q1_end_energy_iron = float(sim.current_match.home_player_energy["h-p01"])
			q1_end_energy_plain = float(sim.current_match.home_player_energy["h-p02"])
			assert_lt(q1_end_energy_iron, 1.0)
			assert_lt(q1_end_energy_plain, q1_end_energy_iron)
		if r.period_before == 1 and r.period_ended and not checked_break:
			energy_before_q2_break = pre_e
			post_break_iron = float(sim.current_match.home_player_energy["h-p01"])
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
		if not subbed_out and not sim.current_match.home_lineup.contains(out_id):
			subbed_out = true
			energy_at_sub = float(sim.current_match.home_player_energy[out_id])
		elif subbed_out:
			assert_gt(float(sim.current_match.home_player_energy[out_id]), energy_at_sub)
			break
	assert_true(subbed_out)


func test_zero_sub_lineup_loses_measurably_to_rotating_mirror_roster() -> void:
	var cfg: MatchConfig = _neutral_config(false, false, true)
	var home_pts_total: int = 0
	var away_pts_total: int = 0
	var matches: int = 40

	for seed_val in range(1, matches + 1):
		var home: Franchise = _make_franchise("zs", "Zero Sub", "ZRS")
		var away: Franchise = _make_franchise("rt", "Rotating", "ROT")
		var sim := MatchSimulator.new(cfg, home, away, seed_val)
		var next_rot_elapsed: int = 360 # swap every ~6 minutes
		var total_elapsed: int = 0
		var starters_out: bool = false
		while not sim.current_match.is_complete:
			if total_elapsed >= next_rot_elapsed and sim.current_match.period <= 4:
				next_rot_elapsed += 360
				if not starters_out:
					for i in range(4):
						sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.AWAY, "rt-p%02d" % (i + 1), "rt-p%02d" % (i + 6)))
					starters_out = true
				else:
					for i in range(4):
						sim.submit_command(CoachCommand.queue_substitution(FranchiseSide.Side.AWAY, "rt-p%02d" % (i + 6), "rt-p%02d" % (i + 1)))
					starters_out = false
			var r: PossessionResult = sim.step_possession()
			total_elapsed += r.clock_elapsed_seconds
		home_pts_total += sim.current_match.box_score.home.points
		away_pts_total += sim.current_match.box_score.away.points

	var avg_diff: float = float(away_pts_total - home_pts_total) / float(matches)
	assert_gt(avg_diff, 4.0)


func test_play_hurt_reduces_fg_pct_and_triggers_aggravations_and_acute_injuries() -> void:
	var cfg: MatchConfig = _neutral_config(false, false, true)
	var healthy_fgm: int = 0
	var healthy_fga: int = 0
	var hurt_fgm: int = 0
	var hurt_fga: int = 0
	var aggravations: int = 0

	for seed_val in range(1, 51):
		var h_healthy: Franchise = _make_franchise("hh", "Healthy", "HLT")
		var h_hurt: Franchise = _make_franchise("hd", "Hurt", "HRT", {
			0: {"injury": InjuryStatus.Status.DAY_TO_DAY, "play_hurt": true},
		})
		var opp: Franchise = _make_franchise("op", "Opp", "OPP")
		var mh: MatchState = MatchSimulator.new(cfg, h_healthy, opp, seed_val).simulate_to_end()
		var md: MatchState = MatchSimulator.new(cfg, h_hurt, opp, seed_val).simulate_to_end()
		healthy_fgm += mh.box_score.home.players[0].field_goals_made
		healthy_fga += mh.box_score.home.players[0].field_goals_attempted
		hurt_fgm += md.box_score.home.players[0].field_goals_made
		hurt_fga += md.box_score.home.players[0].field_goals_attempted
		for ev in md.injury_events:
			if ev.cause == InjuryEvent.Cause.PLAY_HURT_AGGRAVATION:
				aggravations += 1
				assert_true(ev.severity == InjuryEvent.Severity.MODERATE or ev.severity == InjuryEvent.Severity.SEVERE)
				assert_eq(ev.resulting_status, InjuryStatus.Status.OUT)
				assert_eq(ev.player_id, "hd-p01")

	var healthy_pct: float = float(healthy_fgm) / float(healthy_fga)
	var hurt_pct: float = float(hurt_fgm) / float(hurt_fga)
	assert_lt(hurt_pct, healthy_pct - 0.03)
	assert_gt(aggravations, 0)

	# Elevated acute injury rate verifies replacement, re-entry rejection, and telemetry
	var inj_tuning: SimulationTuningConfig = SimulationTuningConfig.default_config().with_overrides({
		"injuries.acute_base_rate_per_min": 0.004,
	})
	var inj_cfg: MatchConfig = _neutral_config(false, false, true, inj_tuning)
	var acute_seen: int = 0
	var rejected_reentry: bool = false
	for seed_val in range(1, 31):
		var h: Franchise = _make_franchise("ai", "Inj", "INJ")
		var a: Franchise = _make_franchise("ao", "Opp", "OPP")
		var sim := MatchSimulator.new(inj_cfg, h, a, seed_val)
		var seed_acute: int = 0
		while not sim.current_match.is_complete:
			var r: PossessionResult = sim.step_possession()
			if r.injury_occurred:
				acute_seen += 1
				seed_acute += 1
				assert_not_null(r.injury_event)
				assert_eq(r.injury_event.cause, InjuryEvent.Cause.ACUTE_IN_MATCH)
				assert_true(r.injury_event.severity in [InjuryEvent.Severity.MINOR, InjuryEvent.Severity.MODERATE, InjuryEvent.Severity.SEVERE])
				var side_lineup: Lineup = r.home_lineup if r.injury_event.side == FranchiseSide.Side.HOME else r.away_lineup
				assert_false(side_lineup.contains(r.injury_event.player_id))
				if not rejected_reentry and not sim.current_match.is_complete:
					var cmd: CoachCommand = CoachCommand.queue_substitution(r.injury_event.side, side_lineup.player_ids[0], r.injury_event.player_id)
					assert_false(sim.submit_command(cmd).accepted)
					rejected_reentry = true
		assert_eq(sim.current_match.injury_events.size(), seed_acute)
	assert_gt(acute_seen, 0)
	assert_true(rejected_reentry)


func test_home_court_advantage_and_b2b_drag() -> void:
	# HCA on (neutral_site = false) vs off (neutral_site = true)
	var hca_cfg: MatchConfig = _neutral_config(false, false, false)
	var neu_cfg: MatchConfig = _neutral_config(false, false, true)
	var hca_home_wins: int = 0
	var neu_home_wins: int = 0
	var hca_home_margin: int = 0
	var neu_home_margin: int = 0
	var n: int = 300
	for seed_val in range(1, n + 1):
		var m1: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var s1: MatchState = MatchSimulator.new(hca_cfg, m1["home"], m1["away"], seed_val).simulate_to_end()
		hca_home_margin += s1.box_score.home.points - s1.box_score.away.points
		if s1.box_score.home.points > s1.box_score.away.points:
			hca_home_wins += 1

		var m2: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var s2: MatchState = MatchSimulator.new(neu_cfg, m2["home"], m2["away"], seed_val).simulate_to_end()
		neu_home_margin += s2.box_score.home.points - s2.box_score.away.points
		if s2.box_score.home.points > s2.box_score.away.points:
			neu_home_wins += 1

	assert_gt(hca_home_wins, neu_home_wins)
	assert_gt(hca_home_margin, neu_home_margin)

	# B2B drag lowers away scoring vs rested away on identical seeds
	var b2b_cfg: MatchConfig = _neutral_config(false, true, true)
	var b2b_away_pts: int = 0
	var rested_away_pts: int = 0
	for seed_val in range(1, 121):
		var m_b2b: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var s_b2b: MatchState = MatchSimulator.new(b2b_cfg, m_b2b["home"], m_b2b["away"], seed_val).simulate_to_end()
		b2b_away_pts += s_b2b.box_score.away.points
		var m_rst: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var s_rst: MatchState = MatchSimulator.new(neu_cfg, m_rst["home"], m_rst["away"], seed_val).simulate_to_end()
		rested_away_pts += s_rst.box_score.away.points
	assert_lt(b2b_away_pts, rested_away_pts)


func test_streaks_form_reset_and_zero_rubber_banding() -> void:
	var cfg: MatchConfig = _neutral_config(false, false, true)
	var saw_form: bool = false
	var saw_nonzero_streak: bool = false
	var q_break_reset_verified: bool = false
	for seed_val in range(1, 21):
		var m: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var sim := MatchSimulator.new(cfg, m["home"], m["away"], seed_val)
		for pid in sim.current_match.home_player_form.keys():
			if absf(float(sim.current_match.home_player_form[pid])) > 0.0001:
				saw_form = true
		while not sim.current_match.is_complete:
			var r: PossessionResult = sim.step_possession()
			if not r.period_ended:
				for v in sim.current_match.home_player_streaks.values():
					if int(v) != 0:
						saw_nonzero_streak = true
			elif not r.match_ended:
				for v in sim.current_match.home_player_streaks.values():
					assert_eq(int(v), 0)
				for v in sim.current_match.away_player_streaks.values():
					assert_eq(int(v), 0)
				q_break_reset_verified = true
	assert_true(saw_form)
	assert_true(saw_nonzero_streak)
	assert_true(q_break_reset_verified)

	# Zero rubber-banding: leading by 10+ in Q4 does not suppress shooting FG%
	var lead_fgm: int = 0
	var lead_fga: int = 0
	var close_fgm: int = 0
	var close_fga: int = 0
	for seed_val in range(1, 81):
		var m_rb: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var sim_rb := MatchSimulator.new(cfg, m_rb["home"], m_rb["away"], seed_val)
		while not sim_rb.current_match.is_complete:
			var pre_margin: int = sim_rb.current_match.box_score.home.points - sim_rb.current_match.box_score.away.points
			var off_is_home: bool = sim_rb.current_match.offense_side == FranchiseSide.Side.HOME
			var off_margin: int = pre_margin if off_is_home else -pre_margin
			var r: PossessionResult = sim_rb.step_possession()
			if r.period_before == 4 and r.has_shot_zone:
				var is_fgm: bool = r.outcome == PossessionResult.Outcome.MADE_TWO_POINT or r.outcome == PossessionResult.Outcome.MADE_THREE_POINT
				var is_fg_miss: bool = r.outcome == PossessionResult.Outcome.MISSED_TWO_POINT or r.outcome == PossessionResult.Outcome.MISSED_THREE_POINT
				if is_fgm or is_fg_miss:
					if off_margin >= 10:
						lead_fga += 1
						if is_fgm:
							lead_fgm += 1
					elif absi(off_margin) <= 5:
						close_fga += 1
						if is_fgm:
							close_fgm += 1
	assert_gt(lead_fga, 50)
	assert_gt(close_fga, 50)
	assert_gt(float(lead_fgm) / float(lead_fga), (float(close_fgm) / float(close_fga)) - 0.04)


func test_full_nba_timeout_caps_and_all_five_effects() -> void:
	var cfg: MatchConfig = _neutral_config(false, false, true)
	var m: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var sim := MatchSimulator.new(cfg, m["home"], m["away"], 42)

	# Play until someone has lower energy and a non-zero streak
	var found_streak: bool = false
	for _i in range(40):
		sim.step_possession()
		for v in sim.current_match.away_player_streaks.values():
			if int(v) != 0:
				found_streak = true
				break
		if found_streak:
			break
	assert_true(found_streak)

	var pre_e: float = float(sim.current_match.home_player_energy[sim.current_match.home_lineup.player_ids[0]])
	assert_lt(pre_e, 1.0)

	# Home calls Timeout -> Effect 1 (dead ball), Effect 2 (opp streak reset), Effect 3 (+7% energy burst), Effect 5 (ATO pending)
	var res: CoachCommandResult = sim.submit_command(CoachCommand.call_timeout(FranchiseSide.Side.HOME))
	assert_true(res.accepted)
	assert_true(sim.is_dead_ball)
	for v in sim.current_match.away_player_streaks.values():
		assert_eq(int(v), 0)
	var post_e: float = float(sim.current_match.home_player_energy[sim.current_match.home_lineup.player_ids[0]])
	assert_almost_eq(post_e, minf(1.0, pre_e + 0.07), 0.0001)
	assert_true(sim.current_match.home_ato_bonus_pending)

	# Next Home offensive possession consumes ATO bonus exactly once
	var ato_consumed_count: int = 0
	for _i in range(12):
		var pr: PossessionResult = sim.step_possession()
		if pr.used_ato_bonus:
			assert_eq(pr.offense_side, FranchiseSide.Side.HOME)
			ato_consumed_count += 1
	assert_eq(ato_consumed_count, 1)
	assert_false(sim.current_match.home_ato_bonus_pending)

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
