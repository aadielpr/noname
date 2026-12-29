class_name ChoreographyBuilder
extends RefCounted

const RIGHT_HOOP_X: float = 0.94
const CENTER_Y: float = 0.50

var _inbound_offense_slots: Array[CourtPoint] = [
	CourtPoint.new(0.14, 0.50),
	CourtPoint.new(0.32, 0.24),
	CourtPoint.new(0.38, 0.78),
	CourtPoint.new(0.56, 0.34),
	CourtPoint.new(0.06, 0.56),
]

var _timeout_frontcourt_inbound_slots: Array[CourtPoint] = [
	CourtPoint.new(0.54, 0.06),
	CourtPoint.new(0.61, 0.36),
	CourtPoint.new(0.66, 0.68),
	CourtPoint.new(0.75, 0.24),
	CourtPoint.new(0.79, 0.56),
]

var _advance_offense_slots: Array[CourtPoint] = [
	CourtPoint.new(0.46, 0.50),
	CourtPoint.new(0.58, 0.20),
	CourtPoint.new(0.60, 0.80),
	CourtPoint.new(0.68, 0.34),
	CourtPoint.new(0.72, 0.62),
]

var _timeout_frontcourt_advance_slots: Array[CourtPoint] = [
	CourtPoint.new(0.63, 0.44),
	CourtPoint.new(0.71, 0.18),
	CourtPoint.new(0.71, 0.80),
	CourtPoint.new(0.81, 0.30),
	CourtPoint.new(0.83, 0.62),
]

var _transition_advance_slots: Array[CourtPoint] = [
	CourtPoint.new(0.56, 0.50),
	CourtPoint.new(0.70, 0.14),
	CourtPoint.new(0.70, 0.86),
	CourtPoint.new(0.78, 0.34),
	CourtPoint.new(0.66, 0.58),
]

var _transition_set_slots: Array[CourtPoint] = [
	CourtPoint.new(0.68, 0.48),
	CourtPoint.new(0.84, 0.12),
	CourtPoint.new(0.84, 0.88),
	CourtPoint.new(0.87, 0.44),
	CourtPoint.new(0.76, 0.64),
]

var _scheme_balanced_slots: Array[CourtPoint] = [
	CourtPoint.new(0.66, 0.50),
	CourtPoint.new(0.74, 0.18),
	CourtPoint.new(0.74, 0.82),
	CourtPoint.new(0.84, 0.26),
	CourtPoint.new(0.86, 0.62),
]

var _scheme_pace_and_space_slots: Array[CourtPoint] = [
	CourtPoint.new(0.64, 0.50),
	CourtPoint.new(0.70, 0.15),
	CourtPoint.new(0.70, 0.85),
	CourtPoint.new(0.90, 0.07),
	CourtPoint.new(0.90, 0.93),
]

var _scheme_pick_and_roll_slots: Array[CourtPoint] = [
	CourtPoint.new(0.66, 0.44),
	CourtPoint.new(0.90, 0.08),
	CourtPoint.new(0.73, 0.82),
	CourtPoint.new(0.90, 0.92),
	CourtPoint.new(0.70, 0.48),
]

var _scheme_motion_slots: Array[CourtPoint] = [
	CourtPoint.new(0.66, 0.54),
	CourtPoint.new(0.73, 0.15),
	CourtPoint.new(0.75, 0.85),
	CourtPoint.new(0.79, 0.34),
	CourtPoint.new(0.87, 0.72),
]

var _scheme_paint_post_slots: Array[CourtPoint] = [
	CourtPoint.new(0.68, 0.50),
	CourtPoint.new(0.74, 0.24),
	CourtPoint.new(0.77, 0.78),
	CourtPoint.new(0.85, 0.60),
	CourtPoint.new(0.88, 0.40),
]

var _scheme_iso_star_slots: Array[CourtPoint] = [
	CourtPoint.new(0.68, 0.50),
	CourtPoint.new(0.74, 0.12),
	CourtPoint.new(0.74, 0.88),
	CourtPoint.new(0.90, 0.07),
	CourtPoint.new(0.90, 0.93),
]

