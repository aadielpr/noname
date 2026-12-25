using System;
using System.Collections.Generic;
using System.Linq;
using Frontcourt.Core.Domain;
using Frontcourt.Core.Simulation;
using Xunit;

namespace Frontcourt.Core.Tests
{
    public sealed class MatchSimulatorDeterminismTests
    {
        [Fact]
        public void IdenticalSeedAndInputs_ProduceIdenticalPossessionsBoxScoreAndRngState()
        {
            const ulong seed = 42UL;
            var (homeA, awayA) = ExhibitionFactory.CreateMirror72Matchup();
            var (homeB, awayB) = ExhibitionFactory.CreateMirror72Matchup();

            var simA = new MatchSimulator(MatchConfig.Default, homeA, awayA, seed);
            var simB = new MatchSimulator(MatchConfig.Default, homeB, awayB, seed);

            var possessionsA = new List<PossessionResult>();
            var possessionsB = new List<PossessionResult>();

            while (!simA.CurrentMatch.IsComplete)
            {
                possessionsA.Add(simA.StepPossession());
                possessionsB.Add(simB.StepPossession());
            }

            Assert.True(simB.CurrentMatch.IsComplete);
            Assert.Equal(possessionsA.Count, possessionsB.Count);

            for (var i = 0; i < possessionsA.Count; i++)
            {
                AssertPossessionsEqual(possessionsA[i], possessionsB[i]);
            }

            AssertBoxScoresEqual(simA.CurrentMatch.BoxScore, simB.CurrentMatch.BoxScore);
            Assert.Equal(simA.CurrentMatch.RngState, simB.CurrentMatch.RngState);
        }

        [Fact]
        public void SimulateToEnd_MatchesStepByStepExecutionBitForBit()
        {
            const ulong seed = 2026UL;
            var (homeA, awayA) = ExhibitionFactory.CreateMirror72Matchup();
            var (homeB, awayB) = ExhibitionFactory.CreateMirror72Matchup();

            var stepSim = new MatchSimulator(MatchConfig.Default, homeA, awayA, seed);
            var quickSim = new MatchSimulator(MatchConfig.Default, homeB, awayB, seed);

            while (!stepSim.CurrentMatch.IsComplete)
            {
                stepSim.StepPossession();
            }

            var finalMatch = quickSim.SimulateToEnd();

            Assert.True(finalMatch.IsComplete);
            Assert.Equal(stepSim.CurrentMatch.Period, finalMatch.Period);
            Assert.Equal(stepSim.CurrentMatch.PossessionCount, finalMatch.PossessionCount);
            Assert.Equal(stepSim.CurrentMatch.RngState, finalMatch.RngState);
            AssertBoxScoresEqual(stepSim.CurrentMatch.BoxScore, finalMatch.BoxScore);
        }

        [Fact]
        public void StepPossession_AfterMatchComplete_ThrowsInvalidOperationException()
        {
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var sim = new MatchSimulator(MatchConfig.Default, home, away, 7UL);

            sim.SimulateToEnd();

            Assert.Throws<InvalidOperationException>(() => sim.StepPossession());
        }

        [Fact]
        public void DifferentSeeds_ProduceDifferentMatchTrajectories()
        {
            var (homeA, awayA) = ExhibitionFactory.CreateMirror72Matchup();
            var (homeB, awayB) = ExhibitionFactory.CreateMirror72Matchup();

            var matchA = new MatchSimulator(MatchConfig.Default, homeA, awayA, 11UL).SimulateToEnd();
            var matchB = new MatchSimulator(MatchConfig.Default, homeB, awayB, 99UL).SimulateToEnd();

            var differs =
                matchA.BoxScore.Home.Points != matchB.BoxScore.Home.Points ||
                matchA.BoxScore.Away.Points != matchB.BoxScore.Away.Points ||
                matchA.PossessionCount != matchB.PossessionCount ||
                matchA.RngState != matchB.RngState;

            Assert.True(differs);
        }

