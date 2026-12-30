extends GutTest


func _make_attrs(overrides: Dictionary = {}) -> PlayerAttributes:
	var data: Dictionary = PlayerAttributes.neutral_mirror_72().to_dict()
	for k in overrides.keys():
		data[k] = overrides[k]
	return PlayerAttributes.from_dict(data)


func _make_franchise(id_prefix: String, name: String, abbr: String, overrides: Dictionary = {}, lineup_order: Array[int] = []) -> Franchise:
	var positions: Array[PrimaryPosition.Position] = PrimaryPosition.all()
	var players: Array[Player] = []
	var starters: PackedStringArray = PackedStringArray()
	for i in range(12):
		var pos: PrimaryPosition.Position = positions[i % 5]
		var pid: String = "%s-p%02d" % [id_prefix, i + 1]
		var ov: Dictionary = overrides.get(i, {})
		var attrs: PlayerAttributes = ov.get("attrs", PlayerAttributes.neutral_mirror_72())
		var h: int = int(ov.get("height", PrimaryPosition.default_height_inches(pos)))
		var w: int = int(ov.get("weight", PrimaryPosition.default_weight_lbs(pos)))
		var sec: Array[PrimaryPosition.Position] = []
		if ov.has("secondary"):
			for s in ov["secondary"]:
				sec.append(s)
		var traits: Array[Trait.Id] = []
		if ov.has("traits"):
			for t in ov["traits"]:
				traits.append(t)
		players.append(Player.new(pid, "%s P%d" % [abbr, i + 1], i + 1, pos, attrs, h, w, 25, sec, -1, traits))
	if lineup_order.size() == Lineup.REQUIRED_SIZE:
		for idx in lineup_order:
			starters.append(players[idx].id)
	else:
		for i in range(Lineup.REQUIRED_SIZE):
			starters.append(players[i].id)
	return Franchise.new(id_prefix, name, abbr, Roster.new(players), Lineup.new(starters))


func _make_skilled_matchup(seed_tag: String) -> Dictionary:
	var home_ov: Dictionary = {
		0: {"attrs": _make_attrs({"passing": 90, "ball_handling": 88, "offensive_iq": 86, "three_point": 82, "speed": 86}), "traits": [Trait.Id.FLOOR_GENERAL]},
		1: {"attrs": _make_attrs({"three_point": 92, "mid_range": 88, "ball_handling": 82, "offensive_iq": 84}), "traits": [Trait.Id.SHARPSHOOTER, Trait.Id.SHOT_CREATOR]},
		2: {"attrs": _make_attrs({"perimeter_defense": 90, "defensive_iq": 85, "three_point": 80, "speed": 82}), "traits": [Trait.Id.TWO_WAY_DISRUPTOR]},
		3: {"attrs": _make_attrs({"rebounding": 89, "strength": 84, "inside_finishing": 82, "vertical": 82}), "traits": [Trait.Id.GLASS_CLEANER]},
		4: {"attrs": _make_attrs({"interior_defense": 90, "vertical": 84, "rebounding": 86, "strength": 86}), "height": 86, "weight": 265, "traits": [Trait.Id.PAINT_ANCHOR]},
	}
	var away_ov: Dictionary = {
		0: {"attrs": _make_attrs({"ball_handling": 84, "passing": 82, "speed": 88, "perimeter_defense": 62})},
		1: {"attrs": _make_attrs({"mid_range": 86, "three_point": 80, "offensive_iq": 82, "inside_finishing": 84})},
		2: {"attrs": _make_attrs({"inside_finishing": 88, "vertical": 86, "strength": 80}), "traits": [Trait.Id.RIM_FINISHER]},
		3: {"attrs": _make_attrs({"three_point": 84, "mid_range": 78, "rebounding": 70})},
		4: {"attrs": _make_attrs({"interior_defense": 66, "rebounding": 78, "inside_finishing": 84})},
	}
	return {
		"home": _make_franchise("%s-h" % seed_tag, "Home Skilled", "HMS", home_ov),
		"away": _make_franchise("%s-a" % seed_tag, "Away Skilled", "AWS", away_ov),
	}


