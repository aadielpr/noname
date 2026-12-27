using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using Frontcourt.Core.Domain;
using Frontcourt.Core.Simulation;

namespace Frontcourt.Core.Choreography
{
    public sealed class LiveScorebugState
    {
        public int Period { get; }
        public int RegulationPeriods { get; }
        public int ClockSecondsRemaining { get; }
        public int ShotClockSecondsRemaining { get; }
        public int HomeScore { get; }
        public int AwayScore { get; }
        public int HomePeriodFouls { get; }
        public int AwayPeriodFouls { get; }
        public int QuarterBonusFoulThreshold { get; }
        public TimeoutBudget HomeTimeouts { get; }
        public TimeoutBudget AwayTimeouts { get; }
        public FranchiseSide OffenseSide { get; }
        public bool IsComplete { get; }

        public string PeriodLabel => Period <= RegulationPeriods
            ? $"Q{Period}"
            : (Period - RegulationPeriods == 1 ? "OT" : $"{Period - RegulationPeriods}OT");

        public string ClockText => $"{ClockSecondsRemaining / 60}:{ClockSecondsRemaining % 60:D2}";
        public string ShotClockText => $":{ShotClockSecondsRemaining:D2}";
        public bool HomeInBonus => AwayPeriodFouls >= QuarterBonusFoulThreshold - 1;
        public bool AwayInBonus => HomePeriodFouls >= QuarterBonusFoulThreshold - 1;

        public LiveScorebugState(
            int period,
            int regulationPeriods,
            int clockSecondsRemaining,
            int shotClockSecondsRemaining,
            int homeScore,
            int awayScore,
            int homePeriodFouls,
            int awayPeriodFouls,
            int quarterBonusFoulThreshold,
            TimeoutBudget homeTimeouts,
            TimeoutBudget awayTimeouts,
            FranchiseSide offenseSide,
            bool isComplete)
        {
            Period = period;
            RegulationPeriods = regulationPeriods;
            ClockSecondsRemaining = Math.Max(0, clockSecondsRemaining);
            ShotClockSecondsRemaining = Math.Min(ClockSecondsRemaining, Math.Max(0, shotClockSecondsRemaining));
            HomeScore = homeScore;
            AwayScore = awayScore;
            HomePeriodFouls = homePeriodFouls;
            AwayPeriodFouls = awayPeriodFouls;
            QuarterBonusFoulThreshold = quarterBonusFoulThreshold;
            HomeTimeouts = homeTimeouts;
            AwayTimeouts = awayTimeouts;
            OffenseSide = offenseSide;
            IsComplete = isComplete;
        }

        public LiveScorebugState WithClocks(int clockSecondsRemaining, int shotClockSecondsRemaining)
        {
            return new LiveScorebugState(
                Period,
                RegulationPeriods,
                clockSecondsRemaining,
                shotClockSecondsRemaining,
                HomeScore,
                AwayScore,
                HomePeriodFouls,
                AwayPeriodFouls,
                QuarterBonusFoulThreshold,
                HomeTimeouts,
                AwayTimeouts,
                OffenseSide,
                IsComplete);
        }
    }

    public sealed class PlayByPlayEntry
    {
        public int PossessionNumber { get; }
        public FranchiseSide OffenseSide { get; }
        public string Text { get; }
        public int HomeScore { get; }
        public int AwayScore { get; }
        public int PointsScored { get; }
        public string ScoreText { get; }

        public PlayByPlayEntry(
            int possessionNumber,
            FranchiseSide offenseSide,
            string text,
            int homeScore,
            int awayScore,
            int pointsScored,
            string scoreText)
        {
            PossessionNumber = possessionNumber;
            OffenseSide = offenseSide;
            Text = text ?? throw new ArgumentNullException(nameof(text));
            HomeScore = homeScore;
            AwayScore = awayScore;
            PointsScored = pointsScored;
            ScoreText = scoreText ?? throw new ArgumentNullException(nameof(scoreText));
        }
    }

