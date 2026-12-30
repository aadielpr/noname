class_name AutoCoach
extends RefCounted


class _SideMemory extends RefCounted:
	var run_against: int = 0
	var last_timeout_possession: int = -100
	var has_base_dials: bool = false
	var base_pace: Gameplan.PaceDial = Gameplan.PaceDial.NORMAL
	var base_glass: Gameplan.OffensiveGlassDial = Gameplan.OffensiveGlassDial.BALANCED
	var base_pressure: Gameplan.DefensivePressureDial = Gameplan.DefensivePressureDial.NORMAL

	func reset() -> void:
		run_against = 0
		last_timeout_possession = -100
		has_base_dials = false
		base_pace = Gameplan.PaceDial.NORMAL
		base_glass = Gameplan.OffensiveGlassDial.BALANCED
		base_pressure = Gameplan.DefensivePressureDial.NORMAL


var _home_mem: _SideMemory = _SideMemory.new()
var _away_mem: _SideMemory = _SideMemory.new()
var _last_seen_possession: int = 0


func reset() -> void:
	_home_mem.reset()
	_away_mem.reset()
	_last_seen_possession = 0


func observe_possession(result: PossessionResult) -> void:
	if result == null or result.possession_number <= _last_seen_possession:
		return
	_last_seen_possession = result.possession_number
	if result.points_scored > 0:
		if result.offense_side == FranchiseSide.Side.HOME:
			_away_mem.run_against += result.points_scored
			_home_mem.run_against = 0
		else:
			_home_mem.run_against += result.points_scored
			_away_mem.run_against = 0
	if result.period_ended:
		_home_mem.run_against = 0
		_away_mem.run_against = 0


func step_side(
	sim: MatchSimulator,
	side: FranchiseSide.Side,
	last_result: PossessionResult = null,
	subs_only: bool = false
) -> Array[CoachCommand]:
	if sim == null or sim.current_match == null or sim.current_match.is_complete:
		return []
	if last_result != null:
		observe_possession(last_result)

	var emitted: Array[CoachCommand] = []

	# 1. Timeout decision (skipped in human Auto-Subs-only mode)
	if not subs_only:
		var to_cmd: CoachCommand = _decide_timeout_command(sim.current_match, side, sim.is_dead_ball)
		if to_cmd != null:
			var to_res: CoachCommandResult = sim.submit_command(to_cmd)
			if to_res.accepted:
				emitted.append(to_cmd)
				var mem: _SideMemory = _get_memory(side)
				mem.run_against = 0
				mem.last_timeout_possession = sim.current_match.possession_count

	# 2. Substitution decisions (strictly when auto_subs_enabled is true)
	var auto_subs_on: bool = sim.current_match.home_auto_subs_enabled if side == FranchiseSide.Side.HOME else sim.current_match.away_auto_subs_enabled
	if auto_subs_on:
		var pending: Array[PendingSubstitution] = sim.get_pending_substitutions(side)
		var sub_cmds: Array[CoachCommand] = _decide_substitution_commands(sim.current_match, side, sim.is_dead_ball, pending)
		for cmd in sub_cmds:
			var sub_res: CoachCommandResult = sim.submit_command(cmd)
			if sub_res.accepted:
				emitted.append(cmd)

	# 3. Endgame Auto toggle / Gameplan management in final 2:00 of Q4/OT (skipped in human Auto-Subs-only mode)
	if not subs_only:
		var gp_cmd: CoachCommand = _decide_endgame_command(sim.current_match, side)
		if gp_cmd != null:
			var gp_res: CoachCommandResult = sim.submit_command(gp_cmd)
			if gp_res.accepted:
				emitted.append(gp_cmd)

	return emitted


static func simulate_match(
	sim: MatchSimulator,
	home_enabled: bool = true,
	away_enabled: bool = true
) -> MatchState:
	var coach := AutoCoach.new()
	while not sim.current_match.is_complete:
		var res: PossessionResult = sim.step_possession()
		if res == null:
			break
		coach.observe_possession(res)
		if not sim.current_match.is_complete:
			if home_enabled:
				coach.step_side(sim, FranchiseSide.Side.HOME, res)
			if away_enabled:
				coach.step_side(sim, FranchiseSide.Side.AWAY, res)
	return sim.current_match


