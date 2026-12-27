using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using Frontcourt.Core.Domain;
using Frontcourt.Core.Random;

namespace Frontcourt.Core.Simulation
{
    public sealed class MatchSimulator
    {
        // NBA 2024-25 baseline Mirror-72 possession probabilities.
        private const double TurnoverProbability = 0.126;
        private const double LiveBallStealShare = 0.57;
        private const double NonShootingFoulProbability = 0.055;
        private const double ThreePointAttemptShare = 0.422;
        private const double TwoPointShootingFoulProbability = 0.125;
        private const double TwoPointAndOneShare = 0.25;
        private const double ThreePointShootingFoulProbability = 0.020;
        private const double ThreePointAndOneShare = 0.15;
        private const double TwoPointBlockProbability = 0.095;
        private const double ThreePointBlockProbability = 0.010;
        private const double UnblockedTwoPointMakeProbability = 0.603;
        private const double UnblockedThreePointMakeProbability = 0.364;
        private const double FreeThrowMakeProbability = 0.780;
        private const double AssistOnMadeFieldGoalProbability = 0.635;
        private const double FieldGoalOffensiveReboundProbability = 0.252;
        private const double FreeThrowOffensiveReboundProbability = 0.130;

        private readonly MatchConfig _config;
        private readonly Franchise _homeFranchise;
        private readonly Franchise _awayFranchise;
        private readonly ulong _seed;
        private readonly Xoshiro256PlusPlus _rng;
        private readonly FranchiseState _homeState;
        private readonly FranchiseState _awayState;
        private readonly FranchiseSide _openingTipWinner;
        private readonly List<Timeout> _timeouts = new List<Timeout>();

        private int _period;
        private int _clockSecondsRemaining;
        private int _shotClockSecondsRemaining;
        private bool _isComplete;
        private bool _isDeadBall;
        private FranchiseSide _offenseSide;
        private int _possessionCount;
        private Match _currentMatch;

        public Match CurrentMatch => _currentMatch;
        public bool IsDeadBall => _isDeadBall;

        public IReadOnlyList<PendingSubstitution> GetPendingSubstitutions(FranchiseSide side)
        {
            var pending = GetState(side).PendingSubstitutions;
            if (pending.Count == 0)
            {
                return Array.Empty<PendingSubstitution>();
            }

            var snapshot = new List<PendingSubstitution>(pending.Count);
            for (var i = 0; i < pending.Count; i++)
            {
                snapshot.Add(new PendingSubstitution(pending[i].OutgoingId, pending[i].IncomingId));
            }

            return new ReadOnlyCollection<PendingSubstitution>(snapshot);
        }

        public MatchSimulator(
            MatchConfig config,
            Franchise homeFranchise,
            Franchise awayFranchise,
            ulong seed)
        {
            _config = config ?? throw new ArgumentNullException(nameof(config));
            _homeFranchise = homeFranchise ?? throw new ArgumentNullException(nameof(homeFranchise));
            _awayFranchise = awayFranchise ?? throw new ArgumentNullException(nameof(awayFranchise));
            _seed = seed;
            _rng = new Xoshiro256PlusPlus(seed);

            _homeState = new FranchiseState(homeFranchise, TimeoutBudget.Create(config.RegulationTimeoutsPerFranchise));
            _awayState = new FranchiseState(awayFranchise, TimeoutBudget.Create(config.RegulationTimeoutsPerFranchise));

            _period = 1;
            _clockSecondsRemaining = config.QuarterLengthSeconds;
            _shotClockSecondsRemaining = config.ShotClockSeconds;
            _isComplete = false;
            _openingTipWinner = _rng.Chance(0.5) ? FranchiseSide.Home : FranchiseSide.Away;
            _offenseSide = _openingTipWinner;
            _possessionCount = 0;

            _currentMatch = BuildMatchState();
        }

        public CoachCommandResult SubmitCommand(CoachCommand command)
        {
            if (command == null)
            {
                throw new ArgumentNullException(nameof(command));
            }

            if (_isComplete)
            {
                return CoachCommandResult.Reject("Cannot submit a CoachCommand after the Match is complete.");
            }

            switch (command.Type)
            {
                case CoachCommandType.CallTimeout:
                    return HandleCallTimeout(command.Side);
                case CoachCommandType.QueueSubstitution:
                    return HandleQueueSubstitution(command.Side, command.OutgoingPlayerId, command.IncomingPlayerId);
                default:
                    return CoachCommandResult.Reject($"Unsupported CoachCommand type '{command.Type}'.");
            }
        }

