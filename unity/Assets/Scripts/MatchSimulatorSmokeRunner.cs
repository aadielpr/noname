using System;
using System.IO;
using Frontcourt.Core.Domain;
using Frontcourt.Core.Persistence;
using Frontcourt.Core.Simulation;
using Frontcourt.Persistence;
using UnityEngine;

namespace Frontcourt.Unity
{
    public sealed class MatchSimulatorSmokeRunner : MonoBehaviour
    {
        private const string SmokeLeagueId = "smoke-league";

        [SerializeField] private ulong seed = 20260001UL;
        [SerializeField] private bool runPersistenceSmokeCheck = true;

        public bool HasRun { get; private set; }
        public Match? LastMatch { get; private set; }
        public bool LastPersistenceCheckPassed { get; private set; }

        private void Start()
        {
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var simulator = new MatchSimulator(MatchConfig.Default, home, away, seed);
            var match = simulator.SimulateToEnd();

            if (!match.IsComplete)
            {
                throw new InvalidOperationException("Smoke Match did not reach completion.");
            }

            LastMatch = match;
            HasRun = true;

            Debug.Log(
                $"[Frontcourt Smoke] Match complete (seed={seed}): " +
                $"{match.HomeFranchise.Abbreviation} {match.BoxScore.Home.Points} - " +
                $"{match.BoxScore.Away.Points} {match.AwayFranchise.Abbreviation} " +
                $"(Period {match.Period}, Possessions={match.PossessionCount})");

            if (runPersistenceSmokeCheck)
            {
                RunPersistenceSmokeCheck(match);
            }
        }

        private void RunPersistenceSmokeCheck(Match match)
        {
            var tempRoot = Path.Combine(
                Application.temporaryCachePath,
                "frontcourt-smoke-" + Guid.NewGuid().ToString("N"));

            try
            {
                var store = new SqliteLeagueStore(tempRoot);
                var payload = new LeaguePayload(
                    schemaVersion: SqliteLeagueStore.CurrentSchemaVersion,
                    homeFranchiseId: match.HomeFranchise.Id,
                    awayFranchiseId: match.AwayFranchise.Id,
                    quarterLengthSeconds: match.Config.QuarterLengthSeconds,
                    overtimeLengthSeconds: match.Config.OvertimeLengthSeconds,
                    tags: new[] { "smoke", "unity6" });

                var expected = new LeagueRecord(
                    leagueId: SmokeLeagueId,
                    leagueName: "Frontcourt Smoke League",
                    seasonNumber: 1,
                    rngState: match.RngState,
                    payload: payload);

                using var session = store.OpenLeague(SmokeLeagueId);
                session.UpsertRecord(expected);
                var actual = session.ReadRecord(SmokeLeagueId);
                if (actual == null || !expected.Equals(actual))
                {
                    throw new InvalidOperationException("Persistence smoke round-trip record mismatch.");
                }

                var schemaVersion = session.SchemaVersion;
                var checkpoint = session.Close();
                if (checkpoint.Busy != 0)
                {
                    throw new InvalidOperationException(
                        $"SQLite WAL checkpoint reported busy={checkpoint.Busy}.");
                }

                LastPersistenceCheckPassed = true;
                Debug.Log(
                    $"[Frontcourt Smoke] Persistence round-trip OK " +
                    $"(schemaVersion={schemaVersion}, checkpointBusy={checkpoint.Busy})");
            }
            finally
            {
                if (Directory.Exists(tempRoot))
                {
                    Directory.Delete(tempRoot, recursive: true);
                }
            }
        }
    }
}