var _zone_2_3_defense_slots: Array[CourtPoint] = [
	CourtPoint.new(0.74, 0.36),
	CourtPoint.new(0.74, 0.64),
	CourtPoint.new(0.86, 0.24),
	CourtPoint.new(0.88, 0.50),
	CourtPoint.new(0.86, 0.76),
]

var _at_rim_spots: Array[CourtPoint] = [
	CourtPoint.new(0.91, 0.50),
	CourtPoint.new(0.90, 0.47),
	CourtPoint.new(0.90, 0.53),
	CourtPoint.new(0.92, 0.48),
	CourtPoint.new(0.92, 0.52),
]

var _short_mid_spots: Array[CourtPoint] = [
	CourtPoint.new(0.83, 0.44),
	CourtPoint.new(0.83, 0.56),
	CourtPoint.new(0.82, 0.50),
	CourtPoint.new(0.85, 0.38),
	CourtPoint.new(0.85, 0.62),
]

var _long_mid_spots: Array[CourtPoint] = [
	CourtPoint.new(0.74, 0.36),
	CourtPoint.new(0.74, 0.64),
	CourtPoint.new(0.73, 0.50),
	CourtPoint.new(0.80, 0.24),
	CourtPoint.new(0.80, 0.76),
]

var _corner_3_spots: Array[CourtPoint] = [
	CourtPoint.new(0.90, 0.07),
	CourtPoint.new(0.90, 0.93),
	CourtPoint.new(0.89, 0.07),
	CourtPoint.new(0.89, 0.93),
	CourtPoint.new(0.91, 0.08),
]

var _above_break_3_spots: Array[CourtPoint] = [
	CourtPoint.new(0.65, 0.50),
	CourtPoint.new(0.69, 0.22),
	CourtPoint.new(0.69, 0.78),
	CourtPoint.new(0.67, 0.34),
	CourtPoint.new(0.67, 0.66),
]


