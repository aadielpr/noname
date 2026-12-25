using System;
using Frontcourt.Core.Random;

namespace Frontcourt.Core.Persistence
{
    public sealed class LeagueRecord : IEquatable<LeagueRecord>
    {
        public string LeagueId { get; }
        public string LeagueName { get; }
        public int SeasonNumber { get; }
        public Xoshiro256PlusPlusState RngState { get; }
        public LeaguePayload Payload { get; }

        public LeagueRecord(
            string leagueId,
            string leagueName,
            int seasonNumber,
            Xoshiro256PlusPlusState rngState,
            LeaguePayload payload)
        {
            if (string.IsNullOrWhiteSpace(leagueId))
            {
                throw new ArgumentException("League ID cannot be empty.", nameof(leagueId));
            }

            if (string.IsNullOrWhiteSpace(leagueName))
            {
                throw new ArgumentException("League name cannot be empty.", nameof(leagueName));
            }

            if (seasonNumber < 1)
            {
                throw new ArgumentOutOfRangeException(nameof(seasonNumber), seasonNumber, "Season number must be at least 1.");
            }

            LeagueId = leagueId;
            LeagueName = leagueName;
            SeasonNumber = seasonNumber;
            RngState = rngState;
            Payload = payload ?? throw new ArgumentNullException(nameof(payload));
        }

        public bool Equals(LeagueRecord? other)
        {
            if (ReferenceEquals(null, other))
            {
                return false;
            }

            if (ReferenceEquals(this, other))
            {
                return true;
            }

            return string.Equals(LeagueId, other.LeagueId, StringComparison.Ordinal) &&
                   string.Equals(LeagueName, other.LeagueName, StringComparison.Ordinal) &&
                   SeasonNumber == other.SeasonNumber &&
                   RngState.Equals(other.RngState) &&
                   Payload.Equals(other.Payload);
        }

        public override bool Equals(object? obj)
        {
            return Equals(obj as LeagueRecord);
        }

        public override int GetHashCode()
        {
            var hash = new HashCode();
            hash.Add(LeagueId, StringComparer.Ordinal);
            hash.Add(LeagueName, StringComparer.Ordinal);
            hash.Add(SeasonNumber);
            hash.Add(RngState);
            hash.Add(Payload);
            return hash.ToHashCode();
        }
    }
}