static func is_in_foul_trouble(
	personal_fouls: int,
	period: int,
	regulation_periods: int,
	clock_seconds_remaining: int,
	preset: Rotation.FoulTroublePreset,
	is_star: bool = false
) -> bool:
	# Final 4:00 of Q4 and all of OT: keep 5-foul starters on court until fouling out at 6
	if period > regulation_periods or (period == regulation_periods and clock_seconds_remaining <= 240):
		return false

	var threshold: int = 6
	match preset:
		Rotation.FoulTroublePreset.PROTECT_STARS:
			if is_star:
				match period:
					1:
						threshold = 2
					2:
						threshold = 2
					3:
						threshold = 3
					_:
						threshold = 4
			else:
				threshold = _standard_foul_threshold(period)
		Rotation.FoulTroublePreset.PLAY_THROUGH:
			match period:
				1:
					threshold = 3
				2:
					threshold = 4
				3:
					threshold = 5
				_:
					threshold = 5
		_:
			threshold = _standard_foul_threshold(period)

	return personal_fouls >= threshold


static func _standard_foul_threshold(period: int) -> int:
	match period:
		1:
			return 2
		2:
			return 3
		3:
			return 4
		_:
			return 5


static func is_garbage_time(
	period: int,
	regulation_periods: int,
	clock_seconds_remaining: int,
	margin_abs: int,
	tuning: SimulationTuningConfig
) -> bool:
	if period != regulation_periods:
		return false
	var early_clock: int = int(tuning.get_value("auto_coach.garbage_time_early_clock_seconds"))
	var early_margin: int = int(tuning.get_value("auto_coach.garbage_time_early_margin"))
	var late_clock: int = int(tuning.get_value("auto_coach.garbage_time_late_clock_seconds"))
	var late_margin: int = int(tuning.get_value("auto_coach.garbage_time_late_margin"))
	return (
		(clock_seconds_remaining <= early_clock and margin_abs >= early_margin)
		or (clock_seconds_remaining <= late_clock and margin_abs >= late_margin)
	)


static func is_closing_time(
	period: int,
	regulation_periods: int,
	clock_seconds_remaining: int,
	margin_abs: int,
	tuning: SimulationTuningConfig
) -> bool:
	if period > regulation_periods:
		return true
	if period < regulation_periods:
		return false
	if is_garbage_time(period, regulation_periods, clock_seconds_remaining, margin_abs, tuning):
		return false
	var close_clock: int = int(tuning.get_value("auto_coach.closing_lineup_clock_seconds"))
	var close_margin: int = int(tuning.get_value("auto_coach.closing_lineup_max_margin"))
	return clock_seconds_remaining <= close_clock and margin_abs <= close_margin


func _get_memory(side: FranchiseSide.Side) -> _SideMemory:
	return _home_mem if side == FranchiseSide.Side.HOME else _away_mem


func _decide_timeout_command(
	state: MatchState,
	side: FranchiseSide.Side,
	is_dead_ball: bool
) -> CoachCommand:
	var budget: TimeoutBudget = state.home_timeouts if side == FranchiseSide.Side.HOME else state.away_timeouts
	if not budget.can_call(state.period, state.config.regulation_periods, state.clock_seconds_remaining):
		return null

	var own_pts: int = state.box_score.home.points if side == FranchiseSide.Side.HOME else state.box_score.away.points
	var opp_pts: int = state.box_score.away.points if side == FranchiseSide.Side.HOME else state.box_score.home.points
	var margin: int = own_pts - opp_pts
	var margin_abs: int = absi(margin)

	if is_garbage_time(state.period, state.config.regulation_periods, state.clock_seconds_remaining, margin_abs, state.config.tuning):
		return null

	var mem: _SideMemory = _get_memory(side)
	var in_final_2m: bool = state.period >= state.config.regulation_periods and state.clock_seconds_remaining <= 120
	var min_gap: int = 2 if in_final_2m else 6
	if state.possession_count - mem.last_timeout_possession < min_gap:
		return null

	# Trigger 1: Late-match stoppage to advance the ball & gain ATO bonus
	var ato_pending: bool = state.home_ato_bonus_pending if side == FranchiseSide.Side.HOME else state.away_ato_bonus_pending
	if in_final_2m and state.offense_side == side and not ato_pending:
		if (margin < 0 and margin >= -6 and state.clock_seconds_remaining <= 75) \
			or (margin == 0 and state.clock_seconds_remaining <= 30):
			return CoachCommand.call_timeout(side)

	# Trigger 2: Stop opponent scoring run (preserve at least 2 timeouts for Q4)
	if not is_dead_ball:
		var run_threshold: int = int(state.config.tuning.get_value("auto_coach.run_timeout_threshold"))
		var reserve_needed: int = 3 if state.period < state.config.regulation_periods else 2
		if mem.run_against >= run_threshold and budget.remaining > reserve_needed and margin_abs <= 18:
			return CoachCommand.call_timeout(side)

	return null


