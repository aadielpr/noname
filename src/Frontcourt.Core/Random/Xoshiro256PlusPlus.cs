using System;

namespace Frontcourt.Core.Random
{
    public sealed class Xoshiro256PlusPlus
    {
        private const double DoubleScale = 1.0 / (1UL << 53);

        private ulong _s0;
        private ulong _s1;
        private ulong _s2;
        private ulong _s3;

        public Xoshiro256PlusPlus(ulong seed)
        {
            var splitMixState = seed;
            _s0 = NextSplitMix64(ref splitMixState);
            _s1 = NextSplitMix64(ref splitMixState);
            _s2 = NextSplitMix64(ref splitMixState);
            _s3 = NextSplitMix64(ref splitMixState);
        }

        private Xoshiro256PlusPlus(Xoshiro256PlusPlusState state)
        {
            _s0 = state.S0;
            _s1 = state.S1;
            _s2 = state.S2;
            _s3 = state.S3;
        }

        public static Xoshiro256PlusPlus FromState(Xoshiro256PlusPlusState state)
        {
            if (state.IsZero)
            {
                throw new ArgumentException("xoshiro256++ state cannot be all zeroes.", nameof(state));
            }

            return new Xoshiro256PlusPlus(state);
        }

        public Xoshiro256PlusPlusState CaptureState()
        {
            return new Xoshiro256PlusPlusState(_s0, _s1, _s2, _s3);
        }

        public ulong NextUInt64()
        {
            var result = RotateLeft(_s0 + _s3, 23) + _s0;
            var t = _s1 << 17;

            _s2 ^= _s0;
            _s3 ^= _s1;
            _s1 ^= _s2;
            _s0 ^= _s3;

            _s2 ^= t;
            _s3 = RotateLeft(_s3, 45);

            return result;
        }

        public double NextDouble()
        {
            return (NextUInt64() >> 11) * DoubleScale;
        }

        public int NextInt(int maxExclusive)
        {
            if (maxExclusive <= 0)
            {
                throw new ArgumentOutOfRangeException(nameof(maxExclusive), "maxExclusive must be positive.");
            }

            return NextInt(0, maxExclusive);
        }

        public int NextInt(int minInclusive, int maxExclusive)
        {
            if (minInclusive >= maxExclusive)
            {
                throw new ArgumentOutOfRangeException(nameof(maxExclusive), "maxExclusive must be greater than minInclusive.");
            }

            var range = (ulong)((long)maxExclusive - minInclusive);
            var threshold = (0UL - range) % range;

            while (true)
            {
                var r = NextUInt64();
                if (r >= threshold)
                {
                    return (int)(minInclusive + (long)(r % range));
                }
            }
        }

        public bool Chance(double probability)
        {
            if (probability <= 0.0)
            {
                return false;
            }

            if (probability >= 1.0)
            {
                return true;
            }

            return NextDouble() < probability;
        }

        private static ulong RotateLeft(ulong x, int k)
        {
            return (x << k) | (x >> (64 - k));
        }

        private static ulong NextSplitMix64(ref ulong state)
        {
            var z = state += 0x9E3779B97F4A7C15UL;
            z = (z ^ (z >> 30)) * 0xBF58476D1CE4E5B9UL;
            z = (z ^ (z >> 27)) * 0x94D049BB133111EBUL;
            return z ^ (z >> 31);
        }
    }
}