func build(possession: PossessionResult, cosmetic_seed: int) -> ChoreographyBeat.PossessionChoreography:
	if possession == null:
		push_error("PossessionResult cannot be null.")
		return null

	var rng := Xoshiro256PlusPlus.new(_mix_seed(cosmetic_seed, possession.possession_number))

	var offense_is_home: bool = possession.offense_side == FranchiseSide.Side.HOME
	var offense_lineup: Lineup = possession.home_lineup_before if offense_is_home else possession.away_lineup_before
	var defense_lineup: Lineup = possession.away_lineup_before if offense_is_home else possession.home_lineup_before
	var defense_side: FranchiseSide.Side = FranchiseSide.Side.AWAY if offense_is_home else FranchiseSide.Side.HOME

	var primary_id: String = possession.shooter_player_id
	if primary_id.is_empty():
		primary_id = possession.fouled_player_id
	if primary_id.is_empty():
		primary_id = possession.turnover_player_id
	if primary_id.is_empty():
		primary_id = offense_lineup.player_ids[0]

	var handler_id: String = possession.assister_player_id if not possession.assister_player_id.is_empty() else primary_id
	var primary_index: int = _find_player_index(offense_lineup, primary_id)
	var handler_index: int = _find_player_index(offense_lineup, handler_id)

	var is_transition: bool = possession.shot_clock_phase == ShotClockPhase.Phase.TRANSITION and not possession.advanced_from_timeout
	var durations: Array[float] = _resolve_beat_durations(possession.shot_clock_phase, possession.advanced_from_timeout, rng)
	var half_court_slots: Array[CourtPoint] = _resolve_set_action_slots(possession.offensive_scheme, is_transition, handler_index)

	var beats: Array[ChoreographyBeat] = []

	# Beat 0: Inbound (frontcourt sideline if advanced_from_timeout, else backcourt baseline)
	var inbound_slots: Array[CourtPoint] = _timeout_frontcourt_inbound_slots if possession.advanced_from_timeout else _inbound_offense_slots
	var inbound_lag: float = 0.08 if possession.advanced_from_timeout else 0.24
	var inbound_players: Array[ChoreographyBeat.PlayerCourtPosition] = _build_formation(
		offense_lineup, possession.offense_side,
		defense_lineup, defense_side,
		inbound_slots, offense_is_home,
		inbound_lag, DefensiveScheme.Scheme.BALANCED_MAN, handler_index, false, rng
	)
	var inbound_carrier: String = handler_id
	beats.append(ChoreographyBeat.new(
		ChoreographyBeat.BeatType.INBOUND,
		durations[0],
		inbound_players,
		_get_player_position(inbound_players, inbound_carrier),
		inbound_carrier
	))

	# Beat 1: Advance (fast-break lanes in Transition, frontcourt ATO after Timeout, else standard)
	var advance_slots: Array[CourtPoint]
	var advance_lag: float
	if possession.advanced_from_timeout:
		advance_slots = _timeout_frontcourt_advance_slots
		advance_lag = 0.06
	elif is_transition:
		advance_slots = _transition_advance_slots
		advance_lag = 0.14
	else:
		advance_slots = _advance_offense_slots
		advance_lag = 0.08
	var advance_players: Array[ChoreographyBeat.PlayerCourtPosition] = _build_formation(
		offense_lineup, possession.offense_side,
		defense_lineup, defense_side,
		advance_slots, offense_is_home,
		advance_lag, DefensiveScheme.Scheme.BALANCED_MAN, handler_index, false, rng
	)
	beats.append(ChoreographyBeat.new(
		ChoreographyBeat.BeatType.ADVANCE,
		durations[1],
		advance_players,
		_get_player_position(advance_players, handler_id),
		handler_id
	))

	# Beat 2: SetAction (shaped by OffensiveScheme, DefensiveScheme, and Transition vs Half-Court)
	var set_players: Array[ChoreographyBeat.PlayerCourtPosition] = _build_formation(
		offense_lineup, possession.offense_side,
		defense_lineup, defense_side,
		half_court_slots, offense_is_home,
		0.05, possession.defensive_scheme, handler_index, not is_transition, rng
	)
	beats.append(ChoreographyBeat.new(
		ChoreographyBeat.BeatType.SET_ACTION,
		durations[2],
		set_players,
		_get_player_position(set_players, handler_id),
		handler_id
	))

	# Beat 3: Pass (shooter moves to actual ShotZone spot; assister delivers pass)
	var pass_slots: Array[CourtPoint] = half_court_slots.duplicate()
	var shot_spot: CourtPoint = _resolve_shot_spot(possession, primary_index, rng)
	pass_slots[primary_index] = shot_spot
	var pass_players: Array[ChoreographyBeat.PlayerCourtPosition] = _build_formation(
		offense_lineup, possession.offense_side,
		defense_lineup, defense_side,
		pass_slots, offense_is_home,
		0.04, possession.defensive_scheme, primary_index, not is_transition, rng
	)
	var pass_target_pos: CourtPoint = _get_player_position(pass_players, primary_id)
	var pass_source_pos: CourtPoint = _get_player_position(pass_players, handler_id)
	var pass_ball: CourtPoint = pass_target_pos if primary_index == handler_index else CourtPoint.new(
		(pass_source_pos.x + pass_target_pos.x) * 0.5,
		(pass_source_pos.y + pass_target_pos.y) * 0.5
	).clamp_court_margin()
	beats.append(ChoreographyBeat.new(
		ChoreographyBeat.BeatType.PASS,
		durations[3],
		pass_players,
		pass_ball,
		primary_id
	))

	# Beat 4: Action (Shot / Foul / Turnover)
	var action_beat_type: ChoreographyBeat.BeatType = _resolve_action_beat_type(possession.outcome)
	var action_players: Array[ChoreographyBeat.PlayerCourtPosition] = _build_formation(
		offense_lineup, possession.offense_side,
		defense_lineup, defense_side,
		pass_slots, offense_is_home,
		0.025, possession.defensive_scheme, primary_index, not is_transition, rng
	)
	var action_carrier: String = possession.stealer_player_id if (action_beat_type == ChoreographyBeat.BeatType.TURNOVER and not possession.stealer_player_id.is_empty()) else primary_id
	var action_ball: CourtPoint
	var action_ball_carrier: String
	if action_beat_type == ChoreographyBeat.BeatType.SHOT:
		action_ball = _orient_point(
			CourtPoint.new(RIGHT_HOOP_X - 0.04, CENTER_Y + ((rng.next_double() - 0.5) * 0.04)),
			offense_is_home
		).clamp_court_margin()
		action_ball_carrier = ""
	else:
		action_ball = _get_player_position(action_players, action_carrier)
		action_ball_carrier = action_carrier
	beats.append(ChoreographyBeat.new(
		action_beat_type,
		durations[4],
		action_players,
		action_ball,
		action_ball_carrier
	))

	# Beat 5: Resolution (Rebound / Make / DeadBall)
	var resolution_defense_lineup: Lineup = defense_lineup
	if possession.foul_out_occurred and not possession.fouled_out_player_id.is_empty() and not possession.replacement_player_id.is_empty() and defense_lineup.contains(possession.fouled_out_player_id):
		resolution_defense_lineup = defense_lineup.replace(possession.fouled_out_player_id, possession.replacement_player_id)
	var resolution_beat_type: ChoreographyBeat.BeatType = _resolve_resolution_beat_type(possession)
	var resolution_slots: Array[CourtPoint] = _build_resolution_slots(half_court_slots, possession, rng)
	var resolution_players: Array[ChoreographyBeat.PlayerCourtPosition] = _build_formation(
		offense_lineup, possession.offense_side,
		resolution_defense_lineup, defense_side,
		resolution_slots, offense_is_home,
		0.02, DefensiveScheme.Scheme.BALANCED_MAN, primary_index, false, rng
	)

	var resolution_ball: CourtPoint
	var resolution_carrier: String = ""
	if resolution_beat_type == ChoreographyBeat.BeatType.REBOUND and not possession.rebounder_player_id.is_empty():
		resolution_carrier = possession.rebounder_player_id
		resolution_ball = _get_player_position(resolution_players, resolution_carrier)
	elif resolution_beat_type == ChoreographyBeat.BeatType.MAKE:
		resolution_carrier = ""
		resolution_ball = _orient_point(CourtPoint.new(RIGHT_HOOP_X, CENTER_Y), offense_is_home).clamp_court_margin()
	else:
		resolution_carrier = possession.stealer_player_id if not possession.stealer_player_id.is_empty() else possession.turnover_player_id
		if not resolution_carrier.is_empty():
			resolution_ball = _get_player_position(resolution_players, resolution_carrier)
		else:
			resolution_ball = _orient_point(CourtPoint.new(RIGHT_HOOP_X - 0.08, CENTER_Y), offense_is_home).clamp_court_margin()

	beats.append(ChoreographyBeat.new(
		resolution_beat_type,
		durations[5],
		resolution_players,
		resolution_ball,
		resolution_carrier
	))

	return ChoreographyBeat.PossessionChoreography.new(possession.possession_number, possession.offense_side, beats)


