using System;
using System.Collections.Generic;
using Frontcourt.Core.Domain;
using Frontcourt.Core.Random;

namespace Frontcourt.Core.Choreography
{
    public sealed class ChoreographyBuilder
    {
        private const double RightHoopX = 0.94;
        private const double CenterY = 0.50;

        // Normalized offensive half-court slots assuming offense attacks right (X -> 0.94).
        private static readonly CourtPoint[] InboundOffenseSlots =
        {
            new CourtPoint(0.14, 0.50),
            new CourtPoint(0.32, 0.24),
            new CourtPoint(0.38, 0.78),
            new CourtPoint(0.56, 0.34),
            new CourtPoint(0.06, 0.56)
        };

        private static readonly CourtPoint[] AdvanceOffenseSlots =
        {
            new CourtPoint(0.46, 0.50),
            new CourtPoint(0.58, 0.20),
            new CourtPoint(0.60, 0.80),
            new CourtPoint(0.68, 0.34),
            new CourtPoint(0.72, 0.62)
        };

        private static readonly CourtPoint[] HalfCourtOffenseSlots =
        {
            new CourtPoint(0.66, 0.50),
            new CourtPoint(0.74, 0.16),
            new CourtPoint(0.74, 0.84),
            new CourtPoint(0.84, 0.28),
            new CourtPoint(0.86, 0.64)
        };

        private static readonly CourtPoint[] ThreePointSpotOffsets =
        {
            new CourtPoint(0.65, 0.50),
            new CourtPoint(0.73, 0.16),
            new CourtPoint(0.73, 0.84),
            new CourtPoint(0.88, 0.09),
            new CourtPoint(0.88, 0.91)
        };

        private static readonly CourtPoint[] TwoPointSpotOffsets =
        {
            new CourtPoint(0.78, 0.50),
            new CourtPoint(0.82, 0.34),
            new CourtPoint(0.82, 0.66),
            new CourtPoint(0.88, 0.42),
            new CourtPoint(0.89, 0.57)
        };