        public PossessionResult StepPossession()
        {
            if (_isComplete)
            {
                throw new InvalidOperationException("Cannot step a Match that is already complete.");
            }

            _isComplete = false;
            _possessionCount++;

            var homeLineupBefore = _homeState.Lineup;
            var awayLineupBefore = _awayState.Lineup;

            var offenseSide = _offenseSide;
            var defenseSide = Opposite(offenseSide);
            var offense = GetState(offenseSide);
            var defense = GetState(defenseSide);

            var periodBefore = _period;
            var clockBefore = _clockSecondsRemaining;
            var elapsed = SamplePossessionSeconds(_shotClockSecondsRemaining, _clockSecondsRemaining);
            var clockAfter = clockBefore - elapsed;

            CreditMinutes(_homeState, elapsed);
            CreditMinutes(_awayState, elapsed);

            var resultDraft = ResolvePossession(offenseSide, offense, defenseSide, defense, elapsed, clockAfter);

            var periodEnded = clockAfter == 0;
            var overtimeStarted = false;
            var matchEnded = false;
            var nextPeriod = periodBefore;
            var nextClock = clockAfter;
            var nextShotClock = resultDraft.NextShotClock;
            var nextOffense = resultDraft.NextOffense;

            if (periodEnded)
            {
                if (periodBefore < _config.RegulationPeriods)
                {
                    nextPeriod = periodBefore + 1;
                    nextClock = _config.QuarterLengthSeconds;
                    nextShotClock = _config.ShotClockSeconds;
                    _homeState.PeriodFouls = 0;
                    _awayState.PeriodFouls = 0;
                    nextOffense = StartingSideForPeriod(nextPeriod);
                }
                else if (_homeState.Points != _awayState.Points)
                {
                    matchEnded = true;
                    _isComplete = true;
                    nextClock = 0;
                    nextShotClock = 0;
                }
                else
                {
                    overtimeStarted = true;
                    nextPeriod = periodBefore + 1;
                    nextClock = _config.OvertimeLengthSeconds;
                    nextShotClock = _config.ShotClockSeconds;
                    _homeState.PeriodFouls = 0;
                    _awayState.PeriodFouls = 0;
                    _homeState.Timeouts = _homeState.Timeouts.GrantAdditional(_config.OvertimeTimeoutsPerFranchise);
                    _awayState.Timeouts = _awayState.Timeouts.GrantAdditional(_config.OvertimeTimeoutsPerFranchise);
                    nextOffense = _rng.Chance(0.5) ? FranchiseSide.Home : FranchiseSide.Away;
                }
            }

            var endedOnDeadBall = resultDraft.EndedOnDeadBall || periodEnded;
            _isDeadBall = endedOnDeadBall && !_isComplete;
            if (_isDeadBall)
            {
                FlushPendingSubstitutions(_homeState);
                FlushPendingSubstitutions(_awayState);
            }

            _period = nextPeriod;
            _clockSecondsRemaining = nextClock;
            _shotClockSecondsRemaining = nextShotClock;
            _offenseSide = nextOffense;

            _currentMatch = BuildMatchState();

            var pbp = BuildPlayByPlayText(periodBefore, clockAfter, resultDraft, periodEnded, overtimeStarted, matchEnded);

            return new PossessionResult(
                possessionNumber: _possessionCount,
                periodBefore: periodBefore,
                periodAfter: _period,
                clockSecondsBefore: clockBefore,
                clockSecondsAfter: clockAfter,
                clockElapsedSeconds: elapsed,
                periodEnded: periodEnded,
                overtimeStarted: overtimeStarted,
                matchEnded: matchEnded,
                endedOnDeadBall: endedOnDeadBall,
                offenseSide: offenseSide,
                outcome: resultDraft.Outcome,
                shooterPlayerId: resultDraft.ShooterPlayerId,
                assisterPlayerId: resultDraft.AssisterPlayerId,
                rebounderPlayerId: resultDraft.RebounderPlayerId,
                reboundSide: resultDraft.ReboundSide,
                turnoverPlayerId: resultDraft.TurnoverPlayerId,
                stealerPlayerId: resultDraft.StealerPlayerId,
                blockerPlayerId: resultDraft.BlockerPlayerId,
                foulerPlayerId: resultDraft.FoulerPlayerId,
                fouledPlayerId: resultDraft.FouledPlayerId,
                pointsScored: resultDraft.PointsScored,
                freeThrowsMade: resultDraft.FreeThrowsMade,
                freeThrowsAttempted: resultDraft.FreeThrowsAttempted,
                missedLiveShots: resultDraft.MissedLiveShots,
                offensiveReboundRetainedPossession: resultDraft.OffensiveReboundRetainedPossession,
                foulOutOccurred: resultDraft.FoulOutOccurred,
                fouledOutPlayerId: resultDraft.FouledOutPlayerId,
                replacementPlayerId: resultDraft.ReplacementPlayerId,
                homeScore: _homeState.Points,
                awayScore: _awayState.Points,
                homePeriodFouls: _homeState.PeriodFouls,
                awayPeriodFouls: _awayState.PeriodFouls,
                homeTimeouts: _homeState.Timeouts,
                awayTimeouts: _awayState.Timeouts,
                homeLineupBefore: homeLineupBefore,
                awayLineupBefore: awayLineupBefore,
                homeLineup: _homeState.Lineup,
                awayLineup: _awayState.Lineup,
                playByPlayText: pbp);
        }

