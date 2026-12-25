using System;
using System.Collections.Generic;
using System.Linq;
using Frontcourt.Core.Choreography;
using Frontcourt.Core.Domain;
using Frontcourt.Core.Simulation;
using Xunit;

namespace Frontcourt.Core.Tests
{
    public sealed class ChoreographyBuilderTests
    {
        [Fact]
        public void MultiSeedMatchBatch_EveryPossessionProducesValidDeterministicSixBeatChoreographyWithoutMutatingMathRng()
        {
            const ulong cosmeticSeed = 9001UL;
            const ulong alternateCosmeticSeed = 9002UL;
            var builder = new ChoreographyBuilder();
            var config = MatchConfig.Default;

            var overtimeSeen = false;
            var foulOutSeen = false;
            var variedCoordinatesSeen = false;

            for (ulong seed = 1UL; seed <= 50UL; seed++)
            {
                var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
                var sim = new MatchSimulator(config, home, away, seed);

                while (!sim.CurrentMatch.IsComplete)
                {
                    var result = sim.StepPossession();
                    if (result.OvertimeStarted)
                    {
                        overtimeSeen = true;
                    }

                    if (result.FoulOutOccurred)
                    {
                        foulOutSeen = true;
                    }

                    var rngBefore = sim.CurrentMatch.RngState;
                    var choreographyA = builder.Build(result, cosmeticSeed);
                    var choreographyB = builder.Build(result, cosmeticSeed);
                    var choreographyAlt = builder.Build(result, alternateCosmeticSeed);
                    var rngAfter = sim.CurrentMatch.RngState;

                    Assert.Equal(rngBefore, rngAfter);
                    Assert.Equal(result.PossessionNumber, choreographyA.PossessionNumber);
                    Assert.Equal(result.OffenseSide, choreographyA.OffenseSide);
                    Assert.Equal(6, choreographyA.Beats.Count);

                    Assert.Equal(ChoreographyBeatType.Inbound, choreographyA.Beats[0].BeatType);
                    Assert.Equal(ChoreographyBeatType.Advance, choreographyA.Beats[1].BeatType);
                    Assert.Equal(ChoreographyBeatType.SetAction, choreographyA.Beats[2].BeatType);
                    Assert.Equal(ChoreographyBeatType.Pass, choreographyA.Beats[3].BeatType);
                    Assert.Equal(ExpectedActionBeat(result.Outcome), choreographyA.Beats[4].BeatType);
                    Assert.Equal(ExpectedResolutionBeat(result), choreographyA.Beats[5].BeatType);

                    var expectedHomeIds = new HashSet<string>(result.HomeLineupBefore.PlayerIds, StringComparer.Ordinal);
                    var expectedAwayIds = new HashSet<string>(result.AwayLineupBefore.PlayerIds, StringComparer.Ordinal);

                    var beat5HomeIds = new HashSet<string>(expectedHomeIds, StringComparer.Ordinal);
                    var beat5AwayIds = new HashSet<string>(expectedAwayIds, StringComparer.Ordinal);
                    if (result.FoulOutOccurred && result.FouledOutPlayerId != null && result.ReplacementPlayerId != null)
                    {
                        if (beat5HomeIds.Remove(result.FouledOutPlayerId))
                        {
                            beat5HomeIds.Add(result.ReplacementPlayerId);
                        }
                        else if (beat5AwayIds.Remove(result.FouledOutPlayerId))
                        {
                            beat5AwayIds.Add(result.ReplacementPlayerId);
                        }
                    }

                    for (var b = 0; b < choreographyA.Beats.Count; b++)
                    {
                        var beatA = choreographyA.Beats[b];
                        var beatB = choreographyB.Beats[b];
                        var allowedHome = b == 5 ? beat5HomeIds : expectedHomeIds;
                        var allowedAway = b == 5 ? beat5AwayIds : expectedAwayIds;

                        Assert.True(IsFinite(beatA.DurationSeconds) && beatA.DurationSeconds > 0.0);
                        AssertInBounds(beatA.BallPosition);
                        Assert.Equal(10, beatA.Players.Count);

                        var seenHome = new HashSet<string>(StringComparer.Ordinal);
                        var seenAway = new HashSet<string>(StringComparer.Ordinal);

                        for (var p = 0; p < beatA.Players.Count; p++)
                        {
                            var playerPos = beatA.Players[p];
                            AssertInBounds(playerPos.Position);

                            if (playerPos.Side == FranchiseSide.Home)
                            {
                                Assert.True(seenHome.Add(playerPos.PlayerId));
                                Assert.Contains(playerPos.PlayerId, allowedHome);
                            }
                            else
                            {
                                Assert.True(seenAway.Add(playerPos.PlayerId));
                                Assert.Contains(playerPos.PlayerId, allowedAway);
                            }

                            Assert.Equal(playerPos.PlayerId, beatB.Players[p].PlayerId);
                            Assert.Equal(playerPos.Side, beatB.Players[p].Side);
                            Assert.Equal(playerPos.Position, beatB.Players[p].Position);

                            if (!playerPos.Position.Equals(choreographyAlt.Beats[b].Players[p].Position))
                            {
                                variedCoordinatesSeen = true;
                            }
                        }

                        if (beatA.BallCarrierPlayerId != null)
                        {
                            Assert.Contains(beatA.Players, pl => string.Equals(pl.PlayerId, beatA.BallCarrierPlayerId, StringComparison.Ordinal));
                        }

                        Assert.Equal(5, seenHome.Count);
                        Assert.Equal(5, seenAway.Count);
                        Assert.Equal(beatA.BeatType, beatB.BeatType);
                        Assert.Equal(beatA.DurationSeconds, beatB.DurationSeconds);
                        Assert.Equal(beatA.BallPosition, beatB.BallPosition);
                        Assert.Equal(beatA.BallCarrierPlayerId, beatB.BallCarrierPlayerId);
                    }
                }
            }

            Assert.True(variedCoordinatesSeen, "Expected alternate cosmetic seed to vary player coordinates.");
            Assert.True(overtimeSeen, "Expected at least one overtime Match across 50 seeds.");
            Assert.True(foulOutSeen, "Expected at least one foul-out across 50 seeds.");
        }

