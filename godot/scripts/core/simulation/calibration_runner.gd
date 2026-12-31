class_name CalibrationRunner
extends RefCounted

const DEFAULT_MIRROR_MATCHES: int = 100
const DEFAULT_TACTICS_MATCHES: int = 100
const VALID_CALIBRATE_MODES: Array[String] = ["mirror", "season", "deep", "tactics"]
const VALID_SWEEP_MODES: Array[String] = ["mirror", "season", "tactics"]
const MAX_SWEEP_STEPS: int = 100000
const MOREY_PYTHAGOREAN_EXPONENT: float = 13.91
const REGULATION_SECONDS: float = 2880.0
const OVERTIME_SECONDS: float = 300.0


class CalibrationRequest extends RefCounted:
	var mode: String = "mirror"
	var seasons: int = 1
	var matches: int = 0
	var seed_value: int = 1
	var tuning: SimulationTuningConfig = null

	static func make(
		p_mode: String = "mirror",
		p_tuning: SimulationTuningConfig = null,
		p_seasons: int = 1,
		p_seed_value: int = 1,
		p_matches: int = 0
	) -> CalibrationRequest:
		var req := CalibrationRequest.new()
		req.mode = p_mode
		req.tuning = p_tuning
		req.seasons = p_seasons
		req.seed_value = p_seed_value
		req.matches = p_matches
		return req


class SweepRequest extends RefCounted:
	var mode: String = "mirror"
	var seasons: int = 1
	var matches: int = 0
	var seed_value: int = 1
	var param1: String = ""
	var from1: float = 0.0
	var to1: float = 0.0
	var step1: float = 0.0
	var has_param2: bool = false
	var param2: String = ""
	var from2: float = 0.0
	var to2: float = 0.0
	var step2: float = 0.0


class SmokeResult extends RefCounted:
	var matches: int = 0
	var start_seed: int = 1
	var total_points: int = 0
	var total_possessions: int = 0
	var overtime_matches: int = 0
	var total_fga: int = 0
	var total_fgm: int = 0
	var total_3pa: int = 0
	var total_3pm: int = 0
	var failures: int = 0
	var elapsed_ms: float = 0.0

	func is_passed() -> bool:
		return failures == 0


class _AggregateAccumulator extends RefCounted:
	var matches: int = 0
	var total_points: int = 0
	var total_possessions: int = 0
	var total_match_seconds: float = 0.0
	var total_fga: int = 0
	var total_fgm: int = 0
	var total_tpa: int = 0
	var total_tpm: int = 0
	var total_fta: int = 0
	var total_ftm: int = 0
	var total_orb: int = 0
	var total_drb: int = 0
	var total_ast: int = 0
	var total_stl: int = 0
	var total_blk: int = 0
	var total_tov: int = 0
	var total_pf: int = 0
	var home_wins: int = 0
	var overtime_matches: int = 0
	var total_lead_changes: int = 0
	var total_ties: int = 0

	var q1_margins: Array[float] = []
	var half_margins: Array[float] = []
	var q3_margins: Array[float] = []
	var q4_2m_margins: Array[float] = []

	var q4_trail10_fga: int = 0
	var q4_trail10_fgm: int = 0
	var q4_trail10_tpm: int = 0
	var q4_lead10_fga: int = 0
	var q4_lead10_fgm: int = 0
	var q4_lead10_tpm: int = 0
	var q4_trail_fga: int = 0
	var q4_trail_fgm: int = 0
	var q4_trail_tpm: int = 0
	var q4_lead_fga: int = 0
	var q4_lead_fgm: int = 0
	var q4_lead_tpm: int = 0

	func record_possession(res: PossessionResult) -> void:
		var is_possession_end: bool = (
			res.period_ended
			or (not res.offensive_rebound_retained_possession and res.outcome != PossessionResult.Outcome.NON_SHOOTING_FOUL)
		)
		if is_possession_end:
			total_possessions += 1
		if res.period_before != 4:
			return
		var is_fg_attempt: bool = (
			res.outcome == PossessionResult.Outcome.MADE_TWO_POINT
			or res.outcome == PossessionResult.Outcome.MISSED_TWO_POINT
			or res.outcome == PossessionResult.Outcome.MADE_THREE_POINT
			or res.outcome == PossessionResult.Outcome.MISSED_THREE_POINT
		)
		if not is_fg_attempt:
			return
		var is_make: bool = (
			res.outcome == PossessionResult.Outcome.MADE_TWO_POINT
			or res.outcome == PossessionResult.Outcome.MADE_THREE_POINT
		)
		var is_three_make: bool = (res.outcome == PossessionResult.Outcome.MADE_THREE_POINT)
		var off_after: int = res.home_score if res.offense_side == FranchiseSide.Side.HOME else res.away_score
		var def_after: int = res.away_score if res.offense_side == FranchiseSide.Side.HOME else res.home_score
		var margin_before: int = (off_after - res.points_scored) - def_after

		if margin_before <= -10:
			q4_trail10_fga += 1
			if is_make:
				q4_trail10_fgm += 1
			if is_three_make:
				q4_trail10_tpm += 1
		elif margin_before >= 10:
			q4_lead10_fga += 1
			if is_make:
				q4_lead10_fgm += 1
			if is_three_make:
				q4_lead10_tpm += 1

		if margin_before < 0:
			q4_trail_fga += 1
			if is_make:
				q4_trail_fgm += 1
			if is_three_make:
				q4_trail_tpm += 1
		elif margin_before > 0:
			q4_lead_fga += 1
			if is_make:
				q4_lead_fgm += 1
			if is_three_make:
				q4_lead_tpm += 1

	func record_match_end(state: MatchState) -> void:
		var box: MatchBoxScore = state.box_score
		var h: FranchiseBoxScore = box.home
		var a: FranchiseBoxScore = box.away

		matches += 1
		total_points += h.points + a.points
		total_match_seconds += REGULATION_SECONDS + float(box.overtime_count) * OVERTIME_SECONDS
		total_fga += h.field_goals_attempted + a.field_goals_attempted
		total_fgm += h.field_goals_made + a.field_goals_made
		total_tpa += h.three_pointers_attempted + a.three_pointers_attempted
		total_tpm += h.three_pointers_made + a.three_pointers_made
		total_fta += h.free_throws_attempted + a.free_throws_attempted
		total_ftm += h.free_throws_made + a.free_throws_made
		total_orb += h.offensive_rebounds + a.offensive_rebounds
		total_drb += h.defensive_rebounds + a.defensive_rebounds
		total_ast += h.assists + a.assists
		total_stl += h.steals + a.steals
		total_blk += h.blocks + a.blocks
		total_tov += h.turnovers + a.turnovers
		total_pf += h.personal_fouls + a.personal_fouls

		if h.points > a.points:
			home_wins += 1
		if box.overtime_count > 0:
			overtime_matches += 1

		total_lead_changes += state.lead_changes
		total_ties += state.ties

		q1_margins.append(float(state.quarter_margins.get("Q1", 0)))
		half_margins.append(float(state.quarter_margins.get("Halftime", 0)))
		q3_margins.append(float(state.quarter_margins.get("Q3", 0)))
		q4_2m_margins.append(float(state.quarter_margins.get("Q4 2:00", 0)))

	func compute_q4_rubber_banding_efg_gap() -> float:
		var t_fga: int = q4_trail10_fga
		var t_fgm: int = q4_trail10_fgm
		var t_tpm: int = q4_trail10_tpm
		var l_fga: int = q4_lead10_fga
		var l_fgm: int = q4_lead10_fgm
		var l_tpm: int = q4_lead10_tpm
		if t_fga == 0 or l_fga == 0:
			t_fga = q4_trail_fga
			t_fgm = q4_trail_fgm
			t_tpm = q4_trail_tpm
			l_fga = q4_lead_fga
			l_fgm = q4_lead_fgm
			l_tpm = q4_lead_tpm
		if t_fga == 0 or l_fga == 0:
			return 0.0
		var trail_efg: float = 100.0 * (float(t_fgm) + 0.5 * float(t_tpm)) / float(t_fga)
		var lead_efg: float = 100.0 * (float(l_fgm) + 0.5 * float(l_tpm)) / float(l_fga)
		return absf(trail_efg - lead_efg)


