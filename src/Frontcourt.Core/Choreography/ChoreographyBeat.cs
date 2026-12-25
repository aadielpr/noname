using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using Frontcourt.Core.Domain;

namespace Frontcourt.Core.Choreography
{
    public enum ChoreographyBeatType
    {
        Inbound,
        Advance,
        SetAction,
        Pass,
        Shot,
        Foul,
        Turnover,
        Rebound,
        Make,
        DeadBall
    }

    public readonly struct PlayerCourtPosition : IEquatable<PlayerCourtPosition>
    {
        public string PlayerId { get; }
        public FranchiseSide Side { get; }
        public CourtPoint Position { get; }

        public PlayerCourtPosition(string playerId, FranchiseSide side, CourtPoint position)
        {
            PlayerId = playerId ?? throw new ArgumentNullException(nameof(playerId));
            Side = side;
            Position = position;
        }

        public bool Equals(PlayerCourtPosition other)
        {
            return string.Equals(PlayerId, other.PlayerId, StringComparison.Ordinal)
                && Side == other.Side
                && Position.Equals(other.Position);
        }

        public override bool Equals(object? obj)
        {
            return obj is PlayerCourtPosition other && Equals(other);
        }

        public override int GetHashCode()
        {
            return HashCode.Combine(PlayerId, Side, Position);
        }
    }

    public sealed class ChoreographyBeat
    {
        public ChoreographyBeatType BeatType { get; }
        public double DurationSeconds { get; }
        public IReadOnlyList<PlayerCourtPosition> Players { get; }
        public CourtPoint BallPosition { get; }
        public string? BallCarrierPlayerId { get; }

        public ChoreographyBeat(
            ChoreographyBeatType beatType,
            double durationSeconds,
            IEnumerable<PlayerCourtPosition> players,
            CourtPoint ballPosition,
            string? ballCarrierPlayerId)
        {
            if (double.IsNaN(durationSeconds) || double.IsInfinity(durationSeconds) || durationSeconds <= 0.0)
            {
                throw new ArgumentOutOfRangeException(nameof(durationSeconds), "Beat duration must be positive and finite.");
            }

            if (players == null)
            {
                throw new ArgumentNullException(nameof(players));
            }

            BeatType = beatType;
            DurationSeconds = durationSeconds;
            Players = new ReadOnlyCollection<PlayerCourtPosition>(new List<PlayerCourtPosition>(players));
            BallPosition = ballPosition;
            BallCarrierPlayerId = ballCarrierPlayerId;
        }
    }

    public sealed class PossessionChoreography
    {
        public int PossessionNumber { get; }
        public FranchiseSide OffenseSide { get; }
        public IReadOnlyList<ChoreographyBeat> Beats { get; }

        public PossessionChoreography(
            int possessionNumber,
            FranchiseSide offenseSide,
            IEnumerable<ChoreographyBeat> beats)
        {
            if (beats == null)
            {
                throw new ArgumentNullException(nameof(beats));
            }

            PossessionNumber = possessionNumber;
            OffenseSide = offenseSide;
            Beats = new ReadOnlyCollection<ChoreographyBeat>(new List<ChoreographyBeat>(beats));
        }
    }
}