        public Match SimulateToEnd()
        {
            while (!_isComplete)
            {
                StepPossession();
            }

            return _currentMatch;
        }

        private CoachCommandResult HandleCallTimeout(FranchiseSide side)
        {
            var state = GetState(side);
            if (state.Timeouts.Remaining <= 0)
            {
                return CoachCommandResult.Reject($"Franchise '{state.Franchise.Abbreviation}' has no remaining Timeouts.");
            }

            state.Timeouts = state.Timeouts.Consume();
            var timeout = new Timeout(side, _period, _clockSecondsRemaining);
            _timeouts.Add(timeout);
            _isDeadBall = true;

            FlushPendingSubstitutions(_homeState);
            FlushPendingSubstitutions(_awayState);

            _currentMatch = BuildMatchState();
            return CoachCommandResult.Accept(timeout, appliedImmediately: true);
        }

        private CoachCommandResult HandleQueueSubstitution(
            FranchiseSide side,
            string? outgoingPlayerId,
            string? incomingPlayerId)
        {
            if (string.IsNullOrWhiteSpace(outgoingPlayerId))
            {
                return CoachCommandResult.Reject("Outgoing player id cannot be empty.");
            }

            if (string.IsNullOrWhiteSpace(incomingPlayerId))
            {
                return CoachCommandResult.Reject("Incoming player id cannot be empty.");
            }

            if (string.Equals(outgoingPlayerId, incomingPlayerId, StringComparison.Ordinal))
            {
                return CoachCommandResult.Reject("Outgoing and incoming players must be different.");
            }

            var state = GetState(side);
            if (!state.Franchise.Roster.Contains(outgoingPlayerId!))
            {
                return CoachCommandResult.Reject($"Outgoing player '{outgoingPlayerId}' is not on Roster '{state.Franchise.Abbreviation}'.");
            }

            if (!state.Franchise.Roster.Contains(incomingPlayerId!))
            {
                return CoachCommandResult.Reject($"Incoming player '{incomingPlayerId}' is not on Roster '{state.Franchise.Abbreviation}'.");
            }

            var incomingStats = state.StatsByPlayerId[incomingPlayerId!];
            if (incomingStats.PersonalFouls >= _config.FoulOutLimit)
            {
                return CoachCommandResult.Reject($"Incoming player '{incomingPlayerId}' has fouled out.");
            }

            for (var i = 0; i < state.PendingSubstitutions.Count; i++)
            {
                var queued = state.PendingSubstitutions[i];
                if (string.Equals(queued.OutgoingId, outgoingPlayerId, StringComparison.Ordinal) ||
                    string.Equals(queued.IncomingId, outgoingPlayerId, StringComparison.Ordinal) ||
                    string.Equals(queued.OutgoingId, incomingPlayerId, StringComparison.Ordinal) ||
                    string.Equals(queued.IncomingId, incomingPlayerId, StringComparison.Ordinal))
                {
                    return CoachCommandResult.Reject($"A pending substitution already involves '{outgoingPlayerId}' or '{incomingPlayerId}'.");
                }
            }

            if (!state.Lineup.Contains(outgoingPlayerId!))
            {
                return CoachCommandResult.Reject($"Outgoing player '{outgoingPlayerId}' is not in the active Lineup.");
            }

            if (state.Lineup.Contains(incomingPlayerId!))
            {
                return CoachCommandResult.Reject($"Incoming player '{incomingPlayerId}' is already in the active Lineup.");
            }

            if (_isDeadBall)
            {
                state.Lineup = state.Lineup.Replace(outgoingPlayerId!, incomingPlayerId!);
                _currentMatch = BuildMatchState();
                return CoachCommandResult.Accept(appliedImmediately: true);
            }

            state.PendingSubstitutions.Add((outgoingPlayerId!, incomingPlayerId!));
            return CoachCommandResult.Accept(appliedImmediately: false);
        }

