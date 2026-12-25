using System;

namespace Frontcourt.Core.Domain
{
    public sealed class Franchise
    {
        public string Id { get; }
        public string Name { get; }
        public string Abbreviation { get; }
        public Roster Roster { get; }
        public Lineup StartingLineup { get; }

        public Franchise(
            string id,
            string name,
            string abbreviation,
            Roster roster,
            Lineup startingLineup)
        {
            if (string.IsNullOrWhiteSpace(id))
            {
                throw new ArgumentException("Franchise id cannot be empty.", nameof(id));
            }

            if (string.IsNullOrWhiteSpace(name))
            {
                throw new ArgumentException("Franchise name cannot be empty.", nameof(name));
            }

            if (string.IsNullOrWhiteSpace(abbreviation))
            {
                throw new ArgumentException("Franchise abbreviation cannot be empty.", nameof(abbreviation));
            }

            Roster = roster ?? throw new ArgumentNullException(nameof(roster));
            StartingLineup = startingLineup ?? throw new ArgumentNullException(nameof(startingLineup));

            foreach (var playerId in StartingLineup.PlayerIds)
            {
                if (!Roster.Contains(playerId))
                {
                    throw new ArgumentException($"Starting Lineup player '{playerId}' is not on Franchise '{id}' Roster.", nameof(startingLineup));
                }
            }

            Id = id;
            Name = name;
            Abbreviation = abbreviation;
        }
    }
}
