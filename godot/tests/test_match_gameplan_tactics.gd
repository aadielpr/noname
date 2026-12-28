extends GutTest


func _make_attrs(overrides: Dictionary = {}) -> PlayerAttributes:
	var data: Dictionary = PlayerAttributes.neutral_mirror_72().to_dict()
	for k in overrides.keys():
		data[k] = overrides[k]
	return PlayerAttributes.from_dict(data)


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


func _collect_match_stats(
	cfg: MatchConfig,
	home_ov: Dictionary,
	away_ov: Dictionary,
	home_gp: Gameplan,
	away_gp: Gameplan,
	matches: int,
	seed_offset: int = 1
) -> Dictionary:
	var stats: Dictionary = {
		"home_poss": 0,
		"away_poss": 0,
		"home_fga": 0,
		"home_3pa": 0,
		"home_rim": 0,
		"home_smid": 0,
		"home_lmid": 0,
		"home_c3": 0,
		"home_ab3": 0,
		"home_c3_open": 0,
		"home_open_total": 0,
		"home_cs": 0,
		"home_ast": 0,
		"home_fgm": 0,
		"home_tov": 0,
		"home_orb": 0,
		"home_live_misses": 0,
		"home_steals": 0,
		"home_blocks": 0,
		"home_fouls": 0,
		"home_perim_shots": 0,
		"home_hunted": 0,
		"home_late_or_desp": 0,
		"away_poss_transition": 0,
		"away_steals": 0,
		"away_blocks": 0,
		"away_fouls": 0,
		"away_perim_shots": 0,
		"away_hunted": 0,
		"away_late_or_desp": 0,
		"home_player_usage": {},
		"home_player_shots": {},
		"home_player_energy_end": {},
		"away_player_energy_end": {},
		"total_seconds": 0,
		"home_total_pts": 0,
		"away_total_pts": 0,
		"home_player_def_fgm": {},
		"home_player_def_fga": {},
		"home_player_open": {},
		"home_player_cs_open": {},
	}
	for s in range(seed_offset, seed_offset + matches):
		var home: Franchise = _make_franchise("h", "Home", "HOM", home_ov, home_gp)
		var away: Franchise = _make_franchise("a", "Away", "AWY", away_ov, away_gp)
		var sim := MatchSimulator.new(cfg, home, away, s)
		while not sim.current_match.is_complete:
			var r: PossessionResult = sim.step_possession()
			if r.offense_side == FranchiseSide.Side.HOME:
				stats["home_poss"] += 1
				if r.shot_clock_phase == ShotClockPhase.Phase.LATE_CLOCK or r.shot_clock_phase == ShotClockPhase.Phase.DESPERATION:
					stats["home_late_or_desp"] += 1
				if not r.shooter_player_id.is_empty():
					var uid: String = r.shooter_player_id
					stats["home_player_usage"][uid] = int(stats["home_player_usage"].get(uid, 0)) + 1
				elif not r.turnover_player_id.is_empty():
					var tid: String = r.turnover_player_id
					stats["home_player_usage"][tid] = int(stats["home_player_usage"].get(tid, 0)) + 1
				if r.has_shot_zone:
					stats["home_player_shots"][r.shooter_player_id] = int(stats["home_player_shots"].get(r.shooter_player_id, 0)) + 1
					if r.shot_zone == ShotZone.Zone.AT_RIM:
						stats["home_rim"] += 1
					elif r.shot_zone == ShotZone.Zone.SHORT_MID:
						stats["home_smid"] += 1
					elif r.shot_zone == ShotZone.Zone.LONG_MID:
						stats["home_lmid"] += 1
					elif r.shot_zone == ShotZone.Zone.CORNER_3:
						stats["home_c3"] += 1
						if r.has_shot_quality and ShotQuality.is_open(r.shot_quality):
							stats["home_c3_open"] += 1
					elif r.shot_zone == ShotZone.Zone.ABOVE_BREAK_3:
						stats["home_ab3"] += 1
					if r.has_shot_quality and ShotQuality.is_open(r.shot_quality):
						stats["home_open_total"] += 1
						stats["home_player_open"][r.shooter_player_id] = int(stats["home_player_open"].get(r.shooter_player_id, 0)) + 1
						if r.has_shot_creation and r.shot_creation == ShotCreation.Tag.CATCH_AND_SHOOT:
							stats["home_player_cs_open"][r.shooter_player_id] = int(stats["home_player_cs_open"].get(r.shooter_player_id, 0)) + 1
					if r.has_shot_creation and r.shot_creation == ShotCreation.Tag.CATCH_AND_SHOOT:
						stats["home_cs"] += 1
					if ShotZone.is_perimeter(r.shot_zone):
						stats["home_perim_shots"] += 1
						if r.was_weak_link_hunted:
							stats["home_hunted"] += 1
					var is_fgm: bool = r.outcome == PossessionResult.Outcome.MADE_TWO_POINT or r.outcome == PossessionResult.Outcome.MADE_THREE_POINT
					var is_miss: bool = r.outcome == PossessionResult.Outcome.MISSED_TWO_POINT or r.outcome == PossessionResult.Outcome.MISSED_THREE_POINT
					if is_fgm or is_miss:
						stats["home_player_def_fga"][r.primary_defender_player_id] = int(stats["home_player_def_fga"].get(r.primary_defender_player_id, 0)) + 1
						if is_fgm:
							stats["home_player_def_fgm"][r.primary_defender_player_id] = int(stats["home_player_def_fgm"].get(r.primary_defender_player_id, 0)) + 1
				if r.has_rebound_side and r.outcome in [PossessionResult.Outcome.MISSED_TWO_POINT, PossessionResult.Outcome.MISSED_THREE_POINT]:
					stats["home_live_misses"] += 1
					if r.offensive_rebound_retained_possession:
						stats["home_orb"] += 1
			else:
				stats["away_poss"] += 1
				if r.shot_clock_phase == ShotClockPhase.Phase.TRANSITION:
					stats["away_poss_transition"] += 1
		var fm: MatchState = sim.current_match
		stats["total_seconds"] += fm.box_score.periods_played * cfg.quarter_length_seconds if fm.box_score.overtime_count == 0 else (4 * cfg.quarter_length_seconds + fm.box_score.overtime_count * cfg.overtime_length_seconds)
		stats["home_fga"] += fm.box_score.home.field_goals_attempted
		stats["home_3pa"] += fm.box_score.home.three_pointers_attempted
		stats["home_ast"] += fm.box_score.home.assists
		stats["home_fgm"] += fm.box_score.home.field_goals_made
		stats["home_tov"] += fm.box_score.home.turnovers
		stats["home_steals"] += fm.box_score.home.steals
		stats["home_blocks"] += fm.box_score.home.blocks
		stats["home_fouls"] += fm.box_score.home.personal_fouls
		stats["away_steals"] += fm.box_score.away.steals
		stats["away_blocks"] += fm.box_score.away.blocks
		stats["away_fouls"] += fm.box_score.away.personal_fouls
		stats["home_total_pts"] += fm.box_score.home.points
		stats["away_total_pts"] += fm.box_score.away.points
		for pid in fm.home_player_energy.keys():
			stats["home_player_energy_end"][pid] = float(stats["home_player_energy_end"].get(pid, 0.0)) + float(fm.home_player_energy[pid])
		for pid in fm.away_player_energy.keys():
			stats["away_player_energy_end"][pid] = float(stats["away_player_energy_end"].get(pid, 0.0)) + float(fm.away_player_energy[pid])
	return stats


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
	assert_eq(sim.current_match.home_gameplan.offensive_scheme, OffensiveScheme.Scheme.PACE_AND_SPACE)
	assert_eq(sim.current_match.home_gameplan.key_matchups.size(), 1)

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


