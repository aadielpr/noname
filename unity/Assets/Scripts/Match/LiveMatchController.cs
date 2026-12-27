using System;
using System.Collections.Generic;
using Frontcourt.Core.Choreography;
using Frontcourt.Core.Domain;
using Frontcourt.Core.Simulation;
using UnityEngine;

namespace Frontcourt.Unity.MatchViewer
{
    public sealed class LiveMatchController : MonoBehaviour
    {
        [SerializeField] private ulong seed = 20260001UL;
        [SerializeField] private ulong cosmeticSeed = 9001UL;
        [SerializeField] private CourtRenderer2D? courtRenderer;
        [SerializeField] private LiveMatchHudController? hudController;
        [SerializeField] private Camera? courtCamera;

        private LiveMatchPlayback? _playback;

        public ulong CurrentSeed => seed;
        public bool IsPaused => _playback?.IsPaused ?? false;
        public double SpeedMultiplier => _playback?.SpeedMultiplier ?? 1.0;
        public bool IsComplete => _playback?.IsComplete ?? false;
        public bool IsAtStoppage => _playback?.IsAtStoppage ?? false;
        public LiveMatchFrame? CurrentFrame => _playback?.CurrentFrame;
        public MatchBoxScore? CommittedBoxScore => _playback?.CommittedBoxScore;
        public Lineup? CommittedHomeLineup => _playback?.CommittedHomeLineup;
        public Lineup? CommittedAwayLineup => _playback?.CommittedAwayLineup;
        public int PlayByPlayCount => _playback?.PlayByPlayLog.Count ?? 0;

        public IReadOnlyList<PendingSubstitution> PendingHomeSubstitutions =>
            _playback != null
                ? _playback.GetPendingSubstitutions(FranchiseSide.Home)
                : Array.Empty<PendingSubstitution>();

        public void ConfigureReferences(
            CourtRenderer2D rendererRef,
            LiveMatchHudController hudRef,
            Camera cameraRef)
        {
            courtRenderer = rendererRef;
            hudController = hudRef;
            courtCamera = cameraRef;
        }

        public void TogglePause()
        {
            if (_playback == null)
            {
                return;
            }

            _playback.TogglePause();
            ApplyHudState();
        }

        public void SetPaused(bool paused)
        {
            if (_playback == null)
            {
                return;
            }

            _playback.SetPaused(paused);
            ApplyHudState();
        }

        public void SetPlaybackSpeed(double speedMultiplier)
        {
            if (_playback == null)
            {
                return;
            }

            _playback.SetSpeed(speedMultiplier);
            ApplyHudState();
        }

        public CoachCommandResult CallHomeTimeout()
        {
            if (_playback == null)
            {
                return CoachCommandResult.Reject("Match is not initialized.");
            }

            var result = _playback.SubmitCommand(CoachCommand.CallTimeout(FranchiseSide.Home));
            if (result.NewlyCompletedEntries.Count > 0)
            {
                hudController?.AppendPlayByPlay(result.NewlyCompletedEntries);
            }

            if (result.CommandResult.Accepted)
            {
                hudController?.ShowCoachFeedback(
                    $"TIMEOUT called ({result.Frame.Scorebug.HomeTimeouts.Remaining} left) — substitutions apply immediately.",
                    isError: false);
            }
            else
            {
                hudController?.ShowCoachFeedback(
                    result.CommandResult.RejectionReason ?? "Timeout rejected.",
                    isError: true);
            }

            courtRenderer?.RenderFrame(result.Frame);
            ApplyHudState();
            return result.CommandResult;
        }

        public CoachCommandResult QueueHomeSubstitution(string outgoingPlayerId, string incomingPlayerId)
        {
            if (_playback == null)
            {
                return CoachCommandResult.Reject("Match is not initialized.");
            }

            var result = _playback.SubmitCommand(
                CoachCommand.QueueSubstitution(FranchiseSide.Home, outgoingPlayerId, incomingPlayerId));

            if (result.CommandResult.Accepted)
            {
                hudController?.ClearSubstitutionSelection();
                hudController?.ShowCoachFeedback(
                    result.CommandResult.AppliedImmediately
                        ? "Substitution completed immediately."
                        : "Substitution queued for next dead ball or Timeout.",
                    isError: false);
            }
            else
            {
                hudController?.ShowCoachFeedback(
                    result.CommandResult.RejectionReason ?? "Substitution rejected.",
                    isError: true);
            }

            courtRenderer?.RenderFrame(result.Frame);
            ApplyHudState();
            return result.CommandResult;
        }