class _FixtureBatchResult extends RefCounted:
	var matches: int = 0
	var home_wins: int = 0
	var home_points: int = 0
	var away_points: int = 0
	var home_fga: int = 0
	var home_fgm: int = 0
	var home_tpa: int = 0
	var home_tpm: int = 0
	var home_fta: int = 0
	var home_tov: int = 0
	var home_orb: int = 0
	var home_drb: int = 0
	var away_fga: int = 0
	var away_fgm: int = 0
	var away_tpa: int = 0
	var away_tpm: int = 0
	var away_fta: int = 0
	var away_tov: int = 0
	var away_orb: int = 0
	var away_drb: int = 0
	var home_at_rim_fga: int = 0
	var away_at_rim_fga: int = 0
	var away_live_ball_tov: int = 0
	var away_open_corner3_fga: int = 0
	var home_transition_points: int = 0
	var away_transition_points: int = 0
	var home_possessions: int = 0
	var away_possessions: int = 0
	var home_elapsed_seconds: int = 0
	var away_elapsed_seconds: int = 0
	var home_starter_energy_sum: float = 0.0
	var home_starter_energy_samples: int = 0
	var away_starter_energy_sum: float = 0.0
	var away_starter_energy_samples: int = 0

	# Tracked player (optional, e.g. #1 scorer on home or away)
	var tracked_home_fga: int = 0
	var tracked_home_fgm: int = 0
	var tracked_away_fga: int = 0
	var tracked_away_fgm: int = 0
	var tracked_away_tpm: int = 0
	var tracked_away_fta: int = 0
	var tracked_away_tov: int = 0
	var tracked_away_seconds: int = 0
	var away_total_player_seconds: int = 0

	func record_possession(res: PossessionResult) -> void:
		var is_home_off: bool = (res.offense_side == FranchiseSide.Side.HOME)
		var is_possession_end: bool = (
			res.period_ended
			or (not res.offensive_rebound_retained_possession and res.outcome != PossessionResult.Outcome.NON_SHOOTING_FOUL)
		)
		var is_fg_attempt: bool = (
			res.outcome == PossessionResult.Outcome.MADE_TWO_POINT
			or res.outcome == PossessionResult.Outcome.MISSED_TWO_POINT
			or res.outcome == PossessionResult.Outcome.MADE_THREE_POINT
			or res.outcome == PossessionResult.Outcome.MISSED_THREE_POINT
		)

		if is_home_off:
			if is_possession_end:
				home_possessions += 1
			home_elapsed_seconds += res.clock_elapsed_seconds
			if res.shot_clock_phase == ShotClockPhase.Phase.TRANSITION:
				home_transition_points += res.points_scored
			if is_fg_attempt and res.has_shot_zone and res.shot_zone == ShotZone.Zone.AT_RIM:
				home_at_rim_fga += 1
		else:
			if is_possession_end:
				away_possessions += 1
			away_elapsed_seconds += res.clock_elapsed_seconds
			if res.shot_clock_phase == ShotClockPhase.Phase.TRANSITION:
				away_transition_points += res.points_scored
			if is_fg_attempt and res.has_shot_zone:
				if res.shot_zone == ShotZone.Zone.AT_RIM:
					away_at_rim_fga += 1
				elif res.shot_zone == ShotZone.Zone.CORNER_3 and res.has_shot_quality and ShotQuality.is_open(res.shot_quality):
					away_open_corner3_fga += 1
			if res.outcome == PossessionResult.Outcome.TURNOVER and not res.stealer_player_id.is_empty():
				away_live_ball_tov += 1

	func home_win_pct() -> float:
		return (100.0 * float(home_wins) / float(matches)) if matches > 0 else 0.0

	func home_net_ppg() -> float:
		return (float(home_points - away_points) / float(matches)) if matches > 0 else 0.0

	func away_net_ppg() -> float:
		return -home_net_ppg()

	func home_tpar_pct() -> float:
		return (100.0 * float(home_tpa) / float(home_fga)) if home_fga > 0 else 0.0

	func home_at_rim_share_pct() -> float:
		return (100.0 * float(home_at_rim_fga) / float(home_fga)) if home_fga > 0 else 0.0

	func away_live_tov_pct() -> float:
		var denom: float = float(away_fga) + 0.44 * float(away_fta) + float(away_tov)
		return (100.0 * float(away_live_ball_tov) / denom) if denom > 0.0 else 0.0

	func away_open_corner3_pct() -> float:
		return (100.0 * float(away_open_corner3_fga) / float(away_fga)) if away_fga > 0 else 0.0

	func home_orb_pct() -> float:
		var denom: int = home_orb + away_drb
		return (100.0 * float(home_orb) / float(denom)) if denom > 0 else 0.0

	func away_orb_pct() -> float:
		var denom: int = away_orb + home_drb
		return (100.0 * float(away_orb) / float(denom)) if denom > 0 else 0.0

	func home_transition_ppg() -> float:
		return (float(home_transition_points) / float(matches)) if matches > 0 else 0.0

	func away_transition_ppg() -> float:
		return (float(away_transition_points) / float(matches)) if matches > 0 else 0.0

	func home_implied_pace_48() -> float:
		if home_possessions <= 0 or home_elapsed_seconds <= 0:
			return 0.0
		var avg_sec: float = float(home_elapsed_seconds) / float(home_possessions)
		return (REGULATION_SECONDS * 0.5) / avg_sec

	func away_implied_pace_48() -> float:
		if away_possessions <= 0 or away_elapsed_seconds <= 0:
			return 0.0
		var avg_sec: float = float(away_elapsed_seconds) / float(away_possessions)
		return (REGULATION_SECONDS * 0.5) / avg_sec

	func home_starter_avg_energy() -> float:
		return (home_starter_energy_sum / float(home_starter_energy_samples)) if home_starter_energy_samples > 0 else 0.0

	func away_starter_avg_energy() -> float:
		return (away_starter_energy_sum / float(away_starter_energy_samples)) if away_starter_energy_samples > 0 else 0.0

	func tracked_home_fg_pct() -> float:
		return (100.0 * float(tracked_home_fgm) / float(tracked_home_fga)) if tracked_home_fga > 0 else 0.0

	func tracked_away_efg_pct() -> float:
		return (100.0 * (float(tracked_away_fgm) + 0.5 * float(tracked_away_tpm)) / float(tracked_away_fga)) if tracked_away_fga > 0 else 0.0

	func tracked_away_usage_pct() -> float:
		var team_denom: float = float(away_fga) + 0.44 * float(away_fta) + float(away_tov)
		if tracked_away_seconds <= 0 or away_total_player_seconds <= 0 or team_denom <= 0.0:
			return 0.0
		var player_used: float = float(tracked_away_fga) + 0.44 * float(tracked_away_fta) + float(tracked_away_tov)
		var team_slot_seconds: float = float(away_total_player_seconds) / 5.0
		return 100.0 * (player_used * team_slot_seconds) / (float(tracked_away_seconds) * team_denom)


static func validate_calibrate_mode(mode: String) -> String:
	if VALID_CALIBRATE_MODES.has(mode):
		return ""
	return "Invalid --mode '%s' (expected: %s)" % [mode, ", ".join(VALID_CALIBRATE_MODES)]


static func validate_sweep_mode(mode: String) -> String:
	if VALID_SWEEP_MODES.has(mode):
		return ""
	return "Invalid sweep --mode '%s' (expected: %s)" % [mode, ", ".join(VALID_SWEEP_MODES)]


