using System;
using System.Collections.Generic;
using System.Linq;
using Frontcourt.Core.Choreography;
using Frontcourt.Core.Domain;
using Frontcourt.Core.Simulation;
using Xunit;

namespace Frontcourt.Core.Tests
{
    public sealed class LiveMatchPlaybackTests
    {
        [Fact]
        public void InitialFrame_ShowsTenStartersAtTipOffWithZeroScoreAndEmptyPlayByPlay()
        {
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var sim = new MatchSimulator(MatchConfig.Default, home, away, 20260001UL);
            var playback = new LiveMatchPlayback(sim, new ChoreographyBuilder(), 9001UL);

            var frame = playback.CurrentFrame;
            Assert.False(playback.IsComplete);
            Assert.False(playback.IsPaused);
            Assert.Equal(1.0, playback.SpeedMultiplier);
            Assert.Empty(playback.PlayByPlayLog);
            Assert.Equal(0, frame.PossessionNumber);
            Assert.Equal(0, frame.Scorebug.HomeScore);
            Assert.Equal(0, frame.Scorebug.AwayScore);
            Assert.Equal("Q1", frame.Scorebug.PeriodLabel);
            Assert.Equal("12:00", frame.Scorebug.ClockText);
            Assert.Equal(":24", frame.Scorebug.ShotClockText);
            Assert.Equal(0, frame.Scorebug.HomePeriodFouls);
            Assert.Equal(0, frame.Scorebug.AwayPeriodFouls);
            Assert.Equal(7, frame.Scorebug.HomeTimeouts.Remaining);
            Assert.Equal(7, frame.Scorebug.AwayTimeouts.Remaining);
            Assert.Equal(0.50, frame.BallPosition.X, 4);
            Assert.Equal(0.50, frame.BallPosition.Y, 4);
            Assert.Equal(10, frame.Players.Count);

            var homePlayers = frame.Players.Where(p => p.Side == FranchiseSide.Home).ToList();
            var awayPlayers = frame.Players.Where(p => p.Side == FranchiseSide.Away).ToList();
            Assert.Equal(5, homePlayers.Count);
            Assert.Equal(5, awayPlayers.Count);

            foreach (var p in homePlayers)
            {
                Assert.Contains(p.PlayerId, home.StartingLineup.PlayerIds);
                Assert.InRange(p.JerseyNumber, 0, 99);
                Assert.InRange(p.Position.X, 0.22, 0.46);
                Assert.InRange(p.Position.Y, 0.0, 1.0);
                Assert.False(p.HasBall);
            }

            foreach (var p in awayPlayers)
            {
                Assert.Contains(p.PlayerId, away.StartingLineup.PlayerIds);
                Assert.InRange(p.JerseyNumber, 0, 99);
                Assert.InRange(p.Position.X, 0.54, 0.78);
                Assert.InRange(p.Position.Y, 0.0, 1.0);
                Assert.False(p.HasBall);
            }
        }

