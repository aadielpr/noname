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

        public bool IsPaused => _playback?.IsPaused ?? false;
        public double SpeedMultiplier => _playback?.SpeedMultiplier ?? 1.0;
        public bool IsComplete => _playback?.IsComplete ?? false;
        public LiveMatchFrame? CurrentFrame => _playback?.CurrentFrame;
        public int PlayByPlayCount => _playback?.PlayByPlayLog.Count ?? 0;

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
            hudController?.ApplyFrame(_playback.CurrentFrame);
        }

        public void SetPaused(bool paused)
        {
            if (_playback == null)
            {
                return;
            }

            _playback.SetPaused(paused);
            hudController?.ApplyFrame(_playback.CurrentFrame);
        }

        public void SetPlaybackSpeed(double speedMultiplier)
        {
            if (_playback == null)
            {
                return;
            }

            _playback.SetSpeed(speedMultiplier);
            hudController?.ApplyFrame(_playback.CurrentFrame);
        }

        private void OnEnable()
        {
            if (hudController != null)
            {
                hudController.PlayPauseToggled += TogglePause;
                hudController.SpeedSelected += SetPlaybackSpeed;
            }
        }

        private void OnDisable()
        {
            if (hudController != null)
            {
                hudController.PlayPauseToggled -= TogglePause;
                hudController.SpeedSelected -= SetPlaybackSpeed;
            }
        }

        private void Start()
        {
            Application.runInBackground = true;
            var (home, away) = ExhibitionFactory.CreateMirror72Matchup();
            var simulator = new MatchSimulator(MatchConfig.Default, home, away, seed);
            var choreographyBuilder = new ChoreographyBuilder();
            _playback = new LiveMatchPlayback(simulator, choreographyBuilder, cosmeticSeed);

            if (courtCamera != null && hudController != null)
            {
                hudController.SetCourtCamera(courtCamera);
            }

            courtRenderer?.Initialize(home.Abbreviation);
            hudController?.BindMatch(home, away);

            var initialFrame = _playback.CurrentFrame;
            courtRenderer?.RenderFrame(initialFrame);
            hudController?.ApplyFrame(initialFrame);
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
            hudController?.ApplyFrame(result.Frame);

            if (result.NewlyCompletedEntries.Count > 0)
            {
                hudController?.AppendPlayByPlay(result.NewlyCompletedEntries);
            }
        }
    }
}