func _decide_substitution_commands(
	state: MatchState,
	side: FranchiseSide.Side,
	is_dead_ball: bool,
	pending_subs: Array[PendingSubstitution]
) -> Array[CoachCommand]:
	var franchise: Franchise = state.home_franchise if side == FranchiseSide.Side.HOME else state.away_franchise
	var lineup: Lineup = state.home_lineup if side == FranchiseSide.Side.HOME else state.away_lineup
	var rotation: Rotation = state.home_rotation if side == FranchiseSide.Side.HOME else state.away_rotation
	if rotation == null:
		rotation = Rotation.auto_generate(franchise.roster, franchise.starting_lineup)
	var energy_map: Dictionary = state.home_player_energy if side == FranchiseSide.Side.HOME else state.away_player_energy
	var manual_locks: Dictionary = state.home_manual_locks if side == FranchiseSide.Side.HOME else state.away_manual_locks
	var injured_out: Dictionary = state.home_injured_out_ids if side == FranchiseSide.Side.HOME else state.away_injured_out_ids
	var franchise_box: FranchiseBoxScore = state.box_score.home if side == FranchiseSide.Side.HOME else state.box_score.away

	var stats_by_id: Dictionary = {}
	for pbox in franchise_box.players:
		stats_by_id[pbox.player_id] = pbox

	var own_pts: int = state.box_score.home.points if side == FranchiseSide.Side.HOME else state.box_score.away.points
	var opp_pts: int = state.box_score.away.points if side == FranchiseSide.Side.HOME else state.box_score.home.points
	var signed_margin: int = own_pts - opp_pts
	var margin_abs: int = absi(signed_margin)

	var tuning: SimulationTuningConfig = state.config.tuning
	var energy_out_threshold: float = float(tuning.get_value("auto_coach.energy_sub_out_threshold"))
	var energy_reenter_threshold: float = float(tuning.get_value("auto_coach.energy_reenter_threshold"))
	var lock_critical_energy: float = float(tuning.get_value("auto_coach.manual_lock_critical_energy"))

	var garbage: bool = is_garbage_time(state.period, state.config.regulation_periods, state.clock_seconds_remaining, margin_abs, tuning)
	if not garbage and state.period == state.config.regulation_periods and signed_margin >= 15 and state.clock_seconds_remaining <= 360:
		garbage = true
	if garbage and signed_margin <= -15 and signed_margin > -22 and state.clock_seconds_remaining > 150:
		garbage = false
	var closing: bool = is_closing_time(state.period, state.config.regulation_periods, state.clock_seconds_remaining, margin_abs, tuning)

	var busy_ids: Dictionary = {}
	for item in pending_subs:
		busy_ids[item.outgoing_player_id] = true
		busy_ids[item.incoming_player_id] = true

	var working_lineup: PackedStringArray = lineup.player_ids.duplicate()
	var max_subs: int = 5 if is_dead_ball else 2

	if garbage:
		return _plan_target_lineup_swaps(
			side,
			franchise.roster,
			rotation,
			working_lineup,
			_pick_garbage_time_five(franchise.roster, rotation, stats_by_id, injured_out, state.config.foul_out_limit),
			energy_map,
			manual_locks,
			injured_out,
			stats_by_id,
			busy_ids,
			state,
			lock_critical_energy,
			max_subs
		)

	if closing:
		var desired_closing: PackedStringArray = _pick_eligible_closing_five(
			franchise.roster,
			rotation,
			stats_by_id,
			injured_out,
			state
		)
		return _plan_target_lineup_swaps(
			side,
			franchise.roster,
			rotation,
			working_lineup,
			desired_closing,
			energy_map,
			manual_locks,
			injured_out,
			stats_by_id,
			busy_ids,
			state,
			lock_critical_energy,
			max_subs
		)

	# Standard Target-Minutes + Stamina + Foul-Trouble rotation
	var cmds: Array[CoachCommand] = []
	var total_reg_seconds: float = float(state.config.regulation_periods * state.config.quarter_length_seconds)
	var elapsed_reg_seconds: float = float(
		mini(state.period - 1, state.config.regulation_periods) * state.config.quarter_length_seconds
		+ (state.config.quarter_length_seconds - state.clock_seconds_remaining)
	)
	var progress: float = clampf(elapsed_reg_seconds / maxf(1.0, total_reg_seconds), 0.0, 1.0)
	var is_quarter_start: bool = is_dead_ball and state.clock_seconds_remaining == state.config.quarter_length_seconds and state.period > 1

	for i in range(working_lineup.size()):
		if cmds.size() >= max_subs:
			break
		var out_id: String = working_lineup[i]
		if busy_ids.has(out_id):
			continue
		var out_box: PlayerBoxScore = stats_by_id[out_id]
		var out_energy: float = float(energy_map.get(out_id, 1.0))
		var in_foul_trouble: bool = _player_in_foul_trouble(rotation, out_id, out_box.personal_fouls, state)

		if _is_protected_by_manual_lock(manual_locks, out_id, out_energy, in_foul_trouble, lock_critical_energy):
			continue

		var out_target_sec: float = float(rotation.get_target_minutes(out_id) * 60)
		var out_pace_delta: float = float(out_box.seconds_played) - (out_target_sec * progress)
		var own_margin: int = own_pts - opp_pts
		var effective_energy_out: float = energy_out_threshold
		var effective_pace_delta_out: float = 120.0
		if state.period >= 2 and own_margin >= 10:
			effective_energy_out = minf(0.86, energy_out_threshold + 0.12)
			effective_pace_delta_out = 45.0
		elif state.period >= 2 and own_margin <= -10:
			effective_energy_out = maxf(0.50, energy_out_threshold - 0.18)
			effective_pace_delta_out = 240.0

		var out_player: Player = franchise.roster.get_player(out_id)
		var slot_pos: PrimaryPosition.Position = PrimaryPosition.slot_position(i)
		var out_fits: bool = out_player.primary_position == slot_pos or out_player.has_secondary_position(slot_pos)

		var should_sub_out: bool = false
		if in_foul_trouble:
			should_sub_out = true
		elif not out_fits:
			should_sub_out = true
		elif out_energy <= effective_energy_out:
			should_sub_out = true
		elif out_target_sec <= 0.0:
			should_sub_out = true
		elif out_pace_delta >= effective_pace_delta_out:
			should_sub_out = true
		elif is_quarter_start and out_pace_delta >= 45.0:
			should_sub_out = true

		if not should_sub_out:
			continue

		var incoming_id: String = _pick_best_replacement(
			franchise.roster,
			rotation,
			working_lineup,
			slot_pos,
			energy_map,
			injured_out,
			stats_by_id,
			busy_ids,
			state,
			progress,
			energy_reenter_threshold,
			in_foul_trouble or out_energy <= effective_energy_out or not out_fits
		)
		if incoming_id.is_empty():
			continue

		# Never replace an in-position player with an out-of-position player unless foul trouble or exhausted
		var in_player: Player = franchise.roster.get_player(incoming_id)
		var in_fits: bool = in_player.primary_position == slot_pos or in_player.has_secondary_position(slot_pos)
		if out_fits and not in_fits and not in_foul_trouble and out_energy > 0.45:
			continue
		if not out_fits and not in_fits and not in_foul_trouble and out_energy > effective_energy_out:
			continue

		# For pure pace-based swaps (not fatigue or foul trouble), require incoming player to be meaningfully behind pace
		if not in_foul_trouble and out_energy > effective_energy_out and out_target_sec > 0.0:
			var in_box: PlayerBoxScore = stats_by_id[incoming_id]
			var in_target_sec: float = float(rotation.get_target_minutes(incoming_id) * 60)
			var in_pace_delta: float = float(in_box.seconds_played) - (in_target_sec * progress)
			var in_energy: float = float(energy_map.get(incoming_id, 1.0))
			if in_pace_delta > -25.0 or in_energy < 0.78:
				continue

		busy_ids[out_id] = true
		busy_ids[incoming_id] = true
		working_lineup[i] = incoming_id
		cmds.append(CoachCommand.queue_substitution(side, out_id, incoming_id, false))

	return cmds


