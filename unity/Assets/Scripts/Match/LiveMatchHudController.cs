using System;
using System.Collections.Generic;
using Frontcourt.Core.Choreography;
using Frontcourt.Core.Domain;
using UnityEngine;
using UnityEngine.UIElements;

namespace Frontcourt.Unity.MatchViewer
{
    [RequireComponent(typeof(UIDocument))]
    public sealed class LiveMatchHudController : MonoBehaviour
    {
        private static readonly double[] SpeedOptions = { 1.0, 2.0, 4.0, 8.0 };

        [SerializeField] private Camera? courtCamera;

        private UIDocument? _document;
        private VisualElement? _root;
        private VisualElement? _courtViewport;

        private Label? _awayAbbrLabel;
        private Label? _awayNameLabel;
        private Label? _awayFoulsLabel;
        private Label? _awayTimeoutsLabel;
        private Label? _awayBonusLabel;
        private Label? _awayScoreLabel;

        private Label? _homeAbbrLabel;
        private Label? _homeNameLabel;
        private Label? _homeFoulsLabel;
        private Label? _homeTimeoutsLabel;
        private Label? _homeBonusLabel;
        private Label? _homeScoreLabel;

        private Label? _statusPill;
        private Label? _periodLabel;
        private Label? _gameClockLabel;
        private Label? _shotClockLabel;
        private Label? _possessionPill;
        private Label? _playbackMeta;
        private Label? _pbpCountBadge;
        private ScrollView? _pbpScroll;
        private Button? _playPauseButton;

        private readonly Label?[] _beatLabels = new Label?[6];
        private readonly Button?[] _speedButtons = new Button?[SpeedOptions.Length];
        private readonly Action[] _speedHandlers = new Action[SpeedOptions.Length];

        private string _homeAbbr = "CRM";
        private string _awayAbbr = "RYL";
        private int _pbpCount;
        private int _lastScreenWidth;
        private int _lastScreenHeight;
        private Rect _lastViewportBound;

        public event Action? PlayPauseToggled;
        public event Action<double>? SpeedSelected;

        public void SetCourtCamera(Camera cameraRef)
        {
            courtCamera = cameraRef;
            SyncCourtCamera();
        }

        private void Awake()
        {
            _document = GetComponent<UIDocument>();
            for (var i = 0; i < SpeedOptions.Length; i++)
            {
                var capturedSpeed = SpeedOptions[i];
                _speedHandlers[i] = () => SpeedSelected?.Invoke(capturedSpeed);
            }
        }

        private void OnEnable()
        {
            if (_document == null)
            {
                _document = GetComponent<UIDocument>();
            }

            _root = _document != null ? _document.rootVisualElement : null;
            if (_root == null)
            {
                return;
            }

            _courtViewport = _root.Q<VisualElement>("court-viewport");
            if (_courtViewport != null)
            {
                _courtViewport.RegisterCallback<GeometryChangedEvent>(OnViewportGeometryChanged);
            }

            _awayAbbrLabel = _root.Q<Label>("away-abbr-label");
            _awayNameLabel = _root.Q<Label>("away-name-label");
            _awayFoulsLabel = _root.Q<Label>("away-fouls-label");
            _awayTimeoutsLabel = _root.Q<Label>("away-timeouts-label");
            _awayBonusLabel = _root.Q<Label>("away-bonus-label");
            _awayScoreLabel = _root.Q<Label>("away-score-label");

            _homeAbbrLabel = _root.Q<Label>("home-abbr-label");
            _homeNameLabel = _root.Q<Label>("home-name-label");
            _homeFoulsLabel = _root.Q<Label>("home-fouls-label");
            _homeTimeoutsLabel = _root.Q<Label>("home-timeouts-label");
            _homeBonusLabel = _root.Q<Label>("home-bonus-label");
            _homeScoreLabel = _root.Q<Label>("home-score-label");

            _statusPill = _root.Q<Label>("live-status-pill");
            _periodLabel = _root.Q<Label>("period-label");
            _gameClockLabel = _root.Q<Label>("game-clock-label");
            _shotClockLabel = _root.Q<Label>("shot-clock-label");
            _possessionPill = _root.Q<Label>("possession-pill");
            _playbackMeta = _root.Q<Label>("playback-meta");
            _pbpCountBadge = _root.Q<Label>("pbp-count-badge");
            _pbpScroll = _root.Q<ScrollView>("pbp-scroll");

            _playPauseButton = _root.Q<Button>("play-pause-btn");
            if (_playPauseButton != null)
            {
                _playPauseButton.clicked += OnPlayPauseClicked;
            }

            for (var i = 0; i < _beatLabels.Length; i++)
            {
                _beatLabels[i] = _root.Q<Label>($"beat-{i}");
            }

            string[] speedNames = { "speed-1x", "speed-2x", "speed-4x", "speed-8x" };
            for (var i = 0; i < speedNames.Length; i++)
            {
                var btn = _root.Q<Button>(speedNames[i]);
                _speedButtons[i] = btn;
                if (btn != null)
                {
                    btn.clicked += _speedHandlers[i];
                }
            }

            SyncCourtCamera();
        }