static func validate_sweep_request(request: SweepRequest, tuning: SimulationTuningConfig = null) -> String:
	if request == null:
		return "SweepRequest cannot be null"
	var mode_error: String = validate_sweep_mode(request.mode)
	if not mode_error.is_empty():
		return mode_error
	var axis1_error: String = _validate_sweep_axis("", request.param1, request.from1, request.to1, request.step1, tuning)
	if not axis1_error.is_empty():
		return axis1_error
	if request.has_param2:
		return _validate_sweep_axis("2", request.param2, request.from2, request.to2, request.step2, tuning)
	return ""


static func _validate_sweep_axis(
	suffix: String,
	param: String,
	from_val: float,
	to_val: float,
	step_val: float,
	tuning: SimulationTuningConfig
) -> String:
	if param.is_empty():
		if suffix.is_empty():
			return "sweep requires --param <Key>"
		return "2D sweep requires all of --param2, --from2, --to2, and --step2"
	if tuning != null and not tuning.has_key(param):
		return "Unknown SimulationTuningConfig key: '%s'" % param
	if step_val <= 0.0:
		return "--step%s must be > 0 (got %s)" % [suffix, str(step_val)]
	if from_val > to_val:
		return "--from%s (%s) cannot be greater than --to%s (%s)" % [suffix, str(from_val), suffix, str(to_val)]
	return ""


static func build_sweep_values(from_val: float, to_val: float, step_val: float) -> Array[float]:
	var values: Array[float] = []
	if step_val <= 0.0 or from_val > to_val:
		return values
	var eps: float = maxf(1e-9, absf(step_val) * 1e-6)
	var idx: int = 0
	while idx < MAX_SWEEP_STEPS:
		var val: float = from_val + float(idx) * step_val
		if val > to_val + eps:
			break
		if val > to_val:
			val = to_val
		values.append(val)
		idx += 1
	return values


static func run_smoke(matches: int = 50, start_seed: int = 1) -> SmokeResult:
	var config := MatchConfig.default_config()
	var result := SmokeResult.new()
	result.matches = matches
	result.start_seed = start_seed

	var start_usec: int = Time.get_ticks_usec()
	for offset in range(matches):
		var seed_value: int = start_seed + offset
		var matchup: Dictionary = ExhibitionFactory.create_mirror_72_matchup()
		var final_match: MatchState = _simulate_match(
			config,
			matchup["home"] as Franchise,
			matchup["away"] as Franchise,
			seed_value,
			false
		)
		var box: MatchBoxScore = final_match.box_score

		if box.home.points == box.away.points:
			push_error("Seed %d ended in a tie!" % seed_value)
			result.failures += 1
		if box.overtime_count > 0:
			result.overtime_matches += 1

		result.total_points += box.home.points + box.away.points
		result.total_possessions += final_match.possession_count
		result.total_fga += box.home.field_goals_attempted + box.away.field_goals_attempted
		result.total_fgm += box.home.field_goals_made + box.away.field_goals_made
		result.total_3pa += box.home.three_pointers_attempted + box.away.three_pointers_attempted
		result.total_3pm += box.home.three_pointers_made + box.away.three_pointers_made

	result.elapsed_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
	return result


static func run_calibrate(request: CalibrationRequest) -> CalibrationReport:
	var start_usec: int = Time.get_ticks_usec()
	var effective_mode: String = request.mode if request != null else ""
	var effective_tuning: SimulationTuningConfig = (
		request.tuning if (request != null and request.tuning != null) else SimulationTuningConfig.default_config()
	)
	var effective_seasons: int = maxi(1, request.seasons) if request != null else 1
	var seed_value: int = request.seed_value if request != null else 1
	var matches_override: int = request.matches if request != null else 0

	var report := CalibrationReport.new()
	report.mode = effective_mode
	report.seed_value = seed_value
	report.seasons = effective_seasons

	var mode_error: String = validate_calibrate_mode(effective_mode)
	if not mode_error.is_empty():
		push_error(mode_error)
		report.metadata["error"] = mode_error
		report.elapsed_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
		return report

	match effective_mode:
		"mirror":
			_run_mirror_mode(report, effective_tuning, seed_value, matches_override)
		"season":
			_run_season_mode(report, effective_tuning, effective_seasons, seed_value, matches_override)
		"tactics":
			_run_tactics_mode(report, effective_tuning, seed_value, matches_override)
		"deep":
			_run_season_mode(report, effective_tuning, effective_seasons, seed_value, matches_override)
			_run_tactics_mode(report, effective_tuning, seed_value + 100000, matches_override)

	report.elapsed_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
	return report


static func run_sweep(
	request: SweepRequest,
	base_tuning: SimulationTuningConfig = null
) -> CalibrationReport.SweepReport:
	var start_usec: int = Time.get_ticks_usec()
	var effective_base: SimulationTuningConfig = base_tuning if base_tuning != null else SimulationTuningConfig.default_config()

	var sweep := CalibrationReport.SweepReport.new()
	if request != null:
		sweep.mode = request.mode
		sweep.seed_value = request.seed_value
		sweep.seasons = request.seasons
		sweep.param1_key = request.param1
		sweep.param2_key = request.param2 if request.has_param2 else ""

	var validation_error: String = validate_sweep_request(request, effective_base)
	if not validation_error.is_empty():
		sweep.metadata["error"] = validation_error
		sweep.elapsed_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
		return sweep

	var values1: Array[float] = build_sweep_values(request.from1, request.to1, request.step1)
	var values2: Array[float] = []
	if request.has_param2:
		values2 = build_sweep_values(request.from2, request.to2, request.step2)

	if request.has_param2:
		for v1 in values1:
			for v2 in values2:
				var overrides: Dictionary = {request.param1: v1, request.param2: v2}
				var point_tuning: SimulationTuningConfig = effective_base.with_overrides(overrides)
				var cal_report: CalibrationReport = run_calibrate(
					CalibrationRequest.make(request.mode, point_tuning, request.seasons, request.seed_value, request.matches)
				)
				sweep.points.append(_build_sweep_point(cal_report, v1, true, v2))
	else:
		for v1 in values1:
			var overrides: Dictionary = {request.param1: v1}
			var point_tuning: SimulationTuningConfig = effective_base.with_overrides(overrides)
			var cal_report: CalibrationReport = run_calibrate(
				CalibrationRequest.make(request.mode, point_tuning, request.seasons, request.seed_value, request.matches)
			)
			sweep.points.append(_build_sweep_point(cal_report, v1, false, 0.0))

	sweep.elapsed_ms = float(Time.get_ticks_usec() - start_usec) / 1000.0
	return sweep


# ---------------------------------------------------------------------------
# Mode Runners
# ---------------------------------------------------------------------------

static func _run_mirror_mode(
	report: CalibrationReport,
	tuning: SimulationTuningConfig,
	seed_value: int,
	matches_override: int
) -> void:
	var match_count: int = matches_override if matches_override > 0 else DEFAULT_MIRROR_MATCHES
	var fixture: Dictionary = BenchmarkLeagueFactory.create_mirror_72_fixture()
	var home: Franchise = fixture["home"] as Franchise
	var away: Franchise = fixture["away"] as Franchise
	var config := MatchConfig.with_tuning(tuning)
	config.neutral_site = false

	var agg := _AggregateAccumulator.new()
	for i in range(match_count):
		var final_state: MatchState = _simulate_match(
			config,
			home,
			away,
			seed_value + i,
			true,
			true,
			true,
			agg.record_possession
		)
		agg.record_match_end(final_state)

	report.matches_simulated += agg.matches
	_append_tier_a_checks(report, agg)
	_append_tier_c_checks(report, agg)