        [Fact]
        public void QuickSimAndLive2DWithChoreography_ProduceBitForBitIdenticalState_HandsOff()
        {
            const ulong seed = 42UL;
            const ulong cosmeticSeed = 777UL;
            var builder = new ChoreographyBuilder();

            var (homeLive, awayLive) = ExhibitionFactory.CreateMirror72Matchup();
            var (homeQuick, awayQuick) = ExhibitionFactory.CreateMirror72Matchup();

            var liveSim = new MatchSimulator(MatchConfig.Default, homeLive, awayLive, seed);
            var quickSim = new MatchSimulator(MatchConfig.Default, homeQuick, awayQuick, seed);

            while (!liveSim.CurrentMatch.IsComplete)
            {
                var possession = liveSim.StepPossession();
                builder.Build(possession, cosmeticSeed);
            }

            var quickFinal = quickSim.SimulateToEnd();
            AssertMatchesIdentical(quickFinal, liveSim.CurrentMatch);
        }

        [Fact]
        public void QuickSimAndLive2DWithChoreography_ProduceBitForBitIdenticalState_WithCoachCommandStream()
        {
            const ulong seed = 42UL;
            const ulong cosmeticSeed = 12345UL;
            var builder = new ChoreographyBuilder();

            var (homeLive, awayLive) = ExhibitionFactory.CreateMirror72Matchup();
            var (homeQuick, awayQuick) = ExhibitionFactory.CreateMirror72Matchup();

            var liveSim = new MatchSimulator(MatchConfig.Default, homeLive, awayLive, seed);
            var quickSim = new MatchSimulator(MatchConfig.Default, homeQuick, awayQuick, seed);

            var homeStarterOut = homeLive.StartingLineup.PlayerIds[0];
            var homeBenchIn = homeLive.Roster.Players.First(p => !homeLive.StartingLineup.Contains(p.Id)).Id;
            var awayStarterOut = awayLive.StartingLineup.PlayerIds[2];
            var awayBenchIn = awayLive.Roster.Players.First(p => !awayLive.StartingLineup.Contains(p.Id)).Id;

            var commandsByPossession = new Dictionary<int, CoachCommand[]>
            {
                [15] = new[] { CoachCommand.QueueSubstitution(FranchiseSide.Home, homeStarterOut, homeBenchIn) },
                [30] = new[] { CoachCommand.CallTimeout(FranchiseSide.Home) },
                [60] = new[]
                {
                    CoachCommand.QueueSubstitution(FranchiseSide.Away, awayStarterOut, awayBenchIn),
                    CoachCommand.CallTimeout(FranchiseSide.Away)
                }
            };

            const int lastCommandPossession = 60;

            while (!liveSim.CurrentMatch.IsComplete)
            {
                var nextPossession = liveSim.CurrentMatch.PossessionCount + 1;
                if (commandsByPossession.TryGetValue(nextPossession, out var commands))
                {
                    for (var i = 0; i < commands.Length; i++)
                    {
                        var liveRes = liveSim.SubmitCommand(commands[i]);
                        var quickRes = quickSim.SubmitCommand(commands[i]);
                        Assert.Equal(quickRes.Accepted, liveRes.Accepted);
                        Assert.Equal(quickRes.AppliedImmediately, liveRes.AppliedImmediately);
                    }
                }

                var livePossession = liveSim.StepPossession();
                builder.Build(livePossession, cosmeticSeed);

                if (quickSim.CurrentMatch.PossessionCount < lastCommandPossession)
                {
                    quickSim.StepPossession();
                }
            }

            var quickFinal = quickSim.SimulateToEnd();
            AssertMatchesIdentical(quickFinal, liveSim.CurrentMatch);
        }