func _plan_target_lineup_swaps(
	side: FranchiseSide.Side,
	roster: Roster,
	rotation: Rotation,
	working_lineup: PackedStringArray,
	desired_five: PackedStringArray,
	energy_map: Dictionary,
	manual_locks: Dictionary,
	injured_out: Dictionary,
	stats_by_id: Dictionary,
	busy_ids: Dictionary,
	state: MatchState,
	lock_critical_energy: float,
	max_subs: int
) -> Array[CoachCommand]:
	var cmds: Array[CoachCommand] = []
	var desired_set: Dictionary = {}
	for pid in desired_five:
		desired_set[pid] = true

	var missing_desired: Array[String] = []
	for pid in desired_five:
		if not working_lineup.has(pid) and not busy_ids.has(pid):
			missing_desired.append(pid)

	if missing_desired.is_empty():
		return cmds

	for i in range(working_lineup.size()):
		if cmds.size() >= max_subs or missing_desired.is_empty():
			break
		var out_id: String = working_lineup[i]
		if desired_set.has(out_id) or busy_ids.has(out_id):
			continue
		var out_box: PlayerBoxScore = stats_by_id[out_id]
		var out_energy: float = float(energy_map.get(out_id, 1.0))
		var in_foul_trouble: bool = _player_in_foul_trouble(rotation, out_id, out_box.personal_fouls, state)
		if _is_protected_by_manual_lock(manual_locks, out_id, out_energy, in_foul_trouble, lock_critical_energy):
			continue

		var slot_pos: PrimaryPosition.Position = PrimaryPosition.slot_position(i)
		var best_idx: int = 0
		var best_score: int = -1
		for j in range(missing_desired.size()):
			var cand: Player = roster.get_player(missing_desired[j])
			var score: int = 2 if cand.primary_position == slot_pos else (1 if cand.has_secondary_position(slot_pos) else 0)
			if score > best_score:
				best_score = score
				best_idx = j
		var in_id: String = missing_desired[best_idx]
		if injured_out.has(in_id):
			missing_desired.remove_at(best_idx)
			continue
		missing_desired.remove_at(best_idx)
		busy_ids[out_id] = true
		busy_ids[in_id] = true
		working_lineup[i] = in_id
		cmds.append(CoachCommand.queue_substitution(side, out_id, in_id, false))

	return cmds