        [Fact]
        public void Advance_ProgressesBeatsAndCommitsScoreAndPlayByPlayOnlyAfterFinalBeat()
        {
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var sim = new MatchSimulator(MatchConfig.Default, home, away, 20260001UL);
            var builder = new ChoreographyBuilder();
            var playback = new LiveMatchPlayback(sim, builder, 9001UL);

            var expectedSim = new MatchSimulator(MatchConfig.Default, home, away, 20260001UL);
            var expectedPossession = expectedSim.StepPossession();
            var expectedChoreography = builder.Build(expectedPossession, 9001UL);

            var totalDuration = expectedChoreography.Beats.Sum(b => b.DurationSeconds);
            var seenBeats = new List<int>();
            var sawAirborneArc = false;
            var entriesDuringPossession = 0;

            var elapsed = 0.0;
            const double step = 0.1;
            while (elapsed + step < totalDuration - 0.05)
            {
                var res = playback.Advance(step);
                elapsed += step;
                Assert.Empty(res.NewlyCompletedEntries);
                Assert.Empty(playback.PlayByPlayLog);
                Assert.Equal(0, res.Frame.Scorebug.HomeScore);
                Assert.Equal(0, res.Frame.Scorebug.AwayScore);
                Assert.Equal(1, res.Frame.PossessionNumber);
                Assert.Equal(10, res.Frame.Players.Count);
                AssertInBounds(res.Frame.BallPosition);
                if (res.Frame.BallArcHeight > 0.01)
                {
                    sawAirborneArc = true;
                }

                foreach (var p in res.Frame.Players)
                {
                    AssertInBounds(p.Position);
                }

                if (seenBeats.Count == 0 || seenBeats[seenBeats.Count - 1] != res.Frame.BeatIndex)
                {
                    seenBeats.Add(res.Frame.BeatIndex);
                }

                entriesDuringPossession += res.NewlyCompletedEntries.Count;
            }

            Assert.Equal(0, entriesDuringPossession);
            Assert.True(sawAirborneArc, "Expected Shot or Pass beat to produce positive BallArcHeight.");

            // Finish remaining duration of possession 1.
            var finalRes = playback.Advance(totalDuration - elapsed + 0.01);
            Assert.Single(finalRes.NewlyCompletedEntries);
            Assert.Single(playback.PlayByPlayLog);
            Assert.Equal(expectedPossession.HomeScore, finalRes.Frame.Scorebug.HomeScore);
            Assert.Equal(expectedPossession.AwayScore, finalRes.Frame.Scorebug.AwayScore);
            Assert.Equal(expectedPossession.PlayByPlayText, finalRes.NewlyCompletedEntries[0].Text);
            Assert.Contains($"{away.Abbreviation} {expectedPossession.AwayScore} - {expectedPossession.HomeScore} {home.Abbreviation}", finalRes.NewlyCompletedEntries[0].ScoreText);
            Assert.Contains(0, seenBeats);
            Assert.Contains(5, seenBeats);
        }

        [Fact]
        public void PauseAndResume_FreezeAllPlaybackStateAndResumeFromExactPoint()
        {
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var sim = new MatchSimulator(MatchConfig.Default, home, away, 20260001UL);
            var playback = new LiveMatchPlayback(sim, new ChoreographyBuilder(), 9001UL);

            playback.Advance(1.2);
            playback.SetPaused(true);
            var frozen = playback.CurrentFrame;
            Assert.True(frozen.IsPaused);
            Assert.True(playback.IsPaused);

            var pausedRes = playback.Advance(10.0);
            Assert.Empty(pausedRes.NewlyCompletedEntries);
            Assert.Equal(frozen.PossessionNumber, pausedRes.Frame.PossessionNumber);
            Assert.Equal(frozen.BeatIndex, pausedRes.Frame.BeatIndex);
            Assert.Equal(frozen.BeatProgress, pausedRes.Frame.BeatProgress, 6);
            Assert.Equal(frozen.Scorebug.ClockSecondsRemaining, pausedRes.Frame.Scorebug.ClockSecondsRemaining);
            Assert.Equal(frozen.BallPosition, pausedRes.Frame.BallPosition);
            Assert.Equal(frozen.Players, pausedRes.Frame.Players);
            Assert.Empty(playback.PlayByPlayLog);

            var resumed = playback.TogglePause();
            Assert.False(resumed);
            var afterResume = playback.Advance(0.25);
            Assert.False(afterResume.Frame.IsPaused);
            Assert.True(
                afterResume.Frame.BeatIndex > frozen.BeatIndex ||
                afterResume.Frame.BeatProgress > frozen.BeatProgress);
        }

