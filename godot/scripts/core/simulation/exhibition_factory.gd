class_name ExhibitionFactory
extends RefCounted


static func create_mirror_72_matchup() -> Dictionary:
	var matchup: BenchmarkLeagueFactory.CalibrationMatchup = BenchmarkLeagueFactory.create_exhibition_mirror_72_matchup()
	return {"home": matchup.home, "away": matchup.away}