func _pick_eligible_closing_five(
	roster: Roster,
	rotation: Rotation,
	stats_by_id: Dictionary,
	injured_out: Dictionary,
	state: MatchState
) -> PackedStringArray:
	var desired := PackedStringArray()
	var base_closing: Lineup = rotation.get_effective_closing_lineup()
	for pid in base_closing.player_ids:
		if _is_eligible_for_court(roster, pid, stats_by_id, injured_out, state.config.foul_out_limit):
			var pbox: PlayerBoxScore = stats_by_id[pid]
			if not _player_in_foul_trouble(rotation, pid, pbox.personal_fouls, state):
				desired.append(pid)

	# First fallback pass: eligible depth_chart players NOT in foul trouble
	if desired.size() < Lineup.REQUIRED_SIZE:
		for pid in rotation.depth_chart:
			if desired.size() >= Lineup.REQUIRED_SIZE:
				break
			if desired.has(pid):
				continue
			if _is_eligible_for_court(roster, pid, stats_by_id, injured_out, state.config.foul_out_limit):
				var pbox: PlayerBoxScore = stats_by_id[pid]
				if not _player_in_foul_trouble(rotation, pid, pbox.personal_fouls, state):
					desired.append(pid)

	# Second fallback pass: any eligible depth_chart player if roster is depleted by fouls
	if desired.size() < Lineup.REQUIRED_SIZE:
		for pid in rotation.depth_chart:
			if desired.size() >= Lineup.REQUIRED_SIZE:
				break
			if desired.has(pid):
				continue
			if _is_eligible_for_court(roster, pid, stats_by_id, injured_out, state.config.foul_out_limit):
				desired.append(pid)

	return desired


