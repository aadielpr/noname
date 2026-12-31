extends GutTest

var _temp_base: String = ""


func before_each() -> void:
	_temp_base = "/tmp/fc_godot_persistence_test_%d_%d" % [Time.get_ticks_usec(), randi()]
	DirAccess.make_dir_recursive_absolute(_temp_base)


func after_each() -> void:
	_remove_dir_recursive(_temp_base)


func test_core_scripts_have_zero_sqlite_node_control_or_cli_dependencies() -> void:
	var cli_tokens: Array[String] = ["scripts/cli/", "CliRunner"]
	var cli_files: Array[String] = []
	_collect_gd_files("res://scripts/cli", cli_files)
	assert_gt(cli_files.size(), 0)
	for cli_path in cli_files:
		cli_tokens.append(cli_path.get_file().get_basename())
		var cli_text: String = FileAccess.get_file_as_string(cli_path)
		for line in cli_text.split("\n"):
			var trimmed: String = line.strip_edges()
			if trimmed.begins_with("class_name "):
				cli_tokens.append(trimmed.trim_prefix("class_name ").strip_edges())

	var files: Array[String] = []
	_collect_gd_files("res://scripts/core", files)
	assert_gt(files.size(), 10)
	for path in files:
		var text: String = FileAccess.get_file_as_string(path)
		assert_false(text.contains("SQLite"), "Core file %s must not reference SQLite" % path)
		assert_false(text.contains("extends Node"), "Core file %s must not extend Node" % path)
		assert_false(text.contains("extends Control"), "Core file %s must not extend Control" % path)
		for token in cli_tokens:
			assert_false(text.contains(token), "Core file %s must not reference CLI symbol '%s'" % [path, token])


func test_open_write_close_reopen_round_trips_and_wal_checkpoints() -> void:
	var expected: LeagueRecord = _sample_record("league-smoke-01", "Frontcourt Smoke League", 1)
	var store := SqliteLeagueStore.new(_temp_base)
	var session: SqliteLeagueSession = store.open_league(expected.league_id)
	assert_not_null(session)
	assert_eq(session.schema_version, 1)
	assert_true(FileAccess.file_exists(session.database_path))
	assert_true(session.upsert_record(expected))

	var cp: WalCheckpointResult = session.close()
	assert_true(cp.has_no_uncheckpointed_frames)
	assert_true(cp.equals(session.last_checkpoint_result))

	var wal_path: String = session.database_path + "-wal"
	if FileAccess.file_exists(wal_path):
		var f := FileAccess.open(wal_path, FileAccess.READ)
		assert_eq(f.get_length(), 0)
		f.close()

	# Reopen and verify exact equality
	var reopened: SqliteLeagueSession = store.open_league(expected.league_id)
	assert_not_null(reopened)
	assert_eq(reopened.schema_version, 1)
	var actual: LeagueRecord = reopened.read_record(expected.league_id)
	assert_not_null(actual)
	assert_true(expected.equals(actual))
	reopened.close()

	# Copy .db standalone and confirm it opens cleanly
	var copy_base: String = _temp_base.path_join("copied")
	var copy_saves: String = copy_base.path_join("saves")
	DirAccess.make_dir_recursive_absolute(copy_saves)
	var copy_db_path: String = copy_saves.path_join(expected.league_id + ".db")
	DirAccess.copy_absolute(session.database_path, copy_db_path)

	var copy_store := SqliteLeagueStore.new(copy_base)
	var copy_session: SqliteLeagueSession = copy_store.open_league(expected.league_id)
	assert_not_null(copy_session)
	assert_true(expected.equals(copy_session.read_record(expected.league_id)))
	copy_session.close()


func test_upsert_updates_row_and_missing_returns_null() -> void:
	var store := SqliteLeagueStore.new(_temp_base)
	var session: SqliteLeagueSession = store.open_league("league-upsert")
	assert_not_null(session)
	assert_null(session.read_record("missing-league"))

	var initial: LeagueRecord = _sample_record("league-upsert", "Initial Name", 1)
	var updated := LeagueRecord.new(
		"league-upsert",
		"Updated Name",
		2,
		Xoshiro256PlusPlus.new(999).capture_state(),
		LeaguePayload.new(1, "bos", "lal", 720, 300, PackedStringArray(["season-2", "playoffs"]))
	)
	assert_true(session.upsert_record(initial))
	assert_true(initial.equals(session.read_record("league-upsert")))
	assert_true(session.upsert_record(updated))
	assert_true(updated.equals(session.read_record("league-upsert")))
	session.close()


func test_rejects_newer_schema_version_and_path_traversal_ids() -> void:
	var saves_dir: String = _temp_base.path_join("saves")
	DirAccess.make_dir_recursive_absolute(saves_dir)
	var future_db_path: String = saves_dir.path_join("future-league.db")
	var seed_db := SQLite.new()
	seed_db.path = future_db_path
	seed_db.verbosity_level = SQLite.QUIET
	assert_true(seed_db.open_db())
	assert_true(seed_db.query("PRAGMA user_version = 99;"))
	seed_db.close_db()

	var store := SqliteLeagueStore.new(_temp_base)
	assert_null(store.open_league("future-league"))
	assert_true(store.last_error.contains("99"))
	assert_push_error("newer than supported")

	for bad_id in ["", "   ", "../escape", "..\\escape", "nested/league", "bad..name", ".."]:
		assert_null(store.open_league(bad_id))
		assert_push_error("League ID")


func test_close_is_idempotent_and_rejects_post_close_and_mismatch() -> void:
	var store := SqliteLeagueStore.new(_temp_base)
	var session: SqliteLeagueSession = store.open_league("league-closed")
	assert_not_null(session)

	var other: LeagueRecord = _sample_record("other-league", "Other", 1)
	assert_false(session.upsert_record(other))
	assert_push_error("does not match")

	var record: LeagueRecord = _sample_record("league-closed", "Closed League", 1)
	assert_true(session.upsert_record(record))
	var cp1: WalCheckpointResult = session.close()
	var cp2: WalCheckpointResult = session.close()
	assert_true(cp1.equals(cp2))
	assert_false(session.upsert_record(record))
	assert_push_error("closed")
	assert_null(session.read_record("league-closed"))
	assert_push_error("closed")


func _sample_record(league_id: String, league_name: String, season_number: int) -> LeagueRecord:
	var rng := Xoshiro256PlusPlus.new(20261225)
	rng.next_u64()
	var payload := LeaguePayload.new(
		1,
		"home-crimson",
		"away-royal",
		720,
		300,
		PackedStringArray(["exhibition", "mirror-72", "milestone-0"])
	)
	return LeagueRecord.new(league_id, league_name, season_number, rng.capture_state(), payload)


func _collect_gd_files(dir_path: String, out_files: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while not name.is_empty():
		if not name.begins_with("."):
			var full: String = dir_path.path_join(name)
			if dir.current_is_dir():
				_collect_gd_files(full, out_files)
			elif name.ends_with(".gd"):
				out_files.append(full)
		name = dir.get_next()
	dir.list_dir_end()


func _remove_dir_recursive(path: String) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name: String = dir.get_next()
	while not name.is_empty():
		if name != "." and name != "..":
			var full: String = path.path_join(name)
			if dir.current_is_dir():
				_remove_dir_recursive(full)
			else:
				DirAccess.remove_absolute(full)
		name = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(path)