func test_telemetry_covers_all_zones_openness_creation_phases_blocks_and_quarter_margins() -> void:
	var config := MatchConfig.default_config()
	var zones_seen: Dictionary = {}
	var qualities_seen: Dictionary = {}
	var creations_seen: Dictionary = {}
	var phases_seen: Dictionary = {}
	var violations_seen: int = 0
	var putbacks_seen: int = 0
	var blocks_def_recovered: int = 0
	var blocks_off_recovered: int = 0
	var steal_to_transition: int = 0
	var normal_to_transition: int = 0
	var steal_next_total: int = 0
	var normal_next_total: int = 0
	var lead_changes_total: int = 0
	var ties_total: int = 0
	var orb_14s_resets: int = 0

	for seed_val in range(1, 61):
		var m: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var sim := MatchSimulator.new(config, m["home"], m["away"], seed_val)
		var prev_was_steal: bool = false
		var prev_was_live: bool = false
		while not sim.current_match.is_complete:
			var res: PossessionResult = sim.step_possession()
			phases_seen[res.shot_clock_phase] = true
			if prev_was_steal:
				steal_next_total += 1
				if res.shot_clock_phase == ShotClockPhase.Phase.TRANSITION:
					steal_to_transition += 1
			elif prev_was_live:
				normal_next_total += 1
				if res.shot_clock_phase == ShotClockPhase.Phase.TRANSITION:
					normal_to_transition += 1

			if res.is_shot_clock_violation:
				violations_seen += 1
				assert_eq(res.outcome, PossessionResult.Outcome.TURNOVER)
				assert_eq(res.shot_clock_phase, ShotClockPhase.Phase.DESPERATION)
				assert_true(res.ended_on_dead_ball)
				assert_true(res.stealer_player_id.is_empty())

			if res.has_shot_zone:
				zones_seen[res.shot_zone] = true
			if res.has_shot_quality:
				qualities_seen[res.shot_quality] = true
			if res.has_shot_creation:
				creations_seen[res.shot_creation] = true
			if res.is_putback:
				putbacks_seen += 1
				assert_eq(res.shot_zone, ShotZone.Zone.AT_RIM)
				assert_true(res.assister_player_id.is_empty())

			if not res.blocker_player_id.is_empty() and res.has_rebound_side:
				if res.offensive_rebound_retained_possession:
					blocks_off_recovered += 1
				else:
					blocks_def_recovered += 1

			if res.offensive_rebound_retained_possession and not res.period_ended:
				assert_eq(sim.current_match.shot_clock_seconds_remaining, config.offensive_rebound_shot_clock_seconds)
				orb_14s_resets += 1

			prev_was_steal = not res.stealer_player_id.is_empty() and not res.period_ended
			prev_was_live = not res.ended_on_dead_ball and not prev_was_steal and not res.period_ended

		var fm: MatchState = sim.current_match
		lead_changes_total += fm.lead_changes
		ties_total += fm.ties
		for key in ["Q1", "Halftime", "Q3", "Q4 2:00", "Final"]:
			assert_true(fm.quarter_margins.has(key), "Missing quarter margin key '%s' on seed %d" % [key, seed_val])
		assert_eq(int(fm.quarter_margins["Final"]), fm.box_score.home.points - fm.box_score.away.points)

	assert_eq(zones_seen.size(), 5)
	assert_eq(qualities_seen.size(), 4)
	assert_eq(creations_seen.size(), 2)
	assert_eq(phases_seen.size(), 4)
	assert_gt(violations_seen, 0)
	assert_gt(putbacks_seen, 0)
	assert_gt(blocks_def_recovered, blocks_off_recovered)
	assert_gt(orb_14s_resets, 0)
	assert_gt(lead_changes_total, 0)
	assert_gt(ties_total, 0)
	assert_gt(float(steal_to_transition) / float(steal_next_total), float(normal_to_transition) / float(normal_next_total) + 0.15)