func _pick_garbage_time_five(
	roster: Roster,
	rotation: Rotation,
	stats_by_id: Dictionary,
	injured_out: Dictionary,
	foul_out_limit: int
) -> PackedStringArray:
	var candidates: Array[String] = []
	for p in roster.players:
		if _is_eligible_for_court(roster, p.id, stats_by_id, injured_out, foul_out_limit):
			candidates.append(p.id)

	candidates.sort_custom(func(a: String, b: String) -> bool:
		var mins_a: int = rotation.get_target_minutes(a)
		var mins_b: int = rotation.get_target_minutes(b)
		if mins_a != mins_b:
			return mins_a < mins_b
		return rotation.depth_rank(a) > rotation.depth_rank(b)
	)

	var desired := PackedStringArray()
	var used: Dictionary = {}
	for slot_idx in range(Lineup.REQUIRED_SIZE):
		var slot_pos: PrimaryPosition.Position = PrimaryPosition.slot_position(slot_idx)
		var picked: String = ""
		for pid in candidates:
			if used.has(pid):
				continue
			if roster.get_player(pid).primary_position == slot_pos:
				picked = pid
				break
		if picked.is_empty():
			for pid in candidates:
				if used.has(pid):
					continue
				if roster.get_player(pid).has_secondary_position(slot_pos):
					picked = pid
					break
		if picked.is_empty():
			for pid in candidates:
				if not used.has(pid):
					picked = pid
					break
		if not picked.is_empty():
			used[picked] = true
			desired.append(picked)
	return desired


func _pick_best_replacement(
	roster: Roster,
	rotation: Rotation,
	working_lineup: PackedStringArray,
	needed_position: PrimaryPosition.Position,
	energy_map: Dictionary,
	injured_out: Dictionary,
	stats_by_id: Dictionary,
	busy_ids: Dictionary,
	state: MatchState,
	progress: float,
	energy_reenter_threshold: float,
	urgent: bool
) -> String:
	var best_id: String = ""
	var best_score: float = -1e9

	var has_positional_rotation_candidate: bool = false
	for pid in rotation.depth_chart:
		if working_lineup.has(pid) or busy_ids.has(pid):
			continue
		if not _is_eligible_for_court(roster, pid, stats_by_id, injured_out, state.config.foul_out_limit):
			continue
		var pbox_check: PlayerBoxScore = stats_by_id[pid]
		if _player_in_foul_trouble(rotation, pid, pbox_check.personal_fouls, state):
			continue
		if rotation.get_target_minutes(pid) > 0:
			var p_check: Player = roster.get_player(pid)
			var e_check: float = float(energy_map.get(pid, 1.0))
			if (urgent or e_check >= 0.76) and (p_check.primary_position == needed_position or p_check.has_secondary_position(needed_position)):
				has_positional_rotation_candidate = true
				break

	for pid in rotation.depth_chart:
		if working_lineup.has(pid) or busy_ids.has(pid):
			continue
		if not _is_eligible_for_court(roster, pid, stats_by_id, injured_out, state.config.foul_out_limit):
			continue
		var pbox: PlayerBoxScore = stats_by_id[pid]
		var target_mins: int = rotation.get_target_minutes(pid)
		if _player_in_foul_trouble(rotation, pid, pbox.personal_fouls, state):
			continue

		var p: Player = roster.get_player(pid)
		var fits_position: bool = p.primary_position == needed_position or p.has_secondary_position(needed_position)
		var energy: float = float(energy_map.get(pid, 1.0))
		if not urgent and target_mins <= 0 and (has_positional_rotation_candidate or not fits_position):
			continue
		if not urgent and energy < 0.76:
			continue

		var pos_bonus: float = 220.0 if p.primary_position == needed_position else (140.0 if p.has_secondary_position(needed_position) else 0.0)
		var target_sec: float = float(target_mins * 60)
		var pace_deficit_mins: float = ((target_sec * progress) - float(pbox.seconds_played)) / 60.0
		var rot_bonus: float = 30.0 if target_mins > 0 else -40.0
		var energy_bonus: float = energy * 25.0 + (8.0 if energy >= energy_reenter_threshold else 0.0)
		var depth_tiebreak: float = -0.05 * float(rotation.depth_rank(pid))

		var score: float = rot_bonus + pos_bonus + (pace_deficit_mins * 12.0) + energy_bonus + depth_tiebreak
		if score > best_score:
			best_score = score
			best_id = pid

	return best_id


