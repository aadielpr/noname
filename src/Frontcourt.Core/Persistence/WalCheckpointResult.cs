using System;

namespace Frontcourt.Core.Persistence
{
    public readonly struct WalCheckpointResult : IEquatable<WalCheckpointResult>
    {
        public int Busy { get; }
        public int LogFrames { get; }
        public int CheckpointedFrames { get; }

        public bool HasNoUncheckpointedFrames => Busy == 0 && LogFrames >= 0 && LogFrames == CheckpointedFrames;

        public WalCheckpointResult(int busy, int logFrames, int checkpointedFrames)
        {
            Busy = busy;
            LogFrames = logFrames;
            CheckpointedFrames = checkpointedFrames;
        }

        public bool Equals(WalCheckpointResult other)
        {
            return Busy == other.Busy &&
                   LogFrames == other.LogFrames &&
                   CheckpointedFrames == other.CheckpointedFrames;
        }

        public override bool Equals(object? obj)
        {
            return obj is WalCheckpointResult other && Equals(other);
        }

        public override int GetHashCode()
        {
            return HashCode.Combine(Busy, LogFrames, CheckpointedFrames);
        }

        public static bool operator ==(WalCheckpointResult left, WalCheckpointResult right)
        {
            return left.Equals(right);
        }

        public static bool operator !=(WalCheckpointResult left, WalCheckpointResult right)
        {
            return !left.Equals(right);
        }
    }
}