        private static ChoreographyBeatType ExpectedActionBeat(PossessionOutcome outcome)
        {
            switch (outcome)
            {
                case PossessionOutcome.Turnover:
                    return ChoreographyBeatType.Turnover;
                case PossessionOutcome.ShootingFoul:
                case PossessionOutcome.BonusFoul:
                case PossessionOutcome.NonShootingFoul:
                    return ChoreographyBeatType.Foul;
                default:
                    return ChoreographyBeatType.Shot;
            }
        }

        private static ChoreographyBeatType ExpectedResolutionBeat(PossessionResult result)
        {
            if (result.RebounderPlayerId != null)
            {
                return ChoreographyBeatType.Rebound;
            }

            if (result.PointsScored > 0)
            {
                return ChoreographyBeatType.Make;
            }

            return ChoreographyBeatType.DeadBall;
        }

        private static bool IsFinite(double value)
        {
            return !double.IsNaN(value) && !double.IsInfinity(value);
        }

        private static void AssertInBounds(CourtPoint point)
        {
            Assert.True(IsFinite(point.X));
            Assert.True(IsFinite(point.Y));
            Assert.InRange(point.X, 0.0, 1.0);
            Assert.InRange(point.Y, 0.0, 1.0);
        }

        private static void AssertMatchesIdentical(Match expected, Match actual)
        {
            Assert.True(expected.IsComplete);
            Assert.True(actual.IsComplete);
            Assert.Equal(expected.Period, actual.Period);
            Assert.Equal(expected.PossessionCount, actual.PossessionCount);
            Assert.Equal(expected.RngState, actual.RngState);
            Assert.Equal(expected.HomeLineup.PlayerIds, actual.HomeLineup.PlayerIds);
            Assert.Equal(expected.AwayLineup.PlayerIds, actual.AwayLineup.PlayerIds);
            Assert.Equal(expected.HomeTimeouts, actual.HomeTimeouts);
            Assert.Equal(expected.AwayTimeouts, actual.AwayTimeouts);
            Assert.Equal(expected.Timeouts.Count, actual.Timeouts.Count);
            Assert.Equal(expected.BoxScore.PeriodsPlayed, actual.BoxScore.PeriodsPlayed);
            Assert.Equal(expected.BoxScore.OvertimeCount, actual.BoxScore.OvertimeCount);
            Assert.Equal(expected.BoxScore.HomeMissedLiveShots, actual.BoxScore.HomeMissedLiveShots);
            Assert.Equal(expected.BoxScore.AwayMissedLiveShots, actual.BoxScore.AwayMissedLiveShots);

            AssertFranchiseBoxScoreIdentical(expected.BoxScore.Home, actual.BoxScore.Home);
            AssertFranchiseBoxScoreIdentical(expected.BoxScore.Away, actual.BoxScore.Away);
        }

        private static void AssertFranchiseBoxScoreIdentical(FranchiseBoxScore expected, FranchiseBoxScore actual)
        {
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

            for (var i = 0; i < expected.Players.Count; i++)
            {
                var e = expected.Players[i];
                var a = actual.Players[i];
                Assert.Equal(e.PlayerId, a.PlayerId);
                Assert.Equal(e.SecondsPlayed, a.SecondsPlayed);
                Assert.Equal(e.Points, a.Points);
                Assert.Equal(e.FieldGoalsMade, a.FieldGoalsMade);
                Assert.Equal(e.FieldGoalsAttempted, a.FieldGoalsAttempted);
                Assert.Equal(e.ThreePointersMade, a.ThreePointersMade);
                Assert.Equal(e.ThreePointersAttempted, a.ThreePointersAttempted);
                Assert.Equal(e.FreeThrowsMade, a.FreeThrowsMade);
                Assert.Equal(e.FreeThrowsAttempted, a.FreeThrowsAttempted);
                Assert.Equal(e.OffensiveRebounds, a.OffensiveRebounds);
                Assert.Equal(e.DefensiveRebounds, a.DefensiveRebounds);
                Assert.Equal(e.Assists, a.Assists);
                Assert.Equal(e.Steals, a.Steals);
                Assert.Equal(e.Blocks, a.Blocks);
                Assert.Equal(e.Turnovers, a.Turnovers);
                Assert.Equal(e.PersonalFouls, a.PersonalFouls);
            }
        }
    }
}