func test_offensive_and_defensive_schemes_show_directional_shifts_and_tradeoffs() -> void:
	var cfg: MatchConfig = _neutral_config()
	var n: int = 40

	var gp_bal := Gameplan.default_gameplan()
	var base: Dictionary = _collect_match_stats(cfg, {}, {}, gp_bal, gp_bal, n)

	# 1. Pace & Space (isolated) raises 3PAr and lowers ORB%; vs Pack the Paint raises 3PAr further
	var gp_ps := Gameplan.new(OffensiveScheme.Scheme.PACE_AND_SPACE)
	var gp_pack := Gameplan.new(OffensiveScheme.Scheme.BALANCED, DefensiveScheme.Scheme.PACK_THE_PAINT)
	var ps_vs_bal: Dictionary = _collect_match_stats(cfg, {}, {}, gp_ps, gp_bal, n)
	var ps_vs_pack: Dictionary = _collect_match_stats(cfg, {}, {}, gp_ps, gp_pack, n)
	assert_gt(float(ps_vs_bal["home_3pa"]) / float(ps_vs_bal["home_fga"]), float(base["home_3pa"]) / float(base["home_fga"]) + 0.05)
	assert_lt(float(ps_vs_bal["home_orb"]) / float(ps_vs_bal["home_live_misses"]), float(base["home_orb"]) / float(base["home_live_misses"]))
	assert_gt(float(ps_vs_pack["home_3pa"]) / float(ps_vs_pack["home_fga"]), float(base["home_3pa"]) / float(base["home_fga"]) + 0.08)

	# 2. Paint / Post Attack raises At Rim share & lowers 3PAr; Pack the Paint cuts At Rim share & raises blocks
	var gp_post := Gameplan.new(OffensiveScheme.Scheme.PAINT_POST)
	var post_vs_bal: Dictionary = _collect_match_stats(cfg, {}, {}, gp_post, gp_bal, n)
	var post_vs_pack: Dictionary = _collect_match_stats(cfg, {}, {}, gp_post, gp_pack, n)
	assert_gt(float(post_vs_bal["home_rim"]) / float(post_vs_bal["home_fga"]), float(base["home_rim"]) / float(base["home_fga"]) + 0.05)
	assert_lt(float(post_vs_bal["home_3pa"]) / float(post_vs_bal["home_fga"]), float(base["home_3pa"]) / float(base["home_fga"]) - 0.04)
	assert_lt(float(post_vs_pack["home_rim"]) / float(post_vs_pack["home_fga"]), float(post_vs_bal["home_rim"]) / float(post_vs_bal["home_fga"]) - 0.06)
	assert_gt(int(post_vs_pack["away_blocks"]), int(post_vs_bal["away_blocks"]))

	# 3. Blitz / Trap vs Iso raises live-ball steals while conceding Open Corner 3s
	var gp_iso := Gameplan.new(OffensiveScheme.Scheme.ISO_STAR)
	var gp_blitz := Gameplan.new(OffensiveScheme.Scheme.BALANCED, DefensiveScheme.Scheme.BLITZ_TRAP)
	var iso_vs_bal: Dictionary = _collect_match_stats(cfg, {}, {}, gp_iso, gp_bal, n)
	var iso_vs_blitz: Dictionary = _collect_match_stats(cfg, {}, {}, gp_iso, gp_blitz, n)
	assert_gt(int(iso_vs_blitz["away_steals"]), int(iso_vs_bal["away_steals"]))
	assert_gt(int(iso_vs_blitz["home_c3_open"]), int(iso_vs_bal["home_c3_open"]))

	# 4. Motion boosts Catch-and-Shoot & Assist rate while Iso lowers Assist rate
	var gp_motion := Gameplan.new(OffensiveScheme.Scheme.MOTION)
	var motion_stats: Dictionary = _collect_match_stats(cfg, {}, {}, gp_motion, gp_bal, n)
	assert_gt(float(motion_stats["home_ast"]) / float(motion_stats["home_fgm"]), float(iso_vs_bal["home_ast"]) / float(iso_vs_bal["home_fgm"]) + 0.08)
	assert_gt(int(motion_stats["home_cs"]), int(iso_vs_bal["home_cs"]))

	# 5. Pick & Roll Heavy concentrates usage on handler (p01) & roll-man (p04/p05)
	var gp_pnr := Gameplan.new(OffensiveScheme.Scheme.PICK_AND_ROLL)
	var pnr_stats: Dictionary = _collect_match_stats(cfg, {}, {}, gp_pnr, gp_bal, n)
	assert_gt(int(pnr_stats["home_player_usage"].get("h-p01", 0)), int(base["home_player_usage"].get("h-p01", 0)))

	# 6. Drop Coverage cuts At Rim vs Balanced, boosts DRB (cuts opp ORB%), and concedes Above-the-Break 3 / Long Mid
	var gp_drop := Gameplan.new(OffensiveScheme.Scheme.BALANCED, DefensiveScheme.Scheme.DROP_COVERAGE)
	var drop_stats: Dictionary = _collect_match_stats(cfg, {}, {}, gp_bal, gp_drop, n)
	assert_lt(float(drop_stats["home_rim"]) / float(drop_stats["home_fga"]), float(base["home_rim"]) / float(base["home_fga"]) - 0.03)
	assert_lt(float(drop_stats["home_orb"]) / float(drop_stats["home_live_misses"]), float(base["home_orb"]) / float(base["home_live_misses"]))
	assert_gt(int(drop_stats["home_ab3"]) + int(drop_stats["home_lmid"]), int(base["home_ab3"]) + int(base["home_lmid"]))

	# 7. Switch Everything & 2-3 Zone curb weak-link hunting; Switch raises late-clock; 2-3 Zone lowers fouls
	var weak_link_ov: Dictionary = {
		0: {"attrs": _make_attrs({"perimeter_defense": 52, "defensive_iq": 55, "speed": 58})},
		1: {"attrs": _make_attrs({"perimeter_defense": 85, "defensive_iq": 82})},
		2: {"attrs": _make_attrs({"perimeter_defense": 85, "defensive_iq": 82})},
		3: {"attrs": _make_attrs({"perimeter_defense": 85, "defensive_iq": 82})},
		4: {"attrs": _make_attrs({"perimeter_defense": 82, "defensive_iq": 82})},
	}
	var gp_switch := Gameplan.new(OffensiveScheme.Scheme.BALANCED, DefensiveScheme.Scheme.SWITCH_EVERYTHING)
	var gp_zone := Gameplan.new(OffensiveScheme.Scheme.BALANCED, DefensiveScheme.Scheme.ZONE_2_3)
	var wl_man: Dictionary = _collect_match_stats(cfg, {}, weak_link_ov, gp_bal, gp_bal, n)
	var wl_sw: Dictionary = _collect_match_stats(cfg, {}, weak_link_ov, gp_bal, gp_switch, n)
	var wl_zn: Dictionary = _collect_match_stats(cfg, {}, weak_link_ov, gp_bal, gp_zone, n)
	var man_hunt: float = float(wl_man["home_hunted"]) / float(wl_man["home_perim_shots"])
	assert_lt(float(wl_sw["home_hunted"]) / float(wl_sw["home_perim_shots"]), man_hunt * 0.45)
	assert_gt(int(wl_sw["home_late_or_desp"]), int(wl_man["home_late_or_desp"]))
	assert_lt(float(wl_zn["home_hunted"]) / float(wl_zn["home_perim_shots"]), man_hunt * 0.30)
	assert_lt(int(wl_zn["away_fouls"]), int(wl_man["away_fouls"]))


