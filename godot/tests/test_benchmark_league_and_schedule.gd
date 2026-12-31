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
	var fixtures: Array[BenchmarkLeagueFactory.CalibrationMatchup] = [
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
		BenchmarkLeagueFactory.create_counter_scheme_vs_contender_fixture(false),
		BenchmarkLeagueFactory.create_post_bruisers_vs_pack_paint_fixture(DefensiveScheme.Scheme.BALANCED_MAN),
		BenchmarkLeagueFactory.create_blitz_vs_iso_fixture(false, DefensiveScheme.Scheme.BALANCED_MAN),
		BenchmarkLeagueFactory.create_blitz_vs_iso_fixture(true, DefensiveScheme.Scheme.BALANCED_MAN),
		BenchmarkLeagueFactory.create_lockdown_vs_shot_creator_fixture(false),
	]

	for fx in fixtures:
		assert_not_null(fx)
		assert_false(fx.name.is_empty())
		assert_false(fx.description.is_empty())
		assert_not_null(fx.home, "Fixture '%s' home is null." % fx.name)
		assert_not_null(fx.away, "Fixture '%s' away is null." % fx.name)
		assert_between(fx.home.roster.players.size(), Roster.MIN_SIZE, Roster.MAX_SIZE)
		assert_between(fx.away.roster.players.size(), Roster.MIN_SIZE, Roster.MAX_SIZE)
		assert_eq(fx.home.rotation.validate(fx.home.roster), "", "Fixture '%s' home rotation invalid." % fx.name)
		assert_eq(fx.away.rotation.validate(fx.away.roster), "", "Fixture '%s' away rotation invalid." % fx.name)
		assert_eq(fx.home.gameplan.validate(fx.home.roster, fx.away.roster), "", "Fixture '%s' home gameplan invalid." % fx.name)
		assert_eq(fx.away.gameplan.validate(fx.away.roster, fx.home.roster), "", "Fixture '%s' away gameplan invalid." % fx.name)
		if not fx.tracked_home_player_id.is_empty():
			assert_true(fx.home.roster.contains(fx.tracked_home_player_id), "Fixture '%s' tracked_home_player_id missing." % fx.name)
		if not fx.tracked_away_player_id.is_empty():
			assert_true(fx.away.roster.contains(fx.tracked_away_player_id), "Fixture '%s' tracked_away_player_id missing." % fx.name)

	# Spot-check specific micro-fixture contracts
	var mirror: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[0]
	assert_true(mirror.neutral_site)
	assert_eq(mirror.home.id, "mirror-home")
	assert_eq(mirror.home.franchise_name, "Mirror North")
	assert_eq(mirror.away.id, "mirror-away")
	assert_eq(mirror.away.franchise_name, "Mirror South")
	assert_eq(mirror.home.roster.players.size(), 12)
	assert_eq(mirror.home.roster.players[0].overall, 72)
	assert_eq(mirror.home.gameplan.offensive_scheme, OffensiveScheme.Scheme.BALANCED)
	assert_eq(mirror.home.gameplan.defensive_scheme, DefensiveScheme.Scheme.BALANCED_MAN)

	var cont_vs_reb: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[1]
	assert_eq(cont_vs_reb.home.roster.players[0].overall, 84)
	assert_eq(cont_vs_reb.away.roster.players[0].overall, 60)

	var mvp_fx: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[2]
	assert_eq(mvp_fx.tracked_home_player_id, mvp_fx.home.roster.players[0].id)
	assert_gte(mvp_fx.home.roster.players[0].overall, 89)
	assert_eq(mvp_fx.home.roster.players[1].overall, 72)

	var five_out: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[4]
	assert_eq(five_out.home.gameplan.offensive_scheme, OffensiveScheme.Scheme.PACE_AND_SPACE)
	assert_eq(five_out.away.gameplan.defensive_scheme, DefensiveScheme.Scheme.PACK_THE_PAINT)
	for sid in five_out.home.starting_lineup.player_ids:
		assert_gte(five_out.home.roster.get_player(sid).attributes.three_point, 75)

	var post_fx: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[5]
	assert_eq(post_fx.home.gameplan.offensive_scheme, OffensiveScheme.Scheme.PAINT_POST)
	assert_eq(post_fx.away.gameplan.defensive_scheme, DefensiveScheme.Scheme.PACK_THE_PAINT)

	var blitz_norm: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[6]
	var blitz_high: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[7]
	assert_eq(blitz_norm.home.gameplan.defensive_scheme, DefensiveScheme.Scheme.BLITZ_TRAP)
	assert_eq(blitz_norm.away.gameplan.offensive_scheme, OffensiveScheme.Scheme.ISO_STAR)
	assert_eq(blitz_norm.tracked_away_player_id, blitz_norm.away.roster.players[0].id)
	var norm_wing_pass: int = blitz_norm.away.roster.players[2].attributes.passing
	var high_wing_pass: int = blitz_high.away.roster.players[2].attributes.passing
	assert_gt(high_wing_pass, norm_wing_pass)

	var lock_fx: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[8]
	assert_eq(lock_fx.tracked_away_player_id, lock_fx.away.roster.players[1].id)
	assert_true(lock_fx.home.roster.players[1].has_trait(Trait.Id.LOCKDOWN_DEFENDER))
	assert_true(lock_fx.away.roster.players[1].has_trait(Trait.Id.SHOT_CREATOR))

	var pace_fx: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[9]
	assert_eq(pace_fx.home.gameplan.pace, Gameplan.PaceDial.FAST)
	assert_eq(pace_fx.away.gameplan.pace, Gameplan.PaceDial.SLOW)

	var glass_fx: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[10]
	assert_eq(glass_fx.home.gameplan.offensive_glass, Gameplan.OffensiveGlassDial.CRASH_GLASS)
	assert_eq(glass_fx.away.gameplan.offensive_glass, Gameplan.OffensiveGlassDial.GET_BACK)

	var zero_sub: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[11]
	assert_false(zero_sub.home_auto_subs)
	assert_true(zero_sub.away_auto_subs)

	var ironman_fx: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[12]
	for sid in ironman_fx.home.starting_lineup.player_ids:
		assert_true(ironman_fx.home.roster.get_player(sid).has_trait(Trait.Id.IRONMAN))
	for sid in ironman_fx.away.starting_lineup.player_ids:
		assert_false(ironman_fx.away.roster.get_player(sid).has_trait(Trait.Id.IRONMAN))

	var dtd_fx: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[13]
	var dtd_star: Player = dtd_fx.home.roster.get_player(dtd_fx.tracked_home_player_id)
	assert_not_null(dtd_star)
	assert_eq(dtd_star.injury_status, InjuryStatus.Status.DAY_TO_DAY)
	assert_true(dtd_star.is_playing_hurt())

	# Parametric baseline variants
	var counter_base: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[14]
	assert_eq(counter_base.home.gameplan.offensive_scheme, OffensiveScheme.Scheme.BALANCED)
	assert_eq(counter_base.home.gameplan.defensive_scheme, DefensiveScheme.Scheme.BALANCED_MAN)
	assert_eq(counter_base.away.gameplan.offensive_scheme, OffensiveScheme.Scheme.PAINT_POST)

	var post_base: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[15]
	assert_eq(post_base.away.gameplan.defensive_scheme, DefensiveScheme.Scheme.BALANCED_MAN)
	assert_eq(post_fx.away.gameplan.defensive_scheme, DefensiveScheme.Scheme.PACK_THE_PAINT)

	var blitz_base: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[16]
	assert_eq(blitz_base.home.gameplan.defensive_scheme, DefensiveScheme.Scheme.BALANCED_MAN)
	assert_eq(blitz_base.tracked_away_player_id, blitz_base.away.roster.players[0].id)

	var blitz_hp_base: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[17]
	assert_eq(blitz_hp_base.home.gameplan.defensive_scheme, DefensiveScheme.Scheme.BALANCED_MAN)
	assert_gt(blitz_hp_base.away.roster.players[2].attributes.passing, norm_wing_pass)

	var lock_base: BenchmarkLeagueFactory.CalibrationMatchup = fixtures[18]
	assert_false(lock_base.home.roster.players[1].has_trait(Trait.Id.LOCKDOWN_DEFENDER))
	assert_true(lock_base.away.roster.players[1].has_trait(Trait.Id.SHOT_CREATOR))
	assert_eq(lock_base.tracked_away_player_id, lock_base.away.roster.players[1].id)