    public readonly struct LivePlayerFrame : IEquatable<LivePlayerFrame>
    {
        public string PlayerId { get; }
        public FranchiseSide Side { get; }
        public int JerseyNumber { get; }
        public string PlayerName { get; }
        public CourtPoint Position { get; }
        public bool HasBall { get; }

        public LivePlayerFrame(
            string playerId,
            FranchiseSide side,
            int jerseyNumber,
            string playerName,
            CourtPoint position,
            bool hasBall)
        {
            PlayerId = playerId ?? throw new ArgumentNullException(nameof(playerId));
            Side = side;
            JerseyNumber = jerseyNumber;
            PlayerName = playerName ?? throw new ArgumentNullException(nameof(playerName));
            Position = position;
            HasBall = hasBall;
        }

        public bool Equals(LivePlayerFrame other)
        {
            return string.Equals(PlayerId, other.PlayerId, StringComparison.Ordinal)
                && Side == other.Side
                && JerseyNumber == other.JerseyNumber
                && string.Equals(PlayerName, other.PlayerName, StringComparison.Ordinal)
                && Position.Equals(other.Position)
                && HasBall == other.HasBall;
        }

        public override bool Equals(object? obj)
        {
            return obj is LivePlayerFrame other && Equals(other);
        }

        public override int GetHashCode()
        {
            return HashCode.Combine(PlayerId, Side, JerseyNumber, PlayerName, Position, HasBall);
        }
    }

    public sealed class LiveMatchFrame
    {
        public LiveScorebugState Scorebug { get; }
        public IReadOnlyList<LivePlayerFrame> Players { get; }
        public CourtPoint BallPosition { get; }
        public double BallArcHeight { get; }
        public string? BallCarrierPlayerId { get; }
        public int PossessionNumber { get; }
        public int BeatIndex { get; }
        public ChoreographyBeatType BeatType { get; }
        public double BeatProgress { get; }
        public bool IsPaused { get; }
        public double SpeedMultiplier { get; }

        public LiveMatchFrame(
            LiveScorebugState scorebug,
            IEnumerable<LivePlayerFrame> players,
            CourtPoint ballPosition,
            double ballArcHeight,
            string? ballCarrierPlayerId,
            int possessionNumber,
            int beatIndex,
            ChoreographyBeatType beatType,
            double beatProgress,
            bool isPaused,
            double speedMultiplier)
        {
            Scorebug = scorebug ?? throw new ArgumentNullException(nameof(scorebug));
            if (players == null)
            {
                throw new ArgumentNullException(nameof(players));
            }

            Players = new ReadOnlyCollection<LivePlayerFrame>(new List<LivePlayerFrame>(players));
            BallPosition = ballPosition;
            BallArcHeight = ballArcHeight;
            BallCarrierPlayerId = ballCarrierPlayerId;
            PossessionNumber = possessionNumber;
            BeatIndex = beatIndex;
            BeatType = beatType;
            BeatProgress = beatProgress;
            IsPaused = isPaused;
            SpeedMultiplier = speedMultiplier;
        }
    }

    public sealed class LiveMatchAdvanceResult
    {
        public static readonly IReadOnlyList<PlayByPlayEntry> EmptyEntries =
            new ReadOnlyCollection<PlayByPlayEntry>(Array.Empty<PlayByPlayEntry>());

        public LiveMatchFrame Frame { get; }
        public IReadOnlyList<PlayByPlayEntry> NewlyCompletedEntries { get; }

        public LiveMatchAdvanceResult(LiveMatchFrame frame, IReadOnlyList<PlayByPlayEntry> newlyCompletedEntries)
        {
            Frame = frame ?? throw new ArgumentNullException(nameof(frame));
            NewlyCompletedEntries = newlyCompletedEntries ?? throw new ArgumentNullException(nameof(newlyCompletedEntries));
        }
    }

    public sealed class LiveCoachCommandResult
    {
        public CoachCommandResult CommandResult { get; }
        public LiveMatchFrame Frame { get; }
        public IReadOnlyList<PlayByPlayEntry> NewlyCompletedEntries { get; }

        public LiveCoachCommandResult(
            CoachCommandResult commandResult,
            LiveMatchFrame frame,
            IReadOnlyList<PlayByPlayEntry> newlyCompletedEntries)
        {
            CommandResult = commandResult ?? throw new ArgumentNullException(nameof(commandResult));
            Frame = frame ?? throw new ArgumentNullException(nameof(frame));
            NewlyCompletedEntries = newlyCompletedEntries ?? throw new ArgumentNullException(nameof(newlyCompletedEntries));
        }
    }

    public sealed class LiveMatchPlayback
    {
        private static readonly CourtPoint CenterCourt = new CourtPoint(0.50, 0.50);

        private static readonly CourtPoint[] HomeTipOffSlots =
        {
            new CourtPoint(0.46, 0.50),
            new CourtPoint(0.36, 0.30),
            new CourtPoint(0.36, 0.70),
            new CourtPoint(0.24, 0.38),
            new CourtPoint(0.24, 0.62)
        };

