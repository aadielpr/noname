using System;

namespace Frontcourt.Core.Domain
{
    public enum CoachCommandType
    {
        CallTimeout,
        QueueSubstitution
    }

    public sealed class CoachCommand
    {
        public CoachCommandType Type { get; }
        public FranchiseSide Side { get; }
        public string? OutgoingPlayerId { get; }
        public string? IncomingPlayerId { get; }

        private CoachCommand(
            CoachCommandType type,
            FranchiseSide side,
            string? outgoingPlayerId,
            string? incomingPlayerId)
        {
            Type = type;
            Side = side;
            OutgoingPlayerId = outgoingPlayerId;
            IncomingPlayerId = incomingPlayerId;
        }

        public static CoachCommand CallTimeout(FranchiseSide side)
        {
            return new CoachCommand(CoachCommandType.CallTimeout, side, null, null);
        }

        public static CoachCommand QueueSubstitution(
            FranchiseSide side,
            string outgoingPlayerId,
            string incomingPlayerId)
        {
            return new CoachCommand(CoachCommandType.QueueSubstitution, side, outgoingPlayerId, incomingPlayerId);
        }
    }

    public sealed class CoachCommandResult
    {
        public bool Accepted { get; }
        public string? RejectionReason { get; }
        public Timeout? TimeoutRecorded { get; }
        public bool AppliedImmediately { get; }

        private CoachCommandResult(
            bool accepted,
            string? rejectionReason,
            Timeout? timeoutRecorded,
            bool appliedImmediately)
        {
            Accepted = accepted;
            RejectionReason = rejectionReason;
            TimeoutRecorded = timeoutRecorded;
            AppliedImmediately = appliedImmediately;
        }

        public static CoachCommandResult Accept(Timeout? timeoutRecorded = null, bool appliedImmediately = true)
        {
            return new CoachCommandResult(true, null, timeoutRecorded, appliedImmediately);
        }

        public static CoachCommandResult Reject(string rejectionReason)
        {
            if (string.IsNullOrWhiteSpace(rejectionReason))
            {
                throw new ArgumentException("Rejection reason cannot be empty.", nameof(rejectionReason));
            }

            return new CoachCommandResult(false, rejectionReason, null, false);
        }
    }

    public readonly struct PendingSubstitution : IEquatable<PendingSubstitution>
    {
        public string OutgoingPlayerId { get; }
        public string IncomingPlayerId { get; }

        public PendingSubstitution(string outgoingPlayerId, string incomingPlayerId)
        {
            OutgoingPlayerId = outgoingPlayerId ?? throw new ArgumentNullException(nameof(outgoingPlayerId));
            IncomingPlayerId = incomingPlayerId ?? throw new ArgumentNullException(nameof(incomingPlayerId));
        }

        public bool Equals(PendingSubstitution other)
        {
            return string.Equals(OutgoingPlayerId, other.OutgoingPlayerId, StringComparison.Ordinal)
                && string.Equals(IncomingPlayerId, other.IncomingPlayerId, StringComparison.Ordinal);
        }

        public override bool Equals(object? obj)
        {
            return obj is PendingSubstitution other && Equals(other);
        }

        public override int GetHashCode()
        {
            return HashCode.Combine(OutgoingPlayerId, IncomingPlayerId);
        }
    }
}
