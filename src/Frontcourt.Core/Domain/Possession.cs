using System;

namespace Frontcourt.Core.Domain
{
    public enum PossessionOutcome
    {
        MadeTwoPoint,
        MissedTwoPoint,
        MadeThreePoint,
        MissedThreePoint,
        Turnover,
        ShootingFoul,
        BonusFoul,
        NonShootingFoul
    }

    public sealed class PossessionResult
    {
        public int PossessionNumber { get; }
        public int PeriodBefore { get; }
        public int PeriodAfter { get; }
        public int ClockSecondsBefore { get; }
        public int ClockSecondsAfter { get; }
        public int ClockElapsedSeconds { get; }
        public bool PeriodEnded { get; }
        public bool OvertimeStarted { get; }
        public bool MatchEnded { get; }
        public bool EndedOnDeadBall { get; }
        public FranchiseSide OffenseSide { get; }
        public PossessionOutcome Outcome { get; }
        public string? ShooterPlayerId { get; }
        public string? AssisterPlayerId { get; }
        public string? RebounderPlayerId { get; }
        public FranchiseSide? ReboundSide { get; }
        public string? TurnoverPlayerId { get; }
        public string? StealerPlayerId { get; }
        public string? BlockerPlayerId { get; }
        public string? FoulerPlayerId { get; }
        public string? FouledPlayerId { get; }
        public int PointsScored { get; }
        public int FreeThrowsMade { get; }
        public int FreeThrowsAttempted { get; }
        public int MissedLiveShots { get; }
        public bool OffensiveReboundRetainedPossession { get; }
        public bool FoulOutOccurred { get; }
        public string? FouledOutPlayerId { get; }
        public string? ReplacementPlayerId { get; }
        public int HomeScore { get; }
        public int AwayScore { get; }
        public int HomePeriodFouls { get; }
        public int AwayPeriodFouls { get; }
        public TimeoutBudget HomeTimeouts { get; }
        public TimeoutBudget AwayTimeouts { get; }
        public Lineup HomeLineupBefore { get; }
        public Lineup AwayLineupBefore { get; }
        public Lineup HomeLineup { get; }
        public Lineup AwayLineup { get; }
        public string PlayByPlayText { get; }

        public PossessionResult(
            int possessionNumber,
            int periodBefore,
            int periodAfter,
            int clockSecondsBefore,
            int clockSecondsAfter,
            int clockElapsedSeconds,
            bool periodEnded,
            bool overtimeStarted,
            bool matchEnded,
            bool endedOnDeadBall,
            FranchiseSide offenseSide,
            PossessionOutcome outcome,
            string? shooterPlayerId,
            string? assisterPlayerId,
            string? rebounderPlayerId,
            FranchiseSide? reboundSide,
            string? turnoverPlayerId,
            string? stealerPlayerId,
            string? blockerPlayerId,
            string? foulerPlayerId,
            string? fouledPlayerId,
            int pointsScored,
            int freeThrowsMade,
            int freeThrowsAttempted,
            int missedLiveShots,
            bool offensiveReboundRetainedPossession,
            bool foulOutOccurred,
            string? fouledOutPlayerId,
            string? replacementPlayerId,
            int homeScore,
            int awayScore,
            int homePeriodFouls,
            int awayPeriodFouls,
            TimeoutBudget homeTimeouts,
            TimeoutBudget awayTimeouts,
            Lineup homeLineupBefore,
            Lineup awayLineupBefore,
            Lineup homeLineup,
            Lineup awayLineup,
            string playByPlayText)
        {
            PossessionNumber = possessionNumber;
            PeriodBefore = periodBefore;
            PeriodAfter = periodAfter;
            ClockSecondsBefore = clockSecondsBefore;
            ClockSecondsAfter = clockSecondsAfter;
            ClockElapsedSeconds = clockElapsedSeconds;
            PeriodEnded = periodEnded;
            OvertimeStarted = overtimeStarted;
            MatchEnded = matchEnded;
            EndedOnDeadBall = endedOnDeadBall;
            OffenseSide = offenseSide;
            Outcome = outcome;
            ShooterPlayerId = shooterPlayerId;
            AssisterPlayerId = assisterPlayerId;
            RebounderPlayerId = rebounderPlayerId;
            ReboundSide = reboundSide;
            TurnoverPlayerId = turnoverPlayerId;
            StealerPlayerId = stealerPlayerId;
            BlockerPlayerId = blockerPlayerId;
            FoulerPlayerId = foulerPlayerId;
            FouledPlayerId = fouledPlayerId;
            PointsScored = pointsScored;
            FreeThrowsMade = freeThrowsMade;
            FreeThrowsAttempted = freeThrowsAttempted;
            MissedLiveShots = missedLiveShots;
            OffensiveReboundRetainedPossession = offensiveReboundRetainedPossession;
            FoulOutOccurred = foulOutOccurred;
            FouledOutPlayerId = fouledOutPlayerId;
            ReplacementPlayerId = replacementPlayerId;
            HomeScore = homeScore;
            AwayScore = awayScore;
            HomePeriodFouls = homePeriodFouls;
            AwayPeriodFouls = awayPeriodFouls;
            HomeTimeouts = homeTimeouts;
            AwayTimeouts = awayTimeouts;
            HomeLineupBefore = homeLineupBefore ?? throw new ArgumentNullException(nameof(homeLineupBefore));
            AwayLineupBefore = awayLineupBefore ?? throw new ArgumentNullException(nameof(awayLineupBefore));
            HomeLineup = homeLineup ?? throw new ArgumentNullException(nameof(homeLineup));
            AwayLineup = awayLineup ?? throw new ArgumentNullException(nameof(awayLineup));
            PlayByPlayText = playByPlayText ?? throw new ArgumentNullException(nameof(playByPlayText));
        }
    }
}
