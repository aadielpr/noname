extends GutTest


func test_canonical_league_is_deterministic_for_same_seed() -> void:
	var league_a: BenchmarkLeague = BenchmarkLeagueFactory.create_canonical_league(1)
	var league_b: BenchmarkLeague = BenchmarkLeagueFactory.create_canonical_league(1)

	assert_eq(league_a.seed_value, 1)
	assert_eq(league_b.seed_value, 1)
	assert_eq(league_a.franchises.size(), league_b.franchises.size())

	for i in range(league_a.franchises.size()):
		var fa: Franchise = league_a.franchises[i]
		var fb: Franchise = league_b.franchises[i]
		assert_eq(fa.id, fb.id)
		assert_eq(fa.franchise_name, fb.franchise_name)
		assert_eq(fa.abbreviation, fb.abbreviation)
		assert_eq(league_a.conferences[fa.id], league_b.conferences[fb.id])
		assert_eq(league_a.tiers[fa.id], league_b.tiers[fb.id])
		assert_eq(fa.gameplan.offensive_scheme, fb.gameplan.offensive_scheme)
		assert_eq(fa.gameplan.defensive_scheme, fb.gameplan.defensive_scheme)
		assert_eq(fa.gameplan.pace, fb.gameplan.pace)
		assert_eq(fa.gameplan.offensive_glass, fb.gameplan.offensive_glass)
		assert_eq(fa.gameplan.defensive_pressure, fb.gameplan.defensive_pressure)
		assert_eq(fa.roster.players.size(), fb.roster.players.size())
		for j in range(fa.roster.players.size()):
			var pa: Player = fa.roster.players[j]
			var pb: Player = fb.roster.players[j]
			if pa.id != pb.id or pa.player_name != pb.player_name or pa.overall != pb.overall or pa.playstyle != pb.playstyle or pa.attributes.to_dict() != pb.attributes.to_dict() or pa.traits != pb.traits or pa.height_inches != pb.height_inches or pa.weight_lbs != pb.weight_lbs or pa.age != pb.age:
				fail_test("Player mismatch at franchise %d player %d (%s vs %s)." % [i, j, pa.id, pb.id])
				return


func test_canonical_league_structural_invariants_across_seeds() -> void:
	for seed_val in [1, 2, 3, 42]:
		var league: BenchmarkLeague = BenchmarkLeagueFactory.create_canonical_league(seed_val)
		assert_eq(league.franchises.size(), 30, "Seed %d: expected 30 Franchises." % seed_val)
		assert_eq(league.get_east_franchises().size(), 15, "Seed %d: expected 15 East Franchises." % seed_val)
		assert_eq(league.get_west_franchises().size(), 15, "Seed %d: expected 15 West Franchises." % seed_val)

		var total_players: int = 0
		var contender_count: int = 0
		var bubble_count: int = 0
		var rebuilding_count: int = 0
		var off_schemes: Dictionary = {}
		var def_schemes: Dictionary = {}
		var seen_franchise_ids: Dictionary = {}

		for f in league.franchises:
			if seen_franchise_ids.has(f.id):
				fail_test("Duplicate franchise id '%s'." % f.id)
				return
			seen_franchise_ids[f.id] = true
			if league.get_franchise_by_id(f.id) != f:
				fail_test("Franchise lookup failed for '%s'." % f.id)
				return
			if f.roster.players.size() != 14:
				fail_test("Franchise '%s' must have 14 players (got %d)." % [f.id, f.roster.players.size()])
				return
			total_players += f.roster.players.size()

			var tier: String = str(league.tiers.get(f.id, ""))
			match tier:
				"Contender":
					contender_count += 1
				"PlayoffBubble":
					bubble_count += 1
				"Rebuilding":
					rebuilding_count += 1
				_:
					fail_test("Unexpected tier '%s' for franchise '%s'." % [tier, f.id])
					return

			if f.rotation == null:
				fail_test("Franchise '%s' must have a Rotation." % f.id)
				return
			var rot_err: String = f.rotation.validate(f.roster)
			if not rot_err.is_empty():
				fail_test("Rotation invalid for '%s': %s" % [f.id, rot_err])
				return
			var rot_size: int = f.rotation.get_rotation_player_ids().size()
			if rot_size < 9 or rot_size > 10:
				fail_test("Franchise '%s' must have a 9- or 10-player Rotation (got %d)." % [f.id, rot_size])
				return

			if f.gameplan == null:
				fail_test("Franchise '%s' must have a Gameplan." % f.id)
				return
			var gp_err: String = f.gameplan.validate(f.roster)
			if not gp_err.is_empty():
				fail_test("Gameplan invalid for '%s': %s" % [f.id, gp_err])
				return
			off_schemes[f.gameplan.offensive_scheme] = true
			def_schemes[f.gameplan.defensive_scheme] = true

		assert_eq(total_players, 420, "Seed %d: expected 420 total players." % seed_val)
		assert_eq(contender_count, 6, "Seed %d: expected 6 Contenders." % seed_val)
		assert_eq(bubble_count, 14, "Seed %d: expected 14 PlayoffBubble." % seed_val)
		assert_eq(rebuilding_count, 10, "Seed %d: expected 10 Rebuilding." % seed_val)

		var represented_styles: Array[Playstyle.Style] = league.get_represented_playstyles()
		assert_eq(represented_styles.size(), Playstyle.all().size(), "Seed %d: all 15 Playstyles must be represented." % seed_val)
		assert_gte(off_schemes.size(), 5, "Seed %d: expected diverse Offensive Schemes." % seed_val)
		assert_gte(def_schemes.size(), 5, "Seed %d: expected diverse Defensive Schemes." % seed_val)

		var mean_rot_ovr: float = league.compute_mean_rotation_overall()
		assert_between(mean_rot_ovr, 71.7, 72.3, "Seed %d: mean rotation Overall %.3f outside 72.0 ± 0.3." % [seed_val, mean_rot_ovr])

		var bands: Dictionary = league.count_players_by_overall_band()
		assert_between(int(bands["stars"]), 25, 30, "Seed %d: Stars (84-95) count %d outside 25..30." % [seed_val, int(bands["stars"])])
		assert_between(int(bands["starters"]), 110, 130, "Seed %d: Starters (72-82) count %d outside 110..130." % [seed_val, int(bands["starters"])])
		assert_between(int(bands["bench"]), 195, 225, "Seed %d: Bench (60-71) count %d outside 195..225." % [seed_val, int(bands["bench"])])