func test_two_axis_defense_weak_link_hunting_and_usage_concentration() -> void:
	var config := MatchConfig.default_config()
	var hunted_count: int = 0
	var perim_count: int = 0
	var rim_against_plain: int = 0
	var fga_against_plain: int = 0
	var rim_against_anchor: int = 0
	var fga_against_anchor: int = 0
	var star_usage_events: int = 0
	var home_usage_events: int = 0

	for seed_val in range(1, 51):
		# Plain vs Anchor (Axis 1 rim deterrence)
		var off := _make_franchise("o1", "Off", "OFF")
		var d_plain := _make_franchise("dp1", "Plain", "PLN")
		var d_anchor := _make_franchise("da1", "Anchor", "ANC", {
			4: {"attrs": _make_attrs({"interior_defense": 94, "defensive_iq": 88, "vertical": 86}), "height": 87, "traits": [Trait.Id.PAINT_ANCHOR]},
		})
		var sp := MatchSimulator.new(config, off, d_plain, seed_val)
		while not sp.current_match.is_complete:
			var r: PossessionResult = sp.step_possession()
			if r.offense_side == FranchiseSide.Side.HOME and r.has_shot_zone:
				fga_against_plain += 1
				if r.shot_zone == ShotZone.Zone.AT_RIM:
					rim_against_plain += 1
		var sa := MatchSimulator.new(config, off, d_anchor, seed_val)
		while not sa.current_match.is_complete:
			var r: PossessionResult = sa.step_possession()
			if r.offense_side == FranchiseSide.Side.HOME and r.has_shot_zone:
				fga_against_anchor += 1
				if r.shot_zone == ShotZone.Zone.AT_RIM:
					rim_against_anchor += 1

		# Weak-link hunting + superstar usage
		var star_off := _make_franchise("so", "Star", "STR", {
			0: {"attrs": _make_attrs({"inside_finishing": 94, "mid_range": 92, "three_point": 94, "ball_handling": 92, "offensive_iq": 90, "speed": 90})},
		})
		var weak_def := _make_franchise("wd", "Weak", "WEK", {
			0: {"attrs": _make_attrs({"perimeter_defense": 52, "defensive_iq": 55, "speed": 60})},
			1: {"attrs": _make_attrs({"perimeter_defense": 84, "defensive_iq": 82})},
			2: {"attrs": _make_attrs({"perimeter_defense": 84, "defensive_iq": 82})},
			3: {"attrs": _make_attrs({"perimeter_defense": 84, "defensive_iq": 82})},
			4: {"attrs": _make_attrs({"perimeter_defense": 82, "defensive_iq": 82})},
		})
		var sw := MatchSimulator.new(config, star_off, weak_def, seed_val)
		while not sw.current_match.is_complete:
			var r: PossessionResult = sw.step_possession()
			if r.offense_side == FranchiseSide.Side.HOME and r.has_shot_zone:
				if ShotZone.is_perimeter(r.shot_zone):
					perim_count += 1
					if r.was_weak_link_hunted:
						hunted_count += 1
				if r.shooter_player_id == "so-p01":
					star_usage_events += 1
				home_usage_events += 1

	var rim_share_plain: float = float(rim_against_plain) / float(fga_against_plain)
	var rim_share_anchor: float = float(rim_against_anchor) / float(fga_against_anchor)
	assert_lt(rim_share_anchor, rim_share_plain - 0.04)

	var hunt_rate: float = float(hunted_count) / float(perim_count)
	assert_between(hunt_rate, 0.22, 0.45)

	var star_share: float = float(star_usage_events) / float(home_usage_events)
	assert_between(star_share, 0.28, 0.42)