        public void SimulateToEnd()
        {
            if (_playback == null)
            {
                return;
            }

            var result = _playback.SimulateToEnd();
            if (result.NewlyCompletedEntries.Count > 0)
            {
                hudController?.AppendPlayByPlay(result.NewlyCompletedEntries);
            }

            hudController?.ShowCoachFeedback("Match simulated to final.", isError: false);
            courtRenderer?.RenderFrame(result.Frame);
            ApplyHudState();
        }

        public void StartNewSeededMatch()
        {
            seed += 1UL;
            cosmeticSeed += 1UL;
            StartMatch(seed, cosmeticSeed);
        }

        private void OnEnable()
        {
            if (hudController != null)
            {
                hudController.PlayPauseToggled += TogglePause;
                hudController.SpeedSelected += SetPlaybackSpeed;
                hudController.TimeoutRequested += OnTimeoutRequested;
                hudController.SubstitutionRequested += OnSubstitutionRequested;
                hudController.SimToEndRequested += SimulateToEnd;
                hudController.NewSeededMatchRequested += StartNewSeededMatch;
            }
        }

        private void OnDisable()
        {
            if (hudController != null)
            {
                hudController.PlayPauseToggled -= TogglePause;
                hudController.SpeedSelected -= SetPlaybackSpeed;
                hudController.TimeoutRequested -= OnTimeoutRequested;
                hudController.SubstitutionRequested -= OnSubstitutionRequested;
                hudController.SimToEndRequested -= SimulateToEnd;
                hudController.NewSeededMatchRequested -= StartNewSeededMatch;
            }
        }

        private void Start()
        {
            Application.runInBackground = true;
            StartMatch(seed, cosmeticSeed);
        }

        private void StartMatch(ulong matchSeed, ulong matchCosmeticSeed)
        {
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();

            var simulator = new MatchSimulator(MatchConfig.Default, home, away, matchSeed);
            var choreographyBuilder = new ChoreographyBuilder();
            _playback = new LiveMatchPlayback(simulator, choreographyBuilder, matchCosmeticSeed);

            if (courtCamera != null && hudController != null)
            {
                hudController.SetCourtCamera(courtCamera);
            }

            courtRenderer?.Initialize(home.Abbreviation);
            hudController?.BindMatch(home, away, MatchConfig.Default.FoulOutLimit);

            var initialFrame = _playback.CurrentFrame;
            courtRenderer?.RenderFrame(initialFrame);
            ApplyHudState();
        }

        private void Update()
        {
            if (_playback == null)
            {
                return;
            }

            var deltaSeconds = Mathf.Min(Time.deltaTime, 0.1f);
            var result = _playback.Advance(deltaSeconds);
            courtRenderer?.RenderFrame(result.Frame);
            ApplyHudState();

            if (result.NewlyCompletedEntries.Count > 0)
            {
                hudController?.AppendPlayByPlay(result.NewlyCompletedEntries);
            }
        }

        private void ApplyHudState()
        {
            if (_playback == null || hudController == null)
            {
                return;
            }

            hudController.ApplyState(
                _playback.CurrentFrame,
                _playback.CommittedBoxScore,
                _playback.CommittedHomeLineup,
                _playback.CommittedAwayLineup,
                _playback.GetPendingSubstitutions(FranchiseSide.Home),
                _playback.IsAtStoppage,
                seed);
        }

        private void OnTimeoutRequested()
        {
            CallHomeTimeout();
        }

        private void OnSubstitutionRequested(string outgoingPlayerId, string incomingPlayerId)
        {
            QueueHomeSubstitution(outgoingPlayerId, incomingPlayerId);
        }
    }
}
