class_name SqliteLeagueStore
extends RefCounted

const CURRENT_SCHEMA_VERSION: int = 1

var base_data_path: String
var supported_schema_version: int
var last_error: String = ""


func _init(p_base_data_path: String, p_supported_schema_version: int = CURRENT_SCHEMA_VERSION) -> void:
	if p_base_data_path.strip_edges().is_empty():
		last_error = "Base data path cannot be empty or whitespace."
		push_error(last_error)
	if p_supported_schema_version < 1:
		last_error = "Supported schema version must be at least 1."
		push_error(last_error)
	base_data_path = p_base_data_path
	supported_schema_version = p_supported_schema_version


func open_league(league_id: String) -> SqliteLeagueSession:
	last_error = ""
	if base_data_path.strip_edges().is_empty():
		last_error = "Base data path cannot be empty or whitespace."
		push_error(last_error)
		return null

	var validation_err: String = validate_league_id(league_id)
	if not validation_err.is_empty():
		last_error = validation_err
		push_error(last_error)
		return null

	var absolute_base: String = ProjectSettings.globalize_path(base_data_path) if base_data_path.begins_with("user://") else base_data_path
	var saves_dir: String = absolute_base.path_join("saves")
	var mk_err: int = DirAccess.make_dir_recursive_absolute(saves_dir)
	if mk_err != OK and mk_err != ERR_ALREADY_EXISTS:
		last_error = "Failed to create saves directory '%s' (err %d)." % [saves_dir, mk_err]
		push_error(last_error)
		return null

	var db_path: String = saves_dir.path_join(league_id + ".db")
	var session := SqliteLeagueSession.new(league_id, db_path, supported_schema_version)
	if not session.is_valid:
		last_error = session.last_error
		return null
	return session


static func validate_league_id(league_id: String) -> String:
	if league_id.strip_edges().is_empty():
		return "League ID cannot be empty or whitespace."
	if league_id.contains("..") or league_id.contains("/") or league_id.contains("\\") or league_id.contains(":"):
		return "League ID '%s' contains invalid path characters." % league_id
	if league_id.get_file() != league_id:
		return "League ID '%s' must be a plain filename without directory segments." % league_id
	return ""
