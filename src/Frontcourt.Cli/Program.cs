using System;
using System.Diagnostics;
using Frontcourt.Core.Domain;
using Frontcourt.Core.Simulation;

namespace Frontcourt.Cli
{
    internal static class Program
    {
        private const ulong DefaultSeed = 42UL;

        private static int Main(string[] args)
        {
            if (!TryParseSeed(args, out var seed, out var error))
            {
                Console.Error.WriteLine(error);
                Console.Error.WriteLine("Usage: Frontcourt.Cli [exhibition] [--seed <ulong>]");
                return 1;
            }

            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var simulator = new MatchSimulator(MatchConfig.Default, home, away, seed);

            var stopwatch = Stopwatch.StartNew();
            var finalMatch = simulator.SimulateToEnd();
            stopwatch.Stop();

            PrintSummary(finalMatch, stopwatch.Elapsed);
            return 0;
        }

        private static bool TryParseSeed(string[] args, out ulong seed, out string error)
        {
            seed = DefaultSeed;
            error = string.Empty;

            var i = 0;
            if (args.Length > 0 && string.Equals(args[0], "exhibition", StringComparison.OrdinalIgnoreCase))
            {
                i = 1;
            }

            while (i < args.Length)
            {
                if (string.Equals(args[i], "--seed", StringComparison.OrdinalIgnoreCase))
                {
                    if (i + 1 >= args.Length)
                    {
                        error = "Missing value for --seed.";
                        return false;
                    }

                    if (!ulong.TryParse(args[i + 1], out seed))
                    {
                        error = $"Invalid --seed value '{args[i + 1]}'. Expected an unsigned 64-bit integer.";
                        return false;
                    }

                    i += 2;
                    continue;
                }

                error = $"Unknown argument '{args[i]}'.";
                return false;
            }

            return true;
        }

        private static void PrintSummary(Match match, TimeSpan elapsed)
        {
            var box = match.BoxScore;
            var otTag = box.OvertimeCount switch
            {
                0 => string.Empty,
                1 => " (OT)",
                _ => $" ({box.OvertimeCount}OT)"
            };

            Console.WriteLine($"Frontcourt Exhibition Match | Seed: {match.Seed}");
            Console.WriteLine($"Final: {box.Away.FranchiseName} ({box.Away.Abbreviation}) {box.Away.Points} @ {box.Home.FranchiseName} ({box.Home.Abbreviation}) {box.Home.Points}{otTag}");
            Console.WriteLine($"Periods: {box.PeriodsPlayed} | Possessions: {match.PossessionCount} | Elapsed: {elapsed.TotalMilliseconds:F2} ms");
            Console.WriteLine($"Final RNG State: {match.RngState}");
            Console.WriteLine();

            PrintFranchiseBoxScore(box.Away);
            Console.WriteLine();
            PrintFranchiseBoxScore(box.Home);
        }

        private static void PrintFranchiseBoxScore(FranchiseBoxScore franchise)
        {
            Console.WriteLine($"{franchise.FranchiseName} ({franchise.Abbreviation})");
            Console.WriteLine($"{"PLAYER",-20} {"POS",-4} {"MIN",6} {"PTS",4} {"FG",7} {"3PT",7} {"FT",7} {"ORB",4} {"DRB",4} {"REB",4} {"AST",4} {"STL",4} {"BLK",4} {"TOV",4} {"PF",3}");
            Console.WriteLine(new string('-', 99));

            foreach (var p in franchise.Players)
            {
                var fg = $"{p.FieldGoalsMade}-{p.FieldGoalsAttempted}";
                var tp = $"{p.ThreePointersMade}-{p.ThreePointersAttempted}";
                var ft = $"{p.FreeThrowsMade}-{p.FreeThrowsAttempted}";
                Console.WriteLine($"{p.PlayerName,-20} {p.PrimaryPosition,-4} {FormatMinutes(p.SecondsPlayed),6} {p.Points,4} {fg,7} {tp,7} {ft,7} {p.OffensiveRebounds,4} {p.DefensiveRebounds,4} {p.TotalRebounds,4} {p.Assists,4} {p.Steals,4} {p.Blocks,4} {p.Turnovers,4} {p.PersonalFouls,3}");
            }

            Console.WriteLine(new string('-', 99));
            var totalFg = $"{franchise.FieldGoalsMade}-{franchise.FieldGoalsAttempted}";
            var totalTp = $"{franchise.ThreePointersMade}-{franchise.ThreePointersAttempted}";
            var totalFt = $"{franchise.FreeThrowsMade}-{franchise.FreeThrowsAttempted}";
            Console.WriteLine($"{"TOTAL",-20} {"", -4} {FormatMinutes(franchise.TotalSecondsPlayed),6} {franchise.Points,4} {totalFg,7} {totalTp,7} {totalFt,7} {franchise.OffensiveRebounds,4} {franchise.DefensiveRebounds,4} {franchise.TotalRebounds,4} {franchise.Assists,4} {franchise.Steals,4} {franchise.Blocks,4} {franchise.Turnovers,4} {franchise.PersonalFouls,3}");
        }

        private static string FormatMinutes(int totalSeconds)
        {
            var minutes = totalSeconds / 60;
            var seconds = totalSeconds % 60;
            return $"{minutes}:{seconds:D2}";
        }
    }
}
