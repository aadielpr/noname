using System.Collections.Generic;
using Frontcourt.Core.Domain;

namespace Frontcourt.Core.Simulation
{
    public static class ExhibitionFactory
    {
        private static readonly (string Name, int Jersey, PrimaryPosition Position)[] HomeTemplate =
        {
            ("Marcus Cole", 1, PrimaryPosition.PG),
            ("Devon Price", 4, PrimaryPosition.SG),
            ("Jalen Brooks", 7, PrimaryPosition.SF),
            ("Toby Mercer", 15, PrimaryPosition.PF),
            ("Andre Hayes", 32, PrimaryPosition.C),
            ("Caleb Foster", 2, PrimaryPosition.PG),
            ("Nolan Grant", 10, PrimaryPosition.SG),
            ("Eli Warren", 12, PrimaryPosition.SF),
            ("Darius Bell", 21, PrimaryPosition.PF),
            ("Victor Stone", 24, PrimaryPosition.C),
            ("Owen Carter", 5, PrimaryPosition.SG),
            ("Isaac Cruz", 18, PrimaryPosition.SF)
        };

        private static readonly (string Name, int Jersey, PrimaryPosition Position)[] AwayTemplate =
        {
            ("Julian Reid", 0, PrimaryPosition.PG),
            ("Miles Bennett", 3, PrimaryPosition.SG),
            ("Trevor Shaw", 11, PrimaryPosition.SF),
            ("Gavin Ortiz", 22, PrimaryPosition.PF),
            ("Malcolm Dunn", 44, PrimaryPosition.C),
            ("Lucas Perry", 6, PrimaryPosition.PG),
            ("Bryce Kelly", 8, PrimaryPosition.SG),
            ("Jordan Ward", 14, PrimaryPosition.SF),
            ("Roman Diaz", 25, PrimaryPosition.PF),
            ("Kenji Sato", 34, PrimaryPosition.C),
            ("Damon Ross", 9, PrimaryPosition.PG),
            ("Parker Flynn", 20, PrimaryPosition.PF)
        };

        public static (Franchise Home, Franchise Away) CreateMirror72Matchup()
        {
            var home = CreateFranchise("home-red", "Crimson Hawks", "CRM", HomeTemplate);
            var away = CreateFranchise("away-blu", "Royal Harbor", "RYL", AwayTemplate);
            return (home, away);
        }

        private static Franchise CreateFranchise(
            string franchiseId,
            string franchiseName,
            string abbreviation,
            (string Name, int Jersey, PrimaryPosition Position)[] template)
        {
            var players = new List<Player>(template.Length);
            var starters = new string[Lineup.RequiredSize];

            for (var i = 0; i < template.Length; i++)
            {
                var entry = template[i];
                var id = $"{franchiseId}-p{i + 1:D2}";
                players.Add(new Player(id, entry.Name, entry.Jersey, entry.Position, PlayerAttributes.NeutralMirror72));
                if (i < Lineup.RequiredSize)
                {
                    starters[i] = id;
                }
            }

            return new Franchise(franchiseId, franchiseName, abbreviation, new Roster(players), new Lineup(starters));
        }
    }
}
