using System;
using System.Globalization;

namespace Frontcourt.Core.Random
{
    [Serializable]
    public readonly struct Xoshiro256PlusPlusState : IEquatable<Xoshiro256PlusPlusState>
    {
        public ulong S0 { get; }
        public ulong S1 { get; }
        public ulong S2 { get; }
        public ulong S3 { get; }

        public Xoshiro256PlusPlusState(ulong s0, ulong s1, ulong s2, ulong s3)
        {
            S0 = s0;
            S1 = s1;
            S2 = s2;
            S3 = s3;
        }

        public bool IsZero => (S0 | S1 | S2 | S3) == 0UL;

        public bool Equals(Xoshiro256PlusPlusState other)
        {
            return S0 == other.S0 && S1 == other.S1 && S2 == other.S2 && S3 == other.S3;
        }

        public override bool Equals(object? obj)
        {
            return obj is Xoshiro256PlusPlusState other && Equals(other);
        }

        public override int GetHashCode()
        {
            return HashCode.Combine(S0, S1, S2, S3);
        }

        public override string ToString()
        {
            return $"{S0:X16}-{S1:X16}-{S2:X16}-{S3:X16}";
        }

        public static Xoshiro256PlusPlusState Parse(string serialized)
        {
            if (string.IsNullOrWhiteSpace(serialized))
            {
                throw new ArgumentException("Serialized xoshiro256++ state cannot be empty.", nameof(serialized));
            }

            var parts = serialized.Split('-');
            if (parts.Length != 4)
            {
                throw new FormatException($"Expected 4 hex segments separated by '-', got {parts.Length}.");
            }

            return new Xoshiro256PlusPlusState(
                ulong.Parse(parts[0], NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture),
                ulong.Parse(parts[1], NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture),
                ulong.Parse(parts[2], NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture),
                ulong.Parse(parts[3], NumberStyles.AllowHexSpecifier, CultureInfo.InvariantCulture));
        }

        public static bool operator ==(Xoshiro256PlusPlusState left, Xoshiro256PlusPlusState right)
        {
            return left.Equals(right);
        }

        public static bool operator !=(Xoshiro256PlusPlusState left, Xoshiro256PlusPlusState right)
        {
            return !left.Equals(right);
        }
    }
}