func test_positional_penalties_and_non_fatigue_traits_have_verified_effects() -> void:
	var config := MatchConfig.default_config()

	# 1. Positional penalties: Primary > Secondary (-5%) > Out-of-Position (-25%)
	var prim_pts: int = 0
	var sec_pts: int = 0
	var oop_pts: int = 0
	for seed_val in range(1, 31):
		var star_ov: Dictionary = {0: {"attrs": _make_attrs({"inside_finishing": 86, "mid_range": 86, "three_point": 86, "ball_handling": 86, "passing": 86, "offensive_iq": 86}), "secondary": [PrimaryPosition.Position.SG]}}
		var f_prim := _make_franchise("pp", "Prim", "PRM", star_ov, [0, 1, 2, 3, 4])
		var f_sec := _make_franchise("ps", "Sec", "SEC", star_ov, [1, 0, 2, 3, 4])
		var f_oop := _make_franchise("po", "OOP", "OOP", star_ov, [4, 1, 2, 3, 0])
		var opp := _make_franchise("op", "Opp", "OPP")
		prim_pts += MatchSimulator.new(config, f_prim, opp, seed_val).simulate_to_end().box_score.home.points
		sec_pts += MatchSimulator.new(config, f_sec, opp, seed_val).simulate_to_end().box_score.home.points
		oop_pts += MatchSimulator.new(config, f_oop, opp, seed_val).simulate_to_end().box_score.home.points
	assert_gt(prim_pts, sec_pts)
	assert_gt(sec_pts, oop_pts + 100)

	# 2. All 9 non-fatigue traits compared head-to-head with identical attributes (trait on vs off)
	var fg_tov_off: int = 0
	var fg_tov_on: int = 0
	var twd_stl_off: int = 0
	var twd_stl_on: int = 0
	var gc_pf_reb_off: int = 0
	var gc_pf_reb_on: int = 0
	var pa_blk_off: int = 0
	var pa_blk_on: int = 0
	var ss_3pm_off: int = 0
	var ss_3pm_on: int = 0
	var rf_pts_off: int = 0
	var rf_pts_on: int = 0
	var sc_pts_off: int = 0
	var sc_pts_on: int = 0
	var ld_def_fgm_off: int = 0
	var ld_def_fga_off: int = 0
	var ld_def_fgm_on: int = 0
	var ld_def_fga_on: int = 0

	var shared_ov: Dictionary = {
		0: {"attrs": _make_attrs({"passing": 86, "offensive_iq": 82})},
		1: {"attrs": _make_attrs({"mid_range": 86, "three_point": 86, "ball_handling": 82, "offensive_iq": 82})},
		2: {"attrs": _make_attrs({"perimeter_defense": 86, "defensive_iq": 82})},
		3: {"attrs": _make_attrs({"rebounding": 86, "strength": 82, "inside_finishing": 86, "vertical": 82})},
		4: {"attrs": _make_attrs({"interior_defense": 86, "vertical": 82})},
	}

	for seed_val in range(1, 51):
		var opp := _make_franchise("to", "Opp", "OPP")
		var h_off := _make_franchise("hoff", "Off", "OFF", shared_ov)
		var sim_off := MatchSimulator.new(config, h_off, opp, seed_val)
		while not sim_off.current_match.is_complete:
			var r: PossessionResult = sim_off.step_possession()
			if r.offense_side == FranchiseSide.Side.AWAY and r.primary_defender_player_id == "hoff-p03" and r.has_shot_zone:
				if r.outcome == PossessionResult.Outcome.MADE_TWO_POINT or r.outcome == PossessionResult.Outcome.MADE_THREE_POINT:
					ld_def_fgm_off += 1
					ld_def_fga_off += 1
				elif r.outcome == PossessionResult.Outcome.MISSED_TWO_POINT or r.outcome == PossessionResult.Outcome.MISSED_THREE_POINT:
					ld_def_fga_off += 1
		var m_off: MatchState = sim_off.current_match

		var fg_ov: Dictionary = shared_ov.duplicate(true)
		fg_ov[0]["traits"] = [Trait.Id.FLOOR_GENERAL]
		var m_fg: MatchState = MatchSimulator.new(config, _make_franchise("hfg", "FG", "FGN", fg_ov), opp, seed_val).simulate_to_end()
		fg_tov_off += m_off.box_score.home.turnovers
		fg_tov_on += m_fg.box_score.home.turnovers

		var twd_ov: Dictionary = shared_ov.duplicate(true)
		twd_ov[2]["traits"] = [Trait.Id.TWO_WAY_DISRUPTOR]
		var m_twd: MatchState = MatchSimulator.new(config, _make_franchise("htwd", "TWD", "TWD", twd_ov), opp, seed_val).simulate_to_end()
		twd_stl_off += m_off.box_score.home.steals
		twd_stl_on += m_twd.box_score.home.steals

		var gc_ov: Dictionary = shared_ov.duplicate(true)
		gc_ov[3]["traits"] = [Trait.Id.GLASS_CLEANER]
		var m_gc: MatchState = MatchSimulator.new(config, _make_franchise("hgc", "GC", "GCN", gc_ov), opp, seed_val).simulate_to_end()
		gc_pf_reb_off += m_off.box_score.home.players[3].total_rebounds
		gc_pf_reb_on += m_gc.box_score.home.players[3].total_rebounds

		var pa_ov: Dictionary = shared_ov.duplicate(true)
		pa_ov[4]["traits"] = [Trait.Id.PAINT_ANCHOR]
		var m_pa: MatchState = MatchSimulator.new(config, _make_franchise("hpa", "PA", "PAN", pa_ov), opp, seed_val).simulate_to_end()
		pa_blk_off += m_off.box_score.home.blocks
		pa_blk_on += m_pa.box_score.home.blocks

		var ss_ov: Dictionary = shared_ov.duplicate(true)
		ss_ov[1]["traits"] = [Trait.Id.SHARPSHOOTER]
		var m_ss: MatchState = MatchSimulator.new(config, _make_franchise("hss", "SS", "SHP", ss_ov), opp, seed_val).simulate_to_end()
		ss_3pm_off += m_off.box_score.home.three_pointers_made
		ss_3pm_on += m_ss.box_score.home.three_pointers_made

		var rf_ov: Dictionary = shared_ov.duplicate(true)
		rf_ov[3]["traits"] = [Trait.Id.RIM_FINISHER]
		var m_rf: MatchState = MatchSimulator.new(config, _make_franchise("hrf", "RF", "RMF", rf_ov), opp, seed_val).simulate_to_end()
		rf_pts_off += m_off.box_score.home.players[3].points
		rf_pts_on += m_rf.box_score.home.players[3].points

		var sc_ov: Dictionary = shared_ov.duplicate(true)
		sc_ov[1]["traits"] = [Trait.Id.SHOT_CREATOR]
		var m_sc: MatchState = MatchSimulator.new(config, _make_franchise("hsc", "SC", "SCR", sc_ov), opp, seed_val).simulate_to_end()
		sc_pts_off += m_off.box_score.home.players[1].points
		sc_pts_on += m_sc.box_score.home.players[1].points

		var ld_ov: Dictionary = shared_ov.duplicate(true)
		ld_ov[2]["traits"] = [Trait.Id.LOCKDOWN_DEFENDER]
		var sim_ld := MatchSimulator.new(config, _make_franchise("hld", "LD", "LCK", ld_ov), opp, seed_val)
		while not sim_ld.current_match.is_complete:
			var r: PossessionResult = sim_ld.step_possession()
			if r.offense_side == FranchiseSide.Side.AWAY and r.primary_defender_player_id == "hld-p03" and r.has_shot_zone:
				if r.outcome == PossessionResult.Outcome.MADE_TWO_POINT or r.outcome == PossessionResult.Outcome.MADE_THREE_POINT:
					ld_def_fgm_on += 1
					ld_def_fga_on += 1
				elif r.outcome == PossessionResult.Outcome.MISSED_TWO_POINT or r.outcome == PossessionResult.Outcome.MISSED_THREE_POINT:
					ld_def_fga_on += 1

	assert_lt(fg_tov_on, fg_tov_off)
	assert_gt(twd_stl_on, twd_stl_off)
	assert_gt(gc_pf_reb_on, gc_pf_reb_off)
	assert_gt(pa_blk_on, pa_blk_off)
	assert_gt(ss_3pm_on, ss_3pm_off)
	assert_gt(rf_pts_on, rf_pts_off)
	assert_gt(sc_pts_on, sc_pts_off)
	assert_lt(float(ld_def_fgm_on) / float(ld_def_fga_on), float(ld_def_fgm_off) / float(ld_def_fga_off))

	# 3. Clutch strictly flags Q4/OT <= 2:00 within 5 points
	var clutch_seen: int = 0
	for seed_val in range(1, 31):
		var m: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var sim := MatchSimulator.new(config, m["home"], m["away"], seed_val)
		while not sim.current_match.is_complete:
			var pre_h: int = sim.current_match.box_score.home.points
			var pre_a: int = sim.current_match.box_score.away.points
			var r: PossessionResult = sim.step_possession()
			var expected: bool = r.period_before >= config.regulation_periods and r.clock_seconds_before <= 120 and absi(pre_h - pre_a) <= 5
			assert_eq(r.is_clutch_time, expected)
			if r.is_clutch_time:
				clutch_seen += 1
	assert_gt(clutch_seen, 0)