        private static void AssertPossessionsEqual(PossessionResult expected, PossessionResult actual)
        {
            Assert.Equal(expected.PossessionNumber, actual.PossessionNumber);
            Assert.Equal(expected.PeriodBefore, actual.PeriodBefore);
            Assert.Equal(expected.PeriodAfter, actual.PeriodAfter);
            Assert.Equal(expected.ClockSecondsBefore, actual.ClockSecondsBefore);
            Assert.Equal(expected.ClockSecondsAfter, actual.ClockSecondsAfter);
            Assert.Equal(expected.ClockElapsedSeconds, actual.ClockElapsedSeconds);
            Assert.Equal(expected.PeriodEnded, actual.PeriodEnded);
            Assert.Equal(expected.OvertimeStarted, actual.OvertimeStarted);
            Assert.Equal(expected.MatchEnded, actual.MatchEnded);
            Assert.Equal(expected.EndedOnDeadBall, actual.EndedOnDeadBall);
            Assert.Equal(expected.OffenseSide, actual.OffenseSide);
            Assert.Equal(expected.Outcome, actual.Outcome);
            Assert.Equal(expected.ShooterPlayerId, actual.ShooterPlayerId);
            Assert.Equal(expected.AssisterPlayerId, actual.AssisterPlayerId);
            Assert.Equal(expected.RebounderPlayerId, actual.RebounderPlayerId);
            Assert.Equal(expected.ReboundSide, actual.ReboundSide);
            Assert.Equal(expected.TurnoverPlayerId, actual.TurnoverPlayerId);
            Assert.Equal(expected.StealerPlayerId, actual.StealerPlayerId);
            Assert.Equal(expected.BlockerPlayerId, actual.BlockerPlayerId);
            Assert.Equal(expected.FoulerPlayerId, actual.FoulerPlayerId);
            Assert.Equal(expected.FouledPlayerId, actual.FouledPlayerId);
            Assert.Equal(expected.PointsScored, actual.PointsScored);
            Assert.Equal(expected.FreeThrowsMade, actual.FreeThrowsMade);
            Assert.Equal(expected.FreeThrowsAttempted, actual.FreeThrowsAttempted);
            Assert.Equal(expected.MissedLiveShots, actual.MissedLiveShots);
            Assert.Equal(expected.OffensiveReboundRetainedPossession, actual.OffensiveReboundRetainedPossession);
            Assert.Equal(expected.FoulOutOccurred, actual.FoulOutOccurred);
            Assert.Equal(expected.FouledOutPlayerId, actual.FouledOutPlayerId);
            Assert.Equal(expected.ReplacementPlayerId, actual.ReplacementPlayerId);
            Assert.Equal(expected.HomeScore, actual.HomeScore);
            Assert.Equal(expected.AwayScore, actual.AwayScore);
            Assert.Equal(expected.HomePeriodFouls, actual.HomePeriodFouls);
            Assert.Equal(expected.AwayPeriodFouls, actual.AwayPeriodFouls);
            Assert.Equal(expected.HomeTimeouts.Remaining, actual.HomeTimeouts.Remaining);
            Assert.Equal(expected.AwayTimeouts.Remaining, actual.AwayTimeouts.Remaining);
            Assert.Equal(expected.HomeLineup.PlayerIds, actual.HomeLineup.PlayerIds);
            Assert.Equal(expected.AwayLineup.PlayerIds, actual.AwayLineup.PlayerIds);
            Assert.Equal(expected.PlayByPlayText, actual.PlayByPlayText);
        }

        private static void AssertBoxScoresEqual(MatchBoxScore expected, MatchBoxScore actual)
        {
            Assert.Equal(expected.PeriodsPlayed, actual.PeriodsPlayed);
            Assert.Equal(expected.OvertimeCount, actual.OvertimeCount);
            Assert.Equal(expected.HomeMissedLiveShots, actual.HomeMissedLiveShots);
            Assert.Equal(expected.AwayMissedLiveShots, actual.AwayMissedLiveShots);
            AssertFranchiseBoxScoreEqual(expected.Home, actual.Home);
            AssertFranchiseBoxScoreEqual(expected.Away, actual.Away);
        }

        private static void AssertFranchiseBoxScoreEqual(FranchiseBoxScore expected, FranchiseBoxScore actual)
        {
            Assert.Equal(expected.FranchiseId, actual.FranchiseId);
            Assert.Equal(expected.Points, actual.Points);
            Assert.Equal(expected.TotalSecondsPlayed, actual.TotalSecondsPlayed);
            Assert.Equal(expected.FieldGoalsMade, actual.FieldGoalsMade);
            Assert.Equal(expected.FieldGoalsAttempted, actual.FieldGoalsAttempted);
            Assert.Equal(expected.ThreePointersMade, actual.ThreePointersMade);
            Assert.Equal(expected.ThreePointersAttempted, actual.ThreePointersAttempted);
            Assert.Equal(expected.FreeThrowsMade, actual.FreeThrowsMade);
            Assert.Equal(expected.FreeThrowsAttempted, actual.FreeThrowsAttempted);
            Assert.Equal(expected.OffensiveRebounds, actual.OffensiveRebounds);
            Assert.Equal(expected.DefensiveRebounds, actual.DefensiveRebounds);
            Assert.Equal(expected.Assists, actual.Assists);
            Assert.Equal(expected.Steals, actual.Steals);
            Assert.Equal(expected.Blocks, actual.Blocks);
            Assert.Equal(expected.Turnovers, actual.Turnovers);
            Assert.Equal(expected.PersonalFouls, actual.PersonalFouls);
            Assert.Equal(expected.Players.Count, actual.Players.Count);

            foreach (var pair in expected.Players.Zip(actual.Players, (e, a) => (e, a)))
            {
                Assert.Equal(pair.e.PlayerId, pair.a.PlayerId);
                Assert.Equal(pair.e.SecondsPlayed, pair.a.SecondsPlayed);
                Assert.Equal(pair.e.Points, pair.a.Points);
                Assert.Equal(pair.e.FieldGoalsMade, pair.a.FieldGoalsMade);
                Assert.Equal(pair.e.FieldGoalsAttempted, pair.a.FieldGoalsAttempted);
                Assert.Equal(pair.e.ThreePointersMade, pair.a.ThreePointersMade);
                Assert.Equal(pair.e.ThreePointersAttempted, pair.a.ThreePointersAttempted);
                Assert.Equal(pair.e.FreeThrowsMade, pair.a.FreeThrowsMade);
                Assert.Equal(pair.e.FreeThrowsAttempted, pair.a.FreeThrowsAttempted);
                Assert.Equal(pair.e.OffensiveRebounds, pair.a.OffensiveRebounds);
                Assert.Equal(pair.e.DefensiveRebounds, pair.a.DefensiveRebounds);
                Assert.Equal(pair.e.Assists, pair.a.Assists);
                Assert.Equal(pair.e.Steals, pair.a.Steals);
                Assert.Equal(pair.e.Blocks, pair.a.Blocks);
                Assert.Equal(pair.e.Turnovers, pair.a.Turnovers);
                Assert.Equal(pair.e.PersonalFouls, pair.a.PersonalFouls);
            }
        }
    }
}