        private static readonly CourtPoint[] AwayTipOffSlots =
        {
            new CourtPoint(0.54, 0.50),
            new CourtPoint(0.64, 0.30),
            new CourtPoint(0.64, 0.70),
            new CourtPoint(0.76, 0.38),
            new CourtPoint(0.76, 0.62)
        };

        private readonly MatchSimulator _simulator;
        private readonly ChoreographyBuilder _choreographyBuilder;
        private readonly ulong _cosmeticSeed;
        private readonly Dictionary<string, Player> _playersById;
        private readonly List<PlayByPlayEntry> _playByPlayLog = new List<PlayByPlayEntry>();
        private readonly ReadOnlyCollection<PlayByPlayEntry> _readOnlyPlayByPlayLog;
        private readonly Dictionary<string, CourtPoint> _previousPositionsByPlayerId =
            new Dictionary<string, CourtPoint>(StringComparer.Ordinal);

        private bool _isPaused;
        private double _speedMultiplier = 1.0;
        private bool _isComplete;

        private LiveScorebugState _committedScorebug;
        private MatchBoxScore _committedBoxScore;
        private Lineup _committedHomeLineup;
        private Lineup _committedAwayLineup;
        private LiveScorebugState? _prePossessionScorebug;
        private LiveScorebugState? _postPossessionScorebug;
        private PossessionResult? _activePossession;
        private PossessionChoreography? _activeChoreography;
        private int _activeBeatIndex;
        private double _beatElapsedSeconds;
        private double _possessionElapsedSeconds;
        private double _totalPossessionDurationSeconds;
        private CourtPoint _previousBallPosition = CenterCourt;
        private string? _previousBallCarrierPlayerId;
        private LiveMatchFrame _currentFrame;

        public MatchSimulator Simulator => _simulator;
        public bool IsPaused => _isPaused;
        public double SpeedMultiplier => _speedMultiplier;
        public bool IsComplete => _isComplete;
        public bool IsAtStoppage => _activePossession == null && _simulator.IsDeadBall && !_isComplete;
        public LiveMatchFrame CurrentFrame => _currentFrame;
        public MatchBoxScore CommittedBoxScore => _committedBoxScore;
        public Lineup CommittedHomeLineup => _committedHomeLineup;
        public Lineup CommittedAwayLineup => _committedAwayLineup;
        public IReadOnlyList<PlayByPlayEntry> PlayByPlayLog => _readOnlyPlayByPlayLog;

        public IReadOnlyList<PendingSubstitution> GetPendingSubstitutions(FranchiseSide side)
        {
            return _simulator.GetPendingSubstitutions(side);
        }

        public LiveMatchPlayback(
            MatchSimulator simulator,
            ChoreographyBuilder choreographyBuilder,
            ulong cosmeticSeed)
        {
            _simulator = simulator ?? throw new ArgumentNullException(nameof(simulator));
            _choreographyBuilder = choreographyBuilder ?? throw new ArgumentNullException(nameof(choreographyBuilder));
            _cosmeticSeed = cosmeticSeed;
            _readOnlyPlayByPlayLog = new ReadOnlyCollection<PlayByPlayEntry>(_playByPlayLog);
            _playersById = IndexPlayers(_simulator.CurrentMatch.HomeFranchise, _simulator.CurrentMatch.AwayFranchise);

            _committedScorebug = CaptureScorebug(_simulator.CurrentMatch);
            _committedBoxScore = _simulator.CurrentMatch.BoxScore;
            _committedHomeLineup = _simulator.CurrentMatch.HomeLineup;
            _committedAwayLineup = _simulator.CurrentMatch.AwayLineup;
            _isComplete = _committedScorebug.IsComplete;
            _currentFrame = BuildInitialFrame(_simulator.CurrentMatch, _committedScorebug);
            CaptureFramePositions(_currentFrame);
        }

        public void SetPaused(bool paused)
        {
            _isPaused = paused;
            _currentFrame = WithPlaybackFlags(_currentFrame);
        }

        public bool TogglePause()
        {
            SetPaused(!_isPaused);
            return _isPaused;
        }

        public void SetSpeed(double speedMultiplier)
        {
            if (double.IsNaN(speedMultiplier) || double.IsInfinity(speedMultiplier) || speedMultiplier <= 0.0)
            {
                throw new ArgumentOutOfRangeException(nameof(speedMultiplier), "Playback speed must be positive and finite.");
            }

            _speedMultiplier = speedMultiplier;
            _currentFrame = WithPlaybackFlags(_currentFrame);
        }

