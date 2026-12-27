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

        private ScorebugSideView? _awaySide;
        private ScorebugSideView? _homeSide;

        private Label? _statusPill;
        private Label? _periodLabel;
        private Label? _matchClockLabel;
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

            _awaySide = new ScorebugSideView(_root, "away");
            _homeSide = new ScorebugSideView(_root, "home");

            _statusPill = _root.Q<Label>("live-status-pill");
            _periodLabel = _root.Q<Label>("period-label");
            _matchClockLabel = _root.Q<Label>("match-clock-label");
            _shotClockLabel = _root.Q<Label>("shot-clock-label");
            _possessionPill = _root.Q<Label>("possession-pill");
            _playbackMeta = _root.Q<Label>("playback-meta");
            _pbpCountBadge = _root.Q<Label>("pbp-count-badge");
            _pbpScroll = _root.Q<ScrollView>("pbp-scroll");

            EnableRichText(_matchClockLabel);
            EnableRichText(_shotClockLabel);
            EnableRichText(_playbackMeta);
            EnableRichText(_pbpCountBadge);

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

            _homeSide?.Bind(_homeAbbr, home.Name.ToUpperInvariant());
            _awaySide?.Bind(_awayAbbr, away.Name.ToUpperInvariant());

            if (_pbpScroll != null)
            {
                _pbpScroll.Clear();
            }

            if (_pbpCountBadge != null)
            {
                _pbpCountBadge.text = FormatTabularDigits("0");
            }

            SyncCourtCamera();
        }

        public void ApplyFrame(LiveMatchFrame frame)
        {
            var sb = frame.Scorebug;

            _homeSide?.Update(sb.HomeScore, sb.HomePeriodFouls, sb.HomeTimeouts.Remaining, sb.HomeInBonus);
            _awaySide?.Update(sb.AwayScore, sb.AwayPeriodFouls, sb.AwayTimeouts.Remaining, sb.AwayInBonus);

            if (_periodLabel != null)
            {
                _periodLabel.text = sb.PeriodLabel;
            }

            if (_matchClockLabel != null)
            {
                _matchClockLabel.text = FormatTabularDigits(sb.ClockText);
            }

            if (_shotClockLabel != null)
            {
                _shotClockLabel.text = FormatTabularDigits(sb.ShotClockText);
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

                var scoreChip = new Label(FormatTabularDigits(entry.ScoreText));
                scoreChip.enableRichText = true;
                scoreChip.AddToClassList("pbp-score-chip");
                footer.Add(scoreChip);

                row.Add(footer);
                _pbpScroll.Add(row);
                lastRow = row;
                _pbpCount++;
            }

            if (_pbpCountBadge != null)
            {
                _pbpCountBadge.text = FormatTabularDigits(_pbpCount.ToString());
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
                _playbackMeta.text = FormatTabularDigits($"POSS {possessionNumber} · {speedLabel}");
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

        private static void EnableRichText(Label? label)
        {
            if (label != null)
            {
                label.enableRichText = true;
            }
        }

        private static string FormatTabularDigits(string text)
        {
            if (string.IsNullOrEmpty(text))
            {
                return text;
            }

            var sb = new System.Text.StringBuilder(text.Length + 24);
            var inDigits = false;
            for (var i = 0; i < text.Length; i++)
            {
                var c = text[i];
                var isDigit = c >= '0' && c <= '9';
                if (isDigit && !inDigits)
                {
                    sb.Append("<mspace=0.62em>");
                    inDigits = true;
                }
                else if (!isDigit && inDigits)
                {
                    sb.Append("</mspace>");
                    inDigits = false;
                }

                sb.Append(c);
            }

            if (inDigits)
            {
                sb.Append("</mspace>");
            }

            return sb.ToString();
        }

        private sealed class ScorebugSideView
        {
            private readonly Label? _abbrLabel;
            private readonly Label? _nameLabel;
            private readonly Label? _foulsLabel;
            private readonly Label? _timeoutsLabel;
            private readonly Label? _bonusLabel;
            private readonly Label? _scoreLabel;

            public ScorebugSideView(VisualElement root, string prefix)
            {
                _abbrLabel = root.Q<Label>($"{prefix}-abbr-label");
                _nameLabel = root.Q<Label>($"{prefix}-name-label");
                _foulsLabel = root.Q<Label>($"{prefix}-fouls-label");
                _timeoutsLabel = root.Q<Label>($"{prefix}-timeouts-label");
                _bonusLabel = root.Q<Label>($"{prefix}-bonus-label");
                _scoreLabel = root.Q<Label>($"{prefix}-score-label");

                EnableRichText(_foulsLabel);
                EnableRichText(_timeoutsLabel);
                EnableRichText(_scoreLabel);
            }

            public void Bind(string abbreviation, string displayName)
            {
                if (_abbrLabel != null)
                {
                    _abbrLabel.text = abbreviation;
                }

                if (_nameLabel != null)
                {
                    _nameLabel.text = displayName;
                }
            }

            public void Update(int score, int periodFouls, int timeoutsRemaining, bool inBonus)
            {
                if (_scoreLabel != null)
                {
                    _scoreLabel.text = FormatTabularDigits(score.ToString());
                }

                if (_foulsLabel != null)
                {
                    _foulsLabel.text = FormatTabularDigits($"PF {periodFouls}");
                }

                if (_timeoutsLabel != null)
                {
                    _timeoutsLabel.text = FormatTabularDigits($"TO {timeoutsRemaining}");
                }

                if (_bonusLabel != null)
                {
                    _bonusLabel.EnableInClassList("bonus-chip--hidden", !inBonus);
                }
            }
        }
    }
}