static func _resolve_beat_durations(
	phase: ShotClockPhase.Phase,
	advanced_from_timeout: bool,
	rng: Xoshiro256PlusPlus
) -> Array[float]:
	var d0: float
	var d1: float
	var d2: float
	var d3: float
	var d4: float
	var d5: float

	match phase:
		ShotClockPhase.Phase.TRANSITION:
			d0 = 0.55 + (rng.next_double() * 0.16)
			d1 = 0.85 + (rng.next_double() * 0.22)
			d2 = 0.72 + (rng.next_double() * 0.20)
			d3 = 0.55 + (rng.next_double() * 0.16)
			d4 = 0.85 + (rng.next_double() * 0.20)
			d5 = 0.78 + (rng.next_double() * 0.18)
		ShotClockPhase.Phase.LATE_CLOCK:
			d0 = 0.88 + (rng.next_double() * 0.15)
			d1 = 1.25 + (rng.next_double() * 0.20)
			d2 = 1.85 + (rng.next_double() * 0.25)
			d3 = 0.80 + (rng.next_double() * 0.15)
			d4 = 1.05 + (rng.next_double() * 0.18)
			d5 = 0.90 + (rng.next_double() * 0.15)
		ShotClockPhase.Phase.DESPERATION:
			d0 = 0.85 + (rng.next_double() * 0.15)
			d1 = 1.20 + (rng.next_double() * 0.20)
			d2 = 1.95 + (rng.next_double() * 0.25)
			d3 = 0.65 + (rng.next_double() * 0.15)
			d4 = 0.95 + (rng.next_double() * 0.18)
			d5 = 0.88 + (rng.next_double() * 0.15)
		_:
			# HALF_COURT: calibrated right into the ~6-7s (6.05s-7.10s) 1x pacing band
			d0 = 0.85 + (rng.next_double() * 0.15)
			d1 = 1.20 + (rng.next_double() * 0.20)
			d2 = 1.38 + (rng.next_double() * 0.22)
			d3 = 0.75 + (rng.next_double() * 0.15)
			d4 = 1.00 + (rng.next_double() * 0.18)
			d5 = 0.87 + (rng.next_double() * 0.15)

	if advanced_from_timeout:
		d0 *= 0.88
		d1 *= 0.85

	return [d0, d1, d2, d3, d4, d5]