        public LiveCoachCommandResult SubmitCommand(CoachCommand command)
        {
            if (command == null)
            {
                throw new ArgumentNullException(nameof(command));
            }

            var cmdResult = _simulator.SubmitCommand(command);
            if (!cmdResult.Accepted)
            {
                return new LiveCoachCommandResult(cmdResult, _currentFrame, LiveMatchAdvanceResult.EmptyEntries);
            }

            List<PlayByPlayEntry>? newlyCompleted = null;

            if (command.Type == CoachCommandType.CallTimeout)
            {
                if (_activePossession != null && _activeChoreography != null)
                {
                    var finalBeat = _activeChoreography.Beats[_activeChoreography.Beats.Count - 1];
                    var completedEntry = CompleteActivePossession(finalBeat);
                    newlyCompleted = new List<PlayByPlayEntry> { completedEntry };
                }

                _isPaused = true;
                SyncCommittedStateFromSimulator();
                CommitFrameWithSyncedLineups(_committedScorebug, _currentFrame.BeatProgress);
            }
            else if (command.Type == CoachCommandType.QueueSubstitution &&
                cmdResult.AppliedImmediately &&
                _activePossession == null)
            {
                SyncCommittedStateFromSimulator();
                CommitFrameWithSyncedLineups(_currentFrame.Scorebug, _currentFrame.BeatProgress);
            }

            IReadOnlyList<PlayByPlayEntry> completed = newlyCompleted != null
                ? new ReadOnlyCollection<PlayByPlayEntry>(newlyCompleted)
                : LiveMatchAdvanceResult.EmptyEntries;

            return new LiveCoachCommandResult(cmdResult, _currentFrame, completed);
        }

        public LiveMatchAdvanceResult SimulateToEnd()
        {
            if (_isComplete)
            {
                return new LiveMatchAdvanceResult(_currentFrame, LiveMatchAdvanceResult.EmptyEntries);
            }

            var newlyCompleted = new List<PlayByPlayEntry>();
            PossessionResult? lastPossession = null;

            if (_activePossession != null && _activeChoreography != null)
            {
                var finalBeat = _activeChoreography.Beats[_activeChoreography.Beats.Count - 1];
                lastPossession = _activePossession;
                newlyCompleted.Add(CompleteActivePossession(finalBeat));
            }

            while (!_simulator.CurrentMatch.IsComplete)
            {
                var possession = _simulator.StepPossession();
                lastPossession = possession;
                var entry = CreatePlayByPlayEntry(possession, _simulator.CurrentMatch);
                _playByPlayLog.Add(entry);
                newlyCompleted.Add(entry);
            }

            SyncCommittedStateFromSimulator();
            _isComplete = true;
            _isPaused = false;

            if (lastPossession != null)
            {
                var lastChoreography = _choreographyBuilder.Build(lastPossession, _cosmeticSeed);
                var finalBeat = lastChoreography.Beats[lastChoreography.Beats.Count - 1];
                var ballCarrierId = finalBeat.BallCarrierPlayerId;
                var finalPlayers = SyncPlayersToLineups(
                    BuildPlayerFrames(finalBeat.Players, ballCarrierId, 1.0),
                    _committedHomeLineup,
                    _committedAwayLineup,
                    ref ballCarrierId);
                _currentFrame = new LiveMatchFrame(
                    _committedScorebug,
                    finalPlayers,
                    finalBeat.BallPosition,
                    0.0,
                    ballCarrierId,
                    lastPossession.PossessionNumber,
                    lastChoreography.Beats.Count - 1,
                    finalBeat.BeatType,
                    1.0,
                    _isPaused,
                    _speedMultiplier);
                CaptureFramePositions(_currentFrame);
            }
            else
            {
                CommitFrameWithSyncedLineups(_committedScorebug, 1.0, ballArcHeight: 0.0);
            }

            return new LiveMatchAdvanceResult(_currentFrame, new ReadOnlyCollection<PlayByPlayEntry>(newlyCompleted));
        }