func test_calibration_schedule_builder_invariants_and_determinism() -> void:
	var league: BenchmarkLeague = BenchmarkLeagueFactory.create_canonical_league(1)
	var sched_a: Array[CalibrationScheduleBuilder.ScheduledMatch] = BenchmarkLeagueFactory.create_calibration_schedule(league, 1)
	var sched_b: Array[CalibrationScheduleBuilder.ScheduledMatch] = BenchmarkLeagueFactory.create_calibration_schedule(league, 1)

	assert_eq(sched_a.size(), 1230, "82-match schedule for 30 Franchises must have exactly 1,230 matches.")
	assert_eq(sched_b.size(), 1230)

	for i in range(sched_a.size()):
		var ma: CalibrationScheduleBuilder.ScheduledMatch = sched_a[i]
		var mb: CalibrationScheduleBuilder.ScheduledMatch = sched_b[i]
		if ma.match_index != mb.match_index or ma.day_index != mb.day_index or ma.home_franchise_id != mb.home_franchise_id or ma.away_franchise_id != mb.away_franchise_id or ma.home_is_back_to_back != mb.home_is_back_to_back or ma.away_is_back_to_back != mb.away_is_back_to_back:
			fail_test("Schedule determinism mismatch at match %d." % i)
			return

	for seed_val in [1, 2, 7]:
		var sched: Array[CalibrationScheduleBuilder.ScheduledMatch] = BenchmarkLeagueFactory.create_calibration_schedule(league, seed_val)
		assert_eq(sched.size(), 1230)

		var home_counts: Dictionary = {}
		var away_counts: Dictionary = {}
		var b2b_counts: Dictionary = {}
		var days_played: Dictionary = {}
		var max_day: int = 0

		for f in league.franchises:
			home_counts[f.id] = 0
			away_counts[f.id] = 0
			b2b_counts[f.id] = 0
			days_played[f.id] = {}

		for idx in range(sched.size()):
			var m: CalibrationScheduleBuilder.ScheduledMatch = sched[idx]
			if m.match_index != idx:
				fail_test("Expected match_index %d, got %d." % [idx, m.match_index])
				return
			if m.home_franchise_id == m.away_franchise_id:
				fail_test("Franchise '%s' scheduled against itself on day %d." % [m.home_franchise_id, m.day_index])
				return
			if not home_counts.has(m.home_franchise_id) or not away_counts.has(m.away_franchise_id):
				fail_test("Unknown franchise id in match %d." % idx)
				return
			var h_days: Dictionary = days_played[m.home_franchise_id]
			var a_days: Dictionary = days_played[m.away_franchise_id]
			if h_days.has(m.day_index):
				fail_test("Franchise '%s' has a same-day doubleheader on day %d." % [m.home_franchise_id, m.day_index])
				return
			if a_days.has(m.day_index):
				fail_test("Franchise '%s' has a same-day doubleheader on day %d." % [m.away_franchise_id, m.day_index])
				return
			h_days[m.day_index] = true
			a_days[m.day_index] = true

			home_counts[m.home_franchise_id] = int(home_counts[m.home_franchise_id]) + 1
			away_counts[m.away_franchise_id] = int(away_counts[m.away_franchise_id]) + 1
			if m.home_is_back_to_back:
				b2b_counts[m.home_franchise_id] = int(b2b_counts[m.home_franchise_id]) + 1
			if m.away_is_back_to_back:
				b2b_counts[m.away_franchise_id] = int(b2b_counts[m.away_franchise_id]) + 1
			if m.day_index > max_day:
				max_day = m.day_index

		assert_between(max_day, 155, 185, "Seed %d: regular season span %d days should be around ~170 days." % [seed_val, max_day])

		for f in league.franchises:
			var h: int = int(home_counts[f.id])
			var a: int = int(away_counts[f.id])
			var b2b: int = int(b2b_counts[f.id])
			if h != 41 or a != 41 or (h + a) != 82:
				fail_test("Seed %d: Franchise '%s' home/away=%d/%d expected 41/41." % [seed_val, f.id, h, a])
				return
			if b2b < 8 or b2b > 22:
				fail_test("Seed %d: Franchise '%s' B2B count %d outside 8..22." % [seed_val, f.id, b2b])
				return

			# Verify B2B flags match actual consecutive days
			var f_days: Dictionary = days_played[f.id]
			var actual_b2b: int = 0
			for d in f_days.keys():
				if f_days.has(int(d) - 1):
					actual_b2b += 1
			if b2b != actual_b2b:
				fail_test("Seed %d: Franchise '%s' B2B flag count %d != consecutive-day count %d." % [seed_val, f.id, b2b, actual_b2b])
				return


