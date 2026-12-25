using System;

namespace Frontcourt.Core.Domain
{
    public sealed class MatchConfig
    {
        public static readonly MatchConfig Default = new MatchConfig(
            regulationPeriods: 4,
            quarterLengthSeconds: 720,
            overtimeLengthSeconds: 300,
            shotClockSeconds: 24,
            offensiveReboundShotClockSeconds: 14,
            foulOutLimit: 6,
            quarterBonusFoulThreshold: 5,
            regulationTimeoutsPerFranchise: 7,
            overtimeTimeoutsPerFranchise: 2);

        public int RegulationPeriods { get; }
        public int QuarterLengthSeconds { get; }
        public int OvertimeLengthSeconds { get; }
        public int ShotClockSeconds { get; }
        public int OffensiveReboundShotClockSeconds { get; }
        public int FoulOutLimit { get; }
        public int QuarterBonusFoulThreshold { get; }
        public int RegulationTimeoutsPerFranchise { get; }
        public int OvertimeTimeoutsPerFranchise { get; }

        public MatchConfig(
            int regulationPeriods,
            int quarterLengthSeconds,
            int overtimeLengthSeconds,
            int shotClockSeconds,
            int offensiveReboundShotClockSeconds,
            int foulOutLimit,
            int quarterBonusFoulThreshold,
            int regulationTimeoutsPerFranchise,
            int overtimeTimeoutsPerFranchise)
        {
            if (regulationPeriods < 1)
            {
                throw new ArgumentOutOfRangeException(nameof(regulationPeriods));
            }

            if (quarterLengthSeconds < 1)
            {
                throw new ArgumentOutOfRangeException(nameof(quarterLengthSeconds));
            }

            if (overtimeLengthSeconds < 1)
            {
                throw new ArgumentOutOfRangeException(nameof(overtimeLengthSeconds));
            }

            if (shotClockSeconds < 1)
            {
                throw new ArgumentOutOfRangeException(nameof(shotClockSeconds));
            }

            if (offensiveReboundShotClockSeconds < 1 || offensiveReboundShotClockSeconds > shotClockSeconds)
            {
                throw new ArgumentOutOfRangeException(nameof(offensiveReboundShotClockSeconds));
            }

            if (foulOutLimit < 1)
            {
                throw new ArgumentOutOfRangeException(nameof(foulOutLimit));
            }

            if (quarterBonusFoulThreshold < 1)
            {
                throw new ArgumentOutOfRangeException(nameof(quarterBonusFoulThreshold));
            }

            if (regulationTimeoutsPerFranchise < 0)
            {
                throw new ArgumentOutOfRangeException(nameof(regulationTimeoutsPerFranchise));
            }

            if (overtimeTimeoutsPerFranchise < 0)
            {
                throw new ArgumentOutOfRangeException(nameof(overtimeTimeoutsPerFranchise));
            }

            RegulationPeriods = regulationPeriods;
            QuarterLengthSeconds = quarterLengthSeconds;
            OvertimeLengthSeconds = overtimeLengthSeconds;
            ShotClockSeconds = shotClockSeconds;
            OffensiveReboundShotClockSeconds = offensiveReboundShotClockSeconds;
            FoulOutLimit = foulOutLimit;
            QuarterBonusFoulThreshold = quarterBonusFoulThreshold;
            RegulationTimeoutsPerFranchise = regulationTimeoutsPerFranchise;
            OvertimeTimeoutsPerFranchise = overtimeTimeoutsPerFranchise;
        }
    }
}