        public LiveMatchAdvanceResult Advance(double deltaSeconds)
        {
            if (double.IsNaN(deltaSeconds) || double.IsInfinity(deltaSeconds) || deltaSeconds < 0.0)
            {
                throw new ArgumentOutOfRangeException(nameof(deltaSeconds), "Delta time must be non-negative and finite.");
            }

            if (_isPaused || _isComplete || deltaSeconds == 0.0)
            {
                _currentFrame = WithPlaybackFlags(_currentFrame);
                return new LiveMatchAdvanceResult(_currentFrame, LiveMatchAdvanceResult.EmptyEntries);
            }

            var remaining = deltaSeconds * _speedMultiplier;
            List<PlayByPlayEntry>? newlyCompleted = null;

            while (remaining > 0.0)
            {
                if (_activeChoreography == null)
                {
                    if (_simulator.CurrentMatch.IsComplete)
                    {
                        _committedScorebug = CaptureScorebug(_simulator.CurrentMatch);
                        _isComplete = true;
                        break;
                    }

                    StartNextPossession();
                }

                var beats = _activeChoreography!.Beats;
                var beat = beats[_activeBeatIndex];
                var timeLeftInBeat = Math.Max(0.0, beat.DurationSeconds - _beatElapsedSeconds);

                if (remaining >= timeLeftInBeat)
                {
                    remaining -= timeLeftInBeat;
                    _possessionElapsedSeconds += timeLeftInBeat;
                    CaptureBeatPositions(beat);
                    _activeBeatIndex++;
                    _beatElapsedSeconds = 0.0;

                    if (_activeBeatIndex >= beats.Count)
                    {
                        var completedEntry = CompleteActivePossession(beat);
                        newlyCompleted ??= new List<PlayByPlayEntry>();
                        newlyCompleted.Add(completedEntry);

                        if (_isComplete)
                        {
                            break;
                        }
                    }
                }
                else
                {
                    _beatElapsedSeconds += remaining;
                    _possessionElapsedSeconds += remaining;
                    remaining = 0.0;
                }
            }

            if (_activeChoreography != null && _activePossession != null && _prePossessionScorebug != null)
            {
                _currentFrame = BuildActiveFrame();
            }
            else
            {
                _currentFrame = new LiveMatchFrame(
                    _committedScorebug,
                    _currentFrame.Players,
                    _currentFrame.BallPosition,
                    0.0,
                    _currentFrame.BallCarrierPlayerId,
                    _currentFrame.PossessionNumber,
                    _currentFrame.BeatIndex,
                    _currentFrame.BeatType,
                    1.0,
                    _isPaused,
                    _speedMultiplier);
            }

            IReadOnlyList<PlayByPlayEntry> completed = newlyCompleted != null
                ? new ReadOnlyCollection<PlayByPlayEntry>(newlyCompleted)
                : LiveMatchAdvanceResult.EmptyEntries;

            return new LiveMatchAdvanceResult(_currentFrame, completed);
        }

        private void StartNextPossession()
        {
            CaptureFramePositions(_currentFrame);
            _prePossessionScorebug = CaptureScorebug(_simulator.CurrentMatch);
            _activePossession = _simulator.StepPossession();
            _postPossessionScorebug = CaptureScorebug(_simulator.CurrentMatch);
            _activeChoreography = _choreographyBuilder.Build(_activePossession, _cosmeticSeed);
            _activeBeatIndex = 0;
            _beatElapsedSeconds = 0.0;
            _possessionElapsedSeconds = 0.0;

            var total = 0.0;
            for (var i = 0; i < _activeChoreography.Beats.Count; i++)
            {
                total += _activeChoreography.Beats[i].DurationSeconds;
            }

            _totalPossessionDurationSeconds = total > 0.0 ? total : 1.0;
        }

        private PlayByPlayEntry CompleteActivePossession(ChoreographyBeat finalBeat)
        {
            var possession = _activePossession!;
            var postScorebug = _postPossessionScorebug!;
            var match = _simulator.CurrentMatch;

            SyncCommittedStateFromSimulator();
            var entry = CreatePlayByPlayEntry(possession, match);
            _playByPlayLog.Add(entry);

            var ballCarrierId = finalBeat.BallCarrierPlayerId;
            var finalPlayers = SyncPlayersToLineups(
                BuildPlayerFrames(finalBeat.Players, ballCarrierId, 1.0),
                _committedHomeLineup,
                _committedAwayLineup,
                ref ballCarrierId);
            _currentFrame = new LiveMatchFrame(
                _committedScorebug,
                finalPlayers,
                finalBeat.BallPosition,
                0.0,
                ballCarrierId,
                possession.PossessionNumber,
                _activeChoreography!.Beats.Count - 1,
                finalBeat.BeatType,
                1.0,
                _isPaused,
                _speedMultiplier);
            CaptureFramePositions(_currentFrame);

            _isComplete = postScorebug.IsComplete;
            _activePossession = null;
            _activeChoreography = null;
            _prePossessionScorebug = null;
            _postPossessionScorebug = null;
            _activeBeatIndex = 0;
            _beatElapsedSeconds = 0.0;
            _possessionElapsedSeconds = 0.0;

            return entry;
        }

