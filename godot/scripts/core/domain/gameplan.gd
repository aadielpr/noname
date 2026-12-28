class_name Gameplan
extends RefCounted

enum PaceDial {
	SLOW,
	NORMAL,
	FAST,
}

enum OffensiveGlassDial {
	GET_BACK,
	BALANCED,
	CRASH_GLASS,
}

enum DefensivePressureDial {
	CONSERVATIVE,
	NORMAL,
	AGGRESSIVE,
}

enum DoubleTeamMode {
	OFF,
	AUTO_ON_HOT_STAR,
	ALWAYS,
}

enum EndgameToggle {
	AUTO,
	FORCE_ON,
	FORCE_OFF,
}

enum EndgameAction {
	NONE,
	BLEED_CLOCK,
	HURRY_UP_THREE,
	INTENTIONAL_FOUL,
	FOUL_UP_THREE,
}

const MAX_GO_TO_SCORERS: int = 2
const MAX_KEY_MATCHUPS: int = 2


class KeyMatchupOverride extends RefCounted:
	var defender_player_id: String
	var target_player_id: String

	func _init(p_defender_player_id: String = "", p_target_player_id: String = "") -> void:
		defender_player_id = p_defender_player_id
		target_player_id = p_target_player_id

	func clone() -> KeyMatchupOverride:
		return KeyMatchupOverride.new(defender_player_id, target_player_id)


var offensive_scheme: OffensiveScheme.Scheme
var defensive_scheme: DefensiveScheme.Scheme
var pace: PaceDial
var offensive_glass: OffensiveGlassDial
var defensive_pressure: DefensivePressureDial
var go_to_scorer_ids: PackedStringArray
var key_matchups: Array[KeyMatchupOverride]
var double_team_mode: DoubleTeamMode
var double_team_target_id: String
var bleed_clock: EndgameToggle
var hurry_up_three: EndgameToggle
var intentional_foul: EndgameToggle
var foul_up_three: EndgameToggle


func _init(
	p_offensive_scheme: OffensiveScheme.Scheme = OffensiveScheme.Scheme.BALANCED,
	p_defensive_scheme: DefensiveScheme.Scheme = DefensiveScheme.Scheme.BALANCED_MAN,
	p_pace: PaceDial = PaceDial.NORMAL,
	p_offensive_glass: OffensiveGlassDial = OffensiveGlassDial.BALANCED,
	p_defensive_pressure: DefensivePressureDial = DefensivePressureDial.NORMAL,
	p_go_to_scorer_ids: PackedStringArray = PackedStringArray(),
	p_key_matchups: Array[KeyMatchupOverride] = [],
	p_double_team_mode: DoubleTeamMode = DoubleTeamMode.OFF,
	p_double_team_target_id: String = "",
	p_bleed_clock: EndgameToggle = EndgameToggle.AUTO,
	p_hurry_up_three: EndgameToggle = EndgameToggle.AUTO,
	p_intentional_foul: EndgameToggle = EndgameToggle.AUTO,
	p_foul_up_three: EndgameToggle = EndgameToggle.AUTO
) -> void:
	offensive_scheme = p_offensive_scheme
	defensive_scheme = p_defensive_scheme
	pace = p_pace
	offensive_glass = p_offensive_glass
	defensive_pressure = p_defensive_pressure
	go_to_scorer_ids = p_go_to_scorer_ids.duplicate()
	key_matchups = []
	for km in p_key_matchups:
		key_matchups.append(km.clone() if km != null else null)
	double_team_mode = p_double_team_mode
	double_team_target_id = p_double_team_target_id
	bleed_clock = p_bleed_clock
	hurry_up_three = p_hurry_up_three
	intentional_foul = p_intentional_foul
	foul_up_three = p_foul_up_three


static func default_gameplan() -> Gameplan:
	return Gameplan.new()


func clone() -> Gameplan:
	return Gameplan.new(
		offensive_scheme,
		defensive_scheme,
		pace,
		offensive_glass,
		defensive_pressure,
		go_to_scorer_ids,
		key_matchups,
		double_team_mode,
		double_team_target_id,
		bleed_clock,
		hurry_up_three,
		intentional_foul,
		foul_up_three
	)


func find_defender_override_for_target(target_player_id: String) -> String:
	if target_player_id.is_empty():
		return ""
	for km in key_matchups:
		if km != null and km.target_player_id == target_player_id:
			return km.defender_player_id
	return ""


func find_target_override_for_defender(defender_player_id: String) -> String:
	if defender_player_id.is_empty():
		return ""
	for km in key_matchups:
		if km != null and km.defender_player_id == defender_player_id:
			return km.target_player_id
	return ""


