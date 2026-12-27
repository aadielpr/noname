class_name SqliteLeagueSession
extends RefCounted

var league_id: String
var database_path: String
var schema_version: int = 0
var last_checkpoint_result: WalCheckpointResult
var last_error: String = ""
var is_valid: bool = false
var is_closed: bool = false

var _db: SQLite


func _init(
	p_league_id: String,
	p_database_path: String,
	p_supported_schema_version: int = SqliteLeagueStore.CURRENT_SCHEMA_VERSION
) -> void:
	league_id = p_league_id
	database_path = p_database_path

	if p_league_id.strip_edges().is_empty():
		last_error = "League ID cannot be empty or whitespace."
		push_error(last_error)
		return
	if p_database_path.strip_edges().is_empty():
		last_error = "Database path cannot be empty or whitespace."
		push_error(last_error)
		return
	if p_supported_schema_version < 1:
		last_error = "Supported schema version must be at least 1."
		push_error(last_error)
		return

	var db := SQLite.new()
	db.path = p_database_path
	db.verbosity_level = SQLite.QUIET
	if not db.open_db():
		last_error = "Failed to open SQLite database '%s': %s" % [p_database_path, db.error_message]
		push_error(last_error)
		return

	if not db.query("PRAGMA user_version;"):
		last_error = "Failed to query PRAGMA user_version: %s" % db.error_message
		db.close_db()
		push_error(last_error)
		return

	var current_version: int = 0
	if not db.query_result.is_empty():
		current_version = int(_get_col(db.query_result[0], "user_version", 0))

	if current_version > p_supported_schema_version:
		last_error = "Database '%s' has schema version %d, which is newer than supported version %d." % [
			p_database_path, current_version, p_supported_schema_version
		]
		db.close_db()
		push_error(last_error)
		return

	if not db.query("PRAGMA journal_mode = WAL;"):
		last_error = "Failed to enable WAL mode: %s" % db.error_message
		db.close_db()
		push_error(last_error)
		return

	var create_sql: String = (
		"CREATE TABLE IF NOT EXISTS league_records ("
		+ "league_id TEXT PRIMARY KEY, "
		+ "league_name TEXT NOT NULL, "
		+ "season_number INTEGER NOT NULL, "
		+ "rng_state_hex TEXT NOT NULL, "
		+ "payload_json TEXT NOT NULL"
		+ ");"
	)
	if not db.query(create_sql):
		last_error = "Failed to create league_records table: %s" % db.error_message
		db.close_db()
		push_error(last_error)
		return

	if current_version < p_supported_schema_version:
		if not db.query("PRAGMA user_version = %d;" % p_supported_schema_version):
			last_error = "Failed to update PRAGMA user_version: %s" % db.error_message
			db.close_db()
			push_error(last_error)
			return

	if not db.query("PRAGMA user_version;"):
		last_error = "Failed to re-read PRAGMA user_version: %s" % db.error_message
		db.close_db()
		push_error(last_error)
		return

	schema_version = int(_get_col(db.query_result[0], "user_version", 0))
	_db = db
	is_valid = true


func upsert_record(record: LeagueRecord) -> bool:
	last_error = ""
	if is_closed or not is_valid:
		last_error = "SqliteLeagueSession is closed."
		push_error(last_error)
		return false
	if record == null:
		last_error = "LeagueRecord cannot be null."
		push_error(last_error)
		return false
	if record.league_id != league_id:
		last_error = "Record league ID '%s' does not match open session league ID '%s'." % [record.league_id, league_id]
		push_error(last_error)
		return false

	var payload_json: String = JSON.stringify(record.payload.to_dict())
	var sql: String = (
		"INSERT OR REPLACE INTO league_records "
		+ "(league_id, league_name, season_number, rng_state_hex, payload_json) "
		+ "VALUES (?, ?, ?, ?, ?);"
	)
	var ok: bool = _db.query_with_bindings(sql, [
		record.league_id,
		record.league_name,
		record.season_number,
		record.rng_state.to_hex_string(),
		payload_json,
	])
	if not ok:
		last_error = "Failed to upsert league record: %s" % _db.error_message
		push_error(last_error)
		return false
	return true


func read_record(target_league_id: String) -> LeagueRecord:
	last_error = ""
	if is_closed or not is_valid:
		last_error = "SqliteLeagueSession is closed."
		push_error(last_error)
		return null
	if target_league_id.strip_edges().is_empty():
		last_error = "League ID cannot be empty or whitespace."
		push_error(last_error)
		return null

	var sql: String = (
		"SELECT league_id, league_name, season_number, rng_state_hex, payload_json "
		+ "FROM league_records WHERE league_id = ? LIMIT 1;"
	)
	if not _db.query_with_bindings(sql, [target_league_id]):
		last_error = "Failed to read league record: %s" % _db.error_message
		push_error(last_error)
		return null

	if _db.query_result.is_empty():
		return null

	var row: Dictionary = _db.query_result[0]
	var payload_json: String = str(_get_col(row, "payload_json", ""))
	var parsed: Variant = JSON.parse_string(payload_json)
	if typeof(parsed) != TYPE_DICTIONARY:
		last_error = "Corrupt payload JSON for league '%s'." % target_league_id
		push_error(last_error)
		return null

	var payload: LeaguePayload = LeaguePayload.from_dict(parsed as Dictionary)
	var rng_state: Xoshiro256PlusPlusState = Xoshiro256PlusPlusState.parse(str(_get_col(row, "rng_state_hex", "")))
	if payload == null or rng_state == null:
		last_error = "Failed to hydrate LeagueRecord for '%s'." % target_league_id
		push_error(last_error)
		return null

	return LeagueRecord.new(
		str(_get_col(row, "league_id", "")),
		str(_get_col(row, "league_name", "")),
		int(_get_col(row, "season_number", 0)),
		rng_state,
		payload
	)


func close() -> WalCheckpointResult:
	if is_closed:
		return last_checkpoint_result if last_checkpoint_result != null else WalCheckpointResult.new()
	is_closed = true
	if _db == null or not is_valid:
		return WalCheckpointResult.new()

	var ok: bool = _db.query("PRAGMA wal_checkpoint(TRUNCATE);")
	if not ok or _db.query_result.is_empty():
		last_error = "PRAGMA wal_checkpoint(TRUNCATE) returned no status row."
		_db.close_db()
		_db = null
		push_error(last_error)
		return WalCheckpointResult.new(1, 0, 0)

	var row: Dictionary = _db.query_result[0]
	last_checkpoint_result = WalCheckpointResult.new(
		int(_get_col(row, "busy", 0)),
		int(_get_col(row, "log", 0)),
		int(_get_col(row, "checkpointed", 0))
	)
	_db.close_db()
	_db = null
	return last_checkpoint_result


static func _get_col(row: Dictionary, key: String, default_value: Variant) -> Variant:
	if row.has(key):
		return row[key]
	var sn := StringName(key)
	if row.has(sn):
		return row[sn]
	return default_value