        private LiveMatchFrame BuildInitialFrame(Match match, LiveScorebugState scorebug)
        {
            var players = new List<LivePlayerFrame>(Lineup.RequiredSize * 2);

            for (var i = 0; i < match.HomeLineup.PlayerIds.Count; i++)
            {
                var p = _playersById[match.HomeLineup.PlayerIds[i]];
                players.Add(new LivePlayerFrame(p.Id, FranchiseSide.Home, p.JerseyNumber, p.Name, HomeTipOffSlots[i], hasBall: false));
            }

            for (var i = 0; i < match.AwayLineup.PlayerIds.Count; i++)
            {
                var p = _playersById[match.AwayLineup.PlayerIds[i]];
                players.Add(new LivePlayerFrame(p.Id, FranchiseSide.Away, p.JerseyNumber, p.Name, AwayTipOffSlots[i], hasBall: false));
            }

            return new LiveMatchFrame(
                scorebug,
                players,
                CenterCourt,
                0.0,
                null,
                0,
                0,
                ChoreographyBeatType.Inbound,
                0.0,
                _isPaused,
                _speedMultiplier);
        }

        private LiveMatchFrame BuildActiveFrame()
        {
            var beat = _activeChoreography!.Beats[_activeBeatIndex];
            var rawT = Clamp01(_beatElapsedSeconds / beat.DurationSeconds);
            var easedT = EaseOutCubic(rawT);

            var players = BuildPlayerFrames(beat.Players, beat.BallCarrierPlayerId, easedT);
            var isActualPass = beat.BeatType == ChoreographyBeatType.Pass &&
                _previousBallCarrierPlayerId != null &&
                beat.BallCarrierPlayerId != null &&
                !string.Equals(_previousBallCarrierPlayerId, beat.BallCarrierPlayerId, StringComparison.Ordinal);

            CourtPoint ballPos;
            double ballArcHeight;
            var parabola = 4.0 * rawT * (1.0 - rawT);
            if (beat.BeatType == ChoreographyBeatType.Shot)
            {
                ballPos = LerpPoint(_previousBallPosition, beat.BallPosition, rawT);
                ballArcHeight = parabola;
            }
            else if (isActualPass)
            {
                var receiverPos = TryFindPlayerPosition(beat.Players, beat.BallCarrierPlayerId, out var targetPos)
                    ? targetPos
                    : beat.BallPosition;
                ballPos = LerpPoint(_previousBallPosition, receiverPos, rawT);
                ballArcHeight = 0.35 * parabola;
            }
            else if (beat.BallCarrierPlayerId != null &&
                TryFindLivePlayerPosition(players, beat.BallCarrierPlayerId, out var carrierPos))
            {
                ballPos = carrierPos;
                ballArcHeight = 0.0;
            }
            else
            {
                ballPos = LerpPoint(_previousBallPosition, beat.BallPosition, easedT);
                ballArcHeight = 0.0;
            }

            var possFraction = Clamp01(_possessionElapsedSeconds / _totalPossessionDurationSeconds);
            var elapsedClock = (int)Math.Round(possFraction * _activePossession!.ClockElapsedSeconds);
            var displayClock = Math.Max(_activePossession.ClockSecondsAfter, _activePossession.ClockSecondsBefore - elapsedClock);
            var displayShotClock = Math.Min(displayClock, Math.Max(0, _prePossessionScorebug!.ShotClockSecondsRemaining - elapsedClock));
            var displayScorebug = _prePossessionScorebug.WithClocks(displayClock, displayShotClock);

            return new LiveMatchFrame(
                displayScorebug,
                players,
                ballPos,
                ballArcHeight,
                beat.BallCarrierPlayerId,
                _activePossession.PossessionNumber,
                _activeBeatIndex,
                beat.BeatType,
                rawT,
                _isPaused,
                _speedMultiplier);
        }