func _resolve_set_action_slots(
	scheme: OffensiveScheme.Scheme,
	is_transition: bool,
	handler_index: int
) -> Array[CourtPoint]:
	if is_transition:
		return _transition_set_slots.duplicate()

	var base: Array[CourtPoint]
	match scheme:
		OffensiveScheme.Scheme.PACE_AND_SPACE:
			base = _scheme_pace_and_space_slots.duplicate()
		OffensiveScheme.Scheme.PICK_AND_ROLL:
			base = _scheme_pick_and_roll_slots.duplicate()
		OffensiveScheme.Scheme.MOTION:
			base = _scheme_motion_slots.duplicate()
		OffensiveScheme.Scheme.PAINT_POST:
			base = _scheme_paint_post_slots.duplicate()
		OffensiveScheme.Scheme.ISO_STAR:
			base = _scheme_iso_star_slots.duplicate()
		_:
			base = _scheme_balanced_slots.duplicate()

	# Place the actual ball handler into the primary initiator slot (slot 0)
	if handler_index > 0 and handler_index < base.size():
		var tmp: CourtPoint = base[0]
		base[0] = base[handler_index]
		base[handler_index] = tmp
	return base


static func _resolve_action_beat_type(outcome: PossessionResult.Outcome) -> ChoreographyBeat.BeatType:
	match outcome:
		PossessionResult.Outcome.TURNOVER:
			return ChoreographyBeat.BeatType.TURNOVER
		PossessionResult.Outcome.SHOOTING_FOUL, PossessionResult.Outcome.BONUS_FOUL, PossessionResult.Outcome.NON_SHOOTING_FOUL:
			return ChoreographyBeat.BeatType.FOUL
		_:
			return ChoreographyBeat.BeatType.SHOT


static func _resolve_resolution_beat_type(possession: PossessionResult) -> ChoreographyBeat.BeatType:
	if not possession.rebounder_player_id.is_empty():
		return ChoreographyBeat.BeatType.REBOUND
	if possession.points_scored > 0:
		return ChoreographyBeat.BeatType.MAKE
	return ChoreographyBeat.BeatType.DEAD_BALL


