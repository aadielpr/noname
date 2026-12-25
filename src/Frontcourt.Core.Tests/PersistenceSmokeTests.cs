using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using Frontcourt.Core.Persistence;
using Frontcourt.Core.Random;
using Frontcourt.Persistence;
using Frontcourt.Persistence.Dtos;
using Newtonsoft.Json.Linq;
using SQLite;
using Xunit;

namespace Frontcourt.Core.Tests
{
    public sealed class PersistenceSmokeTests : IDisposable
    {
        private readonly string _tempBasePath;

        public PersistenceSmokeTests()
        {
            _tempBasePath = Path.Combine(
                Path.GetTempPath(),
                "frontcourt-persistence-tests",
                Guid.NewGuid().ToString("N"));
            Directory.CreateDirectory(_tempBasePath);
        }

        public void Dispose()
        {
            try
            {
                if (Directory.Exists(_tempBasePath))
                {
                    Directory.Delete(_tempBasePath, recursive: true);
                }
            }
            catch (IOException)
            {
                // Best-effort cleanup of temp test directory.
            }
        }

        [Fact]
        public void CoreAssembly_HasZeroSqliteNewtonsoftOrUnityDependencies()
        {
            var referencedNames = typeof(ILeagueStore)
                .Assembly
                .GetReferencedAssemblies()
                .Select(a => a.Name ?? string.Empty)
                .ToList();

            Assert.DoesNotContain(referencedNames, name =>
                name.IndexOf("SQLite", StringComparison.OrdinalIgnoreCase) >= 0 ||
                name.IndexOf("Newtonsoft", StringComparison.OrdinalIgnoreCase) >= 0 ||
                name.IndexOf("Unity", StringComparison.OrdinalIgnoreCase) >= 0);
        }

        [Fact]
        public void NewtonsoftJsonSerializer_RoundTripsFlatPayloadDtoWithExactEquality()
        {
            IJsonSerializer serializer = new NewtonsoftJsonSerializer();
            var dto = new LeaguePayloadDto
            {
                SchemaVersion = 1,
                HomeFranchiseId = "home-001",
                AwayFranchiseId = "away-002",
                QuarterLengthSeconds = 720,
                OvertimeLengthSeconds = 300,
                Tags = new List<string> { "exhibition", "mirror-72", "milestone-0" }
            };

            var json = serializer.Serialize(dto);
            Assert.False(string.IsNullOrWhiteSpace(json));

            var roundTripped = serializer.Deserialize<LeaguePayloadDto>(json);

            Assert.Equal(dto.SchemaVersion, roundTripped.SchemaVersion);
            Assert.Equal(dto.HomeFranchiseId, roundTripped.HomeFranchiseId);
            Assert.Equal(dto.AwayFranchiseId, roundTripped.AwayFranchiseId);
            Assert.Equal(dto.QuarterLengthSeconds, roundTripped.QuarterLengthSeconds);
            Assert.Equal(dto.OvertimeLengthSeconds, roundTripped.OvertimeLengthSeconds);
            Assert.Equal(dto.Tags, roundTripped.Tags);

            Assert.Throws<ArgumentException>(() => serializer.Deserialize<LeaguePayloadDto>(string.Empty));
            Assert.Throws<ArgumentException>(() => serializer.Deserialize<LeaguePayloadDto>("   "));
            Assert.Throws<ArgumentNullException>(() => serializer.Deserialize<LeaguePayloadDto>(null!));
        }