        private List<LivePlayerFrame> BuildPlayerFrames(
            IReadOnlyList<PlayerCourtPosition> targetPlayers,
            string? ballCarrierPlayerId,
            double easedT)
        {
            var frames = new List<LivePlayerFrame>(targetPlayers.Count);
            for (var i = 0; i < targetPlayers.Count; i++)
            {
                var target = targetPlayers[i];
                var meta = _playersById[target.PlayerId];
                var startPos = _previousPositionsByPlayerId.TryGetValue(target.PlayerId, out var prev)
                    ? prev
                    : new CourtPoint(target.Position.X, 0.04);
                var pos = LerpPoint(startPos, target.Position, easedT);
                var hasBall = ballCarrierPlayerId != null &&
                    string.Equals(target.PlayerId, ballCarrierPlayerId, StringComparison.Ordinal);

                frames.Add(new LivePlayerFrame(
                    target.PlayerId,
                    target.Side,
                    meta.JerseyNumber,
                    meta.Name,
                    pos,
                    hasBall));
            }

            return frames;
        }

        private LiveMatchFrame WithPlaybackFlags(LiveMatchFrame frame)
        {
            return new LiveMatchFrame(
                frame.Scorebug,
                frame.Players,
                frame.BallPosition,
                frame.BallArcHeight,
                frame.BallCarrierPlayerId,
                frame.PossessionNumber,
                frame.BeatIndex,
                frame.BeatType,
                frame.BeatProgress,
                _isPaused,
                _speedMultiplier);
        }

        private void CaptureFramePositions(LiveMatchFrame frame)
        {
            _previousPositionsByPlayerId.Clear();
            for (var i = 0; i < frame.Players.Count; i++)
            {
                var p = frame.Players[i];
                _previousPositionsByPlayerId[p.PlayerId] = p.Position;
            }

            _previousBallPosition = frame.BallPosition;
            _previousBallCarrierPlayerId = frame.BallCarrierPlayerId;
        }

        private void CaptureBeatPositions(ChoreographyBeat beat)
        {
            _previousPositionsByPlayerId.Clear();
            for (var i = 0; i < beat.Players.Count; i++)
            {
                var p = beat.Players[i];
                _previousPositionsByPlayerId[p.PlayerId] = p.Position;
            }

            _previousBallCarrierPlayerId = beat.BallCarrierPlayerId;
            if (beat.BeatType == ChoreographyBeatType.Pass &&
                beat.BallCarrierPlayerId != null &&
                TryFindPlayerPosition(beat.Players, beat.BallCarrierPlayerId, out var endCarrierPos))
            {
                _previousBallPosition = endCarrierPos;
            }
            else
            {
                _previousBallPosition = beat.BallPosition;
            }
        }

        private void CommitFrameWithSyncedLineups(
            LiveScorebugState scorebug,
            double beatProgress,
            double? ballArcHeight = null)
        {
            var ballCarrierId = _currentFrame.BallCarrierPlayerId;
            var syncedPlayers = SyncPlayersToLineups(
                _currentFrame.Players,
                _committedHomeLineup,
                _committedAwayLineup,
                ref ballCarrierId);
            _currentFrame = new LiveMatchFrame(
                scorebug,
                syncedPlayers,
                _currentFrame.BallPosition,
                ballArcHeight ?? _currentFrame.BallArcHeight,
                ballCarrierId,
                _currentFrame.PossessionNumber,
                _currentFrame.BeatIndex,
                _currentFrame.BeatType,
                beatProgress,
                _isPaused,
                _speedMultiplier);
            CaptureFramePositions(_currentFrame);
        }

        private void SyncCommittedStateFromSimulator()
        {
            var match = _simulator.CurrentMatch;
            _committedScorebug = CaptureScorebug(match);
            _committedBoxScore = match.BoxScore;
            _committedHomeLineup = match.HomeLineup;
            _committedAwayLineup = match.AwayLineup;
            _isComplete = match.IsComplete;
        }

        private List<LivePlayerFrame> SyncPlayersToLineups(
            IReadOnlyList<LivePlayerFrame> currentPlayers,
            Lineup homeLineup,
            Lineup awayLineup,
            ref string? ballCarrierPlayerId)
        {
            var result = new List<LivePlayerFrame>(currentPlayers);
            SyncSideToLineup(result, FranchiseSide.Home, homeLineup, ref ballCarrierPlayerId);
            SyncSideToLineup(result, FranchiseSide.Away, awayLineup, ref ballCarrierPlayerId);
            return result;
        }

