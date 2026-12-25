using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;

namespace Frontcourt.Core.Domain
{
    public sealed class Lineup
    {
        public const int RequiredSize = 5;

        public IReadOnlyList<string> PlayerIds { get; }

        public Lineup(IEnumerable<string> playerIds)
        {
            if (playerIds == null)
            {
                throw new ArgumentNullException(nameof(playerIds));
            }

            var list = new List<string>(playerIds);
            if (list.Count != RequiredSize)
            {
                throw new ArgumentException($"Lineup must contain exactly {RequiredSize} players (got {list.Count}).", nameof(playerIds));
            }

            var seen = new HashSet<string>(StringComparer.Ordinal);
            foreach (var id in list)
            {
                if (string.IsNullOrWhiteSpace(id))
                {
                    throw new ArgumentException("Lineup cannot contain empty player ids.", nameof(playerIds));
                }

                if (!seen.Add(id))
                {
                    throw new ArgumentException($"Duplicate player id '{id}' in Lineup.", nameof(playerIds));
                }
            }

            PlayerIds = new ReadOnlyCollection<string>(list);
        }

        public bool Contains(string playerId)
        {
            for (var i = 0; i < PlayerIds.Count; i++)
            {
                if (string.Equals(PlayerIds[i], playerId, StringComparison.Ordinal))
                {
                    return true;
                }
            }

            return false;
        }

        public Lineup Replace(string outgoingPlayerId, string incomingPlayerId)
        {
            if (string.IsNullOrWhiteSpace(incomingPlayerId))
            {
                throw new ArgumentException("Incoming player id cannot be empty.", nameof(incomingPlayerId));
            }

            var updated = new string[PlayerIds.Count];
            var foundIndex = -1;

            for (var i = 0; i < PlayerIds.Count; i++)
            {
                var current = PlayerIds[i];
                if (string.Equals(current, outgoingPlayerId, StringComparison.Ordinal))
                {
                    foundIndex = i;
                    updated[i] = incomingPlayerId;
                }
                else
                {
                    if (string.Equals(current, incomingPlayerId, StringComparison.Ordinal))
                    {
                        throw new InvalidOperationException($"Incoming player '{incomingPlayerId}' is already in the Lineup.");
                    }

                    updated[i] = current;
                }
            }

            if (foundIndex < 0)
            {
                throw new InvalidOperationException($"Outgoing player '{outgoingPlayerId}' is not in the Lineup.");
            }

            return new Lineup(updated);
        }
    }
}
