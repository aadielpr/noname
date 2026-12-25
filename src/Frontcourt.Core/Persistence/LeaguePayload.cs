using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;

namespace Frontcourt.Core.Persistence
{
    public sealed class LeaguePayload : IEquatable<LeaguePayload>
    {
        public int SchemaVersion { get; }
        public string HomeFranchiseId { get; }
        public string AwayFranchiseId { get; }
        public int QuarterLengthSeconds { get; }
        public int OvertimeLengthSeconds { get; }
        public IReadOnlyList<string> Tags { get; }

        public LeaguePayload(
            int schemaVersion,
            string homeFranchiseId,
            string awayFranchiseId,
            int quarterLengthSeconds,
            int overtimeLengthSeconds,
            IReadOnlyList<string>? tags = null)
        {
            if (schemaVersion < 1)
            {
                throw new ArgumentOutOfRangeException(nameof(schemaVersion), schemaVersion, "Schema version must be at least 1.");
            }

            if (string.IsNullOrWhiteSpace(homeFranchiseId))
            {
                throw new ArgumentException("Home franchise ID cannot be empty.", nameof(homeFranchiseId));
            }

            if (string.IsNullOrWhiteSpace(awayFranchiseId))
            {
                throw new ArgumentException("Away franchise ID cannot be empty.", nameof(awayFranchiseId));
            }

            if (quarterLengthSeconds <= 0)
            {
                throw new ArgumentOutOfRangeException(nameof(quarterLengthSeconds), quarterLengthSeconds, "Quarter length must be positive.");
            }

            if (overtimeLengthSeconds <= 0)
            {
                throw new ArgumentOutOfRangeException(nameof(overtimeLengthSeconds), overtimeLengthSeconds, "Overtime length must be positive.");
            }

            var copiedTags = new List<string>();
            if (tags != null)
            {
                for (var i = 0; i < tags.Count; i++)
                {
                    var tag = tags[i];
                    if (tag == null)
                    {
                        throw new ArgumentException("Tags cannot contain null elements.", nameof(tags));
                    }

                    copiedTags.Add(tag);
                }
            }

            SchemaVersion = schemaVersion;
            HomeFranchiseId = homeFranchiseId;
            AwayFranchiseId = awayFranchiseId;
            QuarterLengthSeconds = quarterLengthSeconds;
            OvertimeLengthSeconds = overtimeLengthSeconds;
            Tags = new ReadOnlyCollection<string>(copiedTags);
        }

        public bool Equals(LeaguePayload? other)
        {
            if (ReferenceEquals(null, other))
            {
                return false;
            }

            if (ReferenceEquals(this, other))
            {
                return true;
            }

            if (SchemaVersion != other.SchemaVersion ||
                !string.Equals(HomeFranchiseId, other.HomeFranchiseId, StringComparison.Ordinal) ||
                !string.Equals(AwayFranchiseId, other.AwayFranchiseId, StringComparison.Ordinal) ||
                QuarterLengthSeconds != other.QuarterLengthSeconds ||
                OvertimeLengthSeconds != other.OvertimeLengthSeconds ||
                Tags.Count != other.Tags.Count)
            {
                return false;
            }

            for (var i = 0; i < Tags.Count; i++)
            {
                if (!string.Equals(Tags[i], other.Tags[i], StringComparison.Ordinal))
                {
                    return false;
                }
            }

            return true;
        }

        public override bool Equals(object? obj)
        {
            return Equals(obj as LeaguePayload);
        }

        public override int GetHashCode()
        {
            var hash = new HashCode();
            hash.Add(SchemaVersion);
            hash.Add(HomeFranchiseId, StringComparer.Ordinal);
            hash.Add(AwayFranchiseId, StringComparer.Ordinal);
            hash.Add(QuarterLengthSeconds);
            hash.Add(OvertimeLengthSeconds);
            for (var i = 0; i < Tags.Count; i++)
            {
                hash.Add(Tags[i], StringComparer.Ordinal);
            }

            return hash.ToHashCode();
        }
    }
}