func test_asymmetric_skilled_rosters_pass_invariants_and_determinism() -> void:
	var config := MatchConfig.default_config()
	for seed_val in range(1, 41):
		var m_a: Dictionary = _make_skilled_matchup("det-%d" % seed_val)
		var m_b: Dictionary = _make_skilled_matchup("det-%d" % seed_val)
		var home: Franchise = m_a["home"]
		var away: Franchise = m_a["away"]
		var sim_step := MatchSimulator.new(config, home, away, seed_val)
		var sim_quick := MatchSimulator.new(config, m_b["home"], m_b["away"], seed_val)

		var home_fouled_out: Dictionary = {}
		var away_fouled_out: Dictionary = {}
		var home_buzzer_missed_fgs: int = 0
		var away_buzzer_missed_fgs: int = 0
		var home_incomplete_ft_trips: int = 0
		var away_incomplete_ft_trips: int = 0
		var home_reb_events: int = 0
		var away_reb_events: int = 0

		while not sim_step.current_match.is_complete:
			var pre_shot_clock: int = sim_step.current_match.shot_clock_seconds_remaining
			var pre_def_fouls: int = sim_step.current_match.away_period_fouls if sim_step.current_match.offense_side == FranchiseSide.Side.HOME else sim_step.current_match.home_period_fouls
			var r: PossessionResult = sim_step.step_possession()

			if r.outcome == PossessionResult.Outcome.MISSED_TWO_POINT or r.outcome == PossessionResult.Outcome.MISSED_THREE_POINT:
				if r.clock_seconds_after > 0:
					if r.rebounder_player_id.is_empty() or not r.has_rebound_side:
						fail_test("Seed %d poss %d: live missed FG missing rebound." % [seed_val, r.possession_number])
						return
				else:
					if not r.rebounder_player_id.is_empty() or r.has_rebound_side:
						fail_test("Seed %d poss %d: buzzer missed FG should not have rebound." % [seed_val, r.possession_number])
						return
					if r.offense_side == FranchiseSide.Side.HOME:
						home_buzzer_missed_fgs += 1
					else:
						away_buzzer_missed_fgs += 1

			if (r.outcome == PossessionResult.Outcome.SHOOTING_FOUL or r.outcome == PossessionResult.Outcome.BONUS_FOUL) \
				and r.clock_seconds_after > 0 and r.free_throws_made < r.free_throws_attempted:
				if r.offense_side == FranchiseSide.Side.HOME:
					home_incomplete_ft_trips += 1
				else:
					away_incomplete_ft_trips += 1

			if r.has_rebound_side:
				if r.rebound_side == FranchiseSide.Side.HOME:
					home_reb_events += 1
				else:
					away_reb_events += 1

			if r.outcome == PossessionResult.Outcome.NON_SHOOTING_FOUL and not r.period_ended:
				var expected_sc: int = maxi(config.offensive_rebound_shot_clock_seconds, pre_shot_clock - r.clock_elapsed_seconds)
				if sim_step.current_match.shot_clock_seconds_remaining != expected_sc:
					fail_test("Seed %d poss %d: shot clock %d != expected %d." % [seed_val, r.possession_number, sim_step.current_match.shot_clock_seconds_remaining, expected_sc])
					return
			if r.outcome == PossessionResult.Outcome.BONUS_FOUL:
				if pre_def_fouls < config.quarter_bonus_foul_threshold - 1 or r.free_throws_attempted != 2:
					fail_test("Seed %d poss %d: invalid bonus foul state." % [seed_val, r.possession_number])
					return
			if not r.assister_player_id.is_empty() and r.assister_player_id == r.shooter_player_id:
				fail_test("Seed %d poss %d: shooter assisted own basket." % [seed_val, r.possession_number])
				return
			if r.foul_out_occurred:
				if r.offense_side == FranchiseSide.Side.HOME:
					away_fouled_out[r.fouled_out_player_id] = true
				else:
					home_fouled_out[r.fouled_out_player_id] = true

			for pair in [[r.home_lineup, home.roster, home_fouled_out], [r.away_lineup, away.roster, away_fouled_out]]:
				var lu: Lineup = pair[0]
				var ro: Roster = pair[1]
				var fo: Dictionary = pair[2]
				if lu.player_ids.size() != Lineup.REQUIRED_SIZE:
					fail_test("Seed %d poss %d: illegal lineup size %d." % [seed_val, r.possession_number, lu.player_ids.size()])
					return
				var seen: Dictionary = {}
				for pid in lu.player_ids:
					if seen.has(pid) or not ro.contains(pid) or fo.has(pid):
						fail_test("Seed %d poss %d: illegal player %s in lineup." % [seed_val, r.possession_number, pid])
						return
					seen[pid] = true

		var quick_end: MatchState = sim_quick.simulate_to_end()
		var box: MatchBoxScore = quick_end.box_score
		assert_true(sim_step.current_match.rng_state.equals(quick_end.rng_state))
		assert_eq(sim_step.current_match.box_score.home.points, box.home.points)
		assert_eq(sim_step.current_match.box_score.away.points, box.away.points)
		assert_ne(box.home.points, box.away.points)

		var expected_seconds: int = Lineup.REQUIRED_SIZE * ((config.regulation_periods * config.quarter_length_seconds) + (box.overtime_count * config.overtime_length_seconds))
		var expected_timeouts: int = config.regulation_timeouts_per_franchise + (config.overtime_timeouts_per_franchise * box.overtime_count)
		assert_eq(quick_end.home_timeouts.total_granted, expected_timeouts)
		assert_eq(quick_end.away_timeouts.total_granted, expected_timeouts)

		var home_live_missed_fgs: int = (box.home.field_goals_attempted - box.home.field_goals_made) - home_buzzer_missed_fgs
		var away_live_missed_fgs: int = (box.away.field_goals_attempted - box.away.field_goals_made) - away_buzzer_missed_fgs
		assert_between(box.home.offensive_rebounds + box.away.defensive_rebounds, home_live_missed_fgs, home_live_missed_fgs + home_incomplete_ft_trips)
		assert_between(box.away.offensive_rebounds + box.home.defensive_rebounds, away_live_missed_fgs, away_live_missed_fgs + away_incomplete_ft_trips)
		assert_eq(home_reb_events, box.home.offensive_rebounds + box.home.defensive_rebounds)
		assert_eq(away_reb_events, box.away.offensive_rebounds + box.away.defensive_rebounds)
		assert_eq(box.home_missed_live_shots, box.home.offensive_rebounds + box.away.defensive_rebounds)
		assert_eq(box.away_missed_live_shots, box.away.offensive_rebounds + box.home.defensive_rebounds)

		for side_box in [box.home, box.away]:
			assert_lte(absi(side_box.total_seconds_played - expected_seconds), 1)
			var pts_sum: int = 0
			var ast_sum: int = 0
			for p in side_box.players:
				assert_eq(p.points, 2 * (p.field_goals_made - p.three_pointers_made) + 3 * p.three_pointers_made + p.free_throws_made)
				assert_lte(p.three_pointers_made, p.three_pointers_attempted)
				assert_lte(p.three_pointers_attempted, p.field_goals_attempted)
				assert_lte(p.field_goals_made, p.field_goals_attempted)
				assert_lte(p.free_throws_made, p.free_throws_attempted)
				assert_lte(p.assists, side_box.field_goals_made)
				assert_between(p.personal_fouls, 0, config.foul_out_limit)
				pts_sum += p.points
				ast_sum += p.assists
			assert_eq(pts_sum, side_box.points)
			assert_eq(ast_sum, side_box.assists)
			assert_eq(side_box.points, 2 * (side_box.field_goals_made - side_box.three_pointers_made) + 3 * side_box.three_pointers_made + side_box.free_throws_made)