        private void OnDisable()
        {
            if (_courtViewport != null)
            {
                _courtViewport.UnregisterCallback<GeometryChangedEvent>(OnViewportGeometryChanged);
            }

            if (_playPauseButton != null)
            {
                _playPauseButton.clicked -= OnPlayPauseClicked;
            }

            for (var i = 0; i < _speedButtons.Length; i++)
            {
                var btn = _speedButtons[i];
                if (btn != null)
                {
                    btn.clicked -= _speedHandlers[i];
                }
            }
        }

        private void LateUpdate()
        {
            if (_courtViewport == null)
            {
                return;
            }

            if (Screen.width != _lastScreenWidth ||
                Screen.height != _lastScreenHeight ||
                _courtViewport.worldBound != _lastViewportBound)
            {
                SyncCourtCamera();
            }
        }

        public void BindMatch(Franchise home, Franchise away)
        {
            _homeAbbr = home.Abbreviation.ToUpperInvariant();
            _awayAbbr = away.Abbreviation.ToUpperInvariant();
            _pbpCount = 0;

            if (_homeAbbrLabel != null)
            {
                _homeAbbrLabel.text = _homeAbbr;
            }

            if (_homeNameLabel != null)
            {
                _homeNameLabel.text = home.Name.ToUpperInvariant();
            }

            if (_awayAbbrLabel != null)
            {
                _awayAbbrLabel.text = _awayAbbr;
            }

            if (_awayNameLabel != null)
            {
                _awayNameLabel.text = away.Name.ToUpperInvariant();
            }

            if (_pbpScroll != null)
            {
                _pbpScroll.Clear();
            }

            if (_pbpCountBadge != null)
            {
                _pbpCountBadge.text = "0";
            }

            SyncCourtCamera();
        }

        public void ApplyFrame(LiveMatchFrame frame)
        {
            var sb = frame.Scorebug;

            if (_homeScoreLabel != null)
            {
                _homeScoreLabel.text = sb.HomeScore.ToString();
            }

            if (_awayScoreLabel != null)
            {
                _awayScoreLabel.text = sb.AwayScore.ToString();
            }

            if (_homeFoulsLabel != null)
            {
                _homeFoulsLabel.text = $"PF {sb.HomePeriodFouls}";
            }

            if (_awayFoulsLabel != null)
            {
                _awayFoulsLabel.text = $"PF {sb.AwayPeriodFouls}";
            }

            if (_homeTimeoutsLabel != null)
            {
                _homeTimeoutsLabel.text = $"TO {sb.HomeTimeouts.Remaining}";
            }

            if (_awayTimeoutsLabel != null)
            {
                _awayTimeoutsLabel.text = $"TO {sb.AwayTimeouts.Remaining}";
            }

            if (_homeBonusLabel != null)
            {
                _homeBonusLabel.EnableInClassList("bonus-chip--hidden", !sb.HomeInBonus);
            }

            if (_awayBonusLabel != null)
            {
                _awayBonusLabel.EnableInClassList("bonus-chip--hidden", !sb.AwayInBonus);
            }

            if (_periodLabel != null)
            {
                _periodLabel.text = sb.PeriodLabel;
            }

            if (_gameClockLabel != null)
            {
                _gameClockLabel.text = sb.ClockText;
            }

            if (_shotClockLabel != null)
            {
                _shotClockLabel.text = sb.ShotClockText;
            }

            if (_possessionPill != null)
            {
                _possessionPill.text = sb.IsComplete
                    ? "FINAL"
                    : $"POSS {(sb.OffenseSide == FranchiseSide.Home ? _homeAbbr : _awayAbbr)}";
            }

            UpdateStatusPill(sb.IsComplete, frame.IsPaused);
            UpdateBeatStrip(frame.PossessionNumber, frame.BeatIndex, sb.IsComplete);
            UpdatePlaybackControls(frame.IsPaused, frame.SpeedMultiplier, frame.PossessionNumber, sb.IsComplete);
        }