func test_all_four_tactical_dials_move_target_levers() -> void:
	var cfg: MatchConfig = _neutral_config()
	var n: int = 40

	# Pace: FAST > SLOW possessions/48 and lower remaining energy
	var gp_fast := Gameplan.new(OffensiveScheme.Scheme.BALANCED, DefensiveScheme.Scheme.BALANCED_MAN, Gameplan.PaceDial.FAST)
	var gp_slow := Gameplan.new(OffensiveScheme.Scheme.BALANCED, DefensiveScheme.Scheme.BALANCED_MAN, Gameplan.PaceDial.SLOW)
	var fast_s: Dictionary = _collect_match_stats(cfg, {}, {}, gp_fast, gp_fast, n)
	var slow_s: Dictionary = _collect_match_stats(cfg, {}, {}, gp_slow, gp_slow, n)
	assert_gt(int(fast_s["home_poss"]), int(slow_s["home_poss"]))
	assert_lt(float(fast_s["home_player_energy_end"]["h-p01"]), float(slow_s["home_player_energy_end"]["h-p01"]))

	# Offensive Glass: CRASH_GLASS > GET_BACK ORB% and opponent transition possessions
	var gp_crash := Gameplan.new(OffensiveScheme.Scheme.BALANCED, DefensiveScheme.Scheme.BALANCED_MAN, Gameplan.PaceDial.NORMAL, Gameplan.OffensiveGlassDial.CRASH_GLASS)
	var gp_back := Gameplan.new(OffensiveScheme.Scheme.BALANCED, DefensiveScheme.Scheme.BALANCED_MAN, Gameplan.PaceDial.NORMAL, Gameplan.OffensiveGlassDial.GET_BACK)
	var crash_s: Dictionary = _collect_match_stats(cfg, {}, {}, gp_crash, Gameplan.default_gameplan(), n)
	var back_s: Dictionary = _collect_match_stats(cfg, {}, {}, gp_back, Gameplan.default_gameplan(), n)
	assert_gt(float(crash_s["home_orb"]) / float(crash_s["home_live_misses"]), float(back_s["home_orb"]) / float(back_s["home_live_misses"]) + 0.03)
	assert_gt(int(crash_s["away_poss_transition"]), int(back_s["away_poss_transition"]))

	# Defensive Pressure: AGGRESSIVE > CONSERVATIVE steals, contests (fewer open looks), fouls, lower energy
	var gp_agg := Gameplan.new(OffensiveScheme.Scheme.BALANCED, DefensiveScheme.Scheme.BALANCED_MAN, Gameplan.PaceDial.NORMAL, Gameplan.OffensiveGlassDial.BALANCED, Gameplan.DefensivePressureDial.AGGRESSIVE)
	var gp_con := Gameplan.new(OffensiveScheme.Scheme.BALANCED, DefensiveScheme.Scheme.BALANCED_MAN, Gameplan.PaceDial.NORMAL, Gameplan.OffensiveGlassDial.BALANCED, Gameplan.DefensivePressureDial.CONSERVATIVE)
	var agg_s: Dictionary = _collect_match_stats(cfg, {}, {}, Gameplan.default_gameplan(), gp_agg, n)
	var con_s: Dictionary = _collect_match_stats(cfg, {}, {}, Gameplan.default_gameplan(), gp_con, n)
	assert_gt(int(agg_s["away_steals"]), int(con_s["away_steals"]))
	assert_lt(int(agg_s["home_open_total"]), int(con_s["home_open_total"]))
	assert_gt(int(agg_s["away_fouls"]), int(con_s["away_fouls"]))
	assert_lt(float(agg_s["away_player_energy_end"]["a-p01"]), float(con_s["away_player_energy_end"]["a-p01"]))

	# Go-To Scorer: pinning #1 h-p03 biases usage clearly upward
	var gp_goto := Gameplan.default_gameplan()
	gp_goto.go_to_scorer_ids = PackedStringArray(["h-p03"])
	var base_s: Dictionary = _collect_match_stats(cfg, {}, {}, Gameplan.default_gameplan(), Gameplan.default_gameplan(), n)
	var goto_s: Dictionary = _collect_match_stats(cfg, {}, {}, gp_goto, Gameplan.default_gameplan(), n)
	assert_gt(int(goto_s["home_player_usage"].get("h-p03", 0)), int(base_s["home_player_usage"].get("h-p03", 0)) + 60)