        public PossessionChoreography Build(PossessionResult possession, ulong cosmeticSeed)
        {
            if (possession == null)
            {
                throw new ArgumentNullException(nameof(possession));
            }

            var rng = new Xoshiro256PlusPlus(MixSeed(cosmeticSeed, (ulong)possession.PossessionNumber));

            var offenseIsHome = possession.OffenseSide == FranchiseSide.Home;
            var offenseLineup = offenseIsHome ? possession.HomeLineupBefore : possession.AwayLineupBefore;
            var defenseLineup = offenseIsHome ? possession.AwayLineupBefore : possession.HomeLineupBefore;
            var defenseSide = offenseIsHome ? FranchiseSide.Away : FranchiseSide.Home;

            var primaryId = possession.ShooterPlayerId
                ?? possession.FouledPlayerId
                ?? possession.TurnoverPlayerId
                ?? offenseLineup.PlayerIds[0];
            var handlerId = possession.AssisterPlayerId ?? primaryId;
            var primaryIndex = FindPlayerIndex(offenseLineup, primaryId);
            var handlerIndex = FindPlayerIndex(offenseLineup, handlerId);

            var beats = new ChoreographyBeat[6];

            // Beat 0: Inbound
            var inboundPlayers = BuildFormation(
                offenseLineup, possession.OffenseSide,
                defenseLineup, defenseSide,
                InboundOffenseSlots, offenseIsHome,
                defenderLagX: 0.24, rng);
            var inboundCarrier = handlerId;
            beats[0] = new ChoreographyBeat(
                ChoreographyBeatType.Inbound,
                0.70 + (rng.NextDouble() * 0.25),
                inboundPlayers,
                GetPlayerPosition(inboundPlayers, inboundCarrier),
                inboundCarrier);

            // Beat 1: Advance
            var advancePlayers = BuildFormation(
                offenseLineup, possession.OffenseSide,
                defenseLineup, defenseSide,
                AdvanceOffenseSlots, offenseIsHome,
                defenderLagX: 0.08, rng);
            beats[1] = new ChoreographyBeat(
                ChoreographyBeatType.Advance,
                1.00 + (rng.NextDouble() * 0.35),
                advancePlayers,
                GetPlayerPosition(advancePlayers, handlerId),
                handlerId);

            // Beat 2: SetAction
            var setPlayers = BuildFormation(
                offenseLineup, possession.OffenseSide,
                defenseLineup, defenseSide,
                HalfCourtOffenseSlots, offenseIsHome,
                defenderLagX: 0.05, rng);
            var setCarrier = handlerId;
            beats[2] = new ChoreographyBeat(
                ChoreographyBeatType.SetAction,
                0.95 + (rng.NextDouble() * 0.35),
                setPlayers,
                GetPlayerPosition(setPlayers, setCarrier),
                setCarrier);

            // Beat 3: Pass
            var passSlots = (CourtPoint[])HalfCourtOffenseSlots.Clone();
            passSlots[primaryIndex] = ResolveSpot(possession.Outcome, primaryIndex, rng);
            var passPlayers = BuildFormation(
                offenseLineup, possession.OffenseSide,
                defenseLineup, defenseSide,
                passSlots, offenseIsHome,
                defenderLagX: 0.04, rng);
            var passTargetPos = GetPlayerPosition(passPlayers, primaryId);
            var passSourcePos = GetPlayerPosition(passPlayers, handlerId);
            var passBall = primaryIndex == handlerIndex
                ? passTargetPos
                : new CourtPoint((passSourcePos.X + passTargetPos.X) * 0.5, (passSourcePos.Y + passTargetPos.Y) * 0.5).ClampCourtMargin();
            beats[3] = new ChoreographyBeat(
                ChoreographyBeatType.Pass,
                0.55 + (rng.NextDouble() * 0.25),
                passPlayers,
                passBall,
                primaryId);

            // Beat 4: Action (Shot / Foul / Turnover)
            var actionBeatType = ResolveActionBeatType(possession.Outcome);
            var actionPlayers = BuildFormation(
                offenseLineup, possession.OffenseSide,
                defenseLineup, defenseSide,
                passSlots, offenseIsHome,
                defenderLagX: 0.025, rng);
            var actionCarrier = actionBeatType == ChoreographyBeatType.Turnover && possession.StealerPlayerId != null
                ? possession.StealerPlayerId
                : primaryId;
            var actionBall = actionBeatType == ChoreographyBeatType.Shot
                ? OrientPoint(new CourtPoint(RightHoopX - 0.04, CenterY + ((rng.NextDouble() - 0.5) * 0.04)), offenseIsHome).ClampCourtMargin()
                : GetPlayerPosition(actionPlayers, actionCarrier);
            beats[4] = new ChoreographyBeat(
                actionBeatType,
                0.75 + (rng.NextDouble() * 0.30),
                actionPlayers,
                actionBall,
                actionBeatType == ChoreographyBeatType.Shot ? null : actionCarrier);

            // Beat 5: Resolution (Rebound / Make / DeadBall)
            var resolutionDefenseLineup =
                possession.FoulOutOccurred &&
                possession.FouledOutPlayerId != null &&
                possession.ReplacementPlayerId != null &&
                defenseLineup.Contains(possession.FouledOutPlayerId)
                    ? defenseLineup.Replace(possession.FouledOutPlayerId, possession.ReplacementPlayerId)
                    : defenseLineup;
            var resolutionBeatType = ResolveResolutionBeatType(possession);
            var resolutionSlots = BuildResolutionSlots(HalfCourtOffenseSlots, possession, rng);
            var resolutionPlayers = BuildFormation(
                offenseLineup, possession.OffenseSide,
                resolutionDefenseLineup, defenseSide,
                resolutionSlots, offenseIsHome,
                defenderLagX: 0.02, rng);

            CourtPoint resolutionBall;
            string? resolutionCarrier;
            if (resolutionBeatType == ChoreographyBeatType.Rebound && possession.RebounderPlayerId != null)
            {
                resolutionCarrier = possession.RebounderPlayerId;
                resolutionBall = GetPlayerPosition(resolutionPlayers, resolutionCarrier);
            }
            else if (resolutionBeatType == ChoreographyBeatType.Make)
            {
                resolutionCarrier = null;
                resolutionBall = OrientPoint(new CourtPoint(RightHoopX, CenterY), offenseIsHome).ClampCourtMargin();
            }
            else
            {
                resolutionCarrier = possession.StealerPlayerId ?? possession.TurnoverPlayerId;
                resolutionBall = resolutionCarrier != null
                    ? GetPlayerPosition(resolutionPlayers, resolutionCarrier)
                    : OrientPoint(new CourtPoint(RightHoopX - 0.08, CenterY), offenseIsHome).ClampCourtMargin();
            }

            beats[5] = new ChoreographyBeat(
                resolutionBeatType,
                0.65 + (rng.NextDouble() * 0.25),
                resolutionPlayers,
                resolutionBall,
                resolutionCarrier);

            return new PossessionChoreography(possession.PossessionNumber, possession.OffenseSide, beats);
        }

        private static ChoreographyBeatType ResolveActionBeatType(PossessionOutcome outcome)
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