        [Fact]
        public void SpeedMultiplier_ScalesAdvancementAndRejectsInvalidValues()
        {
            var (homeA, awayA) = ExhibitionFactory.CreateMirror72Matchup();
            var (homeB, awayB) = ExhibitionFactory.CreateMirror72Matchup();
            var (homeC, awayC) = ExhibitionFactory.CreateMirror72Matchup();

            var p1x = new LiveMatchPlayback(new MatchSimulator(MatchConfig.Default, homeA, awayA, 77UL), new ChoreographyBuilder(), 55UL);
            var p2x = new LiveMatchPlayback(new MatchSimulator(MatchConfig.Default, homeB, awayB, 77UL), new ChoreographyBuilder(), 55UL);
            var p4x = new LiveMatchPlayback(new MatchSimulator(MatchConfig.Default, homeC, awayC, 77UL), new ChoreographyBuilder(), 55UL);

            p2x.SetSpeed(2.0);
            p4x.SetSpeed(4.0);

            p1x.Advance(0.2);
            p2x.Advance(0.1);
            p4x.Advance(0.05);

            Assert.Equal(p1x.CurrentFrame.BeatIndex, p2x.CurrentFrame.BeatIndex);
            Assert.Equal(p1x.CurrentFrame.BeatIndex, p4x.CurrentFrame.BeatIndex);
            Assert.Equal(p1x.CurrentFrame.BeatProgress, p2x.CurrentFrame.BeatProgress, 6);
            Assert.Equal(p1x.CurrentFrame.BeatProgress, p4x.CurrentFrame.BeatProgress, 6);
            Assert.Equal(p1x.CurrentFrame.BallPosition.X, p4x.CurrentFrame.BallPosition.X, 6);
            Assert.Equal(p1x.CurrentFrame.BallPosition.Y, p4x.CurrentFrame.BallPosition.Y, 6);

            Assert.Throws<ArgumentOutOfRangeException>(() => p1x.SetSpeed(0.0));
            Assert.Throws<ArgumentOutOfRangeException>(() => p1x.SetSpeed(-2.0));
            Assert.Throws<ArgumentOutOfRangeException>(() => p1x.SetSpeed(double.NaN));
            Assert.Throws<ArgumentOutOfRangeException>(() => p1x.SetSpeed(double.PositiveInfinity));
            Assert.Throws<ArgumentOutOfRangeException>(() => p1x.Advance(-0.1));
        }

        [Fact]
        public void FullMatchPlayback_MatchesSimulateToEndBitForBitAndTracksAllPlayByPlayEntries()
        {
            const ulong seed = 42UL;
            const ulong cosmeticSeed = 9001UL;

            var (homeLive, awayLive) = ExhibitionFactory.CreateMirror72Matchup();
            var (homeQuick, awayQuick) = ExhibitionFactory.CreateMirror72Matchup();

            var liveSim = new MatchSimulator(MatchConfig.Default, homeLive, awayLive, seed);
            var quickSim = new MatchSimulator(MatchConfig.Default, homeQuick, awayQuick, seed);
            var playback = new LiveMatchPlayback(liveSim, new ChoreographyBuilder(), cosmeticSeed);

            var speeds = new[] { 1.0, 4.0, 8.0, 2.0 };
            var stepCount = 0;
            while (!playback.IsComplete && stepCount < 20000)
            {
                if (stepCount == 25)
                {
                    playback.SetPaused(true);
                    playback.Advance(0.5);
                    playback.SetPaused(false);
                }

                playback.SetSpeed(speeds[(stepCount / 100) % speeds.Length]);
                playback.Advance(0.1);
                stepCount++;
            }

            var quickFinal = quickSim.SimulateToEnd();
            var liveFinal = liveSim.CurrentMatch;

            Assert.True(playback.IsComplete);
            Assert.True(playback.CurrentFrame.Scorebug.IsComplete);
            Assert.Equal(quickFinal.PossessionCount, playback.PlayByPlayLog.Count);
            Assert.Equal(quickFinal.BoxScore.Home.Points, playback.CurrentFrame.Scorebug.HomeScore);
            Assert.Equal(quickFinal.BoxScore.Away.Points, playback.CurrentFrame.Scorebug.AwayScore);
            Assert.Equal(quickFinal.RngState, liveFinal.RngState);
            Assert.Equal(quickFinal.BoxScore.Home.Points, liveFinal.BoxScore.Home.Points);
            Assert.Equal(quickFinal.BoxScore.Away.Points, liveFinal.BoxScore.Away.Points);
            Assert.Equal(quickFinal.HomeLineup.PlayerIds, liveFinal.HomeLineup.PlayerIds);
            Assert.Equal(quickFinal.AwayLineup.PlayerIds, liveFinal.AwayLineup.PlayerIds);
        }

