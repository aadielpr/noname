class_name Rotation
extends RefCounted

enum FoulTroublePreset {
	STANDARD,
	PROTECT_STARS,
	PLAY_THROUGH,
}

const TOTAL_REGULATION_MINUTES: int = 240
const MIN_ROTATION_PLAYERS: int = 8
const MAX_ROTATION_PLAYERS: int = 10
const MAX_PLAYER_MINUTES: int = 48

var starting_lineup: Lineup
var target_minutes: Dictionary = {}
var depth_chart: PackedStringArray = PackedStringArray()
var closing_lineup: Lineup
var foul_trouble_preset: FoulTroublePreset


func _init(
	p_starting_lineup: Lineup,
	p_target_minutes: Dictionary = {},
	p_depth_chart: PackedStringArray = PackedStringArray(),
	p_closing_lineup: Lineup = null,
	p_foul_trouble_preset: FoulTroublePreset = FoulTroublePreset.STANDARD
) -> void:
	starting_lineup = Lineup.new(p_starting_lineup.player_ids) if p_starting_lineup != null else null
	target_minutes = p_target_minutes.duplicate()
	depth_chart = p_depth_chart.duplicate()
	closing_lineup = Lineup.new(p_closing_lineup.player_ids) if p_closing_lineup != null else null
	foul_trouble_preset = p_foul_trouble_preset


func clone() -> Rotation:
	return Rotation.new(
		starting_lineup,
		target_minutes,
		depth_chart,
		closing_lineup,
		foul_trouble_preset
	)


func get_target_minutes(player_id: String) -> int:
	return int(target_minutes.get(player_id, 0))


func get_effective_closing_lineup() -> Lineup:
	return closing_lineup if closing_lineup != null else starting_lineup


func is_rotation_player(player_id: String) -> bool:
	return get_target_minutes(player_id) > 0


func get_rotation_player_ids() -> PackedStringArray:
	var result := PackedStringArray()
	for pid in depth_chart:
		if get_target_minutes(pid) > 0:
			result.append(pid)
	for raw_pid in target_minutes.keys():
		var pid: String = str(raw_pid)
		if int(target_minutes[raw_pid]) > 0 and not result.has(pid):
			result.append(pid)
	return result


func depth_rank(player_id: String) -> int:
	for i in range(depth_chart.size()):
		if depth_chart[i] == player_id:
			return i
	return 9999