static func _run_season_mode(
	report: CalibrationReport,
	tuning: SimulationTuningConfig,
	seasons: int,
	seed_value: int,
	matches_override: int
) -> void:
	var agg := _AggregateAccumulator.new()
	var abs_margins: Array[float] = []
	var signed_margins: Array[float] = []
	var blowouts_20_plus: int = 0
	var clutch_5_or_less: int = 0
	var total_50_plus_games: int = 0
	var total_40_plus_games: int = 0

	var season_scoring_leaders: Array[float] = []
	var season_scoring_usages: Array[float] = []
	var season_rebound_leaders: Array[float] = []
	var season_assist_leaders: Array[float] = []
	var season_top_wins: Array[float] = []
	var season_bottom_wins: Array[float] = []
	var season_win_std_devs: Array[float] = []
	var season_pyth_rmsds: Array[float] = []

	var starter_seconds_sum: float = 0.0
	var starter_games_sum: int = 0
	var bench_seconds_sum: float = 0.0
	var bench_games_sum: int = 0

	for s_idx in range(seasons):
		var season_seed: int = seed_value + s_idx * 10000
		var league: BenchmarkLeague = BenchmarkLeagueFactory.create_canonical_league(season_seed)
		var schedule: Array[CalibrationScheduleBuilder.ScheduledMatch] = BenchmarkLeagueFactory.create_calibration_schedule(league, season_seed + 1)
		var limit: int = mini(schedule.size(), matches_override) if matches_override > 0 else schedule.size()

		# Per-season franchise and player accumulators
		var team_wins: Dictionary = {}
		var team_games: Dictionary = {}
		var team_pf: Dictionary = {}
		var team_pa: Dictionary = {}
		var team_fga: Dictionary = {}
		var team_fta: Dictionary = {}
		var team_tov: Dictionary = {}
		var team_seconds: Dictionary = {}
		var starter_ids_by_team: Dictionary = {}
		var bench_rot_ids_by_team: Dictionary = {}

		var player_team: Dictionary = {}
		var player_games: Dictionary = {}
		var player_points: Dictionary = {}
		var player_rebounds: Dictionary = {}
		var player_assists: Dictionary = {}
		var player_fga: Dictionary = {}
		var player_fta: Dictionary = {}
		var player_tov: Dictionary = {}
		var player_seconds: Dictionary = {}

		for f in league.franchises:
			team_wins[f.id] = 0
			team_games[f.id] = 0
			team_pf[f.id] = 0.0
			team_pa[f.id] = 0.0
			team_fga[f.id] = 0
			team_fta[f.id] = 0
			team_tov[f.id] = 0
			team_seconds[f.id] = 0
			var s_set: Dictionary = {}
			for pid in f.starting_lineup.player_ids:
				s_set[pid] = true
			starter_ids_by_team[f.id] = s_set
			var b_set: Dictionary = {}
			for p in f.roster.players:
				player_team[p.id] = f.id
				player_games[p.id] = 0
				player_points[p.id] = 0
				player_rebounds[p.id] = 0
				player_assists[p.id] = 0
				player_fga[p.id] = 0
				player_fta[p.id] = 0
				player_tov[p.id] = 0
				player_seconds[p.id] = 0
				if not s_set.has(p.id) and f.rotation != null and f.rotation.get_target_minutes(p.id) > 0:
					b_set[p.id] = true
			bench_rot_ids_by_team[f.id] = b_set

		for m_idx in range(limit):
			var sched: CalibrationScheduleBuilder.ScheduledMatch = schedule[m_idx]
			var home: Franchise = league.get_franchise_by_id(sched.home_franchise_id)
			var away: Franchise = league.get_franchise_by_id(sched.away_franchise_id)
			var cfg := MatchConfig.with_tuning(tuning)
			cfg.home_is_back_to_back = sched.home_is_back_to_back
			cfg.away_is_back_to_back = sched.away_is_back_to_back
			cfg.neutral_site = false

			var final_state: MatchState = _simulate_match(
				cfg,
				home,
				away,
				season_seed + 100 + m_idx,
				true,
				true,
				true,
				agg.record_possession
			)
			agg.record_match_end(final_state)

			var box: MatchBoxScore = final_state.box_score
			var h_box: FranchiseBoxScore = box.home
			var a_box: FranchiseBoxScore = box.away
			var signed_margin: int = h_box.points - a_box.points
			var abs_margin: int = absi(signed_margin)
			signed_margins.append(float(signed_margin))
			abs_margins.append(float(abs_margin))
			if abs_margin >= 20:
				blowouts_20_plus += 1
			if abs_margin <= 5:
				clutch_5_or_less += 1

			# Update franchise totals
			team_games[home.id] = int(team_games[home.id]) + 1
			team_games[away.id] = int(team_games[away.id]) + 1
			if h_box.points > a_box.points:
				team_wins[home.id] = int(team_wins[home.id]) + 1
			else:
				team_wins[away.id] = int(team_wins[away.id]) + 1
			team_pf[home.id] = float(team_pf[home.id]) + float(h_box.points)
			team_pa[home.id] = float(team_pa[home.id]) + float(a_box.points)
			team_pf[away.id] = float(team_pf[away.id]) + float(a_box.points)
			team_pa[away.id] = float(team_pa[away.id]) + float(h_box.points)
			team_fga[home.id] = int(team_fga[home.id]) + h_box.field_goals_attempted
			team_fta[home.id] = int(team_fta[home.id]) + h_box.free_throws_attempted
			team_tov[home.id] = int(team_tov[home.id]) + h_box.turnovers
			team_seconds[home.id] = int(team_seconds[home.id]) + h_box.total_seconds_played
			team_fga[away.id] = int(team_fga[away.id]) + a_box.field_goals_attempted
			team_fta[away.id] = int(team_fta[away.id]) + a_box.free_throws_attempted
			team_tov[away.id] = int(team_tov[away.id]) + a_box.turnovers
			team_seconds[away.id] = int(team_seconds[away.id]) + a_box.total_seconds_played

			# Update player totals
			for side_box in [h_box, a_box]:
				var fid: String = side_box.franchise_id
				var s_set: Dictionary = starter_ids_by_team[fid]
				var b_set: Dictionary = bench_rot_ids_by_team[fid]
				for p_box in side_box.players:
					if p_box.seconds_played <= 0:
						continue
					var pid: String = p_box.player_id
					var pts: int = p_box.points
					if pts >= 50:
						total_50_plus_games += 1
					if pts >= 40:
						total_40_plus_games += 1
					player_games[pid] = int(player_games[pid]) + 1
					player_points[pid] = int(player_points[pid]) + pts
					player_rebounds[pid] = int(player_rebounds[pid]) + p_box.total_rebounds
					player_assists[pid] = int(player_assists[pid]) + p_box.assists
					player_fga[pid] = int(player_fga[pid]) + p_box.field_goals_attempted
					player_fta[pid] = int(player_fta[pid]) + p_box.free_throws_attempted
					player_tov[pid] = int(player_tov[pid]) + p_box.turnovers
					player_seconds[pid] = int(player_seconds[pid]) + p_box.seconds_played

					if s_set.has(pid):
						starter_seconds_sum += float(p_box.seconds_played)
						starter_games_sum += 1
					elif b_set.has(pid):
						bench_seconds_sum += float(p_box.seconds_played)
						bench_games_sum += 1

		# Season summaries
		var max_franchise_gp: int = 0
		var wins_arr: Array[float] = []
		var pf_arr: Array[float] = []
		var pa_arr: Array[float] = []
		var all_same_gp: bool = true
		var first_gp: int = -1
		var pyth_sq_sum: float = 0.0
		var pyth_count: int = 0
		for f in league.franchises:
			var gp: int = int(team_games[f.id])
			max_franchise_gp = maxi(max_franchise_gp, gp)
			var w: float = float(team_wins[f.id])
			wins_arr.append(w)
			if gp > 0:
				if first_gp == -1:
					first_gp = gp
				elif gp != first_gp:
					all_same_gp = false
				pf_arr.append(float(team_pf[f.id]))
				pa_arr.append(float(team_pa[f.id]))
				var exp_w: float = CalibrationStats.morey_pythagorean_expected_wins(
					float(team_pf[f.id]),
					float(team_pa[f.id]),
					gp,
					MOREY_PYTHAGOREAN_EXPONENT
				)
				var diff: float = w - exp_w
				pyth_sq_sum += diff * diff
				pyth_count += 1

		var top_w: float = wins_arr[0] if not wins_arr.is_empty() else 0.0
		var bot_w: float = wins_arr[0] if not wins_arr.is_empty() else 0.0
		for w in wins_arr:
			top_w = maxf(top_w, w)
			bot_w = minf(bot_w, w)
		season_top_wins.append(top_w)
		season_bottom_wins.append(bot_w)
		season_win_std_devs.append(CalibrationStats.std_dev(wins_arr, false))
		var season_rmsd: float = 0.0
		if all_same_gp and first_gp > 0 and pf_arr.size() == wins_arr.size():
			season_rmsd = CalibrationStats.morey_pythagorean_rmsd(wins_arr, pf_arr, pa_arr, first_gp, MOREY_PYTHAGOREAN_EXPONENT)
		elif pyth_count > 0:
			season_rmsd = sqrt(pyth_sq_sum / float(pyth_count))
		season_pyth_rmsds.append(season_rmsd)

		var min_gp_qualifier: int = maxi(1, int(floor(float(max_franchise_gp) * 0.5)))
		var best_ppg: float = 0.0
		var best_ppg_pid: String = ""
		var best_rpg: float = 0.0
		var best_apg: float = 0.0
		for pid in player_games.keys():
			var gp: int = int(player_games[pid])
			if gp < min_gp_qualifier:
				continue
			var ppg_val: float = float(player_points[pid]) / float(gp)
			var rpg_val: float = float(player_rebounds[pid]) / float(gp)
			var apg_val: float = float(player_assists[pid]) / float(gp)
			if ppg_val > best_ppg:
				best_ppg = ppg_val
				best_ppg_pid = str(pid)
			if rpg_val > best_rpg:
				best_rpg = rpg_val
			if apg_val > best_apg:
				best_apg = apg_val

		var best_usg: float = 0.0
		if not best_ppg_pid.is_empty():
			var fid: String = str(player_team[best_ppg_pid])
			var p_sec: float = float(player_seconds[best_ppg_pid])
			var t_sec: float = float(team_seconds[fid])
			var t_denom: float = float(team_fga[fid]) + 0.44 * float(team_fta[fid]) + float(team_tov[fid])
			if p_sec > 0.0 and t_sec > 0.0 and t_denom > 0.0:
				var p_used: float = float(player_fga[best_ppg_pid]) + 0.44 * float(player_fta[best_ppg_pid]) + float(player_tov[best_ppg_pid])
				best_usg = 100.0 * (p_used * (t_sec / 5.0)) / (p_sec * t_denom)

		season_scoring_leaders.append(best_ppg)
		season_scoring_usages.append(best_usg)
		season_rebound_leaders.append(best_rpg)
		season_assist_leaders.append(best_apg)

	report.matches_simulated += agg.matches
	_append_tier_a_checks(report, agg)

	# Tier B checks
	var n_matches: float = float(maxi(1, agg.matches))
	var n_seasons: float = float(maxi(1, seasons))
	var avg_win_margin: float = CalibrationStats.mean(abs_margins)
	var margin_sd: float = CalibrationStats.std_dev(signed_margins, false)
	var blowout_pct: float = 100.0 * float(blowouts_20_plus) / n_matches
	var clutch_pct: float = 100.0 * float(clutch_5_or_less) / n_matches
	var games_50_per_s: float = float(total_50_plus_games) / n_seasons
	var games_40_per_s: float = float(total_40_plus_games) / n_seasons
	var starter_mpg: float = (starter_seconds_sum / float(starter_games_sum) / 60.0) if starter_games_sum > 0 else 0.0
	var bench_mpg: float = (bench_seconds_sum / float(bench_games_sum) / 60.0) if bench_games_sum > 0 else 0.0

	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "avg_winning_margin", "Avg Winning Margin", avg_win_margin, 10.0, 13.0, 11.5, "pts"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "margin_std_dev", "Margin Std Dev", margin_sd, 12.5, 15.5, 14.0, "pts"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "blowout_20_plus_pct", "20+ Pt Blowouts", blowout_pct, 18.0, 26.0, 22.0, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "clutch_5_or_less_pct", "Clutch Finishes <=5 Pts", clutch_pct, 20.0, 28.0, 24.0, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "matches_50_plus_per_season", "Individual 50+ Pt Matches/Season", games_50_per_s, 10.0, 30.0, 20.0))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "matches_40_plus_per_season", "Individual 40+ Pt Matches/Season", games_40_per_s, 90.0, 200.0, 145.0))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "scoring_leader_ppg", "Scoring Leader PPG", CalibrationStats.mean(season_scoring_leaders), 28.0, 34.5, 31.2, "pts"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "scoring_leader_usage_pct", "Scoring Leader Usage", CalibrationStats.mean(season_scoring_usages), 30.0, 36.0, 33.0, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "rebound_leader_rpg", "Rebound Leader RPG", CalibrationStats.mean(season_rebound_leaders), 11.5, 14.5, 13.0, "reb"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "assist_leader_apg", "Assist Leader APG", CalibrationStats.mean(season_assist_leaders), 8.5, 11.5, 10.0, "ast"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "starter_mpg", "Starter MPG", starter_mpg, 30.0, 37.0, 33.5, "min"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "main_bench_mpg", "Main Bench MPG", bench_mpg, 14.0, 24.0, 19.0, "min"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "top_franchise_wins", "Top Franchise Wins", CalibrationStats.mean(season_top_wins), 56.0, 66.0, 61.0, "W"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "bottom_franchise_wins", "Bottom Franchise Wins", CalibrationStats.mean(season_bottom_wins), 16.0, 26.0, 21.0, "W"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("B", "league_win_std_dev", "League Win Std Dev", CalibrationStats.mean(season_win_std_devs), 10.0, 13.5, 11.8, "W"))
	report.checks.append(CalibrationReport.MetricCheck.make_max("B", "morey_pythagorean_rmsd", "Morey Pythagorean RMSD", CalibrationStats.mean(season_pyth_rmsds), 4.0, 2.5, "W"))

	_append_tier_c_checks(report, agg)


