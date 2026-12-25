using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;

namespace Frontcourt.Core.Domain
{
    public sealed class Roster
    {
        public const int MinSize = 12;
        public const int MaxSize = 15;

        private readonly Dictionary<string, Player> _playersById;

        public IReadOnlyList<Player> Players { get; }

        public Roster(IEnumerable<Player> players)
        {
            if (players == null)
            {
                throw new ArgumentNullException(nameof(players));
            }

            var list = new List<Player>(players);
            if (list.Count < MinSize || list.Count > MaxSize)
            {
                throw new ArgumentException($"Roster must contain between {MinSize} and {MaxSize} players (got {list.Count}).", nameof(players));
            }

            var byId = new Dictionary<string, Player>(list.Count, StringComparer.Ordinal);
            foreach (var player in list)
            {
                if (player == null)
                {
                    throw new ArgumentException("Roster cannot contain null players.", nameof(players));
                }

                if (!byId.TryAdd(player.Id, player))
                {
                    throw new ArgumentException($"Duplicate player id '{player.Id}' in Roster.", nameof(players));
                }
            }

            _playersById = byId;
            Players = new ReadOnlyCollection<Player>(list);
        }

        public bool Contains(string playerId)
        {
            return _playersById.ContainsKey(playerId);
        }

        public Player GetPlayer(string playerId)
        {
            if (!_playersById.TryGetValue(playerId, out var player))
            {
                throw new KeyNotFoundException($"Player '{playerId}' is not on this Roster.");
            }

            return player;
        }
    }
}
