using System;
using System.Collections.Generic;
using Frontcourt.Core.Domain;
using Frontcourt.Core.Simulation;
using Xunit;

namespace Frontcourt.Core.Tests
{
    public sealed class MatchSimulatorInvariantTests
    {
        [Fact]
        public void MultiSeedBatch_ObeysAllTier1AccountingAndRuleInvariants()
        {
            const int matchCount = 150;
            var config = MatchConfig.Default;

            var overtimeMatches = 0;
            var bonusFoulsObserved = 0;
            var foulOutsObserved = 0;
            var assistsObserved = 0;
            var nonShootingFoulShotClockChecks = 0;

            for (ulong seed = 1UL; seed <= matchCount; seed++)
            {
                var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
                var simulator = new MatchSimulator(config, home, away, seed);

                var homeFouledOut = new HashSet<string>(StringComparer.Ordinal);
                var awayFouledOut = new HashSet<string>(StringComparer.Ordinal);
                var homeBuzzerMissedFgs = 0;
                var awayBuzzerMissedFgs = 0;
                var homeNonBuzzerMissedFtTrips = 0;
                var awayNonBuzzerMissedFtTrips = 0;
                var homeReboundEvents = 0;
                var awayReboundEvents = 0;

                while (!simulator.CurrentMatch.IsComplete)
                {
                    var preHomeLineup = simulator.CurrentMatch.HomeLineup;
                    var preAwayLineup = simulator.CurrentMatch.AwayLineup;
                    var preShotClock = simulator.CurrentMatch.ShotClockSecondsRemaining;
                    var preDefPeriodFouls = simulator.CurrentMatch.OffenseSide == FranchiseSide.Home
                        ? simulator.CurrentMatch.AwayPeriodFouls
                        : simulator.CurrentMatch.HomePeriodFouls;

                    AssertLineupLegal(preHomeLineup, home.Roster, homeFouledOut);
                    AssertLineupLegal(preAwayLineup, away.Roster, awayFouledOut);

                    var result = simulator.StepPossession();

                    if (result.Outcome == PossessionOutcome.MissedTwoPoint || result.Outcome == PossessionOutcome.MissedThreePoint)
                    {
                        if (result.ClockSecondsAfter > 0)
                        {
                            Assert.NotNull(result.RebounderPlayerId);
                            Assert.NotNull(result.ReboundSide);
                        }
                        else
                        {
                            Assert.Null(result.RebounderPlayerId);
                            Assert.Null(result.ReboundSide);
                            if (result.OffenseSide == FranchiseSide.Home)
                            {
                                homeBuzzerMissedFgs++;
                            }
                            else
                            {
                                awayBuzzerMissedFgs++;
                            }
                        }
                    }

                    if ((result.Outcome == PossessionOutcome.ShootingFoul || result.Outcome == PossessionOutcome.BonusFoul) &&
                        result.ClockSecondsAfter > 0 &&
                        result.FreeThrowsMade < result.FreeThrowsAttempted)
                    {
                        if (result.OffenseSide == FranchiseSide.Home)
                        {
                            homeNonBuzzerMissedFtTrips++;
                        }
                        else
                        {
                            awayNonBuzzerMissedFtTrips++;
                        }
                    }

                    if (result.ReboundSide == FranchiseSide.Home)
                    {
                        homeReboundEvents++;
                    }
                    else if (result.ReboundSide == FranchiseSide.Away)
                    {
                        awayReboundEvents++;
                    }

                    if (result.Outcome == PossessionOutcome.NonShootingFoul && !result.PeriodEnded)
                    {
                        var expectedShotClock = Math.Max(config.OffensiveReboundShotClockSeconds, preShotClock - result.ClockElapsedSeconds);
                        Assert.Equal(expectedShotClock, simulator.CurrentMatch.ShotClockSecondsRemaining);
                        nonShootingFoulShotClockChecks++;
                    }

                    if (result.AssisterPlayerId != null)
                    {
                        assistsObserved++;
                        Assert.NotNull(result.ShooterPlayerId);
                        Assert.NotEqual(result.ShooterPlayerId, result.AssisterPlayerId);

                        var offLineup = result.OffenseSide == FranchiseSide.Home ? preHomeLineup : preAwayLineup;
                        Assert.True(offLineup.Contains(result.ShooterPlayerId!));
                        Assert.True(offLineup.Contains(result.AssisterPlayerId));
                    }

                    if (result.Outcome == PossessionOutcome.BonusFoul)
                    {
                        bonusFoulsObserved++;
                        Assert.True(preDefPeriodFouls >= config.QuarterBonusFoulThreshold - 1);
                        Assert.Equal(2, result.FreeThrowsAttempted);
                    }

                    if (result.FoulOutOccurred)
                    {
                        foulOutsObserved++;
                        Assert.NotNull(result.FouledOutPlayerId);
                        Assert.NotNull(result.ReplacementPlayerId);
                        Assert.NotEqual(result.FouledOutPlayerId, result.ReplacementPlayerId);

                        if (result.OffenseSide == FranchiseSide.Home)
                        {
                            awayFouledOut.Add(result.FouledOutPlayerId!);
                        }
                        else
                        {
                            homeFouledOut.Add(result.FouledOutPlayerId!);
                        }
                    }

                    AssertLineupLegal(result.HomeLineup, home.Roster, homeFouledOut);
                    AssertLineupLegal(result.AwayLineup, away.Roster, awayFouledOut);
                }

                var finalMatch = simulator.CurrentMatch;
                var box = finalMatch.BoxScore;

                // Never tied
                Assert.NotEqual(box.Home.Points, box.Away.Points);

                // Overtime timeout grants
                if (box.OvertimeCount > 0)
                {
                    overtimeMatches++;
                }

                var expectedTimeouts = config.RegulationTimeoutsPerFranchise + (config.OvertimeTimeoutsPerFranchise * box.OvertimeCount);
                Assert.Equal(expectedTimeouts, finalMatch.HomeTimeouts.TotalGranted);
                Assert.Equal(expectedTimeouts, finalMatch.AwayTimeouts.TotalGranted);

                // Franchise box-score accounting
                AssertFranchiseInvariants(box.Home, box.OvertimeCount, config);
                AssertFranchiseInvariants(box.Away, box.OvertimeCount, config);

                // Rebound conservation on missed live shots (independently bounded against FGA - FGM and incomplete FT trips)
                var homeLiveMissedFgs = (box.Home.FieldGoalsAttempted - box.Home.FieldGoalsMade) - homeBuzzerMissedFgs;
                var awayLiveMissedFgs = (box.Away.FieldGoalsAttempted - box.Away.FieldGoalsMade) - awayBuzzerMissedFgs;

                Assert.InRange(
                    box.Home.OffensiveRebounds + box.Away.DefensiveRebounds,
                    homeLiveMissedFgs,
                    homeLiveMissedFgs + homeNonBuzzerMissedFtTrips);
                Assert.InRange(
                    box.Away.OffensiveRebounds + box.Home.DefensiveRebounds,
                    awayLiveMissedFgs,
                    awayLiveMissedFgs + awayNonBuzzerMissedFtTrips);
                Assert.Equal(homeReboundEvents, box.Home.OffensiveRebounds + box.Home.DefensiveRebounds);
                Assert.Equal(awayReboundEvents, box.Away.OffensiveRebounds + box.Away.DefensiveRebounds);
                Assert.Equal(box.HomeMissedLiveShots, box.Home.OffensiveRebounds + box.Away.DefensiveRebounds);
                Assert.Equal(box.AwayMissedLiveShots, box.Away.OffensiveRebounds + box.Home.DefensiveRebounds);
            }

            Assert.True(overtimeMatches > 0, "Expected at least one overtime Match across 150 seeds.");
            Assert.True(bonusFoulsObserved > 0, "Expected at least one bonus foul across 150 seeds.");
            Assert.True(foulOutsObserved > 0, "Expected at least one foul-out replacement across 150 seeds.");
            Assert.True(assistsObserved > 0, "Expected assisted field goals across 150 seeds.");
            Assert.True(nonShootingFoulShotClockChecks > 0, "Expected non-shooting foul shot-clock checks across 150 seeds.");
        }