static func _run_tactics_mode(
	report: CalibrationReport,
	tuning: SimulationTuningConfig,
	seed_value: int,
	matches_override: int
) -> void:
	var n: int = matches_override if matches_override > 0 else DEFAULT_TACTICS_MATCHES
	var seed_cursor: int = seed_value

	# Neutral Mirror-72 baseline for 3PAr delta
	var mirror_fix: Dictionary = BenchmarkLeagueFactory.create_mirror_72_fixture()
	var mirror_res: _FixtureBatchResult = _run_fixture_batch(mirror_fix, tuning, n, seed_cursor)
	seed_cursor += n
	report.matches_simulated += mirror_res.matches

	# 1. 84-OVR Contender vs 60-OVR Rebuilder
	var cont_reb_fix: Dictionary = BenchmarkLeagueFactory.create_contender_vs_rebuilder_fixture()
	var cont_reb_res: _FixtureBatchResult = _run_fixture_batch(cont_reb_fix, tuning, n, seed_cursor)
	seed_cursor += n
	report.matches_simulated += cont_reb_res.matches
	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "contender_vs_rebuilder_win_pct", "84-OVR vs 60-OVR Win%", cont_reb_res.home_win_pct(), 82.0, 93.0, 87.5, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "contender_vs_rebuilder_net_ppg", "84-OVR vs 60-OVR Net PPG", cont_reb_res.home_net_ppg(), 10.0, 16.0, 13.0, "pts"))

	# 2. 90-OVR MVP + 72s vs Mirror-72 (also provides healthy star FG% baseline for Play-Hurt check)
	var mvp_fix: Dictionary = BenchmarkLeagueFactory.create_mvp_plus_72_vs_mirror_fixture()
	var mvp_star_id: String = (mvp_fix["home"] as Franchise).roster.players[0].id
	var mvp_res: _FixtureBatchResult = _run_fixture_batch(mvp_fix, tuning, n, seed_cursor, mvp_star_id)
	seed_cursor += n
	report.matches_simulated += mvp_res.matches
	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "mvp_vs_mirror_win_pct", "90-OVR MVP + 72s vs Mirror-72 Win%", mvp_res.home_win_pct(), 58.0, 66.0, 62.0, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "mvp_vs_mirror_net_ppg", "90-OVR MVP + 72s vs Mirror-72 Net PPG", mvp_res.home_net_ppg(), 2.5, 5.0, 3.75, "pts"))

	# 3. Optimal counter-Scheme on 72-OVR vs 84-OVR Contender (vs Balanced 72-OVR baseline)
	var counter_fix: Dictionary = BenchmarkLeagueFactory.create_counter_scheme_vs_contender_fixture()
	var counter_res: _FixtureBatchResult = _run_fixture_batch(counter_fix, tuning, n, seed_cursor)
	seed_cursor += n
	report.matches_simulated += counter_res.matches

	var counter_base_fix: Dictionary = BenchmarkLeagueFactory.create_counter_scheme_vs_contender_fixture()
	(counter_base_fix["home"] as Franchise).gameplan = Gameplan.default_gameplan()
	var counter_base_res: _FixtureBatchResult = _run_fixture_batch(counter_base_fix, tuning, n, seed_cursor)
	seed_cursor += n
	report.matches_simulated += counter_base_res.matches

	var counter_net_gain: float = counter_res.home_net_ppg() - counter_base_res.home_net_ppg()
	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "counter_scheme_net_gain", "Counter-Scheme vs 84-OVR Net Gain", counter_net_gain, 2.0, 4.0, 3.0, "pts"))
	report.checks.append(CalibrationReport.MetricCheck.make_max("D", "counter_scheme_underdog_win_pct", "Counter-Scheme 72-OVR Win% Cap", counter_res.home_win_pct(), 49.99, 35.0, "%"))

	# 4. Pace & Space (5-Out 75+ 3PT) vs Pack the Paint
	var five_out_fix: Dictionary = BenchmarkLeagueFactory.create_five_out_vs_pack_paint_fixture()
	var five_out_res: _FixtureBatchResult = _run_fixture_batch(five_out_fix, tuning, n, seed_cursor)
	seed_cursor += n
	report.matches_simulated += five_out_res.matches
	var tpar_delta: float = five_out_res.home_tpar_pct() - mirror_res.home_tpar_pct()
	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "five_out_vs_pack_net_ppg", "5-Out vs Pack Paint Net PPG", five_out_res.home_net_ppg(), 2.0, 4.5, 3.25, "pts"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "five_out_vs_pack_tpar_delta", "5-Out vs Pack Paint 3PAr Delta", tpar_delta, 5.0, 10.0, 7.5, "pp"))

	# 5. Pack the Paint vs Post Bruisers (vs Balanced Man baseline)
	var post_pack_fix: Dictionary = BenchmarkLeagueFactory.create_post_bruisers_vs_pack_paint_fixture()
	var post_pack_res: _FixtureBatchResult = _run_fixture_batch(post_pack_fix, tuning, n, seed_cursor)
	seed_cursor += n
	report.matches_simulated += post_pack_res.matches

	var post_base_fix: Dictionary = BenchmarkLeagueFactory.create_post_bruisers_vs_pack_paint_fixture()
	(post_base_fix["away"] as Franchise).gameplan.defensive_scheme = DefensiveScheme.Scheme.BALANCED_MAN
	var post_base_res: _FixtureBatchResult = _run_fixture_batch(post_base_fix, tuning, n, seed_cursor)
	seed_cursor += n
	report.matches_simulated += post_base_res.matches

	var rim_cut_pp: float = post_base_res.home_at_rim_share_pct() - post_pack_res.home_at_rim_share_pct()
	var pack_net_gain: float = post_pack_res.away_net_ppg() - post_base_res.away_net_ppg()
	report.checks.append(CalibrationReport.MetricCheck.make_min("D", "pack_paint_vs_post_rim_cut", "Pack Paint vs Post At-Rim Cut", rim_cut_pp, 4.0, 6.0, "pp"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "pack_paint_vs_post_net_gain", "Pack Paint vs Post Net Gain", pack_net_gain, 1.5, 3.5, 2.5, "pts"))

	# 6. Blitz/Trap vs Iso/Star-Heavy (normal & high-Passing wings)
	var blitz_norm_fix: Dictionary = BenchmarkLeagueFactory.create_blitz_vs_iso_fixture(false)
	var iso_star_id: String = (blitz_norm_fix["away"] as Franchise).roster.players[0].id
	var blitz_norm_res: _FixtureBatchResult = _run_fixture_batch(blitz_norm_fix, tuning, n, seed_cursor, "", iso_star_id)
	seed_cursor += n
	report.matches_simulated += blitz_norm_res.matches

	var blitz_base_fix: Dictionary = BenchmarkLeagueFactory.create_blitz_vs_iso_fixture(false)
	(blitz_base_fix["home"] as Franchise).gameplan.defensive_scheme = DefensiveScheme.Scheme.BALANCED_MAN
	var blitz_base_res: _FixtureBatchResult = _run_fixture_batch(blitz_base_fix, tuning, n, seed_cursor, "", iso_star_id)
	seed_cursor += n
	report.matches_simulated += blitz_base_res.matches

	var blitz_hp_fix: Dictionary = BenchmarkLeagueFactory.create_blitz_vs_iso_fixture(true)
	var blitz_hp_res: _FixtureBatchResult = _run_fixture_batch(blitz_hp_fix, tuning, n, seed_cursor)
	seed_cursor += n
	report.matches_simulated += blitz_hp_res.matches

	var blitz_hp_base_fix: Dictionary = BenchmarkLeagueFactory.create_blitz_vs_iso_fixture(true)
	(blitz_hp_base_fix["home"] as Franchise).gameplan.defensive_scheme = DefensiveScheme.Scheme.BALANCED_MAN
	var blitz_hp_base_res: _FixtureBatchResult = _run_fixture_batch(blitz_hp_base_fix, tuning, n, seed_cursor)
	seed_cursor += n
	report.matches_simulated += blitz_hp_base_res.matches

	var live_tov_gain: float = blitz_norm_res.away_live_tov_pct() - blitz_base_res.away_live_tov_pct()
	var star_usg_drop: float = blitz_base_res.tracked_away_usage_pct() - blitz_norm_res.tracked_away_usage_pct()
	var star_efg_drop: float = blitz_base_res.tracked_away_efg_pct() - blitz_norm_res.tracked_away_efg_pct()
	var star_suppression: float = star_usg_drop + star_efg_drop
	var hp_corner3_delta: float = blitz_hp_res.away_open_corner3_pct() - blitz_hp_base_res.away_open_corner3_pct()

	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "blitz_vs_iso_live_tov_gain", "Blitz vs Iso Live-Ball TOV% Gain", live_tov_gain, 1.5, 3.5, 2.5, "pp"))
	report.checks.append(CalibrationReport.MetricCheck.make_min("D", "blitz_vs_iso_star_suppression", "Blitz vs Iso Star Usage+eFG% Cut", star_suppression, 0.5, 3.0, "pp"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "blitz_high_pass_corner3_delta", "Blitz vs High-Pass Open Corner 3s", hp_corner3_delta, 2.0, 4.0, 3.0, "pp"))

	# 7. Fast vs Slow Pace dial
	var pace_fix: Dictionary = BenchmarkLeagueFactory.create_fast_vs_slow_pace_fixture()
	var pace_res: _FixtureBatchResult = _run_fixture_batch(pace_fix, tuning, n, seed_cursor)
	seed_cursor += n
	report.matches_simulated += pace_res.matches
	var pace_shift: float = pace_res.home_implied_pace_48() - pace_res.away_implied_pace_48()
	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "fast_vs_slow_pace_shift", "Fast vs Slow Pace Shift", pace_shift, 4.0, 8.0, 6.0, "poss"))

	# 8. Crash Glass vs Get Back
	var glass_fix: Dictionary = BenchmarkLeagueFactory.create_crash_glass_vs_get_back_fixture()
	var glass_res: _FixtureBatchResult = _run_fixture_batch(glass_fix, tuning, n, seed_cursor)
	seed_cursor += n
	report.matches_simulated += glass_res.matches
	var orb_delta: float = glass_res.home_orb_pct() - glass_res.away_orb_pct()
	var transition_conceded: float = glass_res.away_transition_ppg() - glass_res.home_transition_ppg()
	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "crash_glass_orb_delta", "Crash Glass vs Get Back ORB% Delta", orb_delta, 2.5, 5.0, 3.75, "pp"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "crash_glass_transition_conceded", "Crash Glass Transition PPG Conceded", transition_conceded, 1.5, 3.5, 2.5, "pts"))

	# 9. Zero-Sub 48-min vs 9-man Rotation
	var zero_sub_fix: Dictionary = BenchmarkLeagueFactory.create_zero_sub_vs_nine_man_fixture()
	var zero_sub_res: _FixtureBatchResult = _run_fixture_batch(zero_sub_fix, tuning, n, seed_cursor)
	seed_cursor += n
	report.matches_simulated += zero_sub_res.matches
	var zero_sub_loss: float = zero_sub_res.away_net_ppg()
	report.checks.append(CalibrationReport.MetricCheck.make_min("D", "zero_sub_net_loss", "Zero-Sub 48m vs 9-Man Loss Margin", zero_sub_loss, 4.0, 6.0, "pts"))

	# 10. Ironman endurance check
	var ironman_fix: Dictionary = BenchmarkLeagueFactory.create_ironman_endurance_fixture()
	var ironman_res: _FixtureBatchResult = _run_fixture_batch(ironman_fix, tuning, n, seed_cursor)
	seed_cursor += n
	report.matches_simulated += ironman_res.matches
	var ironman_energy_diff: float = (ironman_res.home_starter_avg_energy() - ironman_res.away_starter_avg_energy()) * 100.0
	report.checks.append(CalibrationReport.MetricCheck.make_min("D", "ironman_energy_advantage", "Ironman Starter Remaining Energy Gain", ironman_energy_diff, 0.5, 3.0, "energy"))

	# 11. Day-to-Day Play Hurt check
	var hurt_fix: Dictionary = BenchmarkLeagueFactory.create_day_to_day_play_hurt_fixture()
	var hurt_star_id: String = (hurt_fix["home"] as Franchise).roster.players[0].id
	var hurt_res: _FixtureBatchResult = _run_fixture_batch(hurt_fix, tuning, n, seed_cursor, hurt_star_id)
	seed_cursor += n
	report.matches_simulated += hurt_res.matches
	var play_hurt_fg_drop: float = mvp_res.tracked_home_fg_pct() - hurt_res.tracked_home_fg_pct()
	report.checks.append(CalibrationReport.MetricCheck.make_range("D", "play_hurt_fg_drop", "Day-to-Day Play-Hurt Star FG% Drop", play_hurt_fg_drop, 4.0, 7.0, 5.5, "pp"))

	# 12. Lockdown Defender vs Shot Creator check
	var lockdown_fix: Dictionary = BenchmarkLeagueFactory.create_lockdown_vs_shot_creator_fixture()
	var shot_creator_id: String = (lockdown_fix["away"] as Franchise).roster.players[1].id
	var lockdown_res: _FixtureBatchResult = _run_fixture_batch(lockdown_fix, tuning, n, seed_cursor, "", shot_creator_id)
	seed_cursor += n
	report.matches_simulated += lockdown_res.matches

	var lockdown_base_fix: Dictionary = BenchmarkLeagueFactory.create_lockdown_vs_shot_creator_fixture()
	(lockdown_base_fix["home"] as Franchise).roster.players[1].traits = []
	var lockdown_base_res: _FixtureBatchResult = _run_fixture_batch(lockdown_base_fix, tuning, n, seed_cursor, "", shot_creator_id)
	report.matches_simulated += lockdown_base_res.matches
	var lockdown_fg_cut: float = lockdown_base_res.tracked_away_efg_pct() - lockdown_res.tracked_away_efg_pct()
	report.checks.append(CalibrationReport.MetricCheck.make_min("D", "lockdown_vs_shot_creator_efg_cut", "Lockdown Defender vs Shot Creator eFG% Cut", lockdown_fg_cut, 0.5, 2.5, "pp"))


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