        private void FlushPendingSubstitutions(FranchiseState state)
        {
            if (state.PendingSubstitutions.Count == 0)
            {
                return;
            }

            for (var i = 0; i < state.PendingSubstitutions.Count; i++)
            {
                var queued = state.PendingSubstitutions[i];
                if (!state.Lineup.Contains(queued.OutgoingId) || state.Lineup.Contains(queued.IncomingId))
                {
                    continue;
                }

                if (state.StatsByPlayerId[queued.IncomingId].PersonalFouls >= _config.FoulOutLimit)
                {
                    continue;
                }

                state.Lineup = state.Lineup.Replace(queued.OutgoingId, queued.IncomingId);
            }

            state.PendingSubstitutions.Clear();
        }

        private PossessionDraft ResolvePossession(
            FranchiseSide offenseSide,
            FranchiseState offense,
            FranchiseSide defenseSide,
            FranchiseState defense,
            int elapsed,
            int clockAfter)
        {
            var draft = new PossessionDraft
            {
                NextOffense = defenseSide,
                NextShotClock = _config.ShotClockSeconds,
                EndedOnDeadBall = false
            };

            var roll = _rng.NextDouble();
            if (roll < TurnoverProbability)
            {
                ResolveTurnover(offense, defense, draft);
                return draft;
            }

            if (roll < TurnoverProbability + NonShootingFoulProbability)
            {
                ResolveNonShootingFoul(offenseSide, offense, defenseSide, defense, elapsed, clockAfter, draft);
                return draft;
            }

            var isThreePointer = _rng.Chance(ThreePointAttemptShare);
            ResolveFieldGoalPossession(offenseSide, offense, defenseSide, defense, isThreePointer, clockAfter, draft);
            return draft;
        }

        private void ResolveTurnover(FranchiseState offense, FranchiseState defense, PossessionDraft draft)
        {
            var handlerId = PickOnCourtPlayer(offense.Lineup);
            var handlerStats = offense.StatsByPlayerId[handlerId];
            handlerStats.Turnovers++;

            draft.Outcome = PossessionOutcome.Turnover;
            draft.TurnoverPlayerId = handlerId;

            if (_rng.Chance(LiveBallStealShare))
            {
                var stealerId = PickOnCourtPlayer(defense.Lineup);
                defense.StatsByPlayerId[stealerId].Steals++;
                draft.StealerPlayerId = stealerId;
                draft.EndedOnDeadBall = false;
                draft.Summary = $"{handlerStats.Player.Name} turns it over (stolen by {defense.StatsByPlayerId[stealerId].Player.Name}).";
            }
            else
            {
                draft.EndedOnDeadBall = true;
                draft.Summary = $"{handlerStats.Player.Name} dead-ball turnover.";
            }
        }

        private void ResolveNonShootingFoul(
            FranchiseSide offenseSide,
            FranchiseState offense,
            FranchiseSide defenseSide,
            FranchiseState defense,
            int elapsed,
            int clockAfter,
            PossessionDraft draft)
        {
            var fouledId = PickOnCourtPlayer(offense.Lineup);
            var foulerId = PickOnCourtPlayer(defense.Lineup);
            var fouledStats = offense.StatsByPlayerId[fouledId];

            draft.FouledPlayerId = fouledId;
            draft.FoulerPlayerId = foulerId;
            draft.EndedOnDeadBall = true;

            var isBonus = defense.PeriodFouls >= _config.QuarterBonusFoulThreshold - 1;
            RecordDefensiveFoul(defense, foulerId, draft);

            if (isBonus)
            {
                draft.Outcome = PossessionOutcome.BonusFoul;
                var made = ShootFreeThrows(fouledStats, 2, out var lastMissed);
                draft.FreeThrowsMade = made;
                draft.FreeThrowsAttempted = 2;
                draft.PointsScored = made;
                offense.Points += made;

                if (lastMissed && clockAfter > 0)
                {
                    ResolveLiveRebound(offenseSide, offense, defenseSide, defense, FreeThrowOffensiveReboundProbability, draft);
                }
                else
                {
                    draft.NextOffense = defenseSide;
                    draft.NextShotClock = _config.ShotClockSeconds;
                }

                draft.Summary = $"{fouledStats.Player.Name} fouled in the bonus, makes {made}/2 FTs.";
            }
            else
            {
                draft.Outcome = PossessionOutcome.NonShootingFoul;
                draft.NextOffense = offenseSide;
                draft.NextShotClock = Math.Max(_config.OffensiveReboundShotClockSeconds, _shotClockSecondsRemaining - elapsed);
                draft.Summary = $"{defense.StatsByPlayerId[foulerId].Player.Name} personal foul on {fouledStats.Player.Name}.";
            }
        }