func test_key_matchup_override_and_star_double_team() -> void:
	var cfg: MatchConfig = _neutral_config()
	var n: int = 50

	# Key-matchup override: away SF Lockdown Defender (a-p03) shadows home star PG (h-p01) with zero OOP penalty
	var home_star_ov: Dictionary = {
		0: {"attrs": _make_attrs({"three_point": 88, "mid_range": 88, "inside_finishing": 86, "ball_handling": 86})},
	}
	var away_lock_ov: Dictionary = {
		2: {"attrs": _make_attrs({"perimeter_defense": 94, "defensive_iq": 88, "speed": 88, "vertical": 84}), "traits": [Trait.Id.LOCKDOWN_DEFENDER]},
	}
	var gp_ov := Gameplan.default_gameplan()
	gp_ov.key_matchups = [Gameplan.KeyMatchupOverride.new("a-p03", "h-p01")]

	var override_hits: int = 0
	var p01_fgm_ov: int = 0
	var p01_fga_ov: int = 0
	var p01_fgm_no: int = 0
	var p01_fga_no: int = 0
	for s in range(1, n + 1):
		var h1: Franchise = _make_franchise("h", "Home", "HOM", home_star_ov)
		var a1: Franchise = _make_franchise("a", "Away", "AWY", away_lock_ov, gp_ov)
		var sim1 := MatchSimulator.new(cfg, h1, a1, s)
		while not sim1.current_match.is_complete:
			var pre_away_lineup: Lineup = sim1.current_match.away_lineup
			var r: PossessionResult = sim1.step_possession()
			if r.offense_side == FranchiseSide.Side.HOME and r.shooter_player_id == "h-p01" and r.has_shot_zone and pre_away_lineup.contains("a-p03"):
				assert_true(r.was_key_matchup_override)
				assert_eq(r.primary_defender_player_id, "a-p03")
				override_hits += 1
				if r.outcome in [PossessionResult.Outcome.MADE_TWO_POINT, PossessionResult.Outcome.MADE_THREE_POINT]:
					p01_fgm_ov += 1
					p01_fga_ov += 1
				elif r.outcome in [PossessionResult.Outcome.MISSED_TWO_POINT, PossessionResult.Outcome.MISSED_THREE_POINT]:
					p01_fga_ov += 1

		var h2: Franchise = _make_franchise("h", "Home", "HOM", home_star_ov)
		var a2: Franchise = _make_franchise("a", "Away", "AWY", away_lock_ov, Gameplan.default_gameplan())
		var sim2 := MatchSimulator.new(cfg, h2, a2, s)
		while not sim2.current_match.is_complete:
			var r: PossessionResult = sim2.step_possession()
			if r.offense_side == FranchiseSide.Side.HOME and r.shooter_player_id == "h-p01" and r.has_shot_zone:
				if r.outcome in [PossessionResult.Outcome.MADE_TWO_POINT, PossessionResult.Outcome.MADE_THREE_POINT]:
					p01_fgm_no += 1
					p01_fga_no += 1
				elif r.outcome in [PossessionResult.Outcome.MISSED_TWO_POINT, PossessionResult.Outcome.MISSED_THREE_POINT]:
					p01_fga_no += 1
	assert_gt(override_hits, 200)
	assert_lt(float(p01_fgm_ov) / float(p01_fga_ov), float(p01_fgm_no) / float(p01_fga_no) - 0.03)

	# Star Double-Team ALWAYS suppresses target usage & openness while boosting teammate Open Catch-and-Shoot
	var gp_dt := Gameplan.default_gameplan()
	gp_dt.double_team_mode = Gameplan.DoubleTeamMode.ALWAYS
	gp_dt.double_team_target_id = "h-p01"
	var no_dt_s: Dictionary = _collect_match_stats(cfg, home_star_ov, {}, Gameplan.default_gameplan(), Gameplan.default_gameplan(), n)
	var dt_s: Dictionary = _collect_match_stats(cfg, home_star_ov, {}, Gameplan.default_gameplan(), gp_dt, n)
	assert_lt(int(dt_s["home_player_usage"].get("h-p01", 0)), int(no_dt_s["home_player_usage"].get("h-p01", 0)) - 150)
	assert_lt(
		float(dt_s["home_player_open"].get("h-p01", 0)) / maxf(1.0, float(dt_s["home_player_shots"].get("h-p01", 1))),
		float(no_dt_s["home_player_open"].get("h-p01", 0)) / maxf(1.0, float(no_dt_s["home_player_shots"].get("h-p01", 1))) - 0.08
	)
	var tm_cs_open_dt: int = 0
	var tm_cs_open_no: int = 0
	for pid in ["h-p02", "h-p03", "h-p04", "h-p05"]:
		tm_cs_open_dt += int(dt_s["home_player_cs_open"].get(pid, 0))
		tm_cs_open_no += int(no_dt_s["home_player_cs_open"].get(pid, 0))
	assert_gt(tm_cs_open_dt, tm_cs_open_no)

	# AUTO_ON_HOT_STAR only double-teams when target is hot (streak >= 3)
	var gp_hot_dt := Gameplan.default_gameplan()
	gp_hot_dt.double_team_mode = Gameplan.DoubleTeamMode.AUTO_ON_HOT_STAR
	gp_hot_dt.double_team_target_id = "h-p01"
	var hot_dt_seen: int = 0
	for s in range(1, 51):
		var sim_hot := MatchSimulator.new(cfg, _make_franchise("h", "Home", "HOM", home_star_ov), _make_franchise("a", "Away", "AWY", {}, gp_hot_dt), s)
		while not sim_hot.current_match.is_complete:
			var pre_streak: int = int(sim_hot.current_match.home_player_streaks.get("h-p01", 0))
			var r: PossessionResult = sim_hot.step_possession()
			if r.offense_side == FranchiseSide.Side.HOME and r.shooter_player_id == "h-p01" and r.has_shot_zone:
				if pre_streak >= 3:
					assert_true(r.was_double_teamed)
					hot_dt_seen += 1
				else:
					assert_false(r.was_double_teamed)
	assert_gt(hot_dt_seen, 0)