static func _simulate_match(
	config: MatchConfig,
	home: Franchise,
	away: Franchise,
	seed_value: int,
	use_auto_coach: bool = true,
	home_auto_subs: bool = true,
	away_auto_subs: bool = true,
	on_possession: Callable = Callable()
) -> MatchState:
	var sim := MatchSimulator.new(config, home, away, seed_value)
	var coach: AutoCoach = AutoCoach.new() if use_auto_coach else null
	if use_auto_coach:
		if not home_auto_subs:
			sim.submit_command(CoachCommand.set_auto_subs(FranchiseSide.Side.HOME, false))
		if not away_auto_subs:
			sim.submit_command(CoachCommand.set_auto_subs(FranchiseSide.Side.AWAY, false))
	while not sim.current_match.is_complete:
		var res: PossessionResult = sim.step_possession()
		if res == null:
			break
		if on_possession.is_valid():
			on_possession.call(res)
		if coach != null and not sim.current_match.is_complete:
			coach.observe_possession(res)
			coach.step_side(sim, FranchiseSide.Side.HOME, res)
			coach.step_side(sim, FranchiseSide.Side.AWAY, res)
	return sim.current_match


static func _run_fixture_batch(
	fixture: Dictionary,
	tuning: SimulationTuningConfig,
	match_count: int,
	seed_start: int,
	tracked_home_player_id: String = "",
	tracked_away_player_id: String = ""
) -> _FixtureBatchResult:
	var home: Franchise = fixture["home"] as Franchise
	var away: Franchise = fixture["away"] as Franchise
	var neutral_site: bool = bool(fixture.get("neutral_site", true))
	var home_auto_subs: bool = bool(fixture.get("home_auto_subs", true))
	var away_auto_subs: bool = bool(fixture.get("away_auto_subs", true))

	var cfg := MatchConfig.with_tuning(tuning)
	cfg.neutral_site = neutral_site

	var batch := _FixtureBatchResult.new()
	for i in range(match_count):
		var final_state: MatchState = _simulate_match(
			cfg,
			home,
			away,
			seed_start + i,
			true,
			home_auto_subs,
			away_auto_subs,
			batch.record_possession
		)
		var box: MatchBoxScore = final_state.box_score
		var h: FranchiseBoxScore = box.home
		var a: FranchiseBoxScore = box.away

		batch.matches += 1
		if h.points > a.points:
			batch.home_wins += 1
		batch.home_points += h.points
		batch.away_points += a.points
		batch.home_fga += h.field_goals_attempted
		batch.home_fgm += h.field_goals_made
		batch.home_tpa += h.three_pointers_attempted
		batch.home_tpm += h.three_pointers_made
		batch.home_fta += h.free_throws_attempted
		batch.home_tov += h.turnovers
		batch.home_orb += h.offensive_rebounds
		batch.home_drb += h.defensive_rebounds
		batch.away_fga += a.field_goals_attempted
		batch.away_fgm += a.field_goals_made
		batch.away_tpa += a.three_pointers_attempted
		batch.away_tpm += a.three_pointers_made
		batch.away_fta += a.free_throws_attempted
		batch.away_tov += a.turnovers
		batch.away_orb += a.offensive_rebounds
		batch.away_drb += a.defensive_rebounds
		batch.away_total_player_seconds += a.total_seconds_played

		var home_energy: Dictionary = final_state.home.player_energy
		for pid in home.starting_lineup.player_ids:
			if home_energy.has(pid):
				batch.home_starter_energy_sum += float(home_energy[pid])
				batch.home_starter_energy_samples += 1
		var away_energy: Dictionary = final_state.away.player_energy
		for pid in away.starting_lineup.player_ids:
			if away_energy.has(pid):
				batch.away_starter_energy_sum += float(away_energy[pid])
				batch.away_starter_energy_samples += 1

		if not tracked_home_player_id.is_empty():
			for p_box in h.players:
				if p_box.player_id == tracked_home_player_id:
					batch.tracked_home_fga += p_box.field_goals_attempted
					batch.tracked_home_fgm += p_box.field_goals_made
					break
		if not tracked_away_player_id.is_empty():
			for p_box in a.players:
				if p_box.player_id == tracked_away_player_id:
					batch.tracked_away_fga += p_box.field_goals_attempted
					batch.tracked_away_fgm += p_box.field_goals_made
					batch.tracked_away_tpm += p_box.three_pointers_made
					batch.tracked_away_fta += p_box.free_throws_attempted
					batch.tracked_away_tov += p_box.turnovers
					batch.tracked_away_seconds += p_box.seconds_played
					break

	return batch