        private static ChoreographyBeatType ResolveResolutionBeatType(PossessionResult possession)
        {
            if (possession.RebounderPlayerId != null)
            {
                return ChoreographyBeatType.Rebound;
            }

            if (possession.PointsScored > 0)
            {
                return ChoreographyBeatType.Make;
            }

            return ChoreographyBeatType.DeadBall;
        }

        private static CourtPoint ResolveSpot(PossessionOutcome outcome, int playerIndex, Xoshiro256PlusPlus rng)
        {
            var pool = outcome == PossessionOutcome.MadeThreePoint || outcome == PossessionOutcome.MissedThreePoint
                ? ThreePointSpotOffsets
                : TwoPointSpotOffsets;
            var baseSpot = pool[playerIndex % pool.Length];
            return new CourtPoint(
                baseSpot.X + ((rng.NextDouble() - 0.5) * 0.03),
                baseSpot.Y + ((rng.NextDouble() - 0.5) * 0.05)).ClampCourtMargin();
        }

        private static CourtPoint[] BuildResolutionSlots(
            CourtPoint[] baseSlots,
            PossessionResult possession,
            Xoshiro256PlusPlus rng)
        {
            var slots = (CourtPoint[])baseSlots.Clone();
            if (possession.RebounderPlayerId != null)
            {
                for (var i = 0; i < slots.Length; i++)
                {
                    slots[i] = new CourtPoint(
                        Math.Max(slots[i].X, 0.80 + (rng.NextDouble() * 0.10)),
                        CenterY + ((i - 2) * 0.08)).ClampCourtMargin();
                }
            }

            return slots;
        }

        private static PlayerCourtPosition[] BuildFormation(
            Lineup offenseLineup,
            FranchiseSide offenseSide,
            Lineup defenseLineup,
            FranchiseSide defenseSide,
            CourtPoint[] offenseSlots,
            bool offenseIsHome,
            double defenderLagX,
            Xoshiro256PlusPlus rng)
        {
            var positions = new PlayerCourtPosition[Lineup.RequiredSize * 2];

            for (var i = 0; i < Lineup.RequiredSize; i++)
            {
                var offJitterX = (rng.NextDouble() - 0.5) * 0.03;
                var offJitterY = (rng.NextDouble() - 0.5) * 0.04;
                var offNormalized = OrientPoint(
                    new CourtPoint(offenseSlots[i].X + offJitterX, offenseSlots[i].Y + offJitterY),
                    offenseIsHome).ClampCourtMargin();
                positions[i] = new PlayerCourtPosition(offenseLineup.PlayerIds[i], offenseSide, offNormalized);

                var defJitterX = (rng.NextDouble() - 0.5) * 0.025;
                var defJitterY = (rng.NextDouble() - 0.5) * 0.035;
                var defNormalized = OrientPoint(
                    new CourtPoint(
                        Math.Min(RightHoopX - 0.02, offenseSlots[i].X + defenderLagX + defJitterX),
                        offenseSlots[i].Y + defJitterY),
                    offenseIsHome).ClampCourtMargin();
                positions[Lineup.RequiredSize + i] = new PlayerCourtPosition(defenseLineup.PlayerIds[i], defenseSide, defNormalized);
            }

            return positions;
        }

        private static CourtPoint OrientPoint(CourtPoint point, bool offenseAttacksRight)
        {
            return offenseAttacksRight
                ? point
                : new CourtPoint(1.0 - point.X, 1.0 - point.Y);
        }

        private static int FindPlayerIndex(Lineup lineup, string playerId)
        {
            for (var i = 0; i < lineup.PlayerIds.Count; i++)
            {
                if (string.Equals(lineup.PlayerIds[i], playerId, StringComparison.Ordinal))
                {
                    return i;
                }
            }

            return 0;
        }

        private static CourtPoint GetPlayerPosition(PlayerCourtPosition[] players, string playerId)
        {
            for (var i = 0; i < players.Length; i++)
            {
                if (string.Equals(players[i].PlayerId, playerId, StringComparison.Ordinal))
                {
                    return players[i].Position;
                }
            }

            return players[0].Position;
        }

        private static ulong MixSeed(ulong cosmeticSeed, ulong possessionNumber)
        {
            var x = cosmeticSeed ^ (possessionNumber * 0x9E3779B97F4A7C15UL);
            x = (x ^ (x >> 30)) * 0xBF58476D1CE4E5B9UL;
            x = (x ^ (x >> 27)) * 0x94D049BB133111EBUL;
            return x ^ (x >> 31);
        }
    }
}