func _resolve_shot_spot(possession: PossessionResult, player_index: int, rng: Xoshiro256PlusPlus) -> CourtPoint:
	var pool: Array[CourtPoint]
	var jitter_x: float = 0.02
	var jitter_y: float = 0.03

	if possession.has_shot_zone:
		match possession.shot_zone:
			ShotZone.Zone.AT_RIM:
				pool = _at_rim_spots
				jitter_x = 0.012
				jitter_y = 0.018
			ShotZone.Zone.SHORT_MID:
				pool = _short_mid_spots
				jitter_x = 0.018
				jitter_y = 0.024
			ShotZone.Zone.LONG_MID:
				pool = _long_mid_spots
				jitter_x = 0.02
				jitter_y = 0.025
			ShotZone.Zone.CORNER_3:
				pool = _corner_3_spots
				jitter_x = 0.014
				jitter_y = 0.014
			ShotZone.Zone.ABOVE_BREAK_3:
				pool = _above_break_3_spots
				jitter_x = 0.02
				jitter_y = 0.028
			_:
				pool = _short_mid_spots
	else:
		var is_three: bool = possession.outcome == PossessionResult.Outcome.MADE_THREE_POINT or possession.outcome == PossessionResult.Outcome.MISSED_THREE_POINT
		pool = _above_break_3_spots if is_three else _short_mid_spots

	var base_spot: CourtPoint = pool[player_index % pool.size()]
	return CourtPoint.new(
		base_spot.x + ((rng.next_double() - 0.5) * jitter_x),
		base_spot.y + ((rng.next_double() - 0.5) * jitter_y)
	).clamp_court_margin()


static func _build_resolution_slots(base_slots: Array[CourtPoint], possession: PossessionResult, rng: Xoshiro256PlusPlus) -> Array[CourtPoint]:
	var slots: Array[CourtPoint] = []
	for i in range(base_slots.size()):
		if not possession.rebounder_player_id.is_empty():
			slots.append(CourtPoint.new(
				maxf(base_slots[i].x, 0.80 + (rng.next_double() * 0.10)),
				CENTER_Y + ((i - 2) * 0.08)
			).clamp_court_margin())
		else:
			slots.append(CourtPoint.new(base_slots[i].x, base_slots[i].y))
	return slots


func _build_formation(
	offense_lineup: Lineup,
	offense_side: FranchiseSide.Side,
	defense_lineup: Lineup,
	defense_side: FranchiseSide.Side,
	offense_slots: Array[CourtPoint],
	offense_is_home: bool,
	defender_lag_x: float,
	defensive_scheme: DefensiveScheme.Scheme,
	focus_offense_index: int,
	apply_defensive_scheme: bool,
	rng: Xoshiro256PlusPlus
) -> Array[ChoreographyBeat.PlayerCourtPosition]:
	var positions: Array[ChoreographyBeat.PlayerCourtPosition] = []
	positions.resize(Lineup.REQUIRED_SIZE * 2)

	var raw_offense: Array[CourtPoint] = []
	raw_offense.resize(Lineup.REQUIRED_SIZE)
	for i in range(Lineup.REQUIRED_SIZE):
		var off_jx: float = (rng.next_double() - 0.5) * 0.022
		var off_jy: float = (rng.next_double() - 0.5) * 0.028
		var off_raw := CourtPoint.new(offense_slots[i].x + off_jx, offense_slots[i].y + off_jy).clamp_court_margin()
		raw_offense[i] = off_raw
		var off_norm: CourtPoint = _orient_point(off_raw, offense_is_home).clamp_court_margin()
		positions[i] = ChoreographyBeat.PlayerCourtPosition.new(offense_lineup.player_ids[i], offense_side, off_norm)

	var helper_index: int = (focus_offense_index + 1) % Lineup.REQUIRED_SIZE
	for i in range(Lineup.REQUIRED_SIZE):
		var def_jx: float = (rng.next_double() - 0.5) * 0.020
		var def_jy: float = (rng.next_double() - 0.5) * 0.026
		var def_raw: CourtPoint = _compute_defender_raw_position(
			i,
			raw_offense,
			defender_lag_x,
			defensive_scheme,
			focus_offense_index,
			helper_index,
			apply_defensive_scheme,
			def_jx,
			def_jy
		)
		var def_norm: CourtPoint = _orient_point(def_raw, offense_is_home).clamp_court_margin()
		positions[Lineup.REQUIRED_SIZE + i] = ChoreographyBeat.PlayerCourtPosition.new(defense_lineup.player_ids[i], defense_side, def_norm)

	return positions