static func _append_tier_a_checks(report: CalibrationReport, agg: _AggregateAccumulator) -> void:
	var n_matches: float = float(maxi(1, agg.matches))
	var team_games: float = n_matches * 2.0

	var ppg: float = float(agg.total_points) / team_games
	var pace: float = ((float(agg.total_possessions) * 0.5) * (REGULATION_SECONDS / agg.total_match_seconds)) if agg.total_match_seconds > 0.0 else 0.0
	var ortg: float = (100.0 * float(agg.total_points) / float(agg.total_possessions)) if agg.total_possessions > 0 else 0.0
	var fga_pg: float = float(agg.total_fga) / team_games
	var tpar: float = (100.0 * float(agg.total_tpa) / float(agg.total_fga)) if agg.total_fga > 0 else 0.0
	var tp_pct: float = (100.0 * float(agg.total_tpm) / float(agg.total_tpa)) if agg.total_tpa > 0 else 0.0
	var two_pa: int = agg.total_fga - agg.total_tpa
	var two_pm: int = agg.total_fgm - agg.total_tpm
	var two_pct: float = (100.0 * float(two_pm) / float(two_pa)) if two_pa > 0 else 0.0
	var efg_pct: float = (100.0 * (float(agg.total_fgm) + 0.5 * float(agg.total_tpm)) / float(agg.total_fga)) if agg.total_fga > 0 else 0.0
	var ft_pct: float = (100.0 * float(agg.total_ftm) / float(agg.total_fta)) if agg.total_fta > 0 else 0.0
	var fta_pg: float = float(agg.total_fta) / team_games
	var orb_denom: int = agg.total_orb + agg.total_drb
	var orb_pct: float = (100.0 * float(agg.total_orb) / float(orb_denom)) if orb_denom > 0 else 0.0
	var tov_denom: float = float(agg.total_fga) + 0.44 * float(agg.total_fta) + float(agg.total_tov)
	var tov_pct: float = (100.0 * float(agg.total_tov) / tov_denom) if tov_denom > 0.0 else 0.0
	var ast_fg_pct: float = (100.0 * float(agg.total_ast) / float(agg.total_fgm)) if agg.total_fgm > 0 else 0.0
	var stl_pg: float = float(agg.total_stl) / team_games
	var blk_pg: float = float(agg.total_blk) / team_games
	var pf_pg: float = float(agg.total_pf) / team_games
	var home_win_pct: float = 100.0 * float(agg.home_wins) / n_matches
	var ot_rate: float = 100.0 * float(agg.overtime_matches) / n_matches

	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "franchise_ppg", "Franchise PPG", ppg, 111.8, 115.8, 113.8, "pts"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "pace", "Pace (Poss/48m)", pace, 97.3, 100.3, 98.8, "poss"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "offensive_rating", "Offensive Rating", ortg, 112.5, 117.5, 115.0, "pts/100"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "fga_per_match", "FGA / Franchise / Match", fga_pg, 86.5, 92.0, 89.2))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "three_point_attempt_rate", "3PAr", tpar, 40.0, 44.5, 42.2, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "three_point_pct", "3P%", tp_pct, 35.0, 37.0, 36.0, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "two_point_pct", "2P%", two_pct, 53.5, 55.5, 54.5, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "efg_pct", "eFG%", efg_pct, 53.5, 55.5, 54.5, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "ft_pct", "FT%", ft_pct, 76.5, 79.5, 78.0, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "fta_per_match", "FTA / Franchise / Match", fta_pg, 19.5, 24.0, 21.7))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "orb_pct", "ORB%", orb_pct, 23.7, 26.7, 25.2, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "tov_pct", "TOV%", tov_pct, 11.1, 14.1, 12.6, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "assisted_fg_pct", "Assisted FG%", ast_fg_pct, 60.5, 66.5, 63.5, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "steals_per_match", "STL / Match", stl_pg, 7.2, 9.2, 8.2))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "blocks_per_match", "BLK / Match", blk_pg, 4.0, 5.8, 4.9))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "personal_fouls_per_match", "PF / Match", pf_pg, 16.8, 20.8, 18.8))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "home_win_pct", "Home Win%", home_win_pct, 53.0, 57.0, 55.0, "%"))
	report.checks.append(CalibrationReport.MetricCheck.make_range("A", "ot_rate", "OT Rate", ot_rate, 4.5, 7.5, 4.9, "%"))