        [Fact]
        public void OpenWriteCloseReopen_SetsUserVersionAndRoundTripsLeagueRecordAndJsonPayload()
        {
            var expected = CreateSampleLeagueRecord("league-smoke-01", "Frontcourt Smoke League", seasonNumber: 1);
            ILeagueStore store = new SqliteLeagueStore(_tempBasePath);

            string databasePath;
            using (var session = store.OpenLeague(expected.LeagueId))
            {
                databasePath = session.DatabasePath;
                Assert.Equal(Path.Combine(_tempBasePath, "saves", expected.LeagueId + ".db"), databasePath);
                Assert.True(File.Exists(databasePath));
                Assert.Equal(1, session.SchemaVersion);

                session.UpsertRecord(expected);
                session.Close();
            }

            using (var reopened = store.OpenLeague(expected.LeagueId))
            {
                Assert.Equal(1, reopened.SchemaVersion);
                var actual = reopened.ReadRecord(expected.LeagueId);
                Assert.NotNull(actual);
                Assert.Equal(expected, actual);
            }

            using var rawConnection = new SQLiteConnection(databasePath, SQLiteOpenFlags.ReadOnly);
            var userVersion = rawConnection.ExecuteScalar<int>("PRAGMA user_version;");
            Assert.Equal(1, userVersion);

            var rawRow = rawConnection.Find<LeagueRecordDto>(expected.LeagueId);
            Assert.NotNull(rawRow);
            var jsonObject = JObject.Parse(rawRow!.PayloadJson);
            Assert.Equal(1, (int)jsonObject["schemaVersion"]!);
            Assert.Equal(expected.Payload.HomeFranchiseId, (string)jsonObject["homeFranchiseId"]!);
            Assert.Equal(expected.Payload.AwayFranchiseId, (string)jsonObject["awayFranchiseId"]!);
            Assert.Equal(expected.Payload.QuarterLengthSeconds, (int)jsonObject["quarterLengthSeconds"]!);
            Assert.Equal(expected.Payload.OvertimeLengthSeconds, (int)jsonObject["overtimeLengthSeconds"]!);
            Assert.Equal(expected.Payload.Tags, jsonObject["tags"]!.Values<string>());
        }

        [Fact]
        public void UpsertRecord_UpdatesExistingRow_AndReadMissingReturnsNull()
        {
            ILeagueStore store = new SqliteLeagueStore(_tempBasePath);
            var initial = CreateSampleLeagueRecord("league-upsert", "Initial Name", seasonNumber: 1);
            var updated = new LeagueRecord(
                "league-upsert",
                "Updated Name",
                2,
                new Xoshiro256PlusPlus(999UL).CaptureState(),
                new LeaguePayload(1, "bos", "lal", 720, 300, new[] { "season-2", "playoffs" }));

            using var session = store.OpenLeague("league-upsert");
            Assert.Null(session.ReadRecord("missing-league"));

            session.UpsertRecord(initial);
            Assert.Equal(initial, session.ReadRecord("league-upsert"));

            session.UpsertRecord(updated);
            Assert.Equal(updated, session.ReadRecord("league-upsert"));
        }

        [Fact]
        public void OpenLeague_WhenDatabaseUserVersionIsNewerThanSupported_ThrowsInvalidOperationException()
        {
            var savesDir = Path.Combine(_tempBasePath, "saves");
            Directory.CreateDirectory(savesDir);
            var dbPath = Path.Combine(savesDir, "future-league.db");

            using (var seedConnection = new SQLiteConnection(dbPath, SQLiteOpenFlags.ReadWrite | SQLiteOpenFlags.Create))
            {
                seedConnection.Execute("PRAGMA user_version = 99;");
            }

            ILeagueStore store = new SqliteLeagueStore(_tempBasePath);
            var ex = Assert.Throws<InvalidOperationException>(() => store.OpenLeague("future-league"));
            Assert.Contains("99", ex.Message);
        }

        [Fact]
        public void StoreAndSession_RejectInvalidBaseDataPathAndPathTraversalLeagueIds()
        {
            Assert.Throws<ArgumentException>(() => new SqliteLeagueStore(string.Empty));
            Assert.Throws<ArgumentException>(() => new SqliteLeagueStore("   "));

            ILeagueStore store = new SqliteLeagueStore(_tempBasePath);
            var invalidIds = new[]
            {
                string.Empty,
                "   ",
                "../escape",
                "..\\escape",
                "nested/league",
                "nested\\league",
                "bad..name",
                ".."
            };

            foreach (var invalidId in invalidIds)
            {
                Assert.Throws<ArgumentException>(() => store.OpenLeague(invalidId));
            }
        }

