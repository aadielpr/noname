class_name ExhibitionFactory
extends RefCounted

const HOME_TEMPLATE: Array[Dictionary] = [
	{"name": "Marcus Cole", "jersey": 1, "pos": PrimaryPosition.Position.PG},
	{"name": "Devon Price", "jersey": 4, "pos": PrimaryPosition.Position.SG},
	{"name": "Jalen Brooks", "jersey": 7, "pos": PrimaryPosition.Position.SF},
	{"name": "Toby Mercer", "jersey": 15, "pos": PrimaryPosition.Position.PF},
	{"name": "Andre Hayes", "jersey": 32, "pos": PrimaryPosition.Position.C},
	{"name": "Caleb Foster", "jersey": 2, "pos": PrimaryPosition.Position.PG},
	{"name": "Nolan Grant", "jersey": 10, "pos": PrimaryPosition.Position.SG},
	{"name": "Eli Warren", "jersey": 12, "pos": PrimaryPosition.Position.SF},
	{"name": "Darius Bell", "jersey": 21, "pos": PrimaryPosition.Position.PF},
	{"name": "Victor Stone", "jersey": 24, "pos": PrimaryPosition.Position.C},
	{"name": "Owen Carter", "jersey": 5, "pos": PrimaryPosition.Position.SG},
	{"name": "Isaac Cruz", "jersey": 18, "pos": PrimaryPosition.Position.SF},
]

const AWAY_TEMPLATE: Array[Dictionary] = [
	{"name": "Julian Reid", "jersey": 0, "pos": PrimaryPosition.Position.PG},
	{"name": "Miles Bennett", "jersey": 3, "pos": PrimaryPosition.Position.SG},
	{"name": "Trevor Shaw", "jersey": 11, "pos": PrimaryPosition.Position.SF},
	{"name": "Gavin Ortiz", "jersey": 22, "pos": PrimaryPosition.Position.PF},
	{"name": "Malcolm Dunn", "jersey": 44, "pos": PrimaryPosition.Position.C},
	{"name": "Lucas Perry", "jersey": 6, "pos": PrimaryPosition.Position.PG},
	{"name": "Bryce Kelly", "jersey": 8, "pos": PrimaryPosition.Position.SG},
	{"name": "Jordan Ward", "jersey": 14, "pos": PrimaryPosition.Position.SF},
	{"name": "Roman Diaz", "jersey": 25, "pos": PrimaryPosition.Position.PF},
	{"name": "Kenji Sato", "jersey": 34, "pos": PrimaryPosition.Position.C},
	{"name": "Damon Ross", "jersey": 9, "pos": PrimaryPosition.Position.PG},
	{"name": "Parker Flynn", "jersey": 20, "pos": PrimaryPosition.Position.PF},
]


static func create_mirror_72_matchup() -> Dictionary:
	var home: Franchise = _create_franchise("home-red", "Crimson Hawks", "CRM", HOME_TEMPLATE)
	var away: Franchise = _create_franchise("away-blu", "Royal Harbor", "RYL", AWAY_TEMPLATE)
	return {"home": home, "away": away}


static func _create_franchise(
	franchise_id: String,
	franchise_name: String,
	abbreviation: String,
	template: Array[Dictionary]
) -> Franchise:
	var players: Array[Player] = []
	var starters: PackedStringArray = PackedStringArray()
	for i in range(template.size()):
		var entry: Dictionary = template[i]
		var id: String = "%s-p%02d" % [franchise_id, i + 1]
		players.append(Player.new(
			id,
			entry["name"],
			entry["jersey"],
			entry["pos"],
			PlayerAttributes.neutral_mirror_72()
		))
		if i < Lineup.REQUIRED_SIZE:
			starters.append(id)
	return Franchise.new(franchise_id, franchise_name, abbreviation, Roster.new(players), Lineup.new(starters))