        private static void AssertLineupLegal(Lineup lineup, Roster roster, HashSet<string> fouledOutIds)
        {
            Assert.Equal(Lineup.RequiredSize, lineup.PlayerIds.Count);
            var seen = new HashSet<string>(StringComparer.Ordinal);
            foreach (var id in lineup.PlayerIds)
            {
                Assert.True(seen.Add(id), $"Duplicate player '{id}' in active Lineup.");
                Assert.True(roster.Contains(id), $"Player '{id}' is not on Franchise Roster.");
                Assert.False(fouledOutIds.Contains(id), $"Fouled-out player '{id}' remained in active Lineup.");
            }
        }

        private static void AssertFranchiseInvariants(FranchiseBoxScore franchise, int overtimeCount, MatchConfig config)
        {
            var expectedFranchiseSeconds = Lineup.RequiredSize * ((config.RegulationPeriods * config.QuarterLengthSeconds) + (overtimeCount * config.OvertimeLengthSeconds));
            Assert.InRange(Math.Abs(franchise.TotalSecondsPlayed - expectedFranchiseSeconds), 0, 1);

            var playerPointsSum = 0;
            var playerFgmSum = 0;
            var playerFgaSum = 0;
            var player3pmSum = 0;
            var player3paSum = 0;
            var playerFtmSum = 0;
            var playerFtaSum = 0;
            var playerAstSum = 0;

            foreach (var p in franchise.Players)
            {
                Assert.True(p.FieldGoalsMade <= p.FieldGoalsAttempted);
                Assert.True(p.ThreePointersMade <= p.ThreePointersAttempted);
                Assert.True(p.ThreePointersAttempted <= p.FieldGoalsAttempted);
                Assert.True(p.FreeThrowsMade <= p.FreeThrowsAttempted);
                Assert.True(p.Assists <= franchise.FieldGoalsMade);
                Assert.InRange(p.PersonalFouls, 0, config.FoulOutLimit);

                var formulaPts = (2 * (p.FieldGoalsMade - p.ThreePointersMade)) + (3 * p.ThreePointersMade) + p.FreeThrowsMade;
                Assert.Equal(formulaPts, p.Points);

                playerPointsSum += p.Points;
                playerFgmSum += p.FieldGoalsMade;
                playerFgaSum += p.FieldGoalsAttempted;
                player3pmSum += p.ThreePointersMade;
                player3paSum += p.ThreePointersAttempted;
                playerFtmSum += p.FreeThrowsMade;
                playerFtaSum += p.FreeThrowsAttempted;
                playerAstSum += p.Assists;
            }

            Assert.Equal(playerPointsSum, franchise.Points);
            Assert.Equal(playerFgmSum, franchise.FieldGoalsMade);
            Assert.Equal(playerFgaSum, franchise.FieldGoalsAttempted);
            Assert.Equal(player3pmSum, franchise.ThreePointersMade);
            Assert.Equal(player3paSum, franchise.ThreePointersAttempted);
            Assert.Equal(playerFtmSum, franchise.FreeThrowsMade);
            Assert.Equal(playerFtaSum, franchise.FreeThrowsAttempted);
            Assert.Equal(playerAstSum, franchise.Assists);

            var franchiseFormulaPts = (2 * (franchise.FieldGoalsMade - franchise.ThreePointersMade)) + (3 * franchise.ThreePointersMade) + franchise.FreeThrowsMade;
            Assert.Equal(franchiseFormulaPts, franchise.Points);
            Assert.True(franchise.FieldGoalsMade <= franchise.FieldGoalsAttempted);
            Assert.True(franchise.ThreePointersMade <= franchise.ThreePointersAttempted);
            Assert.True(franchise.ThreePointersAttempted <= franchise.FieldGoalsAttempted);
            Assert.True(franchise.FreeThrowsMade <= franchise.FreeThrowsAttempted);
            Assert.True(franchise.Assists <= franchise.FieldGoalsMade);
        }
    }
}