        [Fact]
        public void ScorebugFormattingAndFoulOutReplacement_HandleOvertimeAndKeepTenValidPlayers()
        {
            var ot1 = new LiveScorebugState(5, 4, 300, 24, 100, 100, 2, 5, 5, TimeoutBudget.Create(2), TimeoutBudget.Create(2), FranchiseSide.Home, false);
            var ot2 = new LiveScorebugState(6, 4, 65, 9, 112, 110, 5, 1, 5, TimeoutBudget.Create(1), TimeoutBudget.Create(0), FranchiseSide.Away, false);

            Assert.Equal("OT", ot1.PeriodLabel);
            Assert.Equal("5:00", ot1.ClockText);
            Assert.Equal(":24", ot1.ShotClockText);
            Assert.True(ot1.HomeInBonus);
            Assert.False(ot1.AwayInBonus);

            Assert.Equal("2OT", ot2.PeriodLabel);
            Assert.Equal("1:05", ot2.ClockText);
            Assert.Equal(":09", ot2.ShotClockText);
            Assert.False(ot2.HomeInBonus);
            Assert.True(ot2.AwayInBonus);

            // Scan seeds until we observe a foul-out during live playback and verify 10 distinct valid players.
            var sawFoulOut = false;
            for (ulong seed = 1UL; seed <= 50UL && !sawFoulOut; seed++)
            {
                var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
                var sim = new MatchSimulator(MatchConfig.Default, home, away, seed);
                var playback = new LiveMatchPlayback(sim, new ChoreographyBuilder(), 9001UL);
                playback.SetSpeed(8.0);

                while (!playback.IsComplete)
                {
                    var res = playback.Advance(0.25);
                    Assert.Equal(10, res.Frame.Players.Count);
                    var distinctIds = new HashSet<string>(res.Frame.Players.Select(p => p.PlayerId), StringComparer.Ordinal);
                    Assert.Equal(10, distinctIds.Count);
                    foreach (var p in res.Frame.Players)
                    {
                        AssertInBounds(p.Position);
                    }

                    if (res.NewlyCompletedEntries.Any(e => e.Text.Contains("FOUL OUT")))
                    {
                        sawFoulOut = true;
                    }
                }
            }

            Assert.True(sawFoulOut, "Expected at least one foul-out across 50 seeds.");
        }

        [Fact]
        public void ScorebugState_EntersBonusAtThresholdMinusOneAndCapsShotClockToMatchClock()
        {
            var threeFouls = new LiveScorebugState(1, 4, 180, 24, 20, 18, 3, 3, 5, TimeoutBudget.Create(7), TimeoutBudget.Create(7), FranchiseSide.Home, false);
            Assert.False(threeFouls.HomeInBonus);
            Assert.False(threeFouls.AwayInBonus);

            var fourFouls = new LiveScorebugState(1, 4, 180, 24, 20, 18, 4, 4, 5, TimeoutBudget.Create(7), TimeoutBudget.Create(7), FranchiseSide.Home, false);
            Assert.True(fourFouls.HomeInBonus);
            Assert.True(fourFouls.AwayInBonus);

            var lateQuarter = new LiveScorebugState(1, 4, 11, 24, 20, 18, 1, 1, 5, TimeoutBudget.Create(7), TimeoutBudget.Create(7), FranchiseSide.Home, false);
            Assert.Equal(11, lateQuarter.ShotClockSecondsRemaining);
            Assert.Equal(":11", lateQuarter.ShotClockText);

            var clampedWithClocks = threeFouls.WithClocks(8, 24);
            Assert.Equal(8, clampedWithClocks.ShotClockSecondsRemaining);
            Assert.Equal(":08", clampedWithClocks.ShotClockText);

            // Verify live playback never displays shot clock exceeding match clock in final 24 seconds.
            var sawFinal24 = false;
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var sim = new MatchSimulator(MatchConfig.Default, home, away, 20260001UL);
            var playback = new LiveMatchPlayback(sim, new ChoreographyBuilder(), 9001UL);
            playback.SetSpeed(8.0);
            while (!playback.IsComplete)
            {
                var res = playback.Advance(0.1);
                var sb = res.Frame.Scorebug;
                Assert.True(
                    sb.ShotClockSecondsRemaining <= sb.ClockSecondsRemaining,
                    $"Shot clock {sb.ShotClockSecondsRemaining} exceeded match clock {sb.ClockSecondsRemaining}.");
                if (sb.ClockSecondsRemaining > 0 && sb.ClockSecondsRemaining < 24)
                {
                    sawFinal24 = true;
                }
            }

            Assert.True(sawFinal24, "Expected to observe final 24 seconds of at least one period.");
        }

