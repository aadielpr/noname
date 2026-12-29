class_name CalibrationScheduleBuilder
extends RefCounted

const EXPECTED_FRANCHISE_COUNT: int = 30
const EXPECTED_CONFERENCE_SIZE: int = 15
const REGULAR_SEASON_DAYS: int = 170
const TARGET_MIN_B2B_PER_FRANCHISE: int = 13
const TARGET_MAX_B2B_PER_FRANCHISE: int = 16


class ScheduledMatch extends RefCounted:
	var match_index: int
	var day_index: int
	var home_franchise_id: String
	var away_franchise_id: String
	var home_is_back_to_back: bool
	var away_is_back_to_back: bool

	func _init(
		p_match_index: int = 0,
		p_day_index: int = 0,
		p_home_franchise_id: String = "",
		p_away_franchise_id: String = "",
		p_home_is_back_to_back: bool = false,
		p_away_is_back_to_back: bool = false
	) -> void:
		match_index = p_match_index
		day_index = p_day_index
		home_franchise_id = p_home_franchise_id
		away_franchise_id = p_away_franchise_id
		home_is_back_to_back = p_home_is_back_to_back
		away_is_back_to_back = p_away_is_back_to_back


static func build_82_match_schedule(
	franchises: Array[Franchise],
	conferences: Dictionary,
	seed_value: int = 1
) -> Array[ScheduledMatch]:
	var east_ids: Array[String] = []
	var west_ids: Array[String] = []
	for f in franchises:
		if f == null:
			continue
		var conf: String = str(conferences.get(f.id, ""))
		if conf == BenchmarkLeague.CONFERENCE_EAST:
			east_ids.append(f.id)
		elif conf == BenchmarkLeague.CONFERENCE_WEST:
			west_ids.append(f.id)

	if franchises.size() != EXPECTED_FRANCHISE_COUNT or east_ids.size() != EXPECTED_CONFERENCE_SIZE or west_ids.size() != EXPECTED_CONFERENCE_SIZE:
		push_error(
			"CalibrationScheduleBuilder requires 30 Franchises split 15 East / 15 West (got %d total, %d East, %d West)."
			% [franchises.size(), east_ids.size(), west_ids.size()]
		)
		return []

	var rng := Xoshiro256PlusPlus.new(seed_value)
	_shuffle_strings(east_ids, rng)
	_shuffle_strings(west_ids, rng)

	# Build exact 1,230 directed matchups (41 home / 41 away per Franchise):
	# - Inter-conference: every East vs every West twice (1H, 1A) -> 450 matches (15H/15A each)
	# - Intra-conference: Z_15 circulant construction -> 390 per conference (26H/26A each)
	var matchups: Array[Array] = []
	for e_id in east_ids:
		for w_id in west_ids:
			matchups.append([e_id, w_id])
			matchups.append([w_id, e_id])

	_append_conference_matchups(matchups, east_ids)
	_append_conference_matchups(matchups, west_ids)
	_shuffle_matchups(matchups, rng)

	# Pack matchups onto a 170-day Regular Season calendar.
	# Since 81 + 81 = 162 < 170, every matchup is mathematically guaranteed >= 8 conflict-free days.
	var played_days: Dictionary = {}
	var b2b_counts: Dictionary = {}
	for f in franchises:
		played_days[f.id] = {}
		b2b_counts[f.id] = 0

	var day_load: PackedInt32Array = PackedInt32Array()
	day_load.resize(REGULAR_SEASON_DAYS)
	for d in range(REGULAR_SEASON_DAYS):
		day_load[d] = 0

	var placed: Array[Array] = []
	for m_idx in range(matchups.size()):
		var pair: Array = matchups[m_idx]
		var home_id: String = str(pair[0])
		var away_id: String = str(pair[1])
		var h_days: Dictionary = played_days[home_id]
		var a_days: Dictionary = played_days[away_id]
		var h_b2b: int = int(b2b_counts[home_id])
		var a_b2b: int = int(b2b_counts[away_id])

		var best_day: int = -1
		var best_cost: int = 1_000_000_000
		var start_offset: int = rng.next_int_max(REGULAR_SEASON_DAYS)

		for step in range(REGULAR_SEASON_DAYS):
			var d: int = (start_offset + step) % REGULAR_SEASON_DAYS
			if h_days.has(d) or a_days.has(d):
				continue

			var cost: int = day_load[d] * 4
			cost += _day_fatigue_cost(h_days, h_b2b, d)
			cost += _day_fatigue_cost(a_days, a_b2b, d)
			if cost < best_cost:
				best_cost = cost
				best_day = d

		h_days[best_day] = true
		a_days[best_day] = true
		b2b_counts[home_id] = h_b2b + _count_new_b2bs(h_days, best_day)
		b2b_counts[away_id] = a_b2b + _count_new_b2bs(a_days, best_day)
		day_load[best_day] = day_load[best_day] + 1
		placed.append([best_day, home_id, away_id])

	placed.sort_custom(func(a: Array, b: Array) -> bool:
		if int(a[0]) != int(b[0]):
			return int(a[0]) < int(b[0])
		if str(a[1]) != str(b[1]):
			return str(a[1]) < str(b[1])
		return str(a[2]) < str(b[2])
	)

	var schedule: Array[ScheduledMatch] = []
	for i in range(placed.size()):
		var entry: Array = placed[i]
		var day_idx: int = int(entry[0])
		var home_id: String = str(entry[1])
		var away_id: String = str(entry[2])
		var home_b2b: bool = (played_days[home_id] as Dictionary).has(day_idx - 1)
		var away_b2b: bool = (played_days[away_id] as Dictionary).has(day_idx - 1)
		schedule.append(ScheduledMatch.new(i, day_idx, home_id, away_id, home_b2b, away_b2b))

	return schedule


