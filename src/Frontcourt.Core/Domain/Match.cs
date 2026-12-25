using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using Frontcourt.Core.Random;

namespace Frontcourt.Core.Domain
{
    public sealed class Match
    {
        public MatchConfig Config { get; }
        public Franchise HomeFranchise { get; }
        public Franchise AwayFranchise { get; }
        public ulong Seed { get; }
        public int Period { get; }
        public int ClockSecondsRemaining { get; }
        public int ShotClockSecondsRemaining { get; }
        public bool IsComplete { get; }
        public FranchiseSide OffenseSide { get; }
        public Lineup HomeLineup { get; }
        public Lineup AwayLineup { get; }
        public int HomePeriodFouls { get; }
        public int AwayPeriodFouls { get; }
        public TimeoutBudget HomeTimeouts { get; }
        public TimeoutBudget AwayTimeouts { get; }
        public MatchBoxScore BoxScore { get; }
        public int PossessionCount { get; }
        public Xoshiro256PlusPlusState RngState { get; }
        public IReadOnlyList<Timeout> Timeouts { get; }

        public Match(
            MatchConfig config,
            Franchise homeFranchise,
            Franchise awayFranchise,
            ulong seed,
            int period,
            int clockSecondsRemaining,
            int shotClockSecondsRemaining,
            bool isComplete,
            FranchiseSide offenseSide,
            Lineup homeLineup,
            Lineup awayLineup,
            int homePeriodFouls,
            int awayPeriodFouls,
            TimeoutBudget homeTimeouts,
            TimeoutBudget awayTimeouts,
            MatchBoxScore boxScore,
            int possessionCount,
            Xoshiro256PlusPlusState rngState,
            IReadOnlyList<Timeout>? timeouts = null)
        {
            Config = config ?? throw new ArgumentNullException(nameof(config));
            HomeFranchise = homeFranchise ?? throw new ArgumentNullException(nameof(homeFranchise));
            AwayFranchise = awayFranchise ?? throw new ArgumentNullException(nameof(awayFranchise));
            Seed = seed;
            Period = period;
            ClockSecondsRemaining = clockSecondsRemaining;
            ShotClockSecondsRemaining = shotClockSecondsRemaining;
            IsComplete = isComplete;
            OffenseSide = offenseSide;
            HomeLineup = homeLineup ?? throw new ArgumentNullException(nameof(homeLineup));
            AwayLineup = awayLineup ?? throw new ArgumentNullException(nameof(awayLineup));
            HomePeriodFouls = homePeriodFouls;
            AwayPeriodFouls = awayPeriodFouls;
            HomeTimeouts = homeTimeouts;
            AwayTimeouts = awayTimeouts;
            BoxScore = boxScore ?? throw new ArgumentNullException(nameof(boxScore));
            PossessionCount = possessionCount;
            RngState = rngState;
            Timeouts = timeouts != null
                ? new ReadOnlyCollection<Timeout>(new List<Timeout>(timeouts))
                : new ReadOnlyCollection<Timeout>(new List<Timeout>());
        }
    }
}