static func _append_tier_c_checks(report: CalibrationReport, agg: _AggregateAccumulator) -> void:
	var n_matches: float = float(maxi(1, agg.matches))
	var margin_var: Dictionary = CalibrationStats.compute_margin_variance_r_squared(
		agg.q1_margins,
		agg.half_margins,
		agg.q3_margins,
		agg.q4_2m_margins
	)
	var raw_r_sq: float = float(margin_var["r_squared"])
	var slope: float = float(margin_var.get("slope", 0.0))
	var r_sq: float = raw_r_sq if slope > 0.0 else 0.0
	var lead_changes_pg: float = float(agg.total_lead_changes) / n_matches
	var ties_pg: float = float(agg.total_ties) / n_matches
	var rubber_gap: float = agg.compute_q4_rubber_banding_efg_gap()

	report.checks.append(CalibrationReport.MetricCheck.make_min("C", "margin_variance_r_squared", "Var(margin(t)) R^2", r_sq, 0.95, 0.98))
	report.checks.append(CalibrationReport.MetricCheck.make_range("C", "lead_changes_per_match", "Lead Changes / Match", lead_changes_pg, 6.0, 11.5, 8.5))
	report.checks.append(CalibrationReport.MetricCheck.make_range("C", "ties_per_match", "Ties / Match", ties_pg, 5.0, 9.5, 7.0))
	report.checks.append(CalibrationReport.MetricCheck.make_max("C", "rubber_banding_q4_efg_gap", "Zero Rubber-Banding Q4 |eFG% Gap|", rubber_gap, 5.0, 0.0, "pp"))


static func _build_sweep_point(
	cal_report: CalibrationReport,
	val1: float,
	has_p2: bool,
	val2: float
) -> CalibrationReport.SweepPoint:
	var point := CalibrationReport.SweepPoint.new()
	point.param1_value = val1
	point.has_param2 = has_p2
	point.param2_value = val2
	point.passed = cal_report.is_all_passed()
	point.total_checks = cal_report.checks.size()
	var failed: Array[CalibrationReport.MetricCheck] = cal_report.failed_checks()
	point.failed_count = failed.size()
	for check in failed:
		point.failed_keys.append(check.key)

	var summary_map: Dictionary = {
		"franchise_ppg": "ppg",
		"pace": "pace",
		"offensive_rating": "ortg",
		"efg_pct": "efg_pct",
		"three_point_attempt_rate": "tpar",
		"orb_pct": "orb_pct",
		"tov_pct": "tov_pct",
	}
	for check in cal_report.checks:
		if summary_map.has(check.key):
			point.metrics[summary_map[check.key]] = check.actual
	if point.metrics.is_empty():
		# For tactics-only sweeps, include key tactical deltas
		for check in cal_report.checks:
			if check.key == "contender_vs_rebuilder_net_ppg" or check.key == "five_out_vs_pack_net_ppg" or check.key == "zero_sub_net_loss":
				point.metrics[check.key] = check.actual
	return point