static func _append_conference_matchups(matchups: Array[Array], conf_ids: Array[String]) -> void:
	var n: int = conf_ids.size() # 15
	# Distances 1..5: 4 matches per pair (2H / 2A) -> 20H / 20A per team
	for dist in range(1, 6):
		for i in range(n):
			var a: String = conf_ids[i]
			var b: String = conf_ids[(i + dist) % n]
			matchups.append([a, b])
			matchups.append([a, b])
			matchups.append([b, a])
			matchups.append([b, a])
	# Distances 6..7: 3 matches per pair (2 forward + 1 reverse) -> 6H / 6A per team
	for dist in range(6, 8):
		for i in range(n):
			var a: String = conf_ids[i]
			var b: String = conf_ids[(i + dist) % n]
			matchups.append([a, b])
			matchups.append([a, b])
			matchups.append([b, a])


static func _day_fatigue_cost(team_days: Dictionary, current_b2b: int, d: int) -> int:
	var prev1: bool = team_days.has(d - 1)
	var next1: bool = team_days.has(d + 1)
	var adj: int = (1 if prev1 else 0) + (1 if next1 else 0)
	if adj == 0:
		return 0

	var cost: int = 0
	var prev2: bool = team_days.has(d - 2)
	var next2: bool = team_days.has(d + 2)
	# Strongly avoid 3-in-3 nights
	if (prev1 and prev2) or (prev1 and next1) or (next1 and next2):
		cost += 10000

	if current_b2b + adj <= TARGET_MIN_B2B_PER_FRANCHISE:
		cost -= 8 * adj
	elif current_b2b + adj <= TARGET_MAX_B2B_PER_FRANCHISE:
		cost += 20 * adj
	else:
		cost += 400 * adj
	return cost


static func _count_new_b2bs(team_days: Dictionary, d: int) -> int:
	var added: int = 0
	if team_days.has(d - 1):
		added += 1
	if team_days.has(d + 1):
		added += 1
	return added


static func _shuffle_strings(arr: Array[String], rng: Xoshiro256PlusPlus) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.next_int_max(i + 1)
		var tmp: String = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp


static func _shuffle_matchups(arr: Array[Array], rng: Xoshiro256PlusPlus) -> void:
	for i in range(arr.size() - 1, 0, -1):
		var j: int = rng.next_int_max(i + 1)
		var tmp: Array = arr[i]
		arr[i] = arr[j]
		arr[j] = tmp
