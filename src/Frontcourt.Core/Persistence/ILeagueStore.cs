namespace Frontcourt.Core.Persistence
{
    public interface ILeagueStore
    {
        string BaseDataPath { get; }
        ILeagueSession OpenLeague(string leagueId);
    }
}
