class_name BenchmarkLeagueFactory
extends RefCounted

const FRANCHISE_CATALOG: Array[Dictionary] = [
	# Eastern Conference (15)
	{"id": "east-01", "name": "Boston Shamrocks", "abbr": "BOS", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-02", "name": "New York Empire", "abbr": "NYE", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-03", "name": "Philadelphia Liberty", "abbr": "PHI", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-04", "name": "Brooklyn Bridge", "abbr": "BKN", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-05", "name": "Toronto Northmen", "abbr": "TOR", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-06", "name": "Milwaukee Stags", "abbr": "MIL", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-07", "name": "Cleveland Forge", "abbr": "CLE", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-08", "name": "Indiana Racers", "abbr": "IND", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-09", "name": "Chicago Winds", "abbr": "CHI", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-10", "name": "Detroit Pistonsport", "abbr": "DET", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-11", "name": "Miami Sol", "abbr": "MIA", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-12", "name": "Orlando Comets", "abbr": "ORL", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-13", "name": "Atlanta Falcons", "abbr": "ATL", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-14", "name": "Charlotte Swarm", "abbr": "CHA", "conf": BenchmarkLeague.CONFERENCE_EAST},
	{"id": "east-15", "name": "Washington Capitals", "abbr": "WAS", "conf": BenchmarkLeague.CONFERENCE_EAST},
	# Western Conference (15)
	{"id": "west-01", "name": "Denver Peaks", "abbr": "DEN", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-02", "name": "Oklahoma Storm", "abbr": "OKC", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-03", "name": "Minnesota Timber", "abbr": "MIN", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-04", "name": "Portland Cascades", "abbr": "POR", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-05", "name": "Utah Summit", "abbr": "UTA", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-06", "name": "Los Angeles Harbor", "abbr": "LAH", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-07", "name": "Golden Bay Bridge", "abbr": "GBB", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-08", "name": "Phoenix Sunburst", "abbr": "PHX", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-09", "name": "Sacramento Monarchs", "abbr": "SAC", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-10", "name": "Los Angeles Condors", "abbr": "LAC", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-11", "name": "Dallas Outlaws", "abbr": "DAL", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-12", "name": "Houston Voyagers", "abbr": "HOU", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-13", "name": "Memphis Blues", "abbr": "MEM", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-14", "name": "New Orleans Bayou", "abbr": "NOP", "conf": BenchmarkLeague.CONFERENCE_WEST},
	{"id": "west-15", "name": "San Antonio Missions", "abbr": "SAS", "conf": BenchmarkLeague.CONFERENCE_WEST},
]

const FIRST_NAMES: PackedStringArray = [
	"Marcus", "Devon", "Jalen", "Toby", "Andre", "Caleb", "Nolan", "Eli",
	"Darius", "Victor", "Owen", "Isaac", "Julian", "Miles", "Trevor", "Gavin",
	"Malcolm", "Lucas", "Bryce", "Jordan", "Roman", "Kenji", "Damon", "Parker",
	"Xavier", "Isaiah", "Carter", "Mason", "Liam", "Noah", "Ethan", "Logan",
	"Cam", "Trey", "Desmond", "Malik", "Kobe", "Tyrese", "Keegan", "Jaden",
]

const LAST_NAMES: PackedStringArray = [
	"Cole", "Price", "Brooks", "Mercer", "Hayes", "Foster", "Grant", "Warren",
	"Bell", "Stone", "Carter", "Cruz", "Reid", "Bennett", "Shaw", "Ortiz",
	"Dunn", "Perry", "Kelly", "Ward", "Diaz", "Sato", "Ross", "Flynn",
	"Walker", "Young", "Allen", "King", "Wright", "Scott", "Torres", "Nguyen",
	"Hill", "Flores", "Green", "Adams", "Nelson", "Baker", "Hall", "Rivera",
]

const MICRO_ROSTER_POSITIONS: Array[PrimaryPosition.Position] = [
	PrimaryPosition.Position.PG,
	PrimaryPosition.Position.SG,
	PrimaryPosition.Position.SF,
	PrimaryPosition.Position.PF,
	PrimaryPosition.Position.C,
	PrimaryPosition.Position.PG,
	PrimaryPosition.Position.SG,
	PrimaryPosition.Position.SF,
	PrimaryPosition.Position.PF,
	PrimaryPosition.Position.C,
	PrimaryPosition.Position.SG,
	PrimaryPosition.Position.SF,
]

const CANONICAL_ROSTER_POSITIONS_A: Array[PrimaryPosition.Position] = [
	PrimaryPosition.Position.PG,
	PrimaryPosition.Position.SG,
	PrimaryPosition.Position.SF,
	PrimaryPosition.Position.PF,
	PrimaryPosition.Position.C,
	PrimaryPosition.Position.PG,
	PrimaryPosition.Position.SG,
	PrimaryPosition.Position.SF,
	PrimaryPosition.Position.PF,
	PrimaryPosition.Position.C,
	PrimaryPosition.Position.PG,
	PrimaryPosition.Position.SG,
	PrimaryPosition.Position.SF,
	PrimaryPosition.Position.PF,
]

const CANONICAL_ROSTER_POSITIONS_B: Array[PrimaryPosition.Position] = [
	PrimaryPosition.Position.PG,
	PrimaryPosition.Position.SG,
	PrimaryPosition.Position.SF,
	PrimaryPosition.Position.PF,
	PrimaryPosition.Position.C,
	PrimaryPosition.Position.PG,
	PrimaryPosition.Position.SG,
	PrimaryPosition.Position.SF,
	PrimaryPosition.Position.PF,
	PrimaryPosition.Position.C,
	PrimaryPosition.Position.PG,
	PrimaryPosition.Position.SF,
	PrimaryPosition.Position.PF,
	PrimaryPosition.Position.C,
]


static func create_canonical_league(seed_value: int = 1) -> BenchmarkLeague:
	var rng := Xoshiro256PlusPlus.new(seed_value)

	# Assign 6 Contenders (3E/3W), 14 PlayoffBubble (7E/7W), 10 Rebuilding (5E/5W)
	var east_tiers: Array[String] = _build_conference_tiers(rng)
	var west_tiers: Array[String] = _build_conference_tiers(rng)

	var franchises: Array[Franchise] = []
	var conferences: Dictionary = {}
	var tiers: Dictionary = {}
	var east_idx: int = 0
	var west_idx: int = 0
	var rebuilding_star_remaining: int = 2
	var style_cursor: int = 0

	for f_idx in range(FRANCHISE_CATALOG.size()):
		var meta: Dictionary = FRANCHISE_CATALOG[f_idx]
		var fid: String = str(meta["id"])
		var conf: String = str(meta["conf"])
		var tier: String = ""
		if conf == BenchmarkLeague.CONFERENCE_EAST:
			tier = east_tiers[east_idx]
			east_idx += 1
		else:
			tier = west_tiers[west_idx]
			west_idx += 1

		var has_rebuilding_star: bool = false
		if tier == BenchmarkLeague.TIER_REBUILDING and rebuilding_star_remaining > 0:
			has_rebuilding_star = true
			rebuilding_star_remaining -= 1

		var target_overalls: Array[int] = _build_tier_target_overalls(tier, has_rebuilding_star, rng)
		var pos_template: Array[PrimaryPosition.Position] = CANONICAL_ROSTER_POSITIONS_A if (f_idx % 2 == 0) else CANONICAL_ROSTER_POSITIONS_B
		var players: Array[Player] = []
		var used_jerseys: Dictionary = {}

		for slot in range(14):
			var pos: PrimaryPosition.Position = pos_template[slot]
			var pos_styles: Array[Playstyle.Style] = Playstyle.get_for_position(pos)
			var style: Playstyle.Style = pos_styles[(style_cursor + rng.next_int_max(pos_styles.size())) % pos_styles.size()]
			style_cursor += 1
			var target_ovr: int = target_overalls[slot]
			var jersey: int = _pick_unique_jersey(used_jerseys, rng)
			var p_name: String = "%s %s" % [
				FIRST_NAMES[rng.next_int_max(FIRST_NAMES.size())],
				LAST_NAMES[rng.next_int_max(LAST_NAMES.size())],
			]
			var pid: String = "%s-p%02d" % [fid, slot + 1]
			players.append(_generate_styled_player(pid, p_name, jersey, pos, style, target_ovr, tier, rng))

		var roster := Roster.new(players)
		var starting_lineup: Lineup = _pick_best_positional_starters(roster)
		var use_ten_man: bool = (f_idx % 2 == 1)
		var rotation: Rotation = _build_canonical_rotation(roster, starting_lineup, use_ten_man)
		var gameplan: Gameplan = _build_roster_fit_gameplan(roster, starting_lineup, f_idx, rng)
		var franchise := Franchise.new(fid, str(meta["name"]), str(meta["abbr"]), roster, starting_lineup, gameplan, rotation)

		franchises.append(franchise)
		conferences[fid] = conf
		tiers[fid] = tier

	var league := BenchmarkLeague.new(seed_value, franchises, conferences, tiers)
	_calibrate_mean_rotation_overall(league)
	return league


static func create_calibration_schedule(
	league: BenchmarkLeague,
	seed_value: int = 1
) -> Array[CalibrationScheduleBuilder.ScheduledMatch]:
	if league == null:
		push_error("BenchmarkLeague cannot be null when building calibration schedule.")
		return []
	return CalibrationScheduleBuilder.build_82_match_schedule(league.franchises, league.conferences, seed_value)


class CalibrationMatchup extends RefCounted:
	var name: String = ""
	var home: Franchise = null
	var away: Franchise = null
	var neutral_site: bool = true
	var home_auto_subs: bool = true
	var away_auto_subs: bool = true
	var description: String = ""
	var tracked_home_player_id: String = ""
	var tracked_away_player_id: String = ""

	func _init(
		p_name: String = "",
		p_home: Franchise = null,
		p_away: Franchise = null,
		p_neutral_site: bool = true,
		p_home_auto_subs: bool = true,
		p_away_auto_subs: bool = true,
		p_description: String = ""
	) -> void:
		name = p_name
		home = p_home
		away = p_away
		neutral_site = p_neutral_site
		home_auto_subs = p_home_auto_subs
		away_auto_subs = p_away_auto_subs
		description = p_description


# ---------------------------------------------------------------------------
# Synthetic Micro-Fixtures
# ---------------------------------------------------------------------------

static func create_mirror_72_franchise(
	franchise_id: String,
	franchise_name: String,
	abbreviation: String,
	name_offset: int = 0
) -> Franchise:
	return _build_uniform_franchise(
		franchise_id,
		franchise_name,
		abbreviation,
		PlayerAttributes.NEUTRAL_RATING,
		{},
		null,
		name_offset
	)


const EXHIBITION_HOME_ID: String = "home-red"
const EXHIBITION_HOME_NAME: String = "Crimson Hawks"
const EXHIBITION_HOME_ABBR: String = "CRM"
const EXHIBITION_AWAY_ID: String = "away-blu"
const EXHIBITION_AWAY_NAME: String = "Royal Harbor"
const EXHIBITION_AWAY_ABBR: String = "RYL"


static func create_exhibition_mirror_72_matchup() -> CalibrationMatchup:
	var home: Franchise = create_mirror_72_franchise(EXHIBITION_HOME_ID, EXHIBITION_HOME_NAME, EXHIBITION_HOME_ABBR, 0)
	var away: Franchise = create_mirror_72_franchise(EXHIBITION_AWAY_ID, EXHIBITION_AWAY_NAME, EXHIBITION_AWAY_ABBR, 12)
	return CalibrationMatchup.new(
		"exhibition_mirror_72",
		home,
		away,
		false,
		true,
		true,
		"Exhibition Mirror-72 neutral matchup (%s vs %s)." % [EXHIBITION_HOME_NAME, EXHIBITION_AWAY_NAME]
	)


static func create_mirror_72_fixture() -> CalibrationMatchup:
	var home: Franchise = create_mirror_72_franchise("mirror-home", "Mirror North", "MRN")
	var away: Franchise = create_mirror_72_franchise("mirror-away", "Mirror South", "MRS")
	return CalibrationMatchup.new(
		"mirror_72",
		home,
		away,
		true,
		true,
		true,
		"Mirror-72 neutral 12-player pair with all 16 Attributes = 72, Balanced Schemes, and 9-man Rotations."
	)


static func create_contender_vs_rebuilder_fixture() -> CalibrationMatchup:
	var home: Franchise = _build_uniform_franchise("contender-84", "Apex Contenders", "APX", 84)
	var away: Franchise = _build_uniform_franchise("rebuilder-60", "Valley Rebuilders", "VLY", 60)
	return CalibrationMatchup.new(
		"contender_vs_rebuilder",
		home,
		away,
		true,
		true,
		true,
		"84-OVR Contender vs 60-OVR Rebuilder on neutral court."
	)


static func create_mvp_plus_72_vs_mirror_fixture() -> CalibrationMatchup:
	var home_overrides: Dictionary = {
		0: {
			"base": 90,
			"playstyle": Playstyle.Style.SCORING_GUARD,
			"traits": [Trait.Id.SHARPSHOOTER, Trait.Id.CLUTCH],
		},
	}
	var home: Franchise = _build_uniform_franchise("mvp-home", "Starlight MVP", "MVP", 72, home_overrides)
	var star_id: String = home.roster.players[0].id
	home.gameplan.go_to_scorer_ids = PackedStringArray([star_id])
	var away: Franchise = create_mirror_72_franchise("mirror-away", "Mirror South", "MRS")
	var matchup := CalibrationMatchup.new(
		"mvp_plus_72_vs_mirror",
		home,
		away,
		true,
		true,
		true,
		"72-OVR Roster plus one 90-OVR MVP vs Mirror-72 on neutral court."
	)
	matchup.tracked_home_player_id = star_id
	return matchup


static func create_counter_scheme_vs_contender_fixture(use_counter_schemes: bool = true) -> CalibrationMatchup:
	var home_gp: Gameplan = (
		Gameplan.new(OffensiveScheme.Scheme.PACE_AND_SPACE, DefensiveScheme.Scheme.PACK_THE_PAINT)
		if use_counter_schemes
		else Gameplan.default_gameplan()
	)
	var home: Franchise = _build_uniform_franchise("counter-72", "Tactical Counters", "TCT", 72, {}, home_gp)

	var away_gp := Gameplan.new(
		OffensiveScheme.Scheme.PAINT_POST,
		DefensiveScheme.Scheme.PACK_THE_PAINT
	)
	var away: Franchise = _build_uniform_franchise("contender-84", "Apex Contenders", "APX", 84, {}, away_gp)
	return CalibrationMatchup.new(
		"counter_scheme_vs_contender" if use_counter_schemes else "counter_scheme_vs_contender_baseline",
		home,
		away,
		true,
		true,
		true,
		(
			"72-OVR Franchise running optimal counter-Schemes (Pace & Space + Pack the Paint) vs 84-OVR Paint/Post Contender."
			if use_counter_schemes
			else "72-OVR Franchise running Balanced Schemes vs 84-OVR Paint/Post Contender."
		)
	)


static func create_five_out_vs_pack_paint_fixture() -> CalibrationMatchup:
	var home_overrides: Dictionary = {}
	for i in range(12):
		home_overrides[i] = {"attrs": {"three_point": 82, "passing": 76, "offensive_iq": 76}}
	var home_gp := Gameplan.new(
		OffensiveScheme.Scheme.PACE_AND_SPACE,
		DefensiveScheme.Scheme.BALANCED_MAN
	)
	var home: Franchise = _build_uniform_franchise("five-out", "Five-Out Shooters", "FVO", 72, home_overrides, home_gp)

	var away_gp := Gameplan.new(
		OffensiveScheme.Scheme.BALANCED,
		DefensiveScheme.Scheme.PACK_THE_PAINT
	)
	var away: Franchise = _build_uniform_franchise("pack-paint", "Paint Packers", "PKP", 72, {}, away_gp)
	return CalibrationMatchup.new(
		"five_out_vs_pack_paint",
		home,
		away,
		true,
		true,
		true,
		"5-Out Shooters (82 3PT, Pace & Space) vs Pack the Paint on neutral court."
	)


static func create_post_bruisers_vs_pack_paint_fixture(
	away_defensive_scheme: DefensiveScheme.Scheme = DefensiveScheme.Scheme.PACK_THE_PAINT
) -> CalibrationMatchup:
	var home_overrides: Dictionary = {
		3: {"attrs": {"inside_finishing": 84, "strength": 84, "rebounding": 82, "three_point": 56}},
		4: {"attrs": {"inside_finishing": 86, "strength": 86, "rebounding": 84, "three_point": 52}},
		8: {"attrs": {"inside_finishing": 80, "strength": 80, "rebounding": 78, "three_point": 58}},
		9: {"attrs": {"inside_finishing": 82, "strength": 82, "rebounding": 80, "three_point": 54}},
	}
	var home_gp := Gameplan.new(
		OffensiveScheme.Scheme.PAINT_POST,
		DefensiveScheme.Scheme.BALANCED_MAN
	)
	var home: Franchise = _build_uniform_franchise("post-bruisers", "Post Bruisers", "PST", 72, home_overrides, home_gp)

	var away_gp := Gameplan.new(
		OffensiveScheme.Scheme.BALANCED,
		away_defensive_scheme
	)
	var away: Franchise = _build_uniform_franchise("pack-paint", "Paint Packers", "PKP", 72, {}, away_gp)
	var is_default: bool = away_defensive_scheme == DefensiveScheme.Scheme.PACK_THE_PAINT
	return CalibrationMatchup.new(
		"post_bruisers_vs_pack_paint" if is_default else "post_bruisers_vs_pack_paint_baseline",
		home,
		away,
		true,
		true,
		true,
		"Post Bruisers (Paint/Post Attack) vs %s on neutral court." % DefensiveScheme.to_label(away_defensive_scheme)
	)


static func create_blitz_vs_iso_fixture(
	high_passing_wings: bool = false,
	home_defensive_scheme: DefensiveScheme.Scheme = DefensiveScheme.Scheme.BLITZ_TRAP
) -> CalibrationMatchup:
	var home_gp := Gameplan.new(
		OffensiveScheme.Scheme.BALANCED,
		home_defensive_scheme
	)
	var home: Franchise = _build_uniform_franchise("blitz-def", "Blitz Trappers", "BLZ", 72, {}, home_gp)

	var wing_pass: int = 88 if high_passing_wings else 72
	var away_overrides: Dictionary = {
		0: {
			"base": 88,
			"playstyle": Playstyle.Style.SCORING_GUARD,
			"traits": [Trait.Id.CLUTCH],
		},
		1: {"attrs": {"passing": wing_pass, "three_point": 78}},
		2: {"attrs": {"passing": wing_pass, "three_point": 78}},
		3: {"attrs": {"passing": wing_pass, "three_point": 76}},
	}
	var away_gp := Gameplan.new(
		OffensiveScheme.Scheme.ISO_STAR,
		DefensiveScheme.Scheme.BALANCED_MAN
	)
	var away: Franchise = _build_uniform_franchise(
		"iso-high-pass" if high_passing_wings else "iso-normal-pass",
		"Iso High-Pass" if high_passing_wings else "Iso Stars",
		"IHP" if high_passing_wings else "ISO",
		72,
		away_overrides,
		away_gp
	)
	var iso_star_id: String = away.roster.players[0].id
	away.gameplan.go_to_scorer_ids = PackedStringArray([iso_star_id])

	var base_name: String = "blitz_vs_iso_high_passing" if high_passing_wings else "blitz_vs_iso_normal"
	var fixture_name: String = base_name if home_defensive_scheme == DefensiveScheme.Scheme.BLITZ_TRAP else base_name + "_baseline"
	var matchup := CalibrationMatchup.new(
		fixture_name,
		home,
		away,
		true,
		true,
		true,
		"%s defense vs Iso/Star-Heavy offense with %s wings." % [
			DefensiveScheme.to_label(home_defensive_scheme),
			"high-Passing (88)" if high_passing_wings else "normal-Passing (72)",
		]
	)
	matchup.tracked_away_player_id = iso_star_id
	return matchup


static func create_lockdown_vs_shot_creator_fixture(include_lockdown_trait: bool = true) -> CalibrationMatchup:
	var home_slot_override: Dictionary = {
		"playstyle": Playstyle.Style.TWO_WAY_GUARD,
		"attrs": {"perimeter_defense": 90, "defensive_iq": 86, "speed": 82},
	}
	if include_lockdown_trait:
		home_slot_override["traits"] = [Trait.Id.LOCKDOWN_DEFENDER]
	var home_overrides: Dictionary = {1: home_slot_override}
	var away_overrides: Dictionary = {
		1: {
			"playstyle": Playstyle.Style.PERIMETER_SHOOTER,
			"attrs": {"mid_range": 90, "ball_handling": 86, "three_point": 84, "offensive_iq": 82},
			"traits": [Trait.Id.SHOT_CREATOR],
		},
	}
	var home: Franchise = _build_uniform_franchise("lockdown-home", "Lockdown Wings", "LCK", 72, home_overrides)
	var away: Franchise = _build_uniform_franchise("creator-away", "Shot Creators", "SCR", 72, away_overrides)
	var defender_id: String = home.roster.players[1].id
	var shot_creator_id: String = away.roster.players[1].id
	home.gameplan.key_matchups = [
		Gameplan.KeyMatchupOverride.new(defender_id, shot_creator_id),
	]
	away.gameplan.go_to_scorer_ids = PackedStringArray([shot_creator_id])
	var matchup := CalibrationMatchup.new(
		"lockdown_vs_shot_creator" if include_lockdown_trait else "lockdown_vs_shot_creator_baseline",
		home,
		away,
		true,
		true,
		true,
		(
			"Lockdown Defender SG matched directly onto Shot Creator SG on neutral court."
			if include_lockdown_trait
			else "Non-Lockdown Defender SG matched directly onto Shot Creator SG on neutral court."
		)
	)
	matchup.tracked_away_player_id = shot_creator_id
	return matchup


static func create_fast_vs_slow_pace_fixture() -> CalibrationMatchup:
	var home_gp := Gameplan.new(
		OffensiveScheme.Scheme.BALANCED,
		DefensiveScheme.Scheme.BALANCED_MAN,
		Gameplan.PaceDial.FAST
	)
	var away_gp := Gameplan.new(
		OffensiveScheme.Scheme.BALANCED,
		DefensiveScheme.Scheme.BALANCED_MAN,
		Gameplan.PaceDial.SLOW
	)
	var home: Franchise = _build_uniform_franchise("fast-pace", "Tempo Runners", "FST", 72, {}, home_gp)
	var away: Franchise = _build_uniform_franchise("slow-pace", "Halfcourt Grinders", "SLW", 72, {}, away_gp)
	return CalibrationMatchup.new(
		"fast_vs_slow_pace",
		home,
		away,
		true,
		true,
		true,
		"Fast Pace vs Slow Pace dial on Mirror-72 Franchises."
	)


static func create_crash_glass_vs_get_back_fixture() -> CalibrationMatchup:
	var home_gp := Gameplan.new(
		OffensiveScheme.Scheme.BALANCED,
		DefensiveScheme.Scheme.BALANCED_MAN,
		Gameplan.PaceDial.NORMAL,
		Gameplan.OffensiveGlassDial.CRASH_GLASS
	)
	var away_gp := Gameplan.new(
		OffensiveScheme.Scheme.BALANCED,
		DefensiveScheme.Scheme.BALANCED_MAN,
		Gameplan.PaceDial.NORMAL,
		Gameplan.OffensiveGlassDial.GET_BACK
	)
	var home: Franchise = _build_uniform_franchise("crash-glass", "Board Crashers", "CRG", 72, {}, home_gp)
	var away: Franchise = _build_uniform_franchise("get-back", "Transition Wall", "GTB", 72, {}, away_gp)
	return CalibrationMatchup.new(
		"crash_glass_vs_get_back",
		home,
		away,
		true,
		true,
		true,
		"Crash Glass vs Get Back Offensive Glass dial on Mirror-72 Franchises."
	)


static func create_zero_sub_vs_nine_man_fixture() -> CalibrationMatchup:
	var home: Franchise = create_mirror_72_franchise("zero-sub", "Iron Five", "ZSB")
	var away: Franchise = create_mirror_72_franchise("nine-man", "Deep Rotation", "NIN")
	return CalibrationMatchup.new(
		"zero_sub_vs_nine_man",
		home,
		away,
		true,
		false,
		true,
		"Zero-Sub 48-min 5-man Lineup (home_auto_subs = false) vs 9-man Rotation on identical 72-OVR Franchises."
	)


static func create_ironman_endurance_fixture() -> CalibrationMatchup:
	var home_overrides: Dictionary = {}
	var away_overrides: Dictionary = {}
	for i in range(5):
		home_overrides[i] = {
			"attrs": {"stamina": 88, "durability": 86},
			"traits": [Trait.Id.IRONMAN],
		}
		away_overrides[i] = {
			"attrs": {"stamina": 88, "durability": 86},
		}
	var home: Franchise = _build_uniform_franchise("ironman-home", "Ironman Five", "IRN", 72, home_overrides)
	var away: Franchise = _build_uniform_franchise("standard-away", "Standard Five", "STD", 72, away_overrides)
	return CalibrationMatchup.new(
		"ironman_endurance",
		home,
		away,
		true,
		true,
		true,
		"Ironman-trait starters vs identical-Attribute non-Ironman starters on neutral court."
	)


static func create_day_to_day_play_hurt_fixture() -> CalibrationMatchup:
	var home_overrides: Dictionary = {
		0: {
			"base": 90,
			"playstyle": Playstyle.Style.SCORING_GUARD,
			"traits": [Trait.Id.SHARPSHOOTER, Trait.Id.CLUTCH],
			"injury_status": InjuryStatus.Status.DAY_TO_DAY,
			"play_hurt": true,
		},
	}
	var home: Franchise = _build_uniform_franchise("dtd-home", "Banged-Up Stars", "DTD", 72, home_overrides)
	var star_id: String = home.roster.players[0].id
	home.gameplan.go_to_scorer_ids = PackedStringArray([star_id])
	var away: Franchise = create_mirror_72_franchise("healthy-away", "Healthy Mirror", "HLT")
	var matchup := CalibrationMatchup.new(
		"day_to_day_play_hurt",
		home,
		away,
		true,
		true,
		true,
		"Day-to-Day play_hurt=true 90-OVR star + 72s vs healthy Mirror-72 on neutral court."
	)
	matchup.tracked_home_player_id = star_id
	return matchup


# ---------------------------------------------------------------------------
# Canonical League Helpers
# ---------------------------------------------------------------------------

static func _build_conference_tiers(rng: Xoshiro256PlusPlus) -> Array[String]:
	var result: Array[String] = []
	for _i in range(3):
		result.append(BenchmarkLeague.TIER_CONTENDER)
	for _i in range(7):
		result.append(BenchmarkLeague.TIER_PLAYOFF_BUBBLE)
	for _i in range(5):
		result.append(BenchmarkLeague.TIER_REBUILDING)
	for i in range(result.size() - 1, 0, -1):
		var j: int = rng.next_int_max(i + 1)
		var tmp: String = result[i]
		result[i] = result[j]
		result[j] = tmp
	return result


static func _build_tier_target_overalls(
	tier: String,
	has_rebuilding_star: bool,
	rng: Xoshiro256PlusPlus
) -> Array[int]:
	var targets: Array[int] = []
	match tier:
		BenchmarkLeague.TIER_CONTENDER:
			# 2 Stars (84-95), 4 Starters (72-82), 6 Bench (60-71), 2 Deep (55-59)
			targets = [
				clampi(90 + rng.next_int(-2, 4), 84, 95),
				clampi(86 + rng.next_int(-2, 3), 84, 95),
				clampi(78 + rng.next_int(-1, 2), 72, 82),
				clampi(76 + rng.next_int(-1, 2), 72, 82),
				clampi(75 + rng.next_int(-1, 2), 72, 82),
				clampi(73 + rng.next_int(-1, 2), 72, 82),
				clampi(70 + rng.next_int(-1, 2), 60, 71),
				clampi(68 + rng.next_int(-1, 2), 60, 71),
				clampi(67 + rng.next_int(-1, 2), 60, 71),
				clampi(65 + rng.next_int(-1, 2), 60, 71),
				clampi(63 + rng.next_int(-1, 2), 60, 71),
				clampi(61 + rng.next_int(-1, 2), 60, 71),
				clampi(58 + rng.next_int(-1, 2), 55, 59),
				clampi(56 + rng.next_int(-1, 2), 55, 59),
			]
		BenchmarkLeague.TIER_PLAYOFF_BUBBLE:
			# 1 Star (84-95), 5 Starters (72-82), 6 Bench (60-71), 2 Deep (55-59)
			targets = [
				clampi(86 + rng.next_int(-2, 4), 84, 95),
				clampi(77 + rng.next_int(-1, 2), 72, 82),
				clampi(75 + rng.next_int(-1, 2), 72, 82),
				clampi(74 + rng.next_int(-1, 2), 72, 82),
				clampi(73 + rng.next_int(-1, 2), 72, 82),
				clampi(72 + rng.next_int(0, 2), 72, 82),
				clampi(69 + rng.next_int(-1, 2), 60, 71),
				clampi(67 + rng.next_int(-1, 2), 60, 71),
				clampi(66 + rng.next_int(-1, 2), 60, 71),
				clampi(64 + rng.next_int(-1, 2), 60, 71),
				clampi(62 + rng.next_int(-1, 2), 60, 71),
				clampi(61 + rng.next_int(-1, 2), 60, 71),
				clampi(58 + rng.next_int(-1, 2), 55, 59),
				clampi(56 + rng.next_int(-1, 2), 55, 59),
			]
		_:
			# Rebuilding: 0 or 1 Star, 2 or 3 Starters, 9 Bench, 2 Deep
			if has_rebuilding_star:
				targets = [
					clampi(85 + rng.next_int(-1, 2), 84, 95),
					clampi(74 + rng.next_int(-1, 2), 72, 82),
					clampi(72 + rng.next_int(0, 2), 72, 82),
					clampi(69 + rng.next_int(-1, 2), 60, 71),
					clampi(68 + rng.next_int(-1, 2), 60, 71),
					clampi(67 + rng.next_int(-1, 2), 60, 71),
					clampi(66 + rng.next_int(-1, 2), 60, 71),
					clampi(65 + rng.next_int(-1, 2), 60, 71),
					clampi(64 + rng.next_int(-1, 2), 60, 71),
					clampi(63 + rng.next_int(-1, 2), 60, 71),
					clampi(62 + rng.next_int(-1, 2), 60, 71),
					clampi(61 + rng.next_int(-1, 2), 60, 71),
					clampi(58 + rng.next_int(-1, 2), 55, 59),
					clampi(56 + rng.next_int(-1, 2), 55, 59),
				]
			else:
				targets = [
					clampi(75 + rng.next_int(-1, 2), 72, 82),
					clampi(73 + rng.next_int(-1, 2), 72, 82),
					clampi(72 + rng.next_int(0, 2), 72, 82),
					clampi(69 + rng.next_int(-1, 2), 60, 71),
					clampi(68 + rng.next_int(-1, 2), 60, 71),
					clampi(67 + rng.next_int(-1, 2), 60, 71),
					clampi(66 + rng.next_int(-1, 2), 60, 71),
					clampi(65 + rng.next_int(-1, 2), 60, 71),
					clampi(64 + rng.next_int(-1, 2), 60, 71),
					clampi(63 + rng.next_int(-1, 2), 60, 71),
					clampi(62 + rng.next_int(-1, 2), 60, 71),
					clampi(61 + rng.next_int(-1, 2), 60, 71),
					clampi(58 + rng.next_int(-1, 2), 55, 59),
					clampi(56 + rng.next_int(-1, 2), 55, 59),
				]

	# Shuffle top 5 starter targets so Stars land across varied positions (PG..C)
	for i in range(4, 0, -1):
		var j: int = rng.next_int_max(i + 1)
		var tmp: int = targets[i]
		targets[i] = targets[j]
		targets[j] = tmp
	return targets


static func _generate_styled_player(
	pid: String,
	p_name: String,
	jersey: int,
	pos: PrimaryPosition.Position,
	style: Playstyle.Style,
	target_ovr: int,
	tier: String,
	rng: Xoshiro256PlusPlus
) -> Player:
	var def: Playstyle.Definition = Playstyle.get_definition(style)
	var raw: Dictionary = {}
	for key in PlayerAttributes.ALL_KEYS:
		var base_val: int = int(def.baseline_attributes[key])
		var jitter: int = rng.next_int(-3, 4)
		raw[key] = clampi(base_val + jitter, 35, 99)

	var attrs: PlayerAttributes = _scale_attributes_to_overall(raw, pos, target_ovr)
	var height: int = rng.next_int(def.min_height_inches, def.max_height_inches + 1)
	var weight: int = rng.next_int(def.min_weight_lbs, def.max_weight_lbs + 1)

	var age: int = 25
	if tier == BenchmarkLeague.TIER_CONTENDER:
		age = rng.next_int(24, 34)
	elif tier == BenchmarkLeague.TIER_REBUILDING:
		age = rng.next_int(19, 27)
	else:
		age = rng.next_int(21, 32)

	var secondaries: Array[PrimaryPosition.Position] = []
	if rng.chance(0.45):
		var candidates: Array[PrimaryPosition.Position] = []
		for p_cand in PrimaryPosition.all():
			if PrimaryPosition.are_adjacent(pos, p_cand):
				candidates.append(p_cand)
		if not candidates.is_empty():
			secondaries.append(candidates[rng.next_int_max(candidates.size())])

	var traits: Array[Trait.Id] = []
	if target_ovr >= 78:
		for t_id in def.affinity_traits:
			if traits.size() >= Trait.MAX_TRAITS_PER_PLAYER:
				break
			if Trait.meets_prerequisites(t_id, pos, attrs):
				traits.append(t_id)
		if traits.size() < Trait.MAX_TRAITS_PER_PLAYER and target_ovr >= 85:
			for bonus_t in [Trait.Id.CLUTCH, Trait.Id.IRONMAN]:
				if not traits.has(bonus_t) and Trait.meets_prerequisites(bonus_t, pos, attrs):
					traits.append(bonus_t)
					break

	return Player.new(pid, p_name, jersey, pos, attrs, height, weight, age, secondaries, style, traits)


static func _scale_attributes_to_overall(
	raw: Dictionary,
	pos: PrimaryPosition.Position,
	target_ovr: int
) -> PlayerAttributes:
	var d: Dictionary = raw.duplicate()
	var attrs: PlayerAttributes = PlayerAttributes.from_dict(d)
	for _iter in range(12):
		var current_ovr: int = PlayerAttributes.calculate_overall(pos, attrs)
		var diff: int = target_ovr - current_ovr
		if diff == 0:
			break
		var step: int = diff if absi(diff) > 1 else (1 if diff > 0 else -1)
		for key in PlayerAttributes.ALL_KEYS:
			d[key] = clampi(int(d[key]) + step, 30, 99)
		attrs = PlayerAttributes.from_dict(d)
	return attrs


static func _pick_best_positional_starters(roster: Roster) -> Lineup:
	var chosen := PackedStringArray()
	var used: Dictionary = {}
	for pos in PrimaryPosition.all():
		var best: Player = null
		for p in roster.players:
			if used.has(p.id) or p.primary_position != pos:
				continue
			if best == null or p.overall > best.overall:
				best = p
		if best != null:
			used[best.id] = true
			chosen.append(best.id)
	return Lineup.new(chosen)


static func _build_canonical_rotation(
	roster: Roster,
	starting_lineup: Lineup,
	use_ten_man: bool
) -> Rotation:
	if not use_ten_man:
		return Rotation.auto_generate(roster, starting_lineup)

	var starters: Array[Player] = []
	var bench: Array[Player] = []
	for p in roster.players:
		if starting_lineup.contains(p.id):
			starters.append(p)
		else:
			bench.append(p)

	starters.sort_custom(func(a: Player, b: Player) -> bool: return a.overall > b.overall if a.overall != b.overall else a.id < b.id)
	bench.sort_custom(func(a: Player, b: Player) -> bool: return a.overall > b.overall if a.overall != b.overall else a.id < b.id)

	var s_mins: Array[int] = [33, 32, 32, 31, 30] # 158
	var b_mins: Array[int] = [19, 18, 17, 15, 13] # 82 -> total 240
	var target_minutes: Dictionary = {}
	for i in range(starters.size()):
		target_minutes[starters[i].id] = s_mins[i]
	for i in range(mini(5, bench.size())):
		target_minutes[bench[i].id] = b_mins[i]

	var depth := PackedStringArray()
	for p in starters:
		depth.append(p.id)
	for p in bench:
		depth.append(p.id)

	return Rotation.new(starting_lineup, target_minutes, depth, Lineup.new(starting_lineup.player_ids), Rotation.FoulTroublePreset.STANDARD)


static func _build_roster_fit_gameplan(
	roster: Roster,
	starting_lineup: Lineup,
	franchise_index: int,
	rng: Xoshiro256PlusPlus
) -> Gameplan:
	var all_off: Array[OffensiveScheme.Scheme] = OffensiveScheme.all()
	var all_def: Array[DefensiveScheme.Scheme] = DefensiveScheme.all()

	var starters: Array[Player] = []
	var avg_3pt: float = 0.0
	var avg_inside: float = 0.0
	var avg_pass: float = 0.0
	var max_ovr: int = 0
	var top_scorer: Player = null
	for pid in starting_lineup.player_ids:
		var p: Player = roster.get_player(pid)
		starters.append(p)
		avg_3pt += float(p.attributes.three_point)
		avg_inside += float(p.attributes.inside_finishing)
		avg_pass += float(p.attributes.passing)
		if p.overall > max_ovr:
			max_ovr = p.overall
			top_scorer = p
	avg_3pt /= 5.0
	avg_inside /= 5.0
	avg_pass /= 5.0

	# Guarantee full scheme diversity across the first 6 franchises, then fit to roster profile
	var off_scheme: OffensiveScheme.Scheme
	var def_scheme: DefensiveScheme.Scheme
	if franchise_index < all_off.size():
		off_scheme = all_off[franchise_index]
		def_scheme = all_def[franchise_index]
	else:
		if max_ovr >= 88 and rng.chance(0.5):
			off_scheme = OffensiveScheme.Scheme.ISO_STAR
		elif avg_3pt >= avg_inside and avg_3pt >= 73.0:
			off_scheme = OffensiveScheme.Scheme.PACE_AND_SPACE
		elif avg_inside >= avg_3pt + 3.0:
			off_scheme = OffensiveScheme.Scheme.PAINT_POST
		elif avg_pass >= 72.0:
			off_scheme = OffensiveScheme.Scheme.MOTION if rng.chance(0.5) else OffensiveScheme.Scheme.PICK_AND_ROLL
		else:
			off_scheme = all_off[rng.next_int_max(all_off.size())]
		def_scheme = all_def[rng.next_int_max(all_def.size())]

	var pace_roll: int = rng.next_int_max(3)
	var pace: Gameplan.PaceDial = pace_roll as Gameplan.PaceDial
	var glass_roll: int = rng.next_int_max(3)
	var glass: Gameplan.OffensiveGlassDial = glass_roll as Gameplan.OffensiveGlassDial
	var press_roll: int = rng.next_int_max(3)
	var pressure: Gameplan.DefensivePressureDial = press_roll as Gameplan.DefensivePressureDial

	var go_to := PackedStringArray()
	if top_scorer != null:
		go_to.append(top_scorer.id)

	return Gameplan.new(off_scheme, def_scheme, pace, glass, pressure, go_to)


static func _calibrate_mean_rotation_overall(league: BenchmarkLeague) -> void:
	# Nudge rotation players by +/-1 within their existing Overall band if needed
	# so the league-wide mean rotation Overall is strictly within 72.0 +/- 0.15.
	for _pass in range(25):
		var mean_ovr: float = league.compute_mean_rotation_overall()
		if mean_ovr >= 71.85 and mean_ovr <= 72.15:
			return
		var direction: int = 1 if mean_ovr < 72.0 else -1
		var changed: bool = false
		for f in league.franchises:
			for p in f.roster.players:
				if f.rotation.get_target_minutes(p.id) <= 0:
					continue
				var ovr: int = p.overall
				var target: int = ovr + direction
				# Preserve existing Overall band strictly
				var same_band: bool = (
					(ovr >= 84 and ovr <= 95 and target >= 84 and target <= 95)
					or (ovr >= 72 and ovr <= 82 and target >= 72 and target <= 82)
					or (ovr >= 60 and ovr <= 71 and target >= 60 and target <= 71)
				)
				if not same_band:
					continue
				p.attributes = _scale_attributes_to_overall(p.attributes.to_dict(), p.primary_position, target)
				changed = true
				var updated_mean: float = league.compute_mean_rotation_overall()
				if updated_mean >= 71.85 and updated_mean <= 72.15:
					return
		if not changed:
			return


static func _pick_unique_jersey(used: Dictionary, rng: Xoshiro256PlusPlus) -> int:
	for _attempt in range(200):
		var num: int = rng.next_int_max(100)
		if not used.has(num):
			used[num] = true
			return num
	for num in range(100):
		if not used.has(num):
			used[num] = true
			return num
	return 0


# ---------------------------------------------------------------------------
# Micro-Fixture Helpers
# ---------------------------------------------------------------------------

static func _build_uniform_franchise(
	franchise_id: String,
	franchise_name: String,
	abbreviation: String,
	base_rating: int,
	slot_overrides: Dictionary = {},
	gameplan: Gameplan = null,
	name_offset: int = 0
) -> Franchise:
	var players: Array[Player] = []
	var starters := PackedStringArray()

	for i in range(MICRO_ROSTER_POSITIONS.size()):
		var pos: PrimaryPosition.Position = MICRO_ROSTER_POSITIONS[i]
		var ov: Dictionary = slot_overrides.get(i, {})
		var slot_base: int = int(ov.get("base", base_rating))
		var attr_dict: Dictionary = {}
		for key in PlayerAttributes.ALL_KEYS:
			attr_dict[key] = slot_base
		var custom_attrs: Dictionary = ov.get("attrs", {})
		for k in custom_attrs.keys():
			attr_dict[k] = int(custom_attrs[k])
		var attrs: PlayerAttributes = PlayerAttributes.from_dict(attr_dict)

		var style: int = int(ov.get("playstyle", -1))
		var traits_typed: Array[Trait.Id] = []
		if ov.has("traits"):
			for t_val in ov["traits"]:
				traits_typed.append(t_val as Trait.Id)
		var inj_status: InjuryStatus.Status = ov.get("injury_status", InjuryStatus.Status.HEALTHY) as InjuryStatus.Status
		var play_hurt: bool = bool(ov.get("play_hurt", false))

		var pid: String = "%s-p%02d" % [franchise_id, i + 1]
		var name_idx: int = (name_offset + i) % FIRST_NAMES.size()
		var p_name: String = "%s %s" % [FIRST_NAMES[name_idx], LAST_NAMES[name_idx % LAST_NAMES.size()]]
		players.append(Player.new(
			pid,
			p_name,
			i + 1,
			pos,
			attrs,
			-1,
			-1,
			Player.DEFAULT_AGE,
			[],
			style,
			traits_typed,
			inj_status,
			play_hurt
		))
		if i < Lineup.REQUIRED_SIZE:
			starters.append(pid)

	var roster := Roster.new(players)
	var lineup := Lineup.new(starters)
	var rot: Rotation = Rotation.auto_generate(roster, lineup)
	var gp: Gameplan = gameplan.clone() if gameplan != null else Gameplan.default_gameplan()
	return Franchise.new(franchise_id, franchise_name, abbreviation, roster, lineup, gp, rot)