func test_exhibition_mirror_72_preserves_identities_and_uses_shared_factory() -> void:
	var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
	var home: Franchise = matchup["home"] as Franchise
	var away: Franchise = matchup["away"] as Franchise
	assert_not_null(home)
	assert_not_null(away)
	assert_eq(home.id, "home-red")
	assert_eq(home.franchise_name, "Crimson Hawks")
	assert_eq(home.abbreviation, "CRM")
	assert_eq(away.id, "away-blu")
	assert_eq(away.franchise_name, "Royal Harbor")
	assert_eq(away.abbreviation, "RYL")
	assert_eq(home.roster.players.size(), 12)
	assert_eq(away.roster.players.size(), 12)
	var expected_home_names: Array[String] = [
		"Marcus Cole", "Devon Price", "Jalen Brooks", "Toby Mercer", "Andre Hayes", "Caleb Foster",
		"Nolan Grant", "Eli Warren", "Darius Bell", "Victor Stone", "Owen Carter", "Isaac Cruz",
	]
	var expected_away_names: Array[String] = [
		"Julian Reid", "Miles Bennett", "Trevor Shaw", "Gavin Ortiz", "Malcolm Dunn", "Lucas Perry",
		"Bryce Kelly", "Jordan Ward", "Roman Diaz", "Kenji Sato", "Damon Ross", "Parker Flynn",
	]
	for i in range(12):
		var hp: Player = home.roster.players[i]
		var ap: Player = away.roster.players[i]
		assert_eq(hp.id, "home-red-p%02d" % (i + 1))
		assert_eq(hp.player_name, expected_home_names[i])
		assert_eq(hp.overall, 72)
		assert_eq(hp.traits.size(), 0)
		assert_eq(hp.playstyle, Playstyle.default_for_position(hp.primary_position))
		assert_eq(ap.id, "away-blu-p%02d" % (i + 1))
		assert_eq(ap.player_name, expected_away_names[i])
		assert_eq(ap.overall, 72)
		assert_eq(ap.traits.size(), 0)
		assert_eq(ap.playstyle, Playstyle.default_for_position(ap.primary_position))
