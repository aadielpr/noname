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

var _advance_offense_slots: Array[CourtPoint] = [
	CourtPoint.new(0.46, 0.50),
	CourtPoint.new(0.58, 0.20),
	CourtPoint.new(0.60, 0.80),
	CourtPoint.new(0.68, 0.34),
	CourtPoint.new(0.72, 0.62),
]

var _half_court_offense_slots: Array[CourtPoint] = [
	CourtPoint.new(0.66, 0.50),
	CourtPoint.new(0.74, 0.16),
	CourtPoint.new(0.74, 0.84),
	CourtPoint.new(0.84, 0.28),
	CourtPoint.new(0.86, 0.64),
]

var _three_point_spot_offsets: Array[CourtPoint] = [
	CourtPoint.new(0.65, 0.50),
	CourtPoint.new(0.73, 0.16),
	CourtPoint.new(0.73, 0.84),
	CourtPoint.new(0.88, 0.09),
	CourtPoint.new(0.88, 0.91),
]

var _two_point_spot_offsets: Array[CourtPoint] = [
	CourtPoint.new(0.78, 0.50),
	CourtPoint.new(0.82, 0.34),
	CourtPoint.new(0.82, 0.66),
	CourtPoint.new(0.88, 0.42),
	CourtPoint.new(0.89, 0.57),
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

	var beats: Array[ChoreographyBeat] = []

	# Beat 0: Inbound
	var inbound_players: Array[ChoreographyBeat.PlayerCourtPosition] = _build_formation(
		offense_lineup, possession.offense_side,
		defense_lineup, defense_side,
		_inbound_offense_slots, offense_is_home,
		0.24, rng
	)
	var inbound_carrier: String = handler_id
	beats.append(ChoreographyBeat.new(
		ChoreographyBeat.BeatType.INBOUND,
		0.70 + (rng.next_double() * 0.25),
		inbound_players,
		_get_player_position(inbound_players, inbound_carrier),
		inbound_carrier
	))

	# Beat 1: Advance
	var advance_players: Array[ChoreographyBeat.PlayerCourtPosition] = _build_formation(
		offense_lineup, possession.offense_side,
		defense_lineup, defense_side,
		_advance_offense_slots, offense_is_home,
		0.08, rng
	)
	beats.append(ChoreographyBeat.new(
		ChoreographyBeat.BeatType.ADVANCE,
		1.00 + (rng.next_double() * 0.35),
		advance_players,
		_get_player_position(advance_players, handler_id),
		handler_id
	))

	# Beat 2: SetAction
	var set_players: Array[ChoreographyBeat.PlayerCourtPosition] = _build_formation(
		offense_lineup, possession.offense_side,
		defense_lineup, defense_side,
		_half_court_offense_slots, offense_is_home,
		0.05, rng
	)
	beats.append(ChoreographyBeat.new(
		ChoreographyBeat.BeatType.SET_ACTION,
		0.95 + (rng.next_double() * 0.35),
		set_players,
		_get_player_position(set_players, handler_id),
		handler_id
	))

	# Beat 3: Pass
	var pass_slots: Array[CourtPoint] = _half_court_offense_slots.duplicate()
	pass_slots[primary_index] = _resolve_spot(possession.outcome, primary_index, rng)
	var pass_players: Array[ChoreographyBeat.PlayerCourtPosition] = _build_formation(
		offense_lineup, possession.offense_side,
		defense_lineup, defense_side,
		pass_slots, offense_is_home,
		0.04, rng
	)
	var pass_target_pos: CourtPoint = _get_player_position(pass_players, primary_id)
	var pass_source_pos: CourtPoint = _get_player_position(pass_players, handler_id)
	var pass_ball: CourtPoint = pass_target_pos if primary_index == handler_index else CourtPoint.new(
		(pass_source_pos.x + pass_target_pos.x) * 0.5,
		(pass_source_pos.y + pass_target_pos.y) * 0.5
	).clamp_court_margin()
	beats.append(ChoreographyBeat.new(
		ChoreographyBeat.BeatType.PASS,
		0.55 + (rng.next_double() * 0.25),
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
		0.025, rng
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
		0.75 + (rng.next_double() * 0.30),
		action_players,
		action_ball,
		action_ball_carrier
	))

	# Beat 5: Resolution (Rebound / Make / DeadBall)
	var resolution_defense_lineup: Lineup = defense_lineup
	if possession.foul_out_occurred and not possession.fouled_out_player_id.is_empty() and not possession.replacement_player_id.is_empty() and defense_lineup.contains(possession.fouled_out_player_id):
		resolution_defense_lineup = defense_lineup.replace(possession.fouled_out_player_id, possession.replacement_player_id)
	var resolution_beat_type: ChoreographyBeat.BeatType = _resolve_resolution_beat_type(possession)
	var resolution_slots: Array[CourtPoint] = _build_resolution_slots(_half_court_offense_slots, possession, rng)
	var resolution_players: Array[ChoreographyBeat.PlayerCourtPosition] = _build_formation(
		offense_lineup, possession.offense_side,
		resolution_defense_lineup, defense_side,
		resolution_slots, offense_is_home,
		0.02, rng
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
		0.65 + (rng.next_double() * 0.25),
		resolution_players,
		resolution_ball,
		resolution_carrier
	))

	return ChoreographyBeat.PossessionChoreography.new(possession.possession_number, possession.offense_side, beats)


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


