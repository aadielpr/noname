using System;

namespace Frontcourt.Core.Domain
{
    public sealed class PlayerAttributes
    {
        public const int MinRating = 1;
        public const int MaxRating = 99;
        public const int NeutralRating = 72;

        public static readonly PlayerAttributes NeutralMirror72 = new PlayerAttributes(
            NeutralRating,
            NeutralRating,
            NeutralRating,
            NeutralRating,
            NeutralRating,
            NeutralRating);

        public int TwoPointShooting { get; }
        public int ThreePointShooting { get; }
        public int FreeThrowShooting { get; }
        public int Playmaking { get; }
        public int Rebounding { get; }
        public int Defense { get; }

        public PlayerAttributes(
            int twoPointShooting = NeutralRating,
            int threePointShooting = NeutralRating,
            int freeThrowShooting = NeutralRating,
            int playmaking = NeutralRating,
            int rebounding = NeutralRating,
            int defense = NeutralRating)
        {
            TwoPointShooting = Validate(twoPointShooting, nameof(twoPointShooting));
            ThreePointShooting = Validate(threePointShooting, nameof(threePointShooting));
            FreeThrowShooting = Validate(freeThrowShooting, nameof(freeThrowShooting));
            Playmaking = Validate(playmaking, nameof(playmaking));
            Rebounding = Validate(rebounding, nameof(rebounding));
            Defense = Validate(defense, nameof(defense));
        }

        private static int Validate(int value, string paramName)
        {
            if (value < MinRating || value > MaxRating)
            {
                throw new ArgumentOutOfRangeException(paramName, value, $"Attribute rating must be between {MinRating} and {MaxRating}.");
            }

            return value;
        }
    }
}
