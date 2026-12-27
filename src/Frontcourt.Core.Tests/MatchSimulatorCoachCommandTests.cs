using System;
using System.Linq;
using Frontcourt.Core.Domain;
using Frontcourt.Core.Simulation;
using Xunit;

namespace Frontcourt.Core.Tests
{
    public sealed class MatchSimulatorCoachCommandTests
    {
        [Fact]
        public void CallTimeout_DecrementsRemainingBudgetRecordsStoppageAndRejectsWhenExhausted()
        {
            var config = MatchConfig.Default;
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var sim = new MatchSimulator(config, home, away, 42UL);
            var initialRng = sim.CurrentMatch.RngState;

            for (var i = 1; i <= config.RegulationTimeoutsPerFranchise; i++)
            {
                var result = sim.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Home));

                Assert.True(result.Accepted);
                Assert.True(result.AppliedImmediately);
                Assert.Null(result.RejectionReason);
                Assert.NotNull(result.TimeoutRecorded);
                Assert.Equal(FranchiseSide.Home, result.TimeoutRecorded!.Side);
                Assert.Equal(sim.CurrentMatch.Period, result.TimeoutRecorded.Period);
                Assert.Equal(sim.CurrentMatch.ClockSecondsRemaining, result.TimeoutRecorded.ClockSecondsRemaining);
                Assert.Equal(config.RegulationTimeoutsPerFranchise - i, sim.CurrentMatch.HomeTimeouts.Remaining);
                Assert.Equal(i, sim.CurrentMatch.HomeTimeouts.Used);
                Assert.Equal(i, sim.CurrentMatch.Timeouts.Count);
                Assert.Equal(initialRng, sim.CurrentMatch.RngState);
            }