func _resolve_spot(outcome: PossessionResult.Outcome, player_index: int, rng: Xoshiro256PlusPlus) -> CourtPoint:
	var pool: Array[CourtPoint] = _three_point_spot_offsets if (outcome == PossessionResult.Outcome.MADE_THREE_POINT or outcome == PossessionResult.Outcome.MISSED_THREE_POINT) else _two_point_spot_offsets
	var base_spot: CourtPoint = pool[player_index % pool.size()]
	return CourtPoint.new(
		base_spot.x + ((rng.next_double() - 0.5) * 0.03),
		base_spot.y + ((rng.next_double() - 0.5) * 0.05)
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


static func _build_formation(
	offense_lineup: Lineup,
	offense_side: FranchiseSide.Side,
	defense_lineup: Lineup,
	defense_side: FranchiseSide.Side,
	offense_slots: Array[CourtPoint],
	offense_is_home: bool,
	defender_lag_x: float,
	rng: Xoshiro256PlusPlus
) -> Array[ChoreographyBeat.PlayerCourtPosition]:
	var positions: Array[ChoreographyBeat.PlayerCourtPosition] = []
	positions.resize(Lineup.REQUIRED_SIZE * 2)
	for i in range(Lineup.REQUIRED_SIZE):
		var off_jx: float = (rng.next_double() - 0.5) * 0.03
		var off_jy: float = (rng.next_double() - 0.5) * 0.04
		var off_norm: CourtPoint = _orient_point(
			CourtPoint.new(offense_slots[i].x + off_jx, offense_slots[i].y + off_jy),
			offense_is_home
		).clamp_court_margin()
		positions[i] = ChoreographyBeat.PlayerCourtPosition.new(offense_lineup.player_ids[i], offense_side, off_norm)

		var def_jx: float = (rng.next_double() - 0.5) * 0.025
		var def_jy: float = (rng.next_double() - 0.5) * 0.035
		var def_norm: CourtPoint = _orient_point(
			CourtPoint.new(minf(RIGHT_HOOP_X - 0.02, offense_slots[i].x + defender_lag_x + def_jx), offense_slots[i].y + def_jy),
			offense_is_home
		).clamp_court_margin()
		positions[Lineup.REQUIRED_SIZE + i] = ChoreographyBeat.PlayerCourtPosition.new(defense_lineup.player_ids[i], defense_side, def_norm)
	return positions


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
