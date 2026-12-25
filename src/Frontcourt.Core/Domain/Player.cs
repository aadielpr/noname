using System;

namespace Frontcourt.Core.Domain
{
    public sealed class Player
    {
        public string Id { get; }
        public string Name { get; }
        public int JerseyNumber { get; }
        public PrimaryPosition PrimaryPosition { get; }
        public PlayerAttributes Attributes { get; }

        public Player(
            string id,
            string name,
            int jerseyNumber,
            PrimaryPosition primaryPosition,
            PlayerAttributes attributes)
        {
            if (string.IsNullOrWhiteSpace(id))
            {
                throw new ArgumentException("Player id cannot be empty.", nameof(id));
            }

            if (string.IsNullOrWhiteSpace(name))
            {
                throw new ArgumentException("Player name cannot be empty.", nameof(name));
            }

            if (jerseyNumber < 0 || jerseyNumber > 99)
            {
                throw new ArgumentOutOfRangeException(nameof(jerseyNumber), jerseyNumber, "Jersey number must be between 0 and 99.");
            }

            Id = id;
            Name = name;
            JerseyNumber = jerseyNumber;
            PrimaryPosition = primaryPosition;
            Attributes = attributes ?? throw new ArgumentNullException(nameof(attributes));
        }
    }
}