        private void ResolveFieldGoalPossession(
            FranchiseSide offenseSide,
            FranchiseState offense,
            FranchiseSide defenseSide,
            FranchiseState defense,
            bool isThreePointer,
            int clockAfter,
            PossessionDraft draft)
        {
            var shooterId = PickOnCourtPlayer(offense.Lineup);
            var shooterStats = offense.StatsByPlayerId[shooterId];
            draft.ShooterPlayerId = shooterId;

            var foulProb = isThreePointer ? ThreePointShootingFoulProbability : TwoPointShootingFoulProbability;
            if (_rng.Chance(foulProb))
            {
                ResolveShootingFoul(offenseSide, offense, defenseSide, defense, shooterId, shooterStats, isThreePointer, clockAfter, draft);
                return;
            }

            shooterStats.FieldGoalsAttempted++;
            if (isThreePointer)
            {
                shooterStats.ThreePointersAttempted++;
            }

            var blockProb = isThreePointer ? ThreePointBlockProbability : TwoPointBlockProbability;
            if (_rng.Chance(blockProb))
            {
                var blockerId = PickOnCourtPlayer(defense.Lineup);
                defense.StatsByPlayerId[blockerId].Blocks++;
                draft.BlockerPlayerId = blockerId;
                draft.Outcome = isThreePointer ? PossessionOutcome.MissedThreePoint : PossessionOutcome.MissedTwoPoint;

                if (clockAfter > 0)
                {
                    ResolveLiveRebound(offenseSide, offense, defenseSide, defense, FieldGoalOffensiveReboundProbability, draft);
                }

                var label = isThreePointer ? "3PT" : "2PT";
                draft.Summary = $"{shooterStats.Player.Name} {label} blocked by {defense.StatsByPlayerId[blockerId].Player.Name}.";
                return;
            }

            var makeProb = isThreePointer ? UnblockedThreePointMakeProbability : UnblockedTwoPointMakeProbability;
            if (_rng.Chance(makeProb))
            {
                shooterStats.FieldGoalsMade++;
                if (isThreePointer)
                {
                    shooterStats.ThreePointersMade++;
                }

                var pts = isThreePointer ? 3 : 2;
                offense.Points += pts;
                draft.PointsScored = pts;
                draft.Outcome = isThreePointer ? PossessionOutcome.MadeThreePoint : PossessionOutcome.MadeTwoPoint;
                draft.EndedOnDeadBall = true;

                if (_rng.Chance(AssistOnMadeFieldGoalProbability))
                {
                    var assisterId = PickTeammate(offense.Lineup, shooterId);
                    offense.StatsByPlayerId[assisterId].Assists++;
                    draft.AssisterPlayerId = assisterId;
                    draft.Summary = $"{shooterStats.Player.Name} makes {pts}PT (ast {offense.StatsByPlayerId[assisterId].Player.Name}).";
                }
                else
                {
                    draft.Summary = $"{shooterStats.Player.Name} makes {pts}PT.";
                }
            }
            else
            {
                draft.Outcome = isThreePointer ? PossessionOutcome.MissedThreePoint : PossessionOutcome.MissedTwoPoint;
                if (clockAfter > 0)
                {
                    ResolveLiveRebound(offenseSide, offense, defenseSide, defense, FieldGoalOffensiveReboundProbability, draft);
                }

                draft.Summary = $"{shooterStats.Player.Name} misses {(isThreePointer ? "3PT" : "2PT")}.";
            }
        }