func test_endgame_hooks_execute_in_final_two_minutes() -> void:
	# 1. Bleed Clock & Hurry Up + High 3P via direct evaluate + live final-2:00 simulation
	var tuning: SimulationTuningConfig = SimulationTuningConfig.default_config()
	var gp_auto := Gameplan.default_gameplan()
	var gp_off := Gameplan.default_gameplan()
	gp_off.bleed_clock = Gameplan.EndgameToggle.FORCE_OFF
	gp_off.hurry_up_three = Gameplan.EndgameToggle.FORCE_OFF
	gp_off.intentional_foul = Gameplan.EndgameToggle.FORCE_OFF
	gp_off.foul_up_three = Gameplan.EndgameToggle.FORCE_OFF

	assert_eq(TacticsMath.evaluate_endgame_action(4, 4, 121, 24, 100, 96, false, gp_auto, gp_auto, tuning), Gameplan.EndgameAction.NONE)
	assert_eq(TacticsMath.evaluate_endgame_action(4, 4, 90, 24, 100, 96, false, gp_auto, gp_auto, tuning), Gameplan.EndgameAction.BLEED_CLOCK)
	assert_eq(TacticsMath.evaluate_endgame_action(4, 4, 90, 24, 100, 96, false, gp_off, gp_auto, tuning), Gameplan.EndgameAction.NONE)
	assert_eq(TacticsMath.evaluate_endgame_action(4, 4, 90, 24, 94, 100, false, gp_auto, gp_auto, tuning), Gameplan.EndgameAction.HURRY_UP_THREE)
	assert_eq(TacticsMath.evaluate_endgame_action(4, 4, 90, 24, 94, 100, false, gp_off, gp_auto, tuning), Gameplan.EndgameAction.NONE)
	assert_eq(TacticsMath.evaluate_endgame_action(4, 4, 18, 24, 102, 98, false, gp_auto, gp_auto, tuning), Gameplan.EndgameAction.INTENTIONAL_FOUL)
	assert_eq(TacticsMath.evaluate_endgame_action(4, 4, 18, 24, 102, 98, false, gp_off, gp_off, tuning), Gameplan.EndgameAction.NONE)
	assert_eq(TacticsMath.evaluate_endgame_action(4, 4, 18, 24, 102, 98, false, gp_auto, gp_off, tuning), Gameplan.EndgameAction.BLEED_CLOCK)
	assert_eq(TacticsMath.evaluate_endgame_action(4, 4, 9, 24, 97, 100, false, gp_auto, gp_auto, tuning), Gameplan.EndgameAction.FOUL_UP_THREE)
	assert_eq(TacticsMath.evaluate_endgame_action(4, 4, 9, 24, 97, 100, false, gp_off, gp_off, tuning), Gameplan.EndgameAction.NONE)
	assert_eq(TacticsMath.evaluate_endgame_action(4, 4, 9, 24, 97, 100, false, gp_auto, gp_off, tuning), Gameplan.EndgameAction.HURRY_UP_THREE)

	# Force Bleed Clock vs Force Hurry Up + High 3P in live final-2:00 simulation
	var cfg: MatchConfig = _neutral_config()
	var bleed_elapsed_sum: int = 0
	var bleed_count: int = 0
	var hurry_elapsed_sum: int = 0
	var hurry_count: int = 0
	var hurry_3pa: int = 0
	var hurry_fga: int = 0
	var int_fouls_on_weakest: int = 0
	var foul_up_3_seen: int = 0

	var ft_ov: Dictionary = {
		0: {"attrs": _make_attrs({"free_throw": 92})},
		1: {"attrs": _make_attrs({"free_throw": 88})},
		2: {"attrs": _make_attrs({"free_throw": 85})},
		3: {"attrs": _make_attrs({"free_throw": 82})},
		4: {"attrs": _make_attrs({"free_throw": 45})},
	}

	for s in range(1, 31):
		var m_bleed := Gameplan.default_gameplan()
		m_bleed.bleed_clock = Gameplan.EndgameToggle.FORCE_ON
		m_bleed.hurry_up_three = Gameplan.EndgameToggle.FORCE_OFF
		m_bleed.intentional_foul = Gameplan.EndgameToggle.FORCE_OFF
		m_bleed.foul_up_three = Gameplan.EndgameToggle.FORCE_OFF
		var sb := MatchSimulator.new(cfg, _make_franchise("hb", "HB", "HBL", {}, m_bleed), _make_franchise("ab", "AB", "ABL", {}, m_bleed), s)
		while not sb.current_match.is_complete:
			var r: PossessionResult = sb.step_possession()
			if r.endgame_action == Gameplan.EndgameAction.BLEED_CLOCK:
				bleed_elapsed_sum += r.clock_elapsed_seconds
				bleed_count += 1

		var m_hurry := Gameplan.default_gameplan()
		m_hurry.bleed_clock = Gameplan.EndgameToggle.FORCE_OFF
		m_hurry.hurry_up_three = Gameplan.EndgameToggle.FORCE_ON
		m_hurry.intentional_foul = Gameplan.EndgameToggle.FORCE_OFF
		m_hurry.foul_up_three = Gameplan.EndgameToggle.FORCE_OFF
		var sh := MatchSimulator.new(cfg, _make_franchise("hh", "HH", "HHR", {}, m_hurry), _make_franchise("ah", "AH", "AHR", {}, m_hurry), s)
		while not sh.current_match.is_complete:
			var r: PossessionResult = sh.step_possession()
			if r.endgame_action == Gameplan.EndgameAction.HURRY_UP_THREE:
				hurry_elapsed_sum += r.clock_elapsed_seconds
				hurry_count += 1
				if r.has_shot_zone:
					hurry_fga += 1
					if ShotZone.is_three_pointer(r.shot_zone):
						hurry_3pa += 1

		# Intentional foul targets weakest FT shooter (p05, FT=45)
		var m_if := Gameplan.default_gameplan()
		m_if.intentional_foul = Gameplan.EndgameToggle.FORCE_ON
		m_if.bleed_clock = Gameplan.EndgameToggle.FORCE_OFF
		m_if.hurry_up_three = Gameplan.EndgameToggle.FORCE_OFF
		var si := MatchSimulator.new(cfg, _make_franchise("hi", "HI", "HIF", ft_ov, m_if), _make_franchise("ai", "AI", "AIF", ft_ov, m_if), s)
		while not si.current_match.is_complete:
			var r: PossessionResult = si.step_possession()
			if r.endgame_action == Gameplan.EndgameAction.INTENTIONAL_FOUL:
				assert_true(r.outcome == PossessionResult.Outcome.BONUS_FOUL or r.outcome == PossessionResult.Outcome.NON_SHOOTING_FOUL)
				var expected_prefix: String = "hi" if r.offense_side == FranchiseSide.Side.HOME else "ai"
				var active_lu: Lineup = r.home_lineup_before if r.offense_side == FranchiseSide.Side.HOME else r.away_lineup_before
				if active_lu.contains("%s-p05" % expected_prefix):
					assert_eq(r.fouled_player_id, "%s-p05" % expected_prefix)
					int_fouls_on_weakest += 1

	# Foul Up 3: search seeds with leading-by-3 <= 10s left and confirm it executes and prevents a 3PT attempt
	for s in range(1, 201):
		var s3 := MatchSimulator.new(cfg, _make_franchise("h3", "H3", "HF3"), _make_franchise("a3", "A3", "AF3"), s)
		while not s3.current_match.is_complete:
			var r: PossessionResult = s3.step_possession()
			if r.endgame_action == Gameplan.EndgameAction.FOUL_UP_THREE:
				assert_false(r.has_shot_zone)
				assert_true(r.outcome == PossessionResult.Outcome.BONUS_FOUL or r.outcome == PossessionResult.Outcome.NON_SHOOTING_FOUL)
				foul_up_3_seen += 1
				break
		if foul_up_3_seen > 0:
			break

	assert_gt(bleed_count, 50)
	assert_gt(hurry_count, 50)
	assert_gt(float(bleed_elapsed_sum) / float(bleed_count), float(hurry_elapsed_sum) / float(hurry_count) + 6.0)
	assert_gt(float(hurry_3pa) / float(hurry_fga), 0.50)
	assert_gt(int_fouls_on_weakest, 0)
	assert_gt(foul_up_3_seen, 0)


