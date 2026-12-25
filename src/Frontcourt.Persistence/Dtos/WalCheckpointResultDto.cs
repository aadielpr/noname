using SQLite;

namespace Frontcourt.Persistence.Dtos
{
    [Preserve(AllMembers = true)]
    public sealed class WalCheckpointResultDto
    {
        [Preserve]
        public WalCheckpointResultDto()
        {
        }

        [Column("busy")]
        [Preserve]
        public int Busy { get; set; }

        [Column("log")]
        [Preserve]
        public int Log { get; set; }

        [Column("checkpointed")]
        [Preserve]
        public int Checkpointed { get; set; }
    }
}
