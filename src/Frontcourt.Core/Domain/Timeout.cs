using System;

namespace Frontcourt.Core.Domain
{
    public sealed class Timeout
    {
        public FranchiseSide Side { get; }
        public int Period { get; }
        public int ClockSecondsRemaining { get; }

        public Timeout(FranchiseSide side, int period, int clockSecondsRemaining)
        {
            if (period < 1)
            {
                throw new ArgumentOutOfRangeException(nameof(period), "Period must be at least 1.");
            }

            if (clockSecondsRemaining < 0)
            {
                throw new ArgumentOutOfRangeException(nameof(clockSecondsRemaining), "Clock seconds cannot be negative.");
            }

            Side = side;
            Period = period;
            ClockSecondsRemaining = clockSecondsRemaining;
        }
    }

    public readonly struct TimeoutBudget : IEquatable<TimeoutBudget>
    {
        public int Remaining { get; }
        public int Used { get; }
        public int TotalGranted { get; }

        private TimeoutBudget(int remaining, int used, int totalGranted)
        {
            Remaining = remaining;
            Used = used;
            TotalGranted = totalGranted;
        }

        public static TimeoutBudget Create(int initial)
        {
            if (initial < 0)
            {
                throw new ArgumentOutOfRangeException(nameof(initial), "Initial timeout count cannot be negative.");
            }

            return new TimeoutBudget(initial, 0, initial);
        }

        public TimeoutBudget GrantAdditional(int count)
        {
            if (count < 0)
            {
                throw new ArgumentOutOfRangeException(nameof(count), "Additional timeout count cannot be negative.");
            }

            return new TimeoutBudget(Remaining + count, Used, TotalGranted + count);
        }

        public TimeoutBudget Consume()
        {
            if (Remaining <= 0)
            {
                throw new InvalidOperationException("No remaining Timeouts available.");
            }

            return new TimeoutBudget(Remaining - 1, Used + 1, TotalGranted);
        }

        public bool Equals(TimeoutBudget other)
        {
            return Remaining == other.Remaining && Used == other.Used && TotalGranted == other.TotalGranted;
        }

        public override bool Equals(object? obj)
        {
            return obj is TimeoutBudget other && Equals(other);
        }

        public override int GetHashCode()
        {
            return HashCode.Combine(Remaining, Used, TotalGranted);
        }
    }
}