        [Fact]
        public void Close_RunsWalCheckpointTruncate_LeavesNoUncheckpointedWalFrames_AndDbFileIsSelfContained()
        {
            var expected = CreateSampleLeagueRecord("league-wal-check", "WAL Verification League", seasonNumber: 3);
            ILeagueStore sourceStore = new SqliteLeagueStore(_tempBasePath);

            string sourceDbPath;
            using (var session = sourceStore.OpenLeague(expected.LeagueId))
            {
                sourceDbPath = session.DatabasePath;
                session.UpsertRecord(expected);

                var checkpoint = session.Close();
                Assert.True(
                    checkpoint.HasNoUncheckpointedFrames,
                    $"Expected clean WAL checkpoint, got busy={checkpoint.Busy}, log={checkpoint.LogFrames}, checkpointed={checkpoint.CheckpointedFrames}.");
                Assert.Equal(checkpoint, session.LastCheckpointResult);
            }

            var walPath = sourceDbPath + "-wal";
            if (File.Exists(walPath))
            {
                Assert.Equal(0L, new FileInfo(walPath).Length);
            }

            var copyBasePath = Path.Combine(_tempBasePath, "copied-standalone");
            var copySavesDir = Path.Combine(copyBasePath, "saves");
            Directory.CreateDirectory(copySavesDir);
            File.Copy(sourceDbPath, Path.Combine(copySavesDir, expected.LeagueId + ".db"));

            ILeagueStore copyStore = new SqliteLeagueStore(copyBasePath);
            using var copySession = copyStore.OpenLeague(expected.LeagueId);
            Assert.Equal(1, copySession.SchemaVersion);
            Assert.Equal(expected, copySession.ReadRecord(expected.LeagueId));
        }

        [Fact]
        public void CloseAndDispose_AreIdempotent_AndOperationsAfterCloseThrowObjectDisposedException()
        {
            var record = CreateSampleLeagueRecord("league-closed", "Closed League", seasonNumber: 1);
            ILeagueStore store = new SqliteLeagueStore(_tempBasePath);

            var session = store.OpenLeague(record.LeagueId);
            session.UpsertRecord(record);

            var firstClose = session.Close();
            var secondClose = session.Close();
            session.Dispose();

            Assert.Equal(firstClose, secondClose);
            Assert.Throws<ObjectDisposedException>(() => session.UpsertRecord(record));
            Assert.Throws<ObjectDisposedException>(() => session.ReadRecord(record.LeagueId));
        }

        [Fact]
        public void UpsertRecord_WithMismatchedLeagueId_ThrowsArgumentException()
        {
            var record = CreateSampleLeagueRecord("other-league", "Other", seasonNumber: 1);
            ILeagueStore store = new SqliteLeagueStore(_tempBasePath);

            using var session = store.OpenLeague("open-league");
            Assert.Throws<ArgumentException>(() => session.UpsertRecord(record));
        }

        [Fact]
        public void PersistenceDtos_CarryPreserveAttributeOnTypesConstructorsAndProperties()
        {
            var dtoTypes = new[]
            {
                typeof(LeagueRecordDto),
                typeof(LeaguePayloadDto),
                typeof(WalCheckpointResultDto)
            };

            foreach (var dtoType in dtoTypes)
            {
                Assert.True(
                    HasPreserveAttribute(dtoType),
                    $"DTO type '{dtoType.FullName}' must carry [Preserve].");

                var defaultCtor = dtoType.GetConstructor(Type.EmptyTypes);
                Assert.NotNull(defaultCtor);
                Assert.True(
                    HasPreserveAttribute(defaultCtor!),
                    $"DTO type '{dtoType.FullName}' parameterless constructor must carry [Preserve].");

                var properties = dtoType.GetProperties(BindingFlags.Public | BindingFlags.Instance);
                Assert.NotEmpty(properties);

                foreach (var property in properties)
                {
                    Assert.True(
                        HasPreserveAttribute(property),
                        $"DTO property '{dtoType.FullName}.{property.Name}' must carry [Preserve].");
                }
            }
        }

        private static bool HasPreserveAttribute(MemberInfo member)
        {
            return member.GetCustomAttributes(inherit: false)
                .Any(attr => string.Equals(attr.GetType().Name, "PreserveAttribute", StringComparison.Ordinal));
        }

        private static LeagueRecord CreateSampleLeagueRecord(string leagueId, string leagueName, int seasonNumber)
        {
            var rng = new Xoshiro256PlusPlus(20261225UL);
            rng.NextUInt64();
            var payload = new LeaguePayload(
                schemaVersion: 1,
                homeFranchiseId: "home-crimson",
                awayFranchiseId: "away-royal",
                quarterLengthSeconds: 720,
                overtimeLengthSeconds: 300,
                tags: new[] { "exhibition", "mirror-72", "milestone-0" });

            return new LeagueRecord(leagueId, leagueName, seasonNumber, rng.CaptureState(), payload);
        }
    }
}