        private void ResolveShootingFoul(
            FranchiseSide offenseSide,
            FranchiseState offense,
            FranchiseSide defenseSide,
            FranchiseState defense,
            string shooterId,
            PlayerAccumulator shooterStats,
            bool isThreePointer,
            int clockAfter,
            PossessionDraft draft)
        {
            var foulerId = PickOnCourtPlayer(defense.Lineup);
            draft.Outcome = PossessionOutcome.ShootingFoul;
            draft.FoulerPlayerId = foulerId;
            draft.FouledPlayerId = shooterId;
            draft.EndedOnDeadBall = true;

            RecordDefensiveFoul(defense, foulerId, draft);

            var andOneChance = isThreePointer ? ThreePointAndOneShare : TwoPointAndOneShare;
            var isAndOne = _rng.Chance(andOneChance);
            var ftAttempts = isAndOne ? 1 : (isThreePointer ? 3 : 2);
            var fieldGoalPoints = 0;

            if (isAndOne)
            {
                shooterStats.FieldGoalsAttempted++;
                shooterStats.FieldGoalsMade++;
                if (isThreePointer)
                {
                    shooterStats.ThreePointersAttempted++;
                    shooterStats.ThreePointersMade++;
                    fieldGoalPoints = 3;
                }
                else
                {
                    fieldGoalPoints = 2;
                }

                if (_rng.Chance(AssistOnMadeFieldGoalProbability))
                {
                    var assisterId = PickTeammate(offense.Lineup, shooterId);
                    offense.StatsByPlayerId[assisterId].Assists++;
                    draft.AssisterPlayerId = assisterId;
                }
            }

            var ftMade = ShootFreeThrows(shooterStats, ftAttempts, out var lastMissed);
            var totalPoints = fieldGoalPoints + ftMade;
            offense.Points += totalPoints;
            draft.PointsScored = totalPoints;
            draft.FreeThrowsMade = ftMade;
            draft.FreeThrowsAttempted = ftAttempts;

            if (lastMissed && clockAfter > 0)
            {
                ResolveLiveRebound(offenseSide, offense, defenseSide, defense, FreeThrowOffensiveReboundProbability, draft);
            }

            draft.Summary = isAndOne
                ? $"{shooterStats.Player.Name} and-one! Makes {fieldGoalPoints}PT + {ftMade}/{ftAttempts} FT."
                : $"{shooterStats.Player.Name} fouled shooting, makes {ftMade}/{ftAttempts} FTs.";
        }

        private int ShootFreeThrows(PlayerAccumulator shooter, int attempts, out bool lastMissed)
        {
            var made = 0;
            lastMissed = false;

            for (var i = 0; i < attempts; i++)
            {
                shooter.FreeThrowsAttempted++;
                if (_rng.Chance(FreeThrowMakeProbability))
                {
                    shooter.FreeThrowsMade++;
                    made++;
                    lastMissed = false;
                }
                else
                {
                    lastMissed = true;
                }
            }

            return made;
        }

        private void ResolveLiveRebound(
            FranchiseSide offenseSide,
            FranchiseState offense,
            FranchiseSide defenseSide,
            FranchiseState defense,
            double offensiveReboundProbability,
            PossessionDraft draft)
        {
            offense.MissedLiveShots++;
            draft.MissedLiveShots++;
            draft.EndedOnDeadBall = false;

            if (_rng.Chance(offensiveReboundProbability))
            {
                var rebounderId = PickOnCourtPlayer(offense.Lineup);
                offense.StatsByPlayerId[rebounderId].OffensiveRebounds++;
                draft.RebounderPlayerId = rebounderId;
                draft.ReboundSide = offenseSide;
                draft.OffensiveReboundRetainedPossession = true;
                draft.NextOffense = offenseSide;
                draft.NextShotClock = _config.OffensiveReboundShotClockSeconds;
            }
            else
            {
                var rebounderId = PickOnCourtPlayer(defense.Lineup);
                defense.StatsByPlayerId[rebounderId].DefensiveRebounds++;
                draft.RebounderPlayerId = rebounderId;
                draft.ReboundSide = defenseSide;
                draft.OffensiveReboundRetainedPossession = false;
                draft.NextOffense = defenseSide;
                draft.NextShotClock = _config.ShotClockSeconds;
            }
        }

        private void RecordDefensiveFoul(FranchiseState defense, string foulerId, PossessionDraft draft)
        {
            var foulerStats = defense.StatsByPlayerId[foulerId];
            foulerStats.PersonalFouls++;
            defense.PeriodFouls++;

            if (foulerStats.PersonalFouls < _config.FoulOutLimit)
            {
                return;
            }

            var replacementId = FindEligibleReplacement(defense, foulerStats.Player.PrimaryPosition);
            defense.Lineup = defense.Lineup.Replace(foulerId, replacementId);
            draft.FoulOutOccurred = true;
            draft.FouledOutPlayerId = foulerId;
            draft.ReplacementPlayerId = replacementId;
        }

        private string FindEligibleReplacement(FranchiseState state, PrimaryPosition preferredPosition)
        {
            string? preferredMatch = null;
            string? fallbackId = null;
            string? queuedFallbackId = null;

            for (var i = 0; i < state.Franchise.Roster.Players.Count; i++)
            {
                var candidate = state.Franchise.Roster.Players[i];
                if (state.Lineup.Contains(candidate.Id))
                {
                    continue;
                }

                var stats = state.StatsByPlayerId[candidate.Id];
                if (stats.PersonalFouls >= _config.FoulOutLimit)
                {
                    continue;
                }

                if (IsQueuedIncoming(state, candidate.Id))
                {
                    if (queuedFallbackId == null)
                    {
                        queuedFallbackId = candidate.Id;
                    }

                    continue;
                }

                if (candidate.PrimaryPosition == preferredPosition && preferredMatch == null)
                {
                    preferredMatch = candidate.Id;
                }

                if (fallbackId == null)
                {
                    fallbackId = candidate.Id;
                }
            }

            if (preferredMatch != null)
            {
                return preferredMatch;
            }

            if (fallbackId != null)
            {
                return fallbackId;
            }

            if (queuedFallbackId != null)
            {
                return queuedFallbackId;
            }

            throw new InvalidOperationException($"Franchise '{state.Franchise.Id}' has no eligible bench players left to replace a fouled-out player.");
        }