        [Fact]
        public void BallContinuity_StaysAttachedOnNonPassAndLaunchesShotFromShooterAfterAssistPass()
        {
            var builder = new ChoreographyBuilder();
            PossessionResult? unassistedPoss = null;
            ulong unassistedSeed = 0;
            PossessionResult? assistedPoss = null;
            ulong assistedSeed = 0;

            for (ulong seed = 1UL; seed <= 50UL && (unassistedPoss == null || assistedPoss == null); seed++)
            {
                var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
                var sim = new MatchSimulator(MatchConfig.Default, home, away, seed);
                var poss = sim.StepPossession();
                var primaryId = poss.ShooterPlayerId ?? poss.FouledPlayerId ?? poss.TurnoverPlayerId;
                var handlerId = poss.AssisterPlayerId ?? primaryId;

                if (unassistedPoss == null && primaryId != null && string.Equals(handlerId, primaryId, StringComparison.Ordinal))
                {
                    unassistedPoss = poss;
                    unassistedSeed = seed;
                }

                if (assistedPoss == null && poss.ShooterPlayerId != null && poss.AssisterPlayerId != null &&
                    !string.Equals(poss.AssisterPlayerId, poss.ShooterPlayerId, StringComparison.Ordinal))
                {
                    assistedPoss = poss;
                    assistedSeed = seed;
                }
            }

            Assert.NotNull(unassistedPoss);
            Assert.NotNull(assistedPoss);

            // Unassisted: Beat 3 (Pass) must keep BallArcHeight == 0 and stay attached to the carrier.
            {
                var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
                var playback = new LiveMatchPlayback(new MatchSimulator(MatchConfig.Default, home, away, unassistedSeed), builder, 9001UL);
                var sawUnassistedPassBeat = false;
                while (playback.CurrentFrame.PossessionNumber <= 1 && playback.PlayByPlayLog.Count == 0)
                {
                    var res = playback.Advance(0.05);
                    if (res.Frame.BeatType == ChoreographyBeatType.Pass)
                    {
                        sawUnassistedPassBeat = true;
                        Assert.Equal(0.0, res.Frame.BallArcHeight, 6);
                        Assert.NotNull(res.Frame.BallCarrierPlayerId);
                        var carrier = res.Frame.Players.Single(p => p.PlayerId == res.Frame.BallCarrierPlayerId);
                        Assert.Equal(carrier.Position.X, res.Frame.BallPosition.X, 6);
                        Assert.Equal(carrier.Position.Y, res.Frame.BallPosition.Y, 6);
                    }
                }

                Assert.True(sawUnassistedPassBeat, "Expected to observe Beat 3 on unassisted possession.");
            }

            // Assisted: Beat 3 (Pass) arcs ball to receiver, and Beat 4 (Shot) launches from shooter's position.
            {
                var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
                var playback = new LiveMatchPlayback(new MatchSimulator(MatchConfig.Default, home, away, assistedSeed), builder, 9001UL);
                var sawAssistedPassArc = false;
                CourtPoint? passEndShooterPos = null;
                LiveMatchFrame? firstShotFrame = null;

                var expectedChoreo = builder.Build(assistedPoss!, 9001UL);
                var passBeat = expectedChoreo.Beats[3];
                var passEndTargetShooter = passBeat.Players.Single(p => p.PlayerId == assistedPoss!.ShooterPlayerId).Position;

                while (playback.CurrentFrame.PossessionNumber <= 1 && playback.PlayByPlayLog.Count == 0)
                {
                    var res = playback.Advance(0.02);
                    if (res.Frame.BeatType == ChoreographyBeatType.Pass)
                    {
                        if (res.Frame.BallArcHeight > 0.05)
                        {
                            sawAssistedPassArc = true;
                        }

                        passEndShooterPos = res.Frame.Players.Single(p => p.PlayerId == assistedPoss!.ShooterPlayerId).Position;
                    }
                    else if (res.Frame.BeatType == ChoreographyBeatType.Shot && firstShotFrame == null)
                    {
                        firstShotFrame = res.Frame;
                    }
                }

                Assert.True(sawAssistedPassArc, "Expected positive BallArcHeight during assisted Pass beat.");
                Assert.NotNull(passEndShooterPos);
                Assert.NotNull(firstShotFrame);

                // Shot ball launch point should be right near shooter's pass-end position (not mid-court midpoint).
                var passMidpoint = passBeat.BallPosition;
                var shooterPos = passEndTargetShooter;
                var shotStartBall = firstShotFrame!.BallPosition;
                var distToShooter = Distance(shotStartBall, shooterPos);
                var distToMidpoint = Distance(shotStartBall, passMidpoint);
                Assert.True(
                    distToShooter < distToMidpoint,
                    $"Expected shot to launch near shooter {shooterPos.X:F3},{shooterPos.Y:F3} (d={distToShooter:F3}) rather than midpoint {passMidpoint.X:F3},{passMidpoint.Y:F3} (d={distToMidpoint:F3}). Ball at {shotStartBall.X:F3},{shotStartBall.Y:F3}.");
            }
        }