func validate(roster: Roster, ineligible_ids: Dictionary = {}) -> String:
	if roster == null:
		return "Roster cannot be null."
	if int(foul_trouble_preset) < FoulTroublePreset.STANDARD or int(foul_trouble_preset) > FoulTroublePreset.PLAY_THROUGH:
		return "Invalid FoulTroublePreset value."
	if starting_lineup == null or starting_lineup.player_ids.size() != Lineup.REQUIRED_SIZE:
		return "Rotation must have a valid 5-player Starting Lineup."

	var seen_starters: Dictionary = {}
	for pid in starting_lineup.player_ids:
		if not roster.contains(pid):
			return "Starting Lineup player '%s' is not on the Roster." % pid
		if seen_starters.has(pid):
			return "Duplicate Starting Lineup player '%s'." % pid
		seen_starters[pid] = true
		var p: Player = roster.get_player(pid)
		if p.is_out() or ineligible_ids.has(pid):
			return "Starting Lineup player '%s' is Out or ineligible." % pid

	var total_mins: int = 0
	var active_count: int = 0
	for raw_pid in target_minutes.keys():
		var pid: String = str(raw_pid)
		if not roster.contains(pid):
			return "Target Minutes player '%s' is not on the Roster." % pid
		var mins: int = int(target_minutes[raw_pid])
		if mins < 0 or mins > MAX_PLAYER_MINUTES:
			return "Target Minutes for '%s' must be between 0 and %d (got %d)." % [pid, MAX_PLAYER_MINUTES, mins]
		if mins > 0:
			var p: Player = roster.get_player(pid)
			if p.is_out() or ineligible_ids.has(pid):
				return "Target Minutes player '%s' is Out or ineligible." % pid
			active_count += 1
			total_mins += mins

	if total_mins != TOTAL_REGULATION_MINUTES:
		return "Target Minutes must sum to %d (got %d)." % [TOTAL_REGULATION_MINUTES, total_mins]

	var eligible_count: int = 0
	for p in roster.players:
		if not p.is_out() and not ineligible_ids.has(p.id):
			eligible_count += 1
	var min_required: int = mini(MIN_ROTATION_PLAYERS, eligible_count)
	if active_count < min_required or active_count > MAX_ROTATION_PLAYERS:
		return "Rotation must include between %d and %d players with positive Target Minutes (got %d)." % [min_required, MAX_ROTATION_PLAYERS, active_count]

	for pid in starting_lineup.player_ids:
		if get_target_minutes(pid) <= 0:
			return "Starting Lineup player '%s' must have positive Target Minutes." % pid

	if depth_chart.is_empty():
		return "Depth Chart cannot be empty."
	var seen_depth: Dictionary = {}
	for pid in depth_chart:
		if not roster.contains(pid):
			return "Depth Chart player '%s' is not on the Roster." % pid
		if seen_depth.has(pid):
			return "Duplicate Depth Chart player '%s'." % pid
		seen_depth[pid] = true

	if closing_lineup != null:
		if closing_lineup.player_ids.size() != Lineup.REQUIRED_SIZE:
			return "Closing Lineup must contain exactly %d players." % Lineup.REQUIRED_SIZE
		var seen_close: Dictionary = {}
		for pid in closing_lineup.player_ids:
			if not roster.contains(pid):
				return "Closing Lineup player '%s' is not on the Roster." % pid
			if seen_close.has(pid):
				return "Duplicate Closing Lineup player '%s'." % pid
			seen_close[pid] = true
			var cp: Player = roster.get_player(pid)
			if cp.is_out() or ineligible_ids.has(pid):
				return "Closing Lineup player '%s' is Out or ineligible." % pid

	return ""


static func auto_generate(
	roster: Roster,
	p_starting_lineup: Lineup = null,
	p_preset: FoulTroublePreset = FoulTroublePreset.STANDARD
) -> Rotation:
	if roster == null or roster.players.size() < Lineup.REQUIRED_SIZE:
		push_error("Cannot auto-generate Rotation for null or undersized Roster.")
		return null

	var index_by_id: Dictionary = {}
	var eligible: Array[Player] = []
	var out_players: Array[Player] = []
	for i in range(roster.players.size()):
		var p: Player = roster.players[i]
		index_by_id[p.id] = i
		if p.is_out():
			out_players.append(p)
		else:
			eligible.append(p)

	var starters: Lineup = null
	if p_starting_lineup != null and _is_valid_lineup_for_roster(p_starting_lineup, roster):
		starters = Lineup.new(p_starting_lineup.player_ids)
	else:
		starters = _pick_default_starters(eligible, index_by_id)

	var starter_players: Array[Player] = []
	var bench_eligible: Array[Player] = []
	for p in eligible:
		if starters.contains(p.id):
			starter_players.append(p)
		else:
			bench_eligible.append(p)

	_sort_players_by_overall_desc(starter_players, index_by_id)
	_sort_players_by_overall_desc(bench_eligible, index_by_id)

	var desired_bench_count: int = mini(4, bench_eligible.size())
	var main_bench: Array[Player] = _pick_balanced_bench(bench_eligible, desired_bench_count)
	var deep_bench: Array[Player] = []
	for p in bench_eligible:
		if not main_bench.has(p):
			deep_bench.append(p)

	var mins_map: Dictionary = _distribute_target_minutes(starter_players, main_bench)

	var depth := PackedStringArray()
	for p in starter_players:
		depth.append(p.id)
	for p in main_bench:
		depth.append(p.id)
	for p in deep_bench:
		depth.append(p.id)
	for p in out_players:
		depth.append(p.id)

	var closing := Lineup.new(starters.player_ids)
	return Rotation.new(starters, mins_map, depth, closing, p_preset)


static func _is_valid_lineup_for_roster(lineup: Lineup, roster: Roster) -> bool:
	if lineup == null or lineup.player_ids.size() != Lineup.REQUIRED_SIZE:
		return false
	var seen: Dictionary = {}
	for pid in lineup.player_ids:
		if seen.has(pid) or not roster.contains(pid):
			return false
		if roster.get_player(pid).is_out():
			return false
		seen[pid] = true
	return true


