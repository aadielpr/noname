using System;
using Frontcourt.Core.Random;
using Xunit;

namespace Frontcourt.Core.Tests
{
    public sealed class Xoshiro256PlusPlusTests
    {
        [Fact]
        public void SameSeed_ProducesIdenticalSequences()
        {
            var rngA = new Xoshiro256PlusPlus(123456789UL);
            var rngB = new Xoshiro256PlusPlus(123456789UL);

            for (var i = 0; i < 64; i++)
            {
                Assert.Equal(rngA.NextUInt64(), rngB.NextUInt64());
                Assert.Equal(rngA.NextDouble(), rngB.NextDouble());
                Assert.Equal(rngA.NextInt(10, 50), rngB.NextInt(10, 50));
            }

            Assert.Equal(rngA.CaptureState(), rngB.CaptureState());
        }

        [Fact]
        public void DifferentSeeds_ProduceDifferentSequences()
        {
            var rngA = new Xoshiro256PlusPlus(1UL);
            var rngB = new Xoshiro256PlusPlus(2UL);

            var anyDifference = false;
            for (var i = 0; i < 16; i++)
            {
                if (rngA.NextUInt64() != rngB.NextUInt64())
                {
                    anyDifference = true;
                    break;
                }
            }

            Assert.True(anyDifference);
        }

        [Fact]
        public void CaptureAndRestoreState_ReplaysExactSubsequentStream()
        {
            var original = new Xoshiro256PlusPlus(42UL);
            for (var i = 0; i < 25; i++)
            {
                original.NextUInt64();
            }

            var savedState = original.CaptureState();
            var parsedState = Xoshiro256PlusPlusState.Parse(savedState.ToString());
            var restored = Xoshiro256PlusPlus.FromState(parsedState);

            Assert.Equal(savedState, parsedState);

            for (var i = 0; i < 100; i++)
            {
                Assert.Equal(original.NextUInt64(), restored.NextUInt64());
            }

            Assert.Equal(original.CaptureState(), restored.CaptureState());
        }

        [Fact]
        public void FromState_RejectsAllZeroState()
        {
            var zero = new Xoshiro256PlusPlusState(0UL, 0UL, 0UL, 0UL);
            Assert.Throws<ArgumentException>(() => Xoshiro256PlusPlus.FromState(zero));
        }

        [Fact]
        public void NextDoubleAndNextInt_StayWithinExpectedBounds()
        {
            var rng = new Xoshiro256PlusPlus(9999UL);

            for (var i = 0; i < 1000; i++)
            {
                var d = rng.NextDouble();
                Assert.InRange(d, 0.0, 1.0);
                Assert.True(d < 1.0);

                var n = rng.NextInt(-5, 7);
                Assert.InRange(n, -5, 6);

                var m = rng.NextInt(10);
                Assert.InRange(m, 0, 9);
            }
        }
    }
}