func test_all_micro_fixtures_are_valid_and_match_specifications() -> void:
	var fixtures: Array[Dictionary] = [
		BenchmarkLeagueFactory.create_mirror_72_fixture(),
		BenchmarkLeagueFactory.create_contender_vs_rebuilder_fixture(),
		BenchmarkLeagueFactory.create_mvp_plus_72_vs_mirror_fixture(),
		BenchmarkLeagueFactory.create_counter_scheme_vs_contender_fixture(),
		BenchmarkLeagueFactory.create_five_out_vs_pack_paint_fixture(),
		BenchmarkLeagueFactory.create_post_bruisers_vs_pack_paint_fixture(),
		BenchmarkLeagueFactory.create_blitz_vs_iso_fixture(false),
		BenchmarkLeagueFactory.create_blitz_vs_iso_fixture(true),
		BenchmarkLeagueFactory.create_lockdown_vs_shot_creator_fixture(),
		BenchmarkLeagueFactory.create_fast_vs_slow_pace_fixture(),
		BenchmarkLeagueFactory.create_crash_glass_vs_get_back_fixture(),
		BenchmarkLeagueFactory.create_zero_sub_vs_nine_man_fixture(),
		BenchmarkLeagueFactory.create_ironman_endurance_fixture(),
		BenchmarkLeagueFactory.create_day_to_day_play_hurt_fixture(),
	]

	for fx in fixtures:
		assert_true(fx.has("name") and not str(fx["name"]).is_empty())
		assert_true(fx.has("description") and not str(fx["description"]).is_empty())
		assert_true(fx.has("neutral_site"))
		assert_true(fx.has("home_auto_subs"))
		assert_true(fx.has("away_auto_subs"))

		var home: Franchise = fx["home"] as Franchise
		var away: Franchise = fx["away"] as Franchise
		assert_not_null(home, "Fixture '%s' home is null." % str(fx["name"]))
		assert_not_null(away, "Fixture '%s' away is null." % str(fx["name"]))
		assert_between(home.roster.players.size(), Roster.MIN_SIZE, Roster.MAX_SIZE)
		assert_between(away.roster.players.size(), Roster.MIN_SIZE, Roster.MAX_SIZE)
		assert_eq(home.rotation.validate(home.roster), "", "Fixture '%s' home rotation invalid." % str(fx["name"]))
		assert_eq(away.rotation.validate(away.roster), "", "Fixture '%s' away rotation invalid." % str(fx["name"]))
		assert_eq(home.gameplan.validate(home.roster, away.roster), "", "Fixture '%s' home gameplan invalid." % str(fx["name"]))
		assert_eq(away.gameplan.validate(away.roster, home.roster), "", "Fixture '%s' away gameplan invalid." % str(fx["name"]))

	# Spot-check specific micro-fixture contracts
	var mirror: Dictionary = fixtures[0]
	assert_true(bool(mirror["neutral_site"]))
	assert_eq((mirror["home"] as Franchise).roster.players.size(), 12)
	assert_eq((mirror["home"] as Franchise).roster.players[0].overall, 72)
	assert_eq((mirror["home"] as Franchise).gameplan.offensive_scheme, OffensiveScheme.Scheme.BALANCED)
	assert_eq((mirror["home"] as Franchise).gameplan.defensive_scheme, DefensiveScheme.Scheme.BALANCED_MAN)

	var cont_vs_reb: Dictionary = fixtures[1]
	assert_eq((cont_vs_reb["home"] as Franchise).roster.players[0].overall, 84)
	assert_eq((cont_vs_reb["away"] as Franchise).roster.players[0].overall, 60)

	var mvp_fx: Dictionary = fixtures[2]
	var mvp_home: Franchise = mvp_fx["home"] as Franchise
	assert_gte(mvp_home.roster.players[0].overall, 89)
	assert_eq(mvp_home.roster.players[1].overall, 72)

	var five_out: Dictionary = fixtures[4]
	var five_out_home: Franchise = five_out["home"] as Franchise
	assert_eq(five_out_home.gameplan.offensive_scheme, OffensiveScheme.Scheme.PACE_AND_SPACE)
	assert_eq((five_out["away"] as Franchise).gameplan.defensive_scheme, DefensiveScheme.Scheme.PACK_THE_PAINT)
	for sid in five_out_home.starting_lineup.player_ids:
		assert_gte(five_out_home.roster.get_player(sid).attributes.three_point, 75)

	var post_fx: Dictionary = fixtures[5]
	assert_eq((post_fx["home"] as Franchise).gameplan.offensive_scheme, OffensiveScheme.Scheme.PAINT_POST)
	assert_eq((post_fx["away"] as Franchise).gameplan.defensive_scheme, DefensiveScheme.Scheme.PACK_THE_PAINT)

	var blitz_norm: Dictionary = fixtures[6]
	var blitz_high: Dictionary = fixtures[7]
	assert_eq((blitz_norm["home"] as Franchise).gameplan.defensive_scheme, DefensiveScheme.Scheme.BLITZ_TRAP)
	assert_eq((blitz_norm["away"] as Franchise).gameplan.offensive_scheme, OffensiveScheme.Scheme.ISO_STAR)
	var norm_wing_pass: int = (blitz_norm["away"] as Franchise).roster.players[2].attributes.passing
	var high_wing_pass: int = (blitz_high["away"] as Franchise).roster.players[2].attributes.passing
	assert_gt(high_wing_pass, norm_wing_pass)

	var lock_fx: Dictionary = fixtures[8]
	var lock_home: Franchise = lock_fx["home"] as Franchise
	var lock_away: Franchise = lock_fx["away"] as Franchise
	assert_true(lock_home.roster.players[1].has_trait(Trait.Id.LOCKDOWN_DEFENDER))
	assert_true(lock_away.roster.players[1].has_trait(Trait.Id.SHOT_CREATOR))

	var pace_fx: Dictionary = fixtures[9]
	assert_eq((pace_fx["home"] as Franchise).gameplan.pace, Gameplan.PaceDial.FAST)
	assert_eq((pace_fx["away"] as Franchise).gameplan.pace, Gameplan.PaceDial.SLOW)

	var glass_fx: Dictionary = fixtures[10]
	assert_eq((glass_fx["home"] as Franchise).gameplan.offensive_glass, Gameplan.OffensiveGlassDial.CRASH_GLASS)
	assert_eq((glass_fx["away"] as Franchise).gameplan.offensive_glass, Gameplan.OffensiveGlassDial.GET_BACK)

	var zero_sub: Dictionary = fixtures[11]
	assert_false(bool(zero_sub["home_auto_subs"]))
	assert_true(bool(zero_sub["away_auto_subs"]))

	var ironman_fx: Dictionary = fixtures[12]
	var iron_home: Franchise = ironman_fx["home"] as Franchise
	var iron_away: Franchise = ironman_fx["away"] as Franchise
	for sid in iron_home.starting_lineup.player_ids:
		assert_true(iron_home.roster.get_player(sid).has_trait(Trait.Id.IRONMAN))
	for sid in iron_away.starting_lineup.player_ids:
		assert_false(iron_away.roster.get_player(sid).has_trait(Trait.Id.IRONMAN))

	var dtd_fx: Dictionary = fixtures[13]
	var dtd_star: Player = (dtd_fx["home"] as Franchise).roster.players[0]
	assert_eq(dtd_star.injury_status, InjuryStatus.Status.DAY_TO_DAY)
	assert_true(dtd_star.is_playing_hurt())