        private void SyncSideToLineup(
            List<LivePlayerFrame> players,
            FranchiseSide side,
            Lineup targetLineup,
            ref string? ballCarrierPlayerId)
        {
            var activeIds = new HashSet<string>(StringComparer.Ordinal);
            for (var i = 0; i < players.Count; i++)
            {
                if (players[i].Side == side)
                {
                    activeIds.Add(players[i].PlayerId);
                }
            }

            var missingIds = new List<string>();
            for (var i = 0; i < targetLineup.PlayerIds.Count; i++)
            {
                var id = targetLineup.PlayerIds[i];
                if (!activeIds.Contains(id))
                {
                    missingIds.Add(id);
                }
            }

            if (missingIds.Count == 0)
            {
                return;
            }

            var missingIndex = 0;
            for (var i = 0; i < players.Count && missingIndex < missingIds.Count; i++)
            {
                var frame = players[i];
                if (frame.Side != side || targetLineup.Contains(frame.PlayerId))
                {
                    continue;
                }

                var incoming = _playersById[missingIds[missingIndex++]];
                if (frame.HasBall || (ballCarrierPlayerId != null && string.Equals(ballCarrierPlayerId, frame.PlayerId, StringComparison.Ordinal)))
                {
                    ballCarrierPlayerId = incoming.Id;
                }

                players[i] = new LivePlayerFrame(
                    incoming.Id,
                    side,
                    incoming.JerseyNumber,
                    incoming.Name,
                    frame.Position,
                    frame.HasBall);
            }
        }

        private static PlayByPlayEntry CreatePlayByPlayEntry(PossessionResult possession, Match match)
        {
            var scoreText = $"{match.AwayFranchise.Abbreviation} {possession.AwayScore} - {possession.HomeScore} {match.HomeFranchise.Abbreviation}";
            return new PlayByPlayEntry(
                possession.PossessionNumber,
                possession.OffenseSide,
                possession.PlayByPlayText,
                possession.HomeScore,
                possession.AwayScore,
                possession.PointsScored,
                scoreText);
        }

        private static LiveScorebugState CaptureScorebug(Match match)
        {
            return new LiveScorebugState(
                match.Period,
                match.Config.RegulationPeriods,
                match.ClockSecondsRemaining,
                match.ShotClockSecondsRemaining,
                match.BoxScore.Home.Points,
                match.BoxScore.Away.Points,
                match.HomePeriodFouls,
                match.AwayPeriodFouls,
                match.Config.QuarterBonusFoulThreshold,
                match.HomeTimeouts,
                match.AwayTimeouts,
                match.OffenseSide,
                match.IsComplete);
        }

        private static Dictionary<string, Player> IndexPlayers(Franchise home, Franchise away)
        {
            var dict = new Dictionary<string, Player>(
                home.Roster.Players.Count + away.Roster.Players.Count,
                StringComparer.Ordinal);

            for (var i = 0; i < home.Roster.Players.Count; i++)
            {
                var p = home.Roster.Players[i];
                dict[p.Id] = p;
            }

            for (var i = 0; i < away.Roster.Players.Count; i++)
            {
                var p = away.Roster.Players[i];
                dict[p.Id] = p;
            }

            return dict;
        }

        private static bool TryFindPlayerPosition(
            IReadOnlyList<PlayerCourtPosition> players,
            string? playerId,
            out CourtPoint position)
        {
            if (playerId != null)
            {
                for (var i = 0; i < players.Count; i++)
                {
                    if (string.Equals(players[i].PlayerId, playerId, StringComparison.Ordinal))
                    {
                        position = players[i].Position;
                        return true;
                    }
                }
            }

            position = default;
            return false;
        }

        private static bool TryFindLivePlayerPosition(
            IReadOnlyList<LivePlayerFrame> players,
            string? playerId,
            out CourtPoint position)
        {
            if (playerId != null)
            {
                for (var i = 0; i < players.Count; i++)
                {
                    if (string.Equals(players[i].PlayerId, playerId, StringComparison.Ordinal))
                    {
                        position = players[i].Position;
                        return true;
                    }
                }
            }

            position = default;
            return false;
        }

        private static CourtPoint LerpPoint(CourtPoint a, CourtPoint b, double t)
        {
            return new CourtPoint(a.X + ((b.X - a.X) * t), a.Y + ((b.Y - a.Y) * t));
        }

        private static double EaseOutCubic(double t)
        {
            var inv = 1.0 - t;
            return 1.0 - (inv * inv * inv);
        }

        private static double Clamp01(double value)
        {
            if (value < 0.0)
            {
                return 0.0;
            }

            if (value > 1.0)
            {
                return 1.0;
            }

            return value;
        }
    }
}
