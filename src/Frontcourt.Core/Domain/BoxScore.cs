using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;

namespace Frontcourt.Core.Domain
{
    public sealed class PlayerBoxScore
    {
        public string PlayerId { get; }
        public string PlayerName { get; }
        public int JerseyNumber { get; }
        public PrimaryPosition PrimaryPosition { get; }
        public int SecondsPlayed { get; }
        public int FieldGoalsMade { get; }
        public int FieldGoalsAttempted { get; }
        public int ThreePointersMade { get; }
        public int ThreePointersAttempted { get; }
        public int FreeThrowsMade { get; }
        public int FreeThrowsAttempted { get; }
        public int OffensiveRebounds { get; }
        public int DefensiveRebounds { get; }
        public int Assists { get; }
        public int Steals { get; }
        public int Blocks { get; }
        public int Turnovers { get; }
        public int PersonalFouls { get; }

        public int Points => (2 * (FieldGoalsMade - ThreePointersMade)) + (3 * ThreePointersMade) + FreeThrowsMade;
        public int TotalRebounds => OffensiveRebounds + DefensiveRebounds;

        public PlayerBoxScore(
            string playerId,
            string playerName,
            int jerseyNumber,
            PrimaryPosition primaryPosition,
            int secondsPlayed,
            int fieldGoalsMade,
            int fieldGoalsAttempted,
            int threePointersMade,
            int threePointersAttempted,
            int freeThrowsMade,
            int freeThrowsAttempted,
            int offensiveRebounds,
            int defensiveRebounds,
            int assists,
            int steals,
            int blocks,
            int turnovers,
            int personalFouls)
        {
            PlayerId = playerId ?? throw new ArgumentNullException(nameof(playerId));
            PlayerName = playerName ?? throw new ArgumentNullException(nameof(playerName));
            JerseyNumber = jerseyNumber;
            PrimaryPosition = primaryPosition;
            SecondsPlayed = secondsPlayed;
            FieldGoalsMade = fieldGoalsMade;
            FieldGoalsAttempted = fieldGoalsAttempted;
            ThreePointersMade = threePointersMade;
            ThreePointersAttempted = threePointersAttempted;
            FreeThrowsMade = freeThrowsMade;
            FreeThrowsAttempted = freeThrowsAttempted;
            OffensiveRebounds = offensiveRebounds;
            DefensiveRebounds = defensiveRebounds;
            Assists = assists;
            Steals = steals;
            Blocks = blocks;
            Turnovers = turnovers;
            PersonalFouls = personalFouls;
        }
    }

    public sealed class FranchiseBoxScore
    {
        public string FranchiseId { get; }
        public string FranchiseName { get; }
        public string Abbreviation { get; }
        public IReadOnlyList<PlayerBoxScore> Players { get; }
        public int TotalSecondsPlayed { get; }
        public int Points { get; }
        public int FieldGoalsMade { get; }
        public int FieldGoalsAttempted { get; }
        public int ThreePointersMade { get; }
        public int ThreePointersAttempted { get; }
        public int FreeThrowsMade { get; }
        public int FreeThrowsAttempted { get; }
        public int OffensiveRebounds { get; }
        public int DefensiveRebounds { get; }
        public int TotalRebounds => OffensiveRebounds + DefensiveRebounds;
        public int Assists { get; }
        public int Steals { get; }
        public int Blocks { get; }
        public int Turnovers { get; }
        public int PersonalFouls { get; }

        public FranchiseBoxScore(
            string franchiseId,
            string franchiseName,
            string abbreviation,
            IEnumerable<PlayerBoxScore> players)
        {
            FranchiseId = franchiseId ?? throw new ArgumentNullException(nameof(franchiseId));
            FranchiseName = franchiseName ?? throw new ArgumentNullException(nameof(franchiseName));
            Abbreviation = abbreviation ?? throw new ArgumentNullException(nameof(abbreviation));

            if (players == null)
            {
                throw new ArgumentNullException(nameof(players));
            }

            var list = new List<PlayerBoxScore>(players);
            Players = new ReadOnlyCollection<PlayerBoxScore>(list);

            var seconds = 0;
            var points = 0;
            var fgm = 0;
            var fga = 0;
            var tpm = 0;
            var tpa = 0;
            var ftm = 0;
            var fta = 0;
            var orb = 0;
            var drb = 0;
            var ast = 0;
            var stl = 0;
            var blk = 0;
            var tov = 0;
            var pf = 0;

            for (var i = 0; i < list.Count; i++)
            {
                var p = list[i];
                seconds += p.SecondsPlayed;
                points += p.Points;
                fgm += p.FieldGoalsMade;
                fga += p.FieldGoalsAttempted;
                tpm += p.ThreePointersMade;
                tpa += p.ThreePointersAttempted;
                ftm += p.FreeThrowsMade;
                fta += p.FreeThrowsAttempted;
                orb += p.OffensiveRebounds;
                drb += p.DefensiveRebounds;
                ast += p.Assists;
                stl += p.Steals;
                blk += p.Blocks;
                tov += p.Turnovers;
                pf += p.PersonalFouls;
            }

            TotalSecondsPlayed = seconds;
            Points = points;
            FieldGoalsMade = fgm;
            FieldGoalsAttempted = fga;
            ThreePointersMade = tpm;
            ThreePointersAttempted = tpa;
            FreeThrowsMade = ftm;
            FreeThrowsAttempted = fta;
            OffensiveRebounds = orb;
            DefensiveRebounds = drb;
            Assists = ast;
            Steals = stl;
            Blocks = blk;
            Turnovers = tov;
            PersonalFouls = pf;
        }
    }

    public sealed class MatchBoxScore
    {
        public FranchiseBoxScore Home { get; }
        public FranchiseBoxScore Away { get; }
        public int PeriodsPlayed { get; }
        public int OvertimeCount { get; }
        public int HomeMissedLiveShots { get; }
        public int AwayMissedLiveShots { get; }

        public MatchBoxScore(
            FranchiseBoxScore home,
            FranchiseBoxScore away,
            int periodsPlayed,
            int overtimeCount,
            int homeMissedLiveShots,
            int awayMissedLiveShots)
        {
            Home = home ?? throw new ArgumentNullException(nameof(home));
            Away = away ?? throw new ArgumentNullException(nameof(away));
            PeriodsPlayed = periodsPlayed;
            OvertimeCount = overtimeCount;
            HomeMissedLiveShots = homeMissedLiveShots;
            AwayMissedLiveShots = awayMissedLiveShots;
        }
    }
}