func go_to_priority_rank(player_id: String) -> int:
	if player_id.is_empty():
		return 0
	for i in range(go_to_scorer_ids.size()):
		if go_to_scorer_ids[i] == player_id:
			return i + 1
	return 0


func validate(
	own_roster: Roster,
	opp_roster: Roster = null,
	own_ineligible_ids: Dictionary = {},
	opp_ineligible_ids: Dictionary = {}
) -> String:
	if int(offensive_scheme) < 0 or int(offensive_scheme) >= OffensiveScheme.all().size():
		return "Invalid OffensiveScheme value."
	if int(defensive_scheme) < 0 or int(defensive_scheme) >= DefensiveScheme.all().size():
		return "Invalid DefensiveScheme value."
	if int(pace) < PaceDial.SLOW or int(pace) > PaceDial.FAST:
		return "Invalid PaceDial value."
	if int(offensive_glass) < OffensiveGlassDial.GET_BACK or int(offensive_glass) > OffensiveGlassDial.CRASH_GLASS:
		return "Invalid OffensiveGlassDial value."
	if int(defensive_pressure) < DefensivePressureDial.CONSERVATIVE or int(defensive_pressure) > DefensivePressureDial.AGGRESSIVE:
		return "Invalid DefensivePressureDial value."
	if int(double_team_mode) < DoubleTeamMode.OFF or int(double_team_mode) > DoubleTeamMode.ALWAYS:
		return "Invalid DoubleTeamMode value."
	for toggle in [bleed_clock, hurry_up_three, intentional_foul, foul_up_three]:
		if int(toggle) < EndgameToggle.AUTO or int(toggle) > EndgameToggle.FORCE_OFF:
			return "Invalid EndgameToggle value."

	if go_to_scorer_ids.size() > MAX_GO_TO_SCORERS:
		return "At most %d Go-To Scorers may be pinned." % MAX_GO_TO_SCORERS
	var seen_go_to: Dictionary = {}
	for pid in go_to_scorer_ids:
		if pid.strip_edges().is_empty():
			return "Go-To Scorer player id cannot be empty."
		if seen_go_to.has(pid):
			return "Duplicate Go-To Scorer player id '%s'." % pid
		seen_go_to[pid] = true
		var err: String = _validate_roster_player(own_roster, own_ineligible_ids, pid, "Go-To Scorer", "the Roster")
		if not err.is_empty():
			return err

	if key_matchups.size() > MAX_KEY_MATCHUPS:
		return "At most %d key-matchup overrides are allowed." % MAX_KEY_MATCHUPS
	var seen_defenders: Dictionary = {}
	var seen_targets: Dictionary = {}
	for km in key_matchups:
		if km == null:
			return "Key-matchup override cannot be null."
		if km.defender_player_id.strip_edges().is_empty():
			return "Key-matchup defender id cannot be empty."
		if km.target_player_id.strip_edges().is_empty():
			return "Key-matchup target id cannot be empty."
		if seen_defenders.has(km.defender_player_id):
			return "Duplicate key-matchup defender '%s'." % km.defender_player_id
		if seen_targets.has(km.target_player_id):
			return "Duplicate key-matchup target '%s'." % km.target_player_id
		seen_defenders[km.defender_player_id] = true
		seen_targets[km.target_player_id] = true
		var def_err: String = _validate_roster_player(own_roster, own_ineligible_ids, km.defender_player_id, "Key-matchup defender", "the Roster")
		if not def_err.is_empty():
			return def_err
		var tgt_err: String = _validate_roster_player(opp_roster, opp_ineligible_ids, km.target_player_id, "Key-matchup target", "the opposing Roster")
		if not tgt_err.is_empty():
			return tgt_err

	if not double_team_target_id.is_empty():
		if double_team_target_id.strip_edges().is_empty():
			return "Double-team target id cannot be whitespace."
		var dt_err: String = _validate_roster_player(opp_roster, opp_ineligible_ids, double_team_target_id, "Double-team target", "the opposing Roster")
		if not dt_err.is_empty():
			return dt_err

	return ""


static func _validate_roster_player(
	roster: Roster,
	ineligible_ids: Dictionary,
	player_id: String,
	role_label: String,
	roster_label: String
) -> String:
	if roster == null:
		return ""
	if not roster.contains(player_id):
		return "%s '%s' is not on %s." % [role_label, player_id, roster_label]
	var p: Player = roster.get_player(player_id)
	if p.is_out() or ineligible_ids.has(player_id):
		return "%s '%s' is Out or ineligible." % [role_label, player_id]
	return ""