        public void AppendPlayByPlay(IReadOnlyList<PlayByPlayEntry> entries)
        {
            if (_pbpScroll == null || entries.Count == 0)
            {
                return;
            }

            VisualElement? lastRow = null;
            for (var i = 0; i < entries.Count; i++)
            {
                var entry = entries[i];
                var row = new VisualElement();
                row.AddToClassList("pbp-row");
                row.AddToClassList(entry.OffenseSide == FranchiseSide.Home ? "pbp-row--home" : "pbp-row--away");

                var textLabel = new Label(entry.Text);
                textLabel.AddToClassList("pbp-row-text");
                row.Add(textLabel);

                var footer = new VisualElement();
                footer.AddToClassList("pbp-row-footer");

                var possTag = new Label($"POSS #{entry.PossessionNumber}");
                possTag.AddToClassList("pbp-poss-tag");
                footer.Add(possTag);

                var scoreChip = new Label(entry.ScoreText);
                scoreChip.AddToClassList("pbp-score-chip");
                footer.Add(scoreChip);

                row.Add(footer);
                _pbpScroll.Add(row);
                lastRow = row;
                _pbpCount++;
            }

            if (_pbpCountBadge != null)
            {
                _pbpCountBadge.text = _pbpCount.ToString();
            }

            if (lastRow != null)
            {
                var target = lastRow;
                _pbpScroll.schedule.Execute(() => _pbpScroll.ScrollTo(target));
            }
        }

        private void UpdateStatusPill(bool isComplete, bool isPaused)
        {
            if (_statusPill == null)
            {
                return;
            }

            _statusPill.RemoveFromClassList("status-pill--live");
            _statusPill.RemoveFromClassList("status-pill--paused");
            _statusPill.RemoveFromClassList("status-pill--final");

            if (isComplete)
            {
                _statusPill.text = "FINAL";
                _statusPill.AddToClassList("status-pill--final");
            }
            else if (isPaused)
            {
                _statusPill.text = "PAUSED";
                _statusPill.AddToClassList("status-pill--paused");
            }
            else
            {
                _statusPill.text = "LIVE";
                _statusPill.AddToClassList("status-pill--live");
            }
        }

        private void UpdateBeatStrip(int possessionNumber, int activeBeatIndex, bool isComplete)
        {
            for (var i = 0; i < _beatLabels.Length; i++)
            {
                var label = _beatLabels[i];
                if (label == null)
                {
                    continue;
                }

                label.RemoveFromClassList("beat-step--active");
                label.RemoveFromClassList("beat-step--done");

                if (possessionNumber == 0)
                {
                    continue;
                }

                if (isComplete || i < activeBeatIndex)
                {
                    label.AddToClassList("beat-step--done");
                }
                else if (i == activeBeatIndex)
                {
                    label.AddToClassList("beat-step--active");
                }
            }
        }

        private void UpdatePlaybackControls(bool isPaused, double speedMultiplier, int possessionNumber, bool isComplete)
        {
            if (_playPauseButton != null)
            {
                _playPauseButton.text = isComplete ? "FINAL" : (isPaused ? "PLAY" : "PAUSE");
                _playPauseButton.SetEnabled(!isComplete);
                _playPauseButton.EnableInClassList("ctrl-btn--primary", !isPaused && !isComplete);
                _playPauseButton.EnableInClassList("ctrl-btn--paused", isPaused && !isComplete);
            }

            for (var i = 0; i < _speedButtons.Length; i++)
            {
                var btn = _speedButtons[i];
                if (btn == null)
                {
                    continue;
                }

                var isActive = Math.Abs(speedMultiplier - SpeedOptions[i]) < 0.01;
                btn.EnableInClassList("speed-btn--active", isActive);
            }

            if (_playbackMeta != null)
            {
                var speedLabel = speedMultiplier % 1.0 == 0.0
                    ? $"{(int)speedMultiplier}×"
                    : $"{speedMultiplier:0.#}×";
                _playbackMeta.text = $"POSS {possessionNumber} · {speedLabel}";
            }
        }

        private void OnPlayPauseClicked()
        {
            PlayPauseToggled?.Invoke();
        }

        private void OnViewportGeometryChanged(GeometryChangedEvent evt)
        {
            SyncCourtCamera();
        }

        private void SyncCourtCamera()
        {
            if (courtCamera == null || _courtViewport == null || _courtViewport.panel == null)
            {
                return;
            }

            var panelBound = _courtViewport.panel.visualTree.worldBound;
            var viewportBound = _courtViewport.worldBound;
            _lastScreenWidth = Screen.width;
            _lastScreenHeight = Screen.height;
            _lastViewportBound = viewportBound;

            var cameraRect = CourtCoordinateMapper.ComputeCameraRect(viewportBound, panelBound);
            courtCamera.rect = cameraRect;
            courtCamera.orthographic = true;
            courtCamera.orthographicSize = CourtCoordinateMapper.ComputeOrthographicSize(
                cameraRect,
                Screen.width,
                Screen.height);
        }
    }
}