        private static bool IsQueuedIncoming(FranchiseState state, string playerId)
        {
            for (var i = 0; i < state.PendingSubstitutions.Count; i++)
            {
                if (string.Equals(state.PendingSubstitutions[i].IncomingId, playerId, StringComparison.Ordinal))
                {
                    return true;
                }
            }

            return false;
        }

        private int SamplePossessionSeconds(int shotClockRemaining, int clockRemaining)
        {
            var maxAllowed = Math.Min(shotClockRemaining, clockRemaining);
            if (maxAllowed <= 4)
            {
                return maxAllowed;
            }

            var minAllowed = Math.Min(maxAllowed, shotClockRemaining <= _config.OffensiveReboundShotClockSeconds ? 3 : 8);
            var targetMax = Math.Min(maxAllowed, shotClockRemaining <= _config.OffensiveReboundShotClockSeconds ? 11 : 20);

            if (minAllowed >= targetMax)
            {
                return maxAllowed;
            }

            return _rng.NextInt(minAllowed, targetMax + 1);
        }

        private string PickOnCourtPlayer(Lineup lineup)
        {
            return lineup.PlayerIds[_rng.NextInt(Lineup.RequiredSize)];
        }

        private string PickTeammate(Lineup lineup, string excludedPlayerId)
        {
            var index = _rng.NextInt(Lineup.RequiredSize - 1);
            var seen = 0;
            for (var i = 0; i < lineup.PlayerIds.Count; i++)
            {
                var id = lineup.PlayerIds[i];
                if (string.Equals(id, excludedPlayerId, StringComparison.Ordinal))
                {
                    continue;
                }

                if (seen == index)
                {
                    return id;
                }

                seen++;
            }

            throw new InvalidOperationException("Could not select an on-court teammate.");
        }

        private FranchiseSide StartingSideForPeriod(int period)
        {
            return period == 1 || period == 4
                ? _openingTipWinner
                : Opposite(_openingTipWinner);
        }

        private static FranchiseSide Opposite(FranchiseSide side)
        {
            return side == FranchiseSide.Home ? FranchiseSide.Away : FranchiseSide.Home;
        }

        private FranchiseState GetState(FranchiseSide side)
        {
            return side == FranchiseSide.Home ? _homeState : _awayState;
        }

        private static void CreditMinutes(FranchiseState state, int seconds)
        {
            for (var i = 0; i < state.Lineup.PlayerIds.Count; i++)
            {
                state.StatsByPlayerId[state.Lineup.PlayerIds[i]].SecondsPlayed += seconds;
            }
        }

        private Match BuildMatchState()
        {
            var periodsPlayed = _period;
            var overtimeCount = Math.Max(0, periodsPlayed - _config.RegulationPeriods);

            var boxScore = new MatchBoxScore(
                _homeState.BuildBoxScore(),
                _awayState.BuildBoxScore(),
                periodsPlayed,
                overtimeCount,
                _homeState.MissedLiveShots,
                _awayState.MissedLiveShots);

            return new Match(
                _config,
                _homeFranchise,
                _awayFranchise,
                _seed,
                _period,
                _clockSecondsRemaining,
                _shotClockSecondsRemaining,
                _isComplete,
                _offenseSide,
                _homeState.Lineup,
                _awayState.Lineup,
                _homeState.PeriodFouls,
                _awayState.PeriodFouls,
                _homeState.Timeouts,
                _awayState.Timeouts,
                boxScore,
                _possessionCount,
                _rng.CaptureState(),
                _timeouts);
        }

        private string BuildPlayByPlayText(
            int periodBefore,
            int clockAfter,
            PossessionDraft draft,
            bool periodEnded,
            bool overtimeStarted,
            bool matchEnded)
        {
            var periodLabel = periodBefore <= _config.RegulationPeriods
                ? $"Q{periodBefore}"
                : $"OT{periodBefore - _config.RegulationPeriods}";
            var minutes = clockAfter / 60;
            var seconds = clockAfter % 60;
            var text = $"[{periodLabel} {minutes:D2}:{seconds:D2}] {draft.Summary}";

            if (draft.FoulOutOccurred && draft.FouledOutPlayerId != null && draft.ReplacementPlayerId != null)
            {
                text += $" FOUL OUT -> sub {draft.ReplacementPlayerId}.";
            }

            if (overtimeStarted)
            {
                text += " End of period, heading to OT.";
            }
            else if (matchEnded)
            {
                text += " Final buzzer.";
            }
            else if (periodEnded)
            {
                text += " End of quarter.";
            }

            return text;
        }

