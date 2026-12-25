using SQLite;

namespace Frontcourt.Persistence.Dtos
{
    [Table("league_meta")]
    [Preserve(AllMembers = true)]
    public sealed class LeagueRecordDto
    {
        [Preserve]
        public LeagueRecordDto()
        {
        }

        [PrimaryKey]
        [Column("league_id")]
        [Preserve]
        public string LeagueId { get; set; } = string.Empty;

        [Column("name")]
        [NotNull]
        [Preserve]
        public string LeagueName { get; set; } = string.Empty;

        [Column("season_number")]
        [Preserve]
        public int SeasonNumber { get; set; }

        [Column("rng_state_hex")]
        [NotNull]
        [Preserve]
        public string RngStateHex { get; set; } = string.Empty;

        [Column("payload_json")]
        [NotNull]
        [Preserve]
        public string PayloadJson { get; set; } = string.Empty;
    }
}