static func _pick_default_starters(eligible: Array[Player], index_by_id: Dictionary) -> Lineup:
	var sorted: Array[Player] = eligible.duplicate()
	_sort_players_by_overall_desc(sorted, index_by_id)
	var chosen_ids := PackedStringArray()
	var used: Dictionary = {}
	var slots: Array[PrimaryPosition.Position] = [
		PrimaryPosition.Position.PG,
		PrimaryPosition.Position.SG,
		PrimaryPosition.Position.SF,
		PrimaryPosition.Position.PF,
		PrimaryPosition.Position.C,
	]
	for pos in slots:
		var pick: Player = null
		for p in sorted:
			if not used.has(p.id) and p.primary_position == pos:
				pick = p
				break
		if pick == null:
			for p in sorted:
				if not used.has(p.id) and p.has_secondary_position(pos):
					pick = p
					break
		if pick == null:
			for p in sorted:
				if not used.has(p.id):
					pick = p
					break
		if pick != null:
			used[pick.id] = true
			chosen_ids.append(pick.id)
	return Lineup.new(chosen_ids)


static func _pick_balanced_bench(bench_sorted: Array[Player], count: int) -> Array[Player]:
	var picked: Array[Player] = []
	var used: Dictionary = {}
	var role_groups: Array = [
		[PrimaryPosition.Position.PG, PrimaryPosition.Position.SG],
		[PrimaryPosition.Position.SF, PrimaryPosition.Position.SG],
		[PrimaryPosition.Position.PF, PrimaryPosition.Position.SF],
		[PrimaryPosition.Position.C, PrimaryPosition.Position.PF],
	]
	for group in role_groups:
		if picked.size() >= count:
			break
		for p in bench_sorted:
			if used.has(p.id):
				continue
			if group.has(p.primary_position):
				used[p.id] = true
				picked.append(p)
				break
	for p in bench_sorted:
		if picked.size() >= count:
			break
		if not used.has(p.id):
			used[p.id] = true
			picked.append(p)
	return picked


static func _distribute_target_minutes(starters: Array[Player], bench: Array[Player]) -> Dictionary:
	var mins: Dictionary = {}
	var bench_count: int = bench.size()

	if bench_count == 4:
		var s_base: Array[int] = [34, 34, 33, 33, 32]
		var b_base: Array[int] = [21, 19, 18, 16]
		for i in range(starters.size()):
			mins[starters[i].id] = s_base[i]
		for i in range(bench.size()):
			mins[bench[i].id] = b_base[i]
		return mins

	if bench_count == 3:
		var s_base: Array[int] = [35, 35, 34, 34, 32]
		var b_base: Array[int] = [25, 23, 22]
		for i in range(starters.size()):
			mins[starters[i].id] = s_base[i]
		for i in range(bench.size()):
			mins[bench[i].id] = b_base[i]
		return mins

	# Fallback for small healthy rosters (< 8 healthy players)
	var all_rot: Array[Player] = []
	all_rot.append_array(starters)
	all_rot.append_array(bench)
	var remaining: int = TOTAL_REGULATION_MINUTES
	for i in range(all_rot.size()):
		var share: int = mini(MAX_PLAYER_MINUTES, int(remaining / (all_rot.size() - i)))
		mins[all_rot[i].id] = share
		remaining -= share
	var idx: int = 0
	while remaining > 0 and idx < all_rot.size():
		var pid: String = all_rot[idx].id
		if int(mins[pid]) < MAX_PLAYER_MINUTES:
			mins[pid] = int(mins[pid]) + 1
			remaining -= 1
		idx = (idx + 1) % all_rot.size()
	return mins


static func _sort_players_by_overall_desc(players: Array[Player], index_by_id: Dictionary) -> void:
	players.sort_custom(func(a: Player, b: Player) -> bool:
		var ovr_a: int = a.overall
		var ovr_b: int = b.overall
		if ovr_a != ovr_b:
			return ovr_a > ovr_b
		return int(index_by_id.get(a.id, 0)) < int(index_by_id.get(b.id, 0))
	)