        private sealed class FranchiseState
        {
            public Franchise Franchise { get; }
            public Lineup Lineup { get; set; }
            public TimeoutBudget Timeouts { get; set; }
            public int PeriodFouls { get; set; }
            public int Points { get; set; }
            public int MissedLiveShots { get; set; }
            public Dictionary<string, PlayerAccumulator> StatsByPlayerId { get; }
            public List<(string OutgoingId, string IncomingId)> PendingSubstitutions { get; } = new List<(string OutgoingId, string IncomingId)>();

            public FranchiseState(Franchise franchise, TimeoutBudget timeouts)
            {
                Franchise = franchise;
                Lineup = franchise.StartingLineup;
                Timeouts = timeouts;
                StatsByPlayerId = new Dictionary<string, PlayerAccumulator>(franchise.Roster.Players.Count, StringComparer.Ordinal);

                for (var i = 0; i < franchise.Roster.Players.Count; i++)
                {
                    var player = franchise.Roster.Players[i];
                    StatsByPlayerId.Add(player.Id, new PlayerAccumulator(player));
                }
            }

            public FranchiseBoxScore BuildBoxScore()
            {
                var boxScores = new PlayerBoxScore[Franchise.Roster.Players.Count];
                for (var i = 0; i < Franchise.Roster.Players.Count; i++)
                {
                    boxScores[i] = StatsByPlayerId[Franchise.Roster.Players[i].Id].ToBoxScore();
                }

                return new FranchiseBoxScore(Franchise.Id, Franchise.Name, Franchise.Abbreviation, boxScores);
            }
        }

        private sealed class PlayerAccumulator
        {
            public Player Player { get; }
            public int SecondsPlayed { get; set; }
            public int FieldGoalsMade { get; set; }
            public int FieldGoalsAttempted { get; set; }
            public int ThreePointersMade { get; set; }
            public int ThreePointersAttempted { get; set; }
            public int FreeThrowsMade { get; set; }
            public int FreeThrowsAttempted { get; set; }
            public int OffensiveRebounds { get; set; }
            public int DefensiveRebounds { get; set; }
            public int Assists { get; set; }
            public int Steals { get; set; }
            public int Blocks { get; set; }
            public int Turnovers { get; set; }
            public int PersonalFouls { get; set; }

            public PlayerAccumulator(Player player)
            {
                Player = player;
            }

            public PlayerBoxScore ToBoxScore()
            {
                return new PlayerBoxScore(
                    Player.Id,
                    Player.Name,
                    Player.JerseyNumber,
                    Player.PrimaryPosition,
                    SecondsPlayed,
                    FieldGoalsMade,
                    FieldGoalsAttempted,
                    ThreePointersMade,
                    ThreePointersAttempted,
                    FreeThrowsMade,
                    FreeThrowsAttempted,
                    OffensiveRebounds,
                    DefensiveRebounds,
                    Assists,
                    Steals,
                    Blocks,
                    Turnovers,
                    PersonalFouls);
            }
        }

        private sealed class PossessionDraft
        {
            public FranchiseSide NextOffense { get; set; }
            public int NextShotClock { get; set; }
            public bool EndedOnDeadBall { get; set; }
            public PossessionOutcome Outcome { get; set; }
            public string? ShooterPlayerId { get; set; }
            public string? AssisterPlayerId { get; set; }
            public string? RebounderPlayerId { get; set; }
            public FranchiseSide? ReboundSide { get; set; }
            public string? TurnoverPlayerId { get; set; }
            public string? StealerPlayerId { get; set; }
            public string? BlockerPlayerId { get; set; }
            public string? FoulerPlayerId { get; set; }
            public string? FouledPlayerId { get; set; }
            public int PointsScored { get; set; }
            public int FreeThrowsMade { get; set; }
            public int FreeThrowsAttempted { get; set; }
            public int MissedLiveShots { get; set; }
            public bool OffensiveReboundRetainedPossession { get; set; }
            public bool FoulOutOccurred { get; set; }
            public string? FouledOutPlayerId { get; set; }
            public string? ReplacementPlayerId { get; set; }
            public string Summary { get; set; } = string.Empty;
        }
    }
}
