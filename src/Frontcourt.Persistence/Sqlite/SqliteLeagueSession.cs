using System;
using System.Collections.Generic;
using System.Globalization;
using Frontcourt.Core.Persistence;
using Frontcourt.Core.Random;
using Frontcourt.Persistence.Dtos;
using SQLite;

namespace Frontcourt.Persistence
{
    public sealed class SqliteLeagueSession : ILeagueSession
    {
        private readonly SQLiteConnection _connection;
        private readonly IJsonSerializer _serializer;
        private bool _isClosed;

        public string LeagueId { get; }
        public string DatabasePath { get; }
        public int SchemaVersion { get; }
        public WalCheckpointResult? LastCheckpointResult { get; private set; }

        public SqliteLeagueSession(
            string leagueId,
            string databasePath,
            IJsonSerializer serializer,
            int supportedSchemaVersion = SqliteLeagueStore.CurrentSchemaVersion)
        {
            if (string.IsNullOrWhiteSpace(leagueId))
            {
                throw new ArgumentException("League ID cannot be empty or whitespace.", nameof(leagueId));
            }

            if (string.IsNullOrWhiteSpace(databasePath))
            {
                throw new ArgumentException("Database path cannot be empty or whitespace.", nameof(databasePath));
            }

            if (supportedSchemaVersion < 1)
            {
                throw new ArgumentOutOfRangeException(
                    nameof(supportedSchemaVersion),
                    supportedSchemaVersion,
                    "Supported schema version must be at least 1.");
            }

            LeagueId = leagueId;
            DatabasePath = databasePath;
            _serializer = serializer ?? throw new ArgumentNullException(nameof(serializer));

            var connection = new SQLiteConnection(
                databasePath,
                SQLiteOpenFlags.ReadWrite | SQLiteOpenFlags.Create | SQLiteOpenFlags.FullMutex);

            try
            {
                var currentVersion = connection.ExecuteScalar<int>("PRAGMA user_version;");
                if (currentVersion > supportedSchemaVersion)
                {
                    throw new InvalidOperationException(
                        $"Database '{databasePath}' has schema version {currentVersion}, which is newer than supported version {supportedSchemaVersion}.");
                }

                connection.ExecuteScalar<string>("PRAGMA journal_mode = WAL;");
                connection.CreateTable<LeagueRecordDto>();

                if (currentVersion < supportedSchemaVersion)
                {
                    var targetVersion = supportedSchemaVersion.ToString(CultureInfo.InvariantCulture);
                    connection.Execute($"PRAGMA user_version = {targetVersion};");
                }

                SchemaVersion = connection.ExecuteScalar<int>("PRAGMA user_version;");
                _connection = connection;
            }
            catch
            {
                connection.Close();
                connection.Dispose();
                throw;
            }
        }

        public void UpsertRecord(LeagueRecord record)
        {
            ThrowIfClosed();

            if (record == null)
            {
                throw new ArgumentNullException(nameof(record));
            }

            if (!string.Equals(record.LeagueId, LeagueId, StringComparison.Ordinal))
            {
                throw new ArgumentException(
                    $"Record league ID '{record.LeagueId}' does not match open session league ID '{LeagueId}'.",
                    nameof(record));
            }

            var payloadDto = new LeaguePayloadDto
            {
                SchemaVersion = record.Payload.SchemaVersion,
                HomeFranchiseId = record.Payload.HomeFranchiseId,
                AwayFranchiseId = record.Payload.AwayFranchiseId,
                QuarterLengthSeconds = record.Payload.QuarterLengthSeconds,
                OvertimeLengthSeconds = record.Payload.OvertimeLengthSeconds,
                Tags = new List<string>(record.Payload.Tags)
            };

            var dto = new LeagueRecordDto
            {
                LeagueId = record.LeagueId,
                LeagueName = record.LeagueName,
                SeasonNumber = record.SeasonNumber,
                RngStateHex = record.RngState.ToString(),
                PayloadJson = _serializer.Serialize(payloadDto)
            };

            _connection.InsertOrReplace(dto);
        }

        public LeagueRecord? ReadRecord(string leagueId)
        {
            ThrowIfClosed();

            if (string.IsNullOrWhiteSpace(leagueId))
            {
                throw new ArgumentException("League ID cannot be empty or whitespace.", nameof(leagueId));
            }

            var dto = _connection.Find<LeagueRecordDto>(leagueId);
            if (dto == null)
            {
                return null;
            }

            var payloadDto = _serializer.Deserialize<LeaguePayloadDto>(dto.PayloadJson);
            var payload = new LeaguePayload(
                payloadDto.SchemaVersion,
                payloadDto.HomeFranchiseId,
                payloadDto.AwayFranchiseId,
                payloadDto.QuarterLengthSeconds,
                payloadDto.OvertimeLengthSeconds,
                payloadDto.Tags);

            return new LeagueRecord(
                dto.LeagueId,
                dto.LeagueName,
                dto.SeasonNumber,
                Xoshiro256PlusPlusState.Parse(dto.RngStateHex),
                payload);
        }

        public WalCheckpointResult Close()
        {
            if (_isClosed)
            {
                return LastCheckpointResult ?? default;
            }

            try
            {
                var rows = _connection.Query<WalCheckpointResultDto>("PRAGMA wal_checkpoint(TRUNCATE);");
                if (rows.Count == 0)
                {
                    throw new InvalidOperationException("PRAGMA wal_checkpoint(TRUNCATE) returned no status row.");
                }

                var row = rows[0];
                LastCheckpointResult = new WalCheckpointResult(row.Busy, row.Log, row.Checkpointed);
                return LastCheckpointResult.Value;
            }
            finally
            {
                _isClosed = true;
                _connection.Close();
                _connection.Dispose();
            }
        }

        public void Dispose()
        {
            Close();
        }

        private void ThrowIfClosed()
        {
            if (_isClosed)
            {
                throw new ObjectDisposedException(nameof(SqliteLeagueSession));
            }
        }
    }
}
