extends GutTest


func test_rotation_auto_generate_builds_valid_240_min_plan_for_12_to_15_player_rosters() -> void:
	for roster_size in [12, 13, 14, 15]:
		var roster: Roster = _build_varied_roster("fr-%d" % roster_size, roster_size)
		var rot: Rotation = Rotation.auto_generate(roster)
		assert_not_null(rot)
		assert_eq(rot.validate(roster), "", "Auto-generated rotation for %d-player roster should be valid." % roster_size)
		assert_eq(rot.foul_trouble_preset, Rotation.FoulTroublePreset.STANDARD)
		assert_eq(rot.starting_lineup.player_ids.size(), Lineup.REQUIRED_SIZE)
		assert_not_null(rot.closing_lineup)
		assert_eq(rot.closing_lineup.player_ids.size(), Lineup.REQUIRED_SIZE)
		assert_eq(rot.depth_chart.size(), roster_size)

		var total_minutes: int = 0
		var active_count: int = 0
		for pid in rot.target_minutes.keys():
			var mins: int = int(rot.target_minutes[pid])
			total_minutes += mins
			if mins > 0:
				active_count += 1
		assert_eq(total_minutes, Rotation.TOTAL_REGULATION_MINUTES)
		assert_between(active_count, Rotation.MIN_ROTATION_PLAYERS, Rotation.MAX_ROTATION_PLAYERS)

		for starter_id in rot.starting_lineup.player_ids:
			assert_between(rot.get_target_minutes(starter_id), 28, 38)


func test_rotation_auto_generate_skips_out_players_and_respects_custom_starters() -> void:
	var roster: Roster = _build_varied_roster("inj", 12)
	roster.players[0].injury_status = InjuryStatus.Status.OUT
	var rot: Rotation = Rotation.auto_generate(roster)
	assert_eq(rot.validate(roster), "")
	assert_false(rot.starting_lineup.contains(roster.players[0].id))
	assert_eq(rot.get_target_minutes(roster.players[0].id), 0)

	var roster2: Roster = _build_varied_roster("cust", 12)
	var custom_starters := Lineup.new(PackedStringArray([
		roster2.players[5].id,
		roster2.players[6].id,
		roster2.players[7].id,
		roster2.players[8].id,
		roster2.players[9].id,
	]))
	var rot2: Rotation = Rotation.auto_generate(roster2, custom_starters, Rotation.FoulTroublePreset.PROTECT_STARS)
	assert_eq(rot2.validate(roster2), "")
	assert_eq(rot2.foul_trouble_preset, Rotation.FoulTroublePreset.PROTECT_STARS)
	for sid in custom_starters.player_ids:
		assert_true(rot2.starting_lineup.contains(sid))
		assert_gt(rot2.get_target_minutes(sid), 0)


func test_rotation_validation_rejects_invalid_configurations() -> void:
	var roster: Roster = _build_varied_roster("val", 12)
	var valid_rot: Rotation = Rotation.auto_generate(roster)
	assert_eq(valid_rot.validate(roster), "")

	# Wrong minute sum (239)
	var bad_sum: Rotation = valid_rot.clone()
	var first_starter: String = bad_sum.starting_lineup.player_ids[0]
	bad_sum.target_minutes[first_starter] = int(bad_sum.target_minutes[first_starter]) - 1
	assert_false(bad_sum.validate(roster).is_empty())

	# Too few rotation players (7 players summing to 240)
	var too_few: Rotation = valid_rot.clone()
	too_few.target_minutes = {}
	for i in range(5):
		too_few.target_minutes[roster.players[i].id] = 40
	too_few.target_minutes[roster.players[5].id] = 20
	too_few.target_minutes[roster.players[6].id] = 20
	assert_false(too_few.validate(roster).is_empty())

	# Too many rotation players (11 players summing to 240)
	var too_many: Rotation = valid_rot.clone()
	too_many.target_minutes = {}
	for i in range(10):
		too_many.target_minutes[roster.players[i].id] = 22
	too_many.target_minutes[roster.players[10].id] = 20
	assert_false(too_many.validate(roster).is_empty())

	# Starter with 0 target minutes
	var zero_starter: Rotation = valid_rot.clone()
	var s0: String = zero_starter.starting_lineup.player_ids[0]
	var s1: String = zero_starter.starting_lineup.player_ids[1]
	zero_starter.target_minutes[s1] = int(zero_starter.target_minutes[s1]) + int(zero_starter.target_minutes[s0])
	zero_starter.target_minutes[s0] = 0
	assert_false(zero_starter.validate(roster).is_empty())

	# Unknown player in closing lineup
	var bad_close: Rotation = valid_rot.clone()
	bad_close.closing_lineup = Lineup.new(PackedStringArray([
		"nonexistent-p1",
		roster.players[1].id,
		roster.players[2].id,
		roster.players[3].id,
		roster.players[4].id,
	]))
	assert_false(bad_close.validate(roster).is_empty())

	# Optional closing_lineup = null is valid
	var null_close: Rotation = valid_rot.clone()
	null_close.closing_lineup = null
	assert_eq(null_close.validate(roster), "")

	# Duplicate in depth_chart
	var dup_depth: Rotation = valid_rot.clone()
	dup_depth.depth_chart = PackedStringArray([roster.players[0].id, roster.players[0].id])
	assert_false(dup_depth.validate(roster).is_empty())

	# Clone isolation
	var cloned: Rotation = valid_rot.clone()
	cloned.target_minutes[first_starter] = 10
	assert_ne(cloned.get_target_minutes(first_starter), valid_rot.get_target_minutes(first_starter))


func _build_varied_roster(prefix: String, count: int) -> Roster:
	var positions: Array[PrimaryPosition.Position] = [
		PrimaryPosition.Position.PG,
		PrimaryPosition.Position.SG,
		PrimaryPosition.Position.SF,
		PrimaryPosition.Position.PF,
		PrimaryPosition.Position.C,
	]
	var players: Array[Player] = []
	for i in range(count):
		var pos: PrimaryPosition.Position = positions[i % 5]
		var rating: int = clampi(82 - i * 2, 58, 86)
		var attrs := PlayerAttributes.new(
			rating, rating, rating, rating, rating, rating, rating, rating,
			rating, rating, rating, rating, rating, rating, rating, rating
		)
		players.append(Player.new(
			"%s-p%02d" % [prefix, i + 1],
			"Player %d" % (i + 1),
			i + 1,
			pos,
			attrs
		))
	return Roster.new(players)