func _compute_defender_raw_position(
	index: int,
	raw_offense: Array[CourtPoint],
	defender_lag_x: float,
	defensive_scheme: DefensiveScheme.Scheme,
	focus_offense_index: int,
	helper_index: int,
	apply_defensive_scheme: bool,
	jx: float,
	jy: float
) -> CourtPoint:
	var matchup: CourtPoint = raw_offense[index]
	if apply_defensive_scheme:
		match defensive_scheme:
			DefensiveScheme.Scheme.DROP_COVERAGE:
				if index == Lineup.REQUIRED_SIZE - 1:
					return CourtPoint.new(0.88 + jx, CENTER_Y + jy).clamp_court_margin()
			DefensiveScheme.Scheme.SWITCH_EVERYTHING:
				return CourtPoint.new(
					minf(RIGHT_HOOP_X - 0.02, matchup.x + 0.022 + jx * 0.6),
					matchup.y + jy * 0.6
				).clamp_court_margin()
			DefensiveScheme.Scheme.BLITZ_TRAP:
				var target: CourtPoint = raw_offense[focus_offense_index]
				if index == focus_offense_index:
					return CourtPoint.new(
						minf(RIGHT_HOOP_X - 0.02, target.x + 0.030 + jx * 0.4),
						target.y - 0.032 + jy * 0.4
					).clamp_court_margin()
				if index == helper_index:
					return CourtPoint.new(
						minf(RIGHT_HOOP_X - 0.02, target.x + 0.034 + jx * 0.4),
						target.y + 0.034 + jy * 0.4
					).clamp_court_margin()
				# Off-ball defenders shade toward the paint to zone up behind the trap
				return CourtPoint.new(
					lerpf(matchup.x, 0.84, 0.35) + jx,
					lerpf(matchup.y, CENTER_Y, 0.30) + jy
				).clamp_court_margin()
			DefensiveScheme.Scheme.PACK_THE_PAINT:
				return CourtPoint.new(
					lerpf(matchup.x, 0.89, 0.50) + jx,
					lerpf(matchup.y, CENTER_Y, 0.48) + jy
				).clamp_court_margin()
			DefensiveScheme.Scheme.ZONE_2_3:
				var z: CourtPoint = _zone_2_3_defense_slots[index % _zone_2_3_defense_slots.size()]
				return CourtPoint.new(z.x + jx, z.y + jy).clamp_court_margin()
			_:
				pass

	return CourtPoint.new(
		minf(RIGHT_HOOP_X - 0.02, matchup.x + defender_lag_x + jx),
		matchup.y + jy
	).clamp_court_margin()


static func _orient_point(point: CourtPoint, offense_attacks_right: bool) -> CourtPoint:
	if offense_attacks_right:
		return point
	return CourtPoint.new(1.0 - point.x, 1.0 - point.y)


static func _find_player_index(lineup: Lineup, player_id: String) -> int:
	for i in range(lineup.player_ids.size()):
		if lineup.player_ids[i] == player_id:
			return i
	return 0


static func _get_player_position(players: Array[ChoreographyBeat.PlayerCourtPosition], player_id: String) -> CourtPoint:
	for p in players:
		if p.player_id == player_id:
			return p.position
	return players[0].position


static func _mix_seed(cosmetic_seed: int, possession_number: int) -> int:
	var x: int = cosmetic_seed ^ Xoshiro256PlusPlus.mul64(possession_number, Xoshiro256PlusPlus.SM_GAMMA)
	x = Xoshiro256PlusPlus.mul64(x ^ Xoshiro256PlusPlus.ushr64(x, 30), Xoshiro256PlusPlus.SM_MUL1)
	x = Xoshiro256PlusPlus.mul64(x ^ Xoshiro256PlusPlus.ushr64(x, 27), Xoshiro256PlusPlus.SM_MUL2)
	return x ^ Xoshiro256PlusPlus.ushr64(x, 31)