func test_varied_tactics_preserve_tier1_invariants_and_determinism() -> void:
	var cfg: MatchConfig = _neutral_config()
	var off_schemes: Array[OffensiveScheme.Scheme] = OffensiveScheme.all()
	var def_schemes: Array[DefensiveScheme.Scheme] = DefensiveScheme.all()

	for s in range(1, 25):
		var home_gp := Gameplan.new(
			off_schemes[s % off_schemes.size()],
			def_schemes[(s * 2) % def_schemes.size()],
			(s % 3) as Gameplan.PaceDial,
			((s + 1) % 3) as Gameplan.OffensiveGlassDial,
			((s + 2) % 3) as Gameplan.DefensivePressureDial,
			PackedStringArray(["h-p01"]),
			[Gameplan.KeyMatchupOverride.new("h-p03", "a-p01")],
			Gameplan.DoubleTeamMode.AUTO_ON_HOT_STAR,
			"a-p01"
		)
		var away_gp := Gameplan.new(
			off_schemes[(s + 3) % off_schemes.size()],
			def_schemes[(s + 1) % def_schemes.size()],
			((s + 2) % 3) as Gameplan.PaceDial,
			(s % 3) as Gameplan.OffensiveGlassDial,
			((s + 1) % 3) as Gameplan.DefensivePressureDial
		)

		var sim_a := MatchSimulator.new(cfg, _make_franchise("h", "Home", "HOM", {}, home_gp), _make_franchise("a", "Away", "AWY", {}, away_gp), s)
		var sim_b := MatchSimulator.new(cfg, _make_franchise("h", "Home", "HOM", {}, home_gp), _make_franchise("a", "Away", "AWY", {}, away_gp), s)
		var swapped: bool = false
		while not sim_a.current_match.is_complete:
			if not swapped and sim_a.current_match.possession_count == 60:
				var mid_gp := home_gp.clone()
				mid_gp.offensive_scheme = OffensiveScheme.Scheme.MOTION
				mid_gp.defensive_scheme = DefensiveScheme.Scheme.ZONE_2_3
				assert_true(sim_a.submit_command(CoachCommand.update_gameplan(FranchiseSide.Side.HOME, mid_gp)).accepted)
				assert_true(sim_b.submit_command(CoachCommand.update_gameplan(FranchiseSide.Side.HOME, mid_gp)).accepted)
				swapped = true
			sim_a.step_possession()
			sim_b.step_possession()

		var ma: MatchState = sim_a.current_match
		var mb: MatchState = sim_b.current_match
		assert_true(ma.rng_state.equals(mb.rng_state))
		assert_eq(ma.box_score.home.points, mb.box_score.home.points)
		assert_eq(ma.box_score.away.points, mb.box_score.away.points)
		assert_ne(ma.box_score.home.points, ma.box_score.away.points)

		var expected_sec: int = Lineup.REQUIRED_SIZE * ((cfg.regulation_periods * cfg.quarter_length_seconds) + (ma.box_score.overtime_count * cfg.overtime_length_seconds))
		for side_box in [ma.box_score.home, ma.box_score.away]:
			assert_lte(absi(side_box.total_seconds_played - expected_sec), 1)
			var pts_sum: int = 0
			for p in side_box.players:
				assert_eq(p.points, 2 * (p.field_goals_made - p.three_pointers_made) + 3 * p.three_pointers_made + p.free_throws_made)
				assert_lte(p.assists, side_box.field_goals_made)
				assert_between(p.personal_fouls, 0, cfg.foul_out_limit)
				pts_sum += p.points
			assert_eq(pts_sum, side_box.points)
