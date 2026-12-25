using System.Collections.Generic;
using Newtonsoft.Json;

namespace Frontcourt.Persistence.Dtos
{
    [Preserve(AllMembers = true)]
    public sealed class LeaguePayloadDto
    {
        [Preserve]
        public LeaguePayloadDto()
        {
        }

        [JsonProperty("schemaVersion")]
        [Preserve]
        public int SchemaVersion { get; set; }

        [JsonProperty("homeFranchiseId")]
        [Preserve]
        public string HomeFranchiseId { get; set; } = string.Empty;

        [JsonProperty("awayFranchiseId")]
        [Preserve]
        public string AwayFranchiseId { get; set; } = string.Empty;

        [JsonProperty("quarterLengthSeconds")]
        [Preserve]
        public int QuarterLengthSeconds { get; set; }

        [JsonProperty("overtimeLengthSeconds")]
        [Preserve]
        public int OvertimeLengthSeconds { get; set; }

        [JsonProperty("tags")]
        [Preserve]
        public List<string> Tags { get; set; } = new List<string>();
    }
}
