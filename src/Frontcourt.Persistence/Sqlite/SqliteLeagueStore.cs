using System;
using System.IO;
using Frontcourt.Core.Persistence;

namespace Frontcourt.Persistence
{
    public sealed class SqliteLeagueStore : ILeagueStore
    {
        public const int CurrentSchemaVersion = 1;

        private readonly IJsonSerializer _serializer;
        private readonly int _supportedSchemaVersion;

        public string BaseDataPath { get; }

        public SqliteLeagueStore(
            string baseDataPath,
            IJsonSerializer? serializer = null,
            int supportedSchemaVersion = CurrentSchemaVersion)
        {
            if (string.IsNullOrWhiteSpace(baseDataPath))
            {
                throw new ArgumentException("Base data path cannot be empty or whitespace.", nameof(baseDataPath));
            }

            if (supportedSchemaVersion < 1)
            {
                throw new ArgumentOutOfRangeException(
                    nameof(supportedSchemaVersion),
                    supportedSchemaVersion,
                    "Supported schema version must be at least 1.");
            }

            BaseDataPath = baseDataPath;
            _serializer = serializer ?? new NewtonsoftJsonSerializer();
            _supportedSchemaVersion = supportedSchemaVersion;
        }

        public ILeagueSession OpenLeague(string leagueId)
        {
            ValidateLeagueId(leagueId);

            var savesDirectory = Path.Combine(BaseDataPath, "saves");
            Directory.CreateDirectory(savesDirectory);

            var databasePath = Path.Combine(savesDirectory, leagueId + ".db");
            return new SqliteLeagueSession(leagueId, databasePath, _serializer, _supportedSchemaVersion);
        }

        private static void ValidateLeagueId(string leagueId)
        {
            if (string.IsNullOrWhiteSpace(leagueId))
            {
                throw new ArgumentException("League ID cannot be empty or whitespace.", nameof(leagueId));
            }

            if (leagueId.Contains("..") ||
                leagueId.IndexOf('/') >= 0 ||
                leagueId.IndexOf('\\') >= 0 ||
                leagueId.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0 ||
                !string.Equals(Path.GetFileName(leagueId), leagueId, StringComparison.Ordinal))
            {
                throw new ArgumentException($"League ID '{leagueId}' contains invalid path characters.", nameof(leagueId));
            }
        }
    }
}
