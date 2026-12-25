using System;

namespace Frontcourt.Core.Persistence
{
    public interface ILeagueSession : IDisposable
    {
        string LeagueId { get; }
        string DatabasePath { get; }
        int SchemaVersion { get; }
        WalCheckpointResult? LastCheckpointResult { get; }

        void UpsertRecord(LeagueRecord record);
        LeagueRecord? ReadRecord(string leagueId);
        WalCheckpointResult Close();
    }
}