        [Fact]
        public void SubmitCommand_CallTimeout_PausesAtStoppageDecrementsBudgetAndRejectsWhenExhausted()
        {
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var sim = new MatchSimulator(MatchConfig.Default, home, away, 20260001UL);
            var playback = new LiveMatchPlayback(sim, new ChoreographyBuilder(), 9001UL);

            // Advance into the middle of possession 1.
            playback.Advance(1.0);
            Assert.Equal(1, playback.CurrentFrame.PossessionNumber);
            Assert.Empty(playback.PlayByPlayLog);
            Assert.False(playback.IsPaused);

            var timeoutRes = playback.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Home));
            Assert.True(timeoutRes.CommandResult.Accepted);
            Assert.True(playback.IsPaused);
            Assert.True(timeoutRes.Frame.IsPaused);
            Assert.True(playback.IsAtStoppage);
            Assert.Equal(6, timeoutRes.Frame.Scorebug.HomeTimeouts.Remaining);
            Assert.Single(timeoutRes.NewlyCompletedEntries);
            Assert.Single(playback.PlayByPlayLog);
            Assert.Equal(playback.CommittedBoxScore.Home.Points, timeoutRes.Frame.Scorebug.HomeScore);
            Assert.Equal(playback.CommittedBoxScore.Away.Points, timeoutRes.Frame.Scorebug.AwayScore);