func _decide_endgame_command(state: MatchState, side: FranchiseSide.Side) -> CoachCommand:
	var in_final_2m: bool = state.period >= state.config.regulation_periods and state.clock_seconds_remaining <= 120
	var gp: Gameplan = state.home_gameplan if side == FranchiseSide.Side.HOME else state.away_gameplan
	if gp == null:
		return null

	var mem: _SideMemory = _get_memory(side)
	var own_pts: int = state.box_score.home.points if side == FranchiseSide.Side.HOME else state.box_score.away.points
	var opp_pts: int = state.box_score.away.points if side == FranchiseSide.Side.HOME else state.box_score.home.points
	var margin: int = own_pts - opp_pts

	if not in_final_2m:
		if mem.has_base_dials and (gp.pace != mem.base_pace or gp.offensive_glass != mem.base_glass or gp.defensive_pressure != mem.base_pressure):
			var restored: Gameplan = gp.clone()
			restored.pace = mem.base_pace
			restored.offensive_glass = mem.base_glass
			restored.defensive_pressure = mem.base_pressure
			mem.has_base_dials = false
			return CoachCommand.update_gameplan(side, restored)
		mem.has_base_dials = false
		return null

	if not mem.has_base_dials:
		mem.base_pace = gp.pace
		mem.base_glass = gp.offensive_glass
		mem.base_pressure = gp.defensive_pressure
		mem.has_base_dials = true

	var desired_pace: Gameplan.PaceDial = mem.base_pace
	var desired_glass: Gameplan.OffensiveGlassDial = mem.base_glass
	var desired_pressure: Gameplan.DefensivePressureDial = mem.base_pressure

	if margin > 0 and margin <= 8 and gp.bleed_clock == Gameplan.EndgameToggle.AUTO:
		desired_pace = Gameplan.PaceDial.SLOW
	elif margin < 0 and margin >= -12 and gp.hurry_up_three == Gameplan.EndgameToggle.AUTO:
		desired_pace = Gameplan.PaceDial.FAST
		if gp.intentional_foul == Gameplan.EndgameToggle.AUTO:
			desired_pressure = Gameplan.DefensivePressureDial.AGGRESSIVE

	if desired_pace != gp.pace or desired_glass != gp.offensive_glass or desired_pressure != gp.defensive_pressure:
		var updated: Gameplan = gp.clone()
		updated.pace = desired_pace
		updated.offensive_glass = desired_glass
		updated.defensive_pressure = desired_pressure
		return CoachCommand.update_gameplan(side, updated)

	return null


static func _is_star_player(rotation: Rotation, player_id: String) -> bool:
	return rotation.starting_lineup.contains(player_id) or rotation.get_target_minutes(player_id) >= 28


static func _player_in_foul_trouble(
	rotation: Rotation,
	player_id: String,
	personal_fouls: int,
	state: MatchState
) -> bool:
	return is_in_foul_trouble(
		personal_fouls,
		state.period,
		state.config.regulation_periods,
		state.clock_seconds_remaining,
		rotation.foul_trouble_preset,
		_is_star_player(rotation, player_id)
	)


static func _is_protected_by_manual_lock(
	manual_locks: Dictionary,
	player_id: String,
	energy: float,
	in_foul_trouble: bool,
	lock_critical_energy: float
) -> bool:
	return int(manual_locks.get(player_id, 0)) > 0 and not in_foul_trouble and energy >= lock_critical_energy


static func _is_eligible_for_court(
	roster: Roster,
	player_id: String,
	stats_by_id: Dictionary,
	injured_out: Dictionary,
	foul_out_limit: int
) -> bool:
	if not roster.contains(player_id) or injured_out.has(player_id):
		return false
	var p: Player = roster.get_player(player_id)
	if p.is_out():
		return false
	var pbox: PlayerBoxScore = stats_by_id.get(player_id, null)
	if pbox == null or pbox.personal_fouls >= foul_out_limit:
		return false
	return true
