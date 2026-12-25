using System;

namespace Frontcourt.Core.Choreography
{
    public readonly struct CourtPoint : IEquatable<CourtPoint>
    {
        public double X { get; }
        public double Y { get; }

        public CourtPoint(double x, double y)
        {
            X = x;
            Y = y;
        }

        public CourtPoint Clamp01()
        {
            return new CourtPoint(Clamp(X, 0.0, 1.0), Clamp(Y, 0.0, 1.0));
        }

        public CourtPoint ClampCourtMargin()
        {
            return new CourtPoint(Clamp(X, 0.02, 0.98), Clamp(Y, 0.04, 0.96));
        }

        public bool Equals(CourtPoint other)
        {
            return X.Equals(other.X) && Y.Equals(other.Y);
        }

        public override bool Equals(object? obj)
        {
            return obj is CourtPoint other && Equals(other);
        }

        public override int GetHashCode()
        {
            return HashCode.Combine(X, Y);
        }

        public override string ToString()
        {
            return $"({X:F3}, {Y:F3})";
        }

        public static bool operator ==(CourtPoint left, CourtPoint right)
        {
            return left.Equals(right);
        }

        public static bool operator !=(CourtPoint left, CourtPoint right)
        {
            return !left.Equals(right);
        }

        private static double Clamp(double value, double min, double max)
        {
            if (value < min)
            {
                return min;
            }

            if (value > max)
            {
                return max;
            }

            return value;
        }
    }
}