            // Exhaust remaining 6 timeouts.
            for (var i = 0; i < 6; i++)
            {
                var next = playback.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Home));
                Assert.True(next.CommandResult.Accepted);
                Assert.Equal(5 - i, next.Frame.Scorebug.HomeTimeouts.Remaining);
            }

            // Resume playback, then attempt an 8th timeout; must reject without pausing.
            playback.SetPaused(false);
            var rejected = playback.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Home));
            Assert.False(rejected.CommandResult.Accepted);
            Assert.False(playback.IsPaused);
            Assert.Equal(0, rejected.Frame.Scorebug.HomeTimeouts.Remaining);
            Assert.Empty(rejected.NewlyCompletedEntries);
        }

        [Fact]
        public void SubmitCommand_QueueSubstitution_ExecutesAtDeadBallOrImmediatelyInTimeoutAndTracksMinutes()
        {
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var sim = new MatchSimulator(MatchConfig.Default, home, away, 20260001UL);
            var playback = new LiveMatchPlayback(sim, new ChoreographyBuilder(), 9001UL);

            var starterOut = home.StartingLineup.PlayerIds[0];
            var benchIn = home.Roster.Players.First(p => !home.StartingLineup.Contains(p.Id)).Id;

            // Advance into live play and queue a substitution.
            playback.Advance(0.5);
            var queued = playback.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, starterOut, benchIn));
            Assert.True(queued.CommandResult.Accepted);
            Assert.False(queued.CommandResult.AppliedImmediately);
            Assert.Single(playback.GetPendingSubstitutions(FranchiseSide.Home));
            Assert.Contains(playback.CurrentFrame.Players, p => p.PlayerId == starterOut);
            Assert.DoesNotContain(playback.CurrentFrame.Players, p => p.PlayerId == benchIn);

            // Advance until the dead-ball possession finishes and updates committed lineup + court tokens.
            playback.SetSpeed(8.0);
            for (var i = 0; i < 600 && !playback.CommittedHomeLineup.Contains(benchIn); i++)
            {
                playback.Advance(0.1);
            }

            Assert.Empty(playback.GetPendingSubstitutions(FranchiseSide.Home));
            Assert.DoesNotContain(playback.CommittedHomeLineup.PlayerIds, id => id == starterOut);
            Assert.Contains(playback.CommittedHomeLineup.PlayerIds, id => id == benchIn);
            Assert.DoesNotContain(playback.CurrentFrame.Players, p => p.PlayerId == starterOut);
            Assert.Contains(playback.CurrentFrame.Players, p => p.PlayerId == benchIn);

            // Now call Timeout and swap benchIn for a second bench player immediately.
            var benchIn2 = home.Roster.Players.First(p => !playback.CommittedHomeLineup.Contains(p.Id)).Id;
            var timeoutRes = playback.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Home));
            Assert.True(timeoutRes.CommandResult.Accepted);
            Assert.True(playback.IsAtStoppage);

            var immediateSub = playback.SubmitCommand(CoachCommand.QueueSubstitution(FranchiseSide.Home, benchIn, benchIn2));
            Assert.True(immediateSub.CommandResult.Accepted);
            Assert.True(immediateSub.CommandResult.AppliedImmediately);
            Assert.Empty(playback.GetPendingSubstitutions(FranchiseSide.Home));
            Assert.Contains(immediateSub.Frame.Players, p => p.PlayerId == benchIn2);
            Assert.DoesNotContain(immediateSub.Frame.Players, p => p.PlayerId == benchIn);

            // Finish the match and verify minutes tracked accurately for all involved players.
            playback.SetPaused(false);
            while (!playback.IsComplete)
            {
                playback.Advance(0.5);
            }

            var homeBox = playback.CommittedBoxScore.Home;
            Assert.True(homeBox.Players.First(p => p.PlayerId == starterOut).SecondsPlayed > 0);
            Assert.True(homeBox.Players.First(p => p.PlayerId == benchIn).SecondsPlayed > 0);
            Assert.True(homeBox.Players.First(p => p.PlayerId == benchIn2).SecondsPlayed > 0);

            var expectedSeconds = Lineup.RequiredSize *
                ((MatchConfig.Default.RegulationPeriods * MatchConfig.Default.QuarterLengthSeconds) +
                 (playback.CommittedBoxScore.OvertimeCount * MatchConfig.Default.OvertimeLengthSeconds));
            Assert.InRange(Math.Abs(homeBox.TotalSecondsPlayed - expectedSeconds), 0, 1);
        }

        [Fact]
        public void CommittedBoxScore_MatchesScorebugTotalsOnEveryFrame()
        {
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var sim = new MatchSimulator(MatchConfig.Default, home, away, 20260001UL);
            var playback = new LiveMatchPlayback(sim, new ChoreographyBuilder(), 9001UL);
            playback.SetSpeed(8.0);

            Assert.Equal(playback.CommittedBoxScore.Home.Points, playback.CurrentFrame.Scorebug.HomeScore);
            Assert.Equal(playback.CommittedBoxScore.Away.Points, playback.CurrentFrame.Scorebug.AwayScore);

            while (!playback.IsComplete)
            {
                var res = playback.Advance(0.05);
                Assert.Equal(playback.CommittedBoxScore.Home.Points, res.Frame.Scorebug.HomeScore);
                Assert.Equal(playback.CommittedBoxScore.Away.Points, res.Frame.Scorebug.AwayScore);
            }
        }

        [Fact]
        public void SimulateToEnd_FromTipOffAndMidPossession_PreservesBitForBitParityWithQuickSim()
        {
            const ulong seed = 20260001UL;
            const ulong cosmeticSeed = 9001UL;

            var (homeQuick, awayQuick) = ExhibitionFactory.CreateMirror72Matchup();
            var quickFinal = new MatchSimulator(MatchConfig.Default, homeQuick, awayQuick, seed).SimulateToEnd();

            // From tip-off
            var (homeTip, awayTip) = ExhibitionFactory.CreateMirror72Matchup();
            var tipPlayback = new LiveMatchPlayback(
                new MatchSimulator(MatchConfig.Default, homeTip, awayTip, seed),
                new ChoreographyBuilder(),
                cosmeticSeed);
            var tipResult = tipPlayback.SimulateToEnd();

            Assert.True(tipPlayback.IsComplete);
            Assert.True(tipResult.Frame.Scorebug.IsComplete);
            Assert.Equal(quickFinal.PossessionCount, tipResult.NewlyCompletedEntries.Count);
            Assert.Equal(quickFinal.PossessionCount, tipPlayback.PlayByPlayLog.Count);
            Assert.Equal(quickFinal.BoxScore.Home.Points, tipResult.Frame.Scorebug.HomeScore);
            Assert.Equal(quickFinal.BoxScore.Away.Points, tipResult.Frame.Scorebug.AwayScore);
            Assert.Equal(quickFinal.BoxScore.Home.Points, tipPlayback.CommittedBoxScore.Home.Points);
            Assert.Equal(quickFinal.BoxScore.Away.Points, tipPlayback.CommittedBoxScore.Away.Points);
            Assert.Equal(quickFinal.RngState, tipPlayback.Simulator.CurrentMatch.RngState);

            // From mid-possession
            var (homeMid, awayMid) = ExhibitionFactory.CreateMirror72Matchup();
            var midPlayback = new LiveMatchPlayback(
                new MatchSimulator(MatchConfig.Default, homeMid, awayMid, seed),
                new ChoreographyBuilder(),
                cosmeticSeed);
            var preEntries = 0;
            for (var i = 0; i < 15; i++)
            {
                preEntries += midPlayback.Advance(0.25).NewlyCompletedEntries.Count;
            }

            var midResult = midPlayback.SimulateToEnd();

            Assert.True(midPlayback.IsComplete);
            Assert.Equal(quickFinal.PossessionCount, preEntries + midResult.NewlyCompletedEntries.Count);
            Assert.Equal(quickFinal.PossessionCount, midPlayback.PlayByPlayLog.Count);
            Assert.Equal(quickFinal.BoxScore.Home.Points, midResult.Frame.Scorebug.HomeScore);
            Assert.Equal(quickFinal.BoxScore.Away.Points, midResult.Frame.Scorebug.AwayScore);
            Assert.Equal(quickFinal.BoxScore.Home.TotalSecondsPlayed, midPlayback.CommittedBoxScore.Home.TotalSecondsPlayed);
            Assert.Equal(quickFinal.BoxScore.Away.TotalSecondsPlayed, midPlayback.CommittedBoxScore.Away.TotalSecondsPlayed);
            Assert.Equal(quickFinal.RngState, midPlayback.Simulator.CurrentMatch.RngState);
        }

        private static double Distance(CourtPoint a, CourtPoint b)
        {
            var dx = a.X - b.X;
            var dy = a.Y - b.Y;
            return Math.Sqrt((dx * dx) + (dy * dy));
        }

        private static void AssertInBounds(CourtPoint point)
        {
            Assert.False(double.IsNaN(point.X) || double.IsInfinity(point.X));
            Assert.False(double.IsNaN(point.Y) || double.IsInfinity(point.Y));
            Assert.InRange(point.X, 0.0, 1.0);
            Assert.InRange(point.Y, 0.0, 1.0);
        }
    }
}