            var rejected = sim.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Home));
            Assert.False(rejected.Accepted);
            Assert.False(string.IsNullOrWhiteSpace(rejected.RejectionReason));
            Assert.Null(rejected.TimeoutRecorded);
            Assert.Equal(0, sim.CurrentMatch.HomeTimeouts.Remaining);
            Assert.Equal(config.RegulationTimeoutsPerFranchise, sim.CurrentMatch.Timeouts.Count);
            Assert.Equal(initialRng, sim.CurrentMatch.RngState);

            // Verify OT grants +2 additional Timeouts
            var otSim = FindOvertimeMatchAtStartOfOvertime(config);
            Assert.NotNull(otSim);
            var preOtRemaining = otSim!.CurrentMatch.HomeTimeouts.Remaining;
            for (var i = 0; i < preOtRemaining; i++)
            {
                Assert.True(otSim.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Home)).Accepted);
            }

            Assert.Equal(0, otSim.CurrentMatch.HomeTimeouts.Remaining);
            Assert.False(otSim.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Home)).Accepted);

            // Finish the Match and confirm Timeout rejected after completion
            otSim.SimulateToEnd();
            var afterFinal = otSim.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Away));
            Assert.False(afterFinal.Accepted);
        }

        [Fact]
        public void CallTimeout_InOvertime_GrantsTwoAdditionalTimeoutsAboveRegulationBudget()
        {
            var config = MatchConfig.Default;
            var otSim = FindOvertimeMatchAtStartOfOvertime(config);
            Assert.NotNull(otSim);

            var expectedTotal = config.RegulationTimeoutsPerFranchise + config.OvertimeTimeoutsPerFranchise;
            Assert.Equal(expectedTotal, otSim!.CurrentMatch.HomeTimeouts.TotalGranted);
            Assert.Equal(expectedTotal, otSim.CurrentMatch.HomeTimeouts.Remaining);

            for (var i = 0; i < expectedTotal; i++)
            {
                Assert.True(otSim.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Home)).Accepted);
            }

            Assert.Equal(0, otSim.CurrentMatch.HomeTimeouts.Remaining);
            Assert.False(otSim.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Home)).Accepted);
        }

        [Fact]
        public void QueueSubstitution_ExecutesAtNextDeadBallOrTimeoutAndPreservesMinutesInvariant()
        {
            var config = MatchConfig.Default;
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var sim = new MatchSimulator(config, home, away, 42UL);

            var starterOut = home.StartingLineup.PlayerIds[0];
            var benchIn = home.Roster.Players.First(p => !home.StartingLineup.Contains(p.Id)).Id;

            // Live play: substitution queues without immediately changing active Lineup
            var queueResult = sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, starterOut, benchIn));
            Assert.True(queueResult.Accepted);
            Assert.False(queueResult.AppliedImmediately);
            Assert.True(sim.CurrentMatch.HomeLineup.Contains(starterOut));
            Assert.False(sim.CurrentMatch.HomeLineup.Contains(benchIn));

            // Step until a dead ball applies the queued substitution
            var appliedAtDeadBall = false;
            for (var i = 0; i < 40 && !sim.CurrentMatch.IsComplete; i++)
            {
                var possession = sim.StepPossession();
                if (possession.EndedOnDeadBall)
                {
                    appliedAtDeadBall = true;
                    break;
                }

                Assert.True(sim.CurrentMatch.HomeLineup.Contains(starterOut));
                Assert.False(sim.CurrentMatch.HomeLineup.Contains(benchIn));
            }

            Assert.True(appliedAtDeadBall);
            Assert.False(sim.CurrentMatch.HomeLineup.Contains(starterOut));
            Assert.True(sim.CurrentMatch.HomeLineup.Contains(benchIn));

            // Queue another swap during live play, then trigger Timeout to flush it immediately
            var starterOut2 = away.StartingLineup.PlayerIds[1];
            var benchIn2 = away.Roster.Players.First(p => !away.StartingLineup.Contains(p.Id)).Id;
            while (!sim.CurrentMatch.IsComplete && sim.StepPossession().EndedOnDeadBall)
            {
            }

            var queueAway = sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Away, starterOut2, benchIn2));
            Assert.True(queueAway.Accepted);
            Assert.False(queueAway.AppliedImmediately);
            Assert.True(sim.CurrentMatch.AwayLineup.Contains(starterOut2));

            var timeoutResult = sim.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Away));
            Assert.True(timeoutResult.Accepted);
            Assert.False(sim.CurrentMatch.AwayLineup.Contains(starterOut2));
            Assert.True(sim.CurrentMatch.AwayLineup.Contains(benchIn2));

            // While stopped in Timeout, a new legal substitution applies immediately
            var benchIn3 = away.Roster.Players.First(p => !sim.CurrentMatch.AwayLineup.Contains(p.Id)).Id;
            var immediateSwap = sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Away, benchIn2, benchIn3));
            Assert.True(immediateSwap.Accepted);
            Assert.True(immediateSwap.AppliedImmediately);
            Assert.False(sim.CurrentMatch.AwayLineup.Contains(benchIn2));
            Assert.True(sim.CurrentMatch.AwayLineup.Contains(benchIn3));

            var finalMatch = sim.SimulateToEnd();
            var homeBox = finalMatch.BoxScore.Home;
            var awayBox = finalMatch.BoxScore.Away;

            Assert.True(homeBox.Players.First(p => p.PlayerId == starterOut).SecondsPlayed > 0);
            Assert.True(homeBox.Players.First(p => p.PlayerId == benchIn).SecondsPlayed > 0);
            Assert.True(awayBox.Players.First(p => p.PlayerId == starterOut2).SecondsPlayed > 0);
            Assert.True(awayBox.Players.First(p => p.PlayerId == benchIn3).SecondsPlayed > 0);

            var expectedSeconds = Lineup.RequiredSize * ((config.RegulationPeriods * config.QuarterLengthSeconds) + (finalMatch.BoxScore.OvertimeCount * config.OvertimeLengthSeconds));
            Assert.InRange(Math.Abs(homeBox.TotalSecondsPlayed - expectedSeconds), 0, 1);
            Assert.InRange(Math.Abs(awayBox.TotalSecondsPlayed - expectedSeconds), 0, 1);
        }

        [Fact]
        public void QueueSubstitution_RejectsIllegalSwaps()
        {
            var config = MatchConfig.Default;
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var sim = new MatchSimulator(config, home, away, 42UL);

            var starter0 = home.StartingLineup.PlayerIds[0];
            var starter1 = home.StartingLineup.PlayerIds[1];
            var bench0 = home.Roster.Players.First(p => !home.StartingLineup.Contains(p.Id)).Id;
            var bench1 = home.Roster.Players.First(p => !home.StartingLineup.Contains(p.Id) && p.Id != bench0).Id;
            var foreignPlayer = away.Roster.Players[0].Id;

            // Not on Roster
            Assert.False(sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, starter0, foreignPlayer)).Accepted);
            Assert.False(sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, foreignPlayer, bench0)).Accepted);

            // Outgoing on bench / incoming already on court / self-swap
            Assert.False(sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, bench0, bench1)).Accepted);
            Assert.False(sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, starter0, starter1)).Accepted);
            Assert.False(sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, starter0, starter0)).Accepted);

            // Duplicate or contradictory queued swaps before dead ball
            Assert.True(sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, starter0, bench0)).Accepted);
            Assert.False(sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, starter0, bench1)).Accepted);
            Assert.False(sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, starter1, bench0)).Accepted);
            Assert.False(sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, bench0, starter0)).Accepted);

            // Reject substituting a fouled-out player back in
            string? fouledOutId = null;
            FranchiseSide fouledOutSide = FranchiseSide.Home;
            for (ulong seed = 1UL; seed <= 100UL && fouledOutId == null; seed++)
            {
                var (h, a) = ExhibitionFactory.CreateMirror72Matchup();
                var foulSim = new MatchSimulator(config, h, a, seed);
                while (!foulSim.CurrentMatch.IsComplete)
                {
                    var result = foulSim.StepPossession();
                    if (result.FoulOutOccurred)
                    {
                        fouledOutId = result.FouledOutPlayerId;
                        fouledOutSide = result.OffenseSide == FranchiseSide.Home ? FranchiseSide.Away : FranchiseSide.Home;
                        var active = fouledOutSide == FranchiseSide.Home
                            ? foulSim.CurrentMatch.HomeLineup
                            : foulSim.CurrentMatch.AwayLineup;

                        var res = foulSim.SubmitCommand(CoachCommand.QueueSubstitution(fouledOutSide, active.PlayerIds[0], fouledOutId!));
                        Assert.False(res.Accepted);
                        Assert.False(string.IsNullOrWhiteSpace(res.RejectionReason));
                        break;
                    }
                }
            }

            Assert.NotNull(fouledOutId);

            // Reject substitution after Match completion
            sim.SimulateToEnd();
            Assert.False(sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, sim.CurrentMatch.HomeLineup.PlayerIds[0], bench1)).Accepted);
        }

        [Fact]
        public void GetPendingSubstitutionsAndIsDeadBall_TrackQueuedSwapsUntilStoppageFlush()
        {
            var config = MatchConfig.Default;
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var sim = new MatchSimulator(config, home, away, 42UL);

            Assert.False(sim.IsDeadBall);
            Assert.Empty(sim.GetPendingSubstitutions(FranchiseSide.Home));
            Assert.Empty(sim.GetPendingSubstitutions(FranchiseSide.Away));

            var starterOut = home.StartingLineup.PlayerIds[0];
            var benchIn = home.Roster.Players.First(p => !home.StartingLineup.Contains(p.Id)).Id;

            var queued = sim.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, starterOut, benchIn));
            Assert.True(queued.Accepted);
            Assert.False(queued.AppliedImmediately);

            var pendingHome = sim.GetPendingSubstitutions(FranchiseSide.Home);
            Assert.Single(pendingHome);
            Assert.Equal(starterOut, pendingHome[0].OutgoingPlayerId);
            Assert.Equal(benchIn, pendingHome[0].IncomingPlayerId);
            Assert.Empty(sim.GetPendingSubstitutions(FranchiseSide.Away));

            var timeout = sim.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Home));
            Assert.True(timeout.Accepted);
            Assert.True(sim.IsDeadBall);
            Assert.Empty(sim.GetPendingSubstitutions(FranchiseSide.Home));
        }

        private static MatchSimulator? FindOvertimeMatchAtStartOfOvertime(MatchConfig config)
        {
            for (ulong seed = 1UL; seed <= 150UL; seed++)
            {
                var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
                var sim = new MatchSimulator(config, home, away, seed);
                while (!sim.CurrentMatch.IsComplete)
                {
                    var res = sim.StepPossession();
                    if (res.OvertimeStarted)
                    {
                        return sim;
                    }
                }
            }

            return null;
        }
    }
}
