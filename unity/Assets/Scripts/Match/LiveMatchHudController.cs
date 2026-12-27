using System;
using System.Collections.Generic;
using System.Text;
using Frontcourt.Core.Choreography;
using Frontcourt.Core.Domain;
using UnityEngine;
using UnityEngine.UIElements;

namespace Frontcourt.Unity.MatchViewer
{
    [RequireComponent(typeof(UIDocument))]
    public sealed class LiveMatchHudController : MonoBehaviour
    {
        public const string TabPlayByPlay = "pbp";
        public const string TabBoxScore = "boxscore";
        public const string TabLineup = "lineup";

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
        private Button? _timeoutButton;
        private Button? _simToEndButton;
        private Button? _newMatchButton;

        private VisualElement? _finalSummaryCard;
        private Label? _finalSummaryHeadline;
        private Label? _finalSummarySubline;
        private Label? _coachFeedbackBar;

        private Button? _tabPbpButton;
        private Button? _tabBoxScoreButton;
        private Button? _tabLineupButton;
        private VisualElement? _pbpView;
        private VisualElement? _boxScoreView;
        private VisualElement? _lineupView;

        private VisualElement? _boxScoreHomeSection;
        private VisualElement? _boxScoreAwaySection;
        private BoxScoreTableView? _homeBoxTable;
        private BoxScoreTableView? _awayBoxTable;

        private Label? _lineupPendingLabel;
        private Label? _lineupSelectionLabel;
        private Button? _confirmSubButton;
        private Label? _lineupCourtHeader;
        private Label? _lineupBenchHeader;
        private VisualElement? _lineupCourtList;
        private VisualElement? _lineupBenchList;

        private readonly Label?[] _beatLabels = new Label?[6];
        private readonly Button?[] _speedButtons = new Button?[SpeedOptions.Length];
        private readonly Action[] _speedHandlers = new Action[SpeedOptions.Length];
        private readonly Dictionary<string, LineupRowView> _homeLineupRows =
            new Dictionary<string, LineupRowView>(StringComparer.Ordinal);
        private readonly Dictionary<string, Player> _homePlayersById =
            new Dictionary<string, Player>(StringComparer.Ordinal);

        private string _homeAbbr = "CRM";
        private string _awayAbbr = "RYL";
        private string _homeName = "CRIMSON HAWKS";
        private string _awayName = "ROYAL HARBOR";
        private string _activeTab = TabPlayByPlay;
        private string? _selectedOutgoingId;
        private string? _selectedIncomingId;
        private int _pbpCount;
        private int _foulOutLimit = 6;
        private bool _isMatchComplete;
        private int _lastScreenWidth;
        private int _lastScreenHeight;
        private Rect _lastViewportBound;

        public string ActiveTab => _activeTab;
        public string? SelectedOutgoingId => _selectedOutgoingId;
        public string? SelectedIncomingId => _selectedIncomingId;

        public event Action? PlayPauseToggled;
        public event Action<double>? SpeedSelected;
        public event Action? TimeoutRequested;
        public event Action<string, string>? SubstitutionRequested;
        public event Action? SimToEndRequested;
        public event Action? NewSeededMatchRequested;

        public void SetCourtCamera(Camera cameraRef)
        {
            courtCamera = cameraRef;
            SyncCourtCamera();
        }

        public void SelectTab(string tabId)
        {
            if (tabId != TabPlayByPlay && tabId != TabBoxScore && tabId != TabLineup)
            {
                return;
            }

            _activeTab = tabId;
            ApplyActiveTabVisuals();
        }

        public void ClearSubstitutionSelection()
        {
            _selectedOutgoingId = null;
            _selectedIncomingId = null;
            RefreshLineupSelectionHighlights();
        }

        public void ShowCoachFeedback(string message, bool isError = false)
        {
            if (_coachFeedbackBar == null)
            {
                return;
            }

            if (string.IsNullOrWhiteSpace(message))
            {
                _coachFeedbackBar.text = string.Empty;
                _coachFeedbackBar.AddToClassList("is-hidden");
                _coachFeedbackBar.RemoveFromClassList("coach-feedback--error");
                return;
            }

            _coachFeedbackBar.text = message;
            _coachFeedbackBar.RemoveFromClassList("is-hidden");
            _coachFeedbackBar.EnableInClassList("coach-feedback--error", isError);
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

            _finalSummaryCard = _root.Q<VisualElement>("final-summary-card");
            _finalSummaryHeadline = _root.Q<Label>("final-summary-headline");
            _finalSummarySubline = _root.Q<Label>("final-summary-subline");
            _coachFeedbackBar = _root.Q<Label>("coach-feedback-bar");

            _pbpView = _root.Q<VisualElement>("pbp-view");
            _boxScoreView = _root.Q<VisualElement>("boxscore-view");
            _lineupView = _root.Q<VisualElement>("lineup-view");
            _boxScoreHomeSection = _root.Q<VisualElement>("boxscore-home-section");
            _boxScoreAwaySection = _root.Q<VisualElement>("boxscore-away-section");

            _lineupPendingLabel = _root.Q<Label>("lineup-pending-label");
            _lineupSelectionLabel = _root.Q<Label>("lineup-selection-label");
            _lineupCourtHeader = _root.Q<Label>("lineup-court-header");
            _lineupBenchHeader = _root.Q<Label>("lineup-bench-header");
            _lineupCourtList = _root.Q<VisualElement>("lineup-court-list");
            _lineupBenchList = _root.Q<VisualElement>("lineup-bench-list");

            EnableRichText(_matchClockLabel);
            EnableRichText(_shotClockLabel);
            EnableRichText(_playbackMeta);
            EnableRichText(_pbpCountBadge);
            EnableRichText(_finalSummarySubline);

            _playPauseButton = _root.Q<Button>("play-pause-btn");
            if (_playPauseButton != null)
            {
                _playPauseButton.clicked += OnPlayPauseClicked;
            }

            _timeoutButton = _root.Q<Button>("timeout-btn");
            if (_timeoutButton != null)
            {
                _timeoutButton.clicked += OnTimeoutClicked;
            }

            _simToEndButton = _root.Q<Button>("sim-to-end-btn");
            if (_simToEndButton != null)
            {
                _simToEndButton.clicked += OnSimToEndClicked;
            }

            _newMatchButton = _root.Q<Button>("new-match-btn");
            if (_newMatchButton != null)
            {
                _newMatchButton.clicked += OnNewMatchClicked;
            }

            _confirmSubButton = _root.Q<Button>("confirm-sub-btn");
            if (_confirmSubButton != null)
            {
                _confirmSubButton.clicked += OnConfirmSubClicked;
            }

            _tabPbpButton = _root.Q<Button>("tab-pbp");
            if (_tabPbpButton != null)
            {
                _tabPbpButton.clicked += OnTabPbpClicked;
            }

            _tabBoxScoreButton = _root.Q<Button>("tab-boxscore");
            if (_tabBoxScoreButton != null)
            {
                _tabBoxScoreButton.clicked += OnTabBoxScoreClicked;
            }

            _tabLineupButton = _root.Q<Button>("tab-lineup");
            if (_tabLineupButton != null)
            {
                _tabLineupButton.clicked += OnTabLineupClicked;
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

            ApplyActiveTabVisuals();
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

            if (_timeoutButton != null)
            {
                _timeoutButton.clicked -= OnTimeoutClicked;
            }

            if (_simToEndButton != null)
            {
                _simToEndButton.clicked -= OnSimToEndClicked;
            }

            if (_newMatchButton != null)
            {
                _newMatchButton.clicked -= OnNewMatchClicked;
            }

            if (_confirmSubButton != null)
            {
                _confirmSubButton.clicked -= OnConfirmSubClicked;
            }

            if (_tabPbpButton != null)
            {
                _tabPbpButton.clicked -= OnTabPbpClicked;
            }

            if (_tabBoxScoreButton != null)
            {
                _tabBoxScoreButton.clicked -= OnTabBoxScoreClicked;
            }

            if (_tabLineupButton != null)
            {
                _tabLineupButton.clicked -= OnTabLineupClicked;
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

        public void BindMatch(Franchise home, Franchise away, int foulOutLimit)
        {
            _homeAbbr = home.Abbreviation.ToUpperInvariant();
            _awayAbbr = away.Abbreviation.ToUpperInvariant();
            _homeName = home.Name.ToUpperInvariant();
            _awayName = away.Name.ToUpperInvariant();
            _foulOutLimit = foulOutLimit;
            _isMatchComplete = false;
            _pbpCount = 0;
            _selectedOutgoingId = null;
            _selectedIncomingId = null;

            _homeSide?.Bind(_homeAbbr, _homeName);
            _awaySide?.Bind(_awayAbbr, _awayName);

            _homePlayersById.Clear();
            for (var i = 0; i < home.Roster.Players.Count; i++)
            {
                var p = home.Roster.Players[i];
                _homePlayersById[p.Id] = p;
            }

            if (_pbpScroll != null)
            {
                _pbpScroll.Clear();
            }

            if (_pbpCountBadge != null)
            {
                _pbpCountBadge.text = FormatTabularDigits("0");
            }

            if (_boxScoreHomeSection != null)
            {
                _homeBoxTable = new BoxScoreTableView(_boxScoreHomeSection, home, isHome: true);
            }

            if (_boxScoreAwaySection != null)
            {
                _awayBoxTable = new BoxScoreTableView(_boxScoreAwaySection, away, isHome: false);
            }

            BuildHomeLineupRows(home);
            ShowCoachFeedback(string.Empty);
            _finalSummaryCard?.AddToClassList("is-hidden");
            SyncCourtCamera();
        }

        public void ApplyState(
            LiveMatchFrame frame,
            MatchBoxScore boxScore,
            Lineup homeLineup,
            Lineup awayLineup,
            IReadOnlyList<PendingSubstitution> pendingHomeSubs,
            bool isAtStoppage,
            ulong seed)
        {
            var sb = frame.Scorebug;
            _isMatchComplete = sb.IsComplete;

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
            UpdatePlaybackControls(frame.IsPaused, frame.SpeedMultiplier, frame.PossessionNumber, sb.IsComplete, sb.HomeTimeouts.Remaining);

            _homeBoxTable?.Update(boxScore.Home, homeLineup);
            _awayBoxTable?.Update(boxScore.Away, awayLineup);

            UpdateLineupPanel(boxScore.Home, homeLineup, pendingHomeSubs, isAtStoppage);
            UpdateFinalSummary(sb, frame.PossessionNumber, seed);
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
                _pbpScroll.schedule.Execute(() =>
                {
                    if (_pbpScroll != null && target.parent == _pbpScroll.contentContainer)
                    {
                        _pbpScroll.ScrollTo(target);
                    }
                });
            }
        }

        private void BuildHomeLineupRows(Franchise home)
        {
            _homeLineupRows.Clear();
            _lineupCourtList?.Clear();
            _lineupBenchList?.Clear();

            for (var i = 0; i < home.Roster.Players.Count; i++)
            {
                var player = home.Roster.Players[i];
                var capturedId = player.Id;
                var rowView = new LineupRowView(player, () => OnLineupPlayerClicked(capturedId));
                _homeLineupRows[player.Id] = rowView;
            }
        }

        private void OnLineupPlayerClicked(string playerId)
        {
            if (!_homeLineupRows.TryGetValue(playerId, out var rowView))
            {
                return;
            }

            if (rowView.IsOnCourt)
            {
                _selectedOutgoingId = string.Equals(_selectedOutgoingId, playerId, StringComparison.Ordinal)
                    ? null
                    : playerId;
            }
            else if (!rowView.IsFouledOut)
            {
                _selectedIncomingId = string.Equals(_selectedIncomingId, playerId, StringComparison.Ordinal)
                    ? null
                    : playerId;
            }

            RefreshLineupSelectionHighlights();
        }

        private void UpdateLineupPanel(
            FranchiseBoxScore homeBox,
            Lineup homeLineup,
            IReadOnlyList<PendingSubstitution> pendingSubs,
            bool isAtStoppage)
        {
            if (_lineupCourtList == null || _lineupBenchList == null)
            {
                return;
            }

            var queuedIds = new HashSet<string>(StringComparer.Ordinal);
            if (_lineupPendingLabel != null)
            {
                if (pendingSubs.Count == 0)
                {
                    _lineupPendingLabel.text = isAtStoppage
                        ? "STOPPAGE · Substitutions apply immediately"
                        : "No pending substitutions";
                }
                else
                {
                    var sb = new StringBuilder();
                    sb.Append("PENDING: ");
                    for (var i = 0; i < pendingSubs.Count; i++)
                    {
                        var sub = pendingSubs[i];
                        queuedIds.Add(sub.OutgoingPlayerId);
                        queuedIds.Add(sub.IncomingPlayerId);
                        if (i > 0)
                        {
                            sb.Append(" · ");
                        }

                        var outNum = _homePlayersById.TryGetValue(sub.OutgoingPlayerId, out var outP) ? $"#{outP.JerseyNumber}" : sub.OutgoingPlayerId;
                        var inNum = _homePlayersById.TryGetValue(sub.IncomingPlayerId, out var inP) ? $"#{inP.JerseyNumber}" : sub.IncomingPlayerId;
                        sb.Append($"{outNum}→{inNum}");
                    }

                    _lineupPendingLabel.text = sb.ToString();
                }
            }

            var statsById = new Dictionary<string, PlayerBoxScore>(homeBox.Players.Count, StringComparer.Ordinal);
            for (var i = 0; i < homeBox.Players.Count; i++)
            {
                statsById[homeBox.Players[i].PlayerId] = homeBox.Players[i];
            }

            if (_selectedOutgoingId != null && !homeLineup.Contains(_selectedOutgoingId))
            {
                _selectedOutgoingId = null;
            }

            if (_selectedIncomingId != null &&
                (homeLineup.Contains(_selectedIncomingId) ||
                 (statsById.TryGetValue(_selectedIncomingId, out var inStats) && inStats.PersonalFouls >= _foulOutLimit)))
            {
                _selectedIncomingId = null;
            }

            var courtCount = 0;
            var benchCount = 0;

            for (var i = 0; i < homeBox.Players.Count; i++)
            {
                var ps = homeBox.Players[i];
                if (!_homeLineupRows.TryGetValue(ps.PlayerId, out var rowView))
                {
                    continue;
                }

                var onCourt = homeLineup.Contains(ps.PlayerId);
                var fouledOut = ps.PersonalFouls >= _foulOutLimit;
                var isQueued = queuedIds.Contains(ps.PlayerId);
                rowView.Update(ps, onCourt, fouledOut, isQueued);

                var targetList = onCourt ? _lineupCourtList : _lineupBenchList;
                if (rowView.Root.parent != targetList)
                {
                    targetList.Add(rowView.Root);
                }

                if (onCourt)
                {
                    courtCount++;
                }
                else
                {
                    benchCount++;
                }
            }

            if (_lineupCourtHeader != null)
            {
                _lineupCourtHeader.text = $"ON COURT ({courtCount})";
            }

            if (_lineupBenchHeader != null)
            {
                _lineupBenchHeader.text = $"BENCH ({benchCount})";
            }

            if (_confirmSubButton != null)
            {
                _confirmSubButton.text = isAtStoppage ? "SUB NOW" : "QUEUE SUB";
            }

            RefreshLineupSelectionHighlights();
        }

        private void RefreshLineupSelectionHighlights()
        {
            foreach (var kvp in _homeLineupRows)
            {
                var row = kvp.Value;
                row.Root.EnableInClassList(
                    "lineup-row--selected-out",
                    _selectedOutgoingId != null && string.Equals(kvp.Key, _selectedOutgoingId, StringComparison.Ordinal));
                row.Root.EnableInClassList(
                    "lineup-row--selected-in",
                    _selectedIncomingId != null && string.Equals(kvp.Key, _selectedIncomingId, StringComparison.Ordinal));
            }

            if (_lineupSelectionLabel != null)
            {
                if (_selectedOutgoingId != null && _selectedIncomingId != null &&
                    _homePlayersById.TryGetValue(_selectedOutgoingId, out var outP) &&
                    _homePlayersById.TryGetValue(_selectedIncomingId, out var inP))
                {
                    _lineupSelectionLabel.text = $"OUT #{outP.JerseyNumber} {ShortName(outP.Name)}  →  IN #{inP.JerseyNumber} {ShortName(inP.Name)}";
                }
                else if (_selectedOutgoingId != null && _homePlayersById.TryGetValue(_selectedOutgoingId, out var onlyOut))
                {
                    _lineupSelectionLabel.text = $"OUT #{onlyOut.JerseyNumber} {ShortName(onlyOut.Name)} · pick bench player";
                }
                else if (_selectedIncomingId != null && _homePlayersById.TryGetValue(_selectedIncomingId, out var onlyIn))
                {
                    _lineupSelectionLabel.text = $"IN #{onlyIn.JerseyNumber} {ShortName(onlyIn.Name)} · pick on-court player";
                }
                else
                {
                    _lineupSelectionLabel.text = "Select 1 on-court & 1 bench player";
                }
            }

            if (_confirmSubButton != null)
            {
                _confirmSubButton.SetEnabled(!_isMatchComplete && _selectedOutgoingId != null && _selectedIncomingId != null);
            }
        }

        private void UpdateFinalSummary(LiveScorebugState sb, int possessionNumber, ulong seed)
        {
            if (_finalSummaryCard == null)
            {
                return;
            }

            if (!sb.IsComplete)
            {
                _finalSummaryCard.AddToClassList("is-hidden");
                return;
            }

            _finalSummaryCard.RemoveFromClassList("is-hidden");

            if (_finalSummaryHeadline != null)
            {
                var winnerText = sb.HomeScore >= sb.AwayScore
                    ? $"{_homeName} WIN {sb.HomeScore} - {sb.AwayScore}"
                    : $"{_awayName} WIN {sb.AwayScore} - {sb.HomeScore}";
                _finalSummaryHeadline.text = $"FINAL · {winnerText}";
            }

            if (_finalSummarySubline != null)
            {
                _finalSummarySubline.text = FormatTabularDigits($"SEED {seed} · {sb.PeriodLabel} · {possessionNumber} POSSESSIONS");
            }
        }

        private void ApplyActiveTabVisuals()
        {
            var showPbp = _activeTab == TabPlayByPlay;
            var showBox = _activeTab == TabBoxScore;
            var showLineup = _activeTab == TabLineup;

            _pbpView?.EnableInClassList("is-hidden", !showPbp);
            _boxScoreView?.EnableInClassList("is-hidden", !showBox);
            _lineupView?.EnableInClassList("is-hidden", !showLineup);

            _tabPbpButton?.EnableInClassList("studio-tab--active", showPbp);
            _tabBoxScoreButton?.EnableInClassList("studio-tab--active", showBox);
            _tabLineupButton?.EnableInClassList("studio-tab--active", showLineup);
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

        private void UpdatePlaybackControls(
            bool isPaused,
            double speedMultiplier,
            int possessionNumber,
            bool isComplete,
            int homeTimeoutsRemaining)
        {
            if (_playPauseButton != null)
            {
                _playPauseButton.text = isComplete ? "FINAL" : (isPaused ? "PLAY" : "PAUSE");
                _playPauseButton.SetEnabled(!isComplete);
                _playPauseButton.EnableInClassList("ctrl-btn--primary", !isPaused && !isComplete);
                _playPauseButton.EnableInClassList("ctrl-btn--paused", isPaused && !isComplete);
            }

            if (_timeoutButton != null)
            {
                _timeoutButton.text = $"TIMEOUT ({homeTimeoutsRemaining})";
                _timeoutButton.SetEnabled(!isComplete && homeTimeoutsRemaining > 0);
            }

            if (_simToEndButton != null)
            {
                _simToEndButton.SetEnabled(!isComplete);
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

        private void OnPlayPauseClicked() => PlayPauseToggled?.Invoke();
        private void OnTimeoutClicked() => TimeoutRequested?.Invoke();
        private void OnSimToEndClicked() => SimToEndRequested?.Invoke();
        private void OnNewMatchClicked() => NewSeededMatchRequested?.Invoke();
        private void OnTabPbpClicked() => SelectTab(TabPlayByPlay);
        private void OnTabBoxScoreClicked() => SelectTab(TabBoxScore);
        private void OnTabLineupClicked() => SelectTab(TabLineup);

        private void OnConfirmSubClicked()
        {
            if (_selectedOutgoingId != null && _selectedIncomingId != null)
            {
                SubstitutionRequested?.Invoke(_selectedOutgoingId, _selectedIncomingId);
            }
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

        private static string FormatMinutes(int seconds)
        {
            return $"{seconds / 60}:{seconds % 60:D2}";
        }

        private static string ShortName(string fullName)
        {
            var spaceIdx = fullName.IndexOf(' ');
            if (spaceIdx <= 0 || spaceIdx + 1 >= fullName.Length)
            {
                return fullName;
            }

            return $"{fullName[0]}. {fullName.Substring(spaceIdx + 1)}";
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

            var sb = new StringBuilder(text.Length + 24);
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

        private sealed class BoxScoreTableView
        {
            private readonly Label _teamPointsLabel;
            private readonly Dictionary<string, BoxScoreRowCells> _rowsByPlayerId =
                new Dictionary<string, BoxScoreRowCells>(StringComparer.Ordinal);
            private readonly BoxScoreRowCells _totalRow;

            public BoxScoreTableView(VisualElement container, Franchise franchise, bool isHome)
            {
                container.Clear();

                var headerBar = new VisualElement();
                headerBar.AddToClassList("bs-team-header");
                headerBar.AddToClassList(isHome ? "bs-team-header--home" : "bs-team-header--away");
                var titleLabel = new Label($"{franchise.Name.ToUpperInvariant()} ({franchise.Abbreviation.ToUpperInvariant()})");
                titleLabel.AddToClassList("bs-team-title");
                _teamPointsLabel = new Label("0 PTS");
                _teamPointsLabel.AddToClassList("bs-team-pts");
                EnableRichText(_teamPointsLabel);
                headerBar.Add(titleLabel);
                headerBar.Add(_teamPointsLabel);
                container.Add(headerBar);

                var colHeader = new VisualElement();
                colHeader.AddToClassList("bs-row");
                colHeader.AddToClassList("bs-row--header");
                AddHeaderCell(colHeader, "PLAYER", "bs-col-player");
                AddHeaderCell(colHeader, "MIN", "bs-col-min");
                AddHeaderCell(colHeader, "PTS", "bs-col-pts");
                AddHeaderCell(colHeader, "FG", "bs-col-shot");
                AddHeaderCell(colHeader, "3P", "bs-col-shot");
                AddHeaderCell(colHeader, "FT", "bs-col-shot");
                AddHeaderCell(colHeader, "REB", "bs-col-stat");
                AddHeaderCell(colHeader, "AST", "bs-col-stat");
                AddHeaderCell(colHeader, "STL", "bs-col-stat");
                AddHeaderCell(colHeader, "BLK", "bs-col-stat");
                AddHeaderCell(colHeader, "TOV", "bs-col-stat");
                AddHeaderCell(colHeader, "PF", "bs-col-stat");
                container.Add(colHeader);

                for (var i = 0; i < franchise.Roster.Players.Count; i++)
                {
                    var p = franchise.Roster.Players[i];
                    var row = new BoxScoreRowCells($"#{p.JerseyNumber} {ShortName(p.Name)}", isTotal: false);
                    _rowsByPlayerId[p.Id] = row;
                    container.Add(row.Root);
                }

                _totalRow = new BoxScoreRowCells("TOTAL", isTotal: true);
                container.Add(_totalRow.Root);
            }

            public void Update(FranchiseBoxScore boxScore, Lineup activeLineup)
            {
                _teamPointsLabel.text = FormatTabularDigits($"{boxScore.Points} PTS");

                for (var i = 0; i < boxScore.Players.Count; i++)
                {
                    var ps = boxScore.Players[i];
                    if (!_rowsByPlayerId.TryGetValue(ps.PlayerId, out var row))
                    {
                        continue;
                    }

                    row.Root.EnableInClassList("bs-row--on-court", activeLineup.Contains(ps.PlayerId));
                    row.Update(
                        ps.SecondsPlayed,
                        ps.Points,
                        ps.FieldGoalsMade, ps.FieldGoalsAttempted,
                        ps.ThreePointersMade, ps.ThreePointersAttempted,
                        ps.FreeThrowsMade, ps.FreeThrowsAttempted,
                        ps.TotalRebounds,
                        ps.Assists,
                        ps.Steals,
                        ps.Blocks,
                        ps.Turnovers,
                        ps.PersonalFouls);
                }

                _totalRow.Update(
                    boxScore.TotalSecondsPlayed,
                    boxScore.Points,
                    boxScore.FieldGoalsMade, boxScore.FieldGoalsAttempted,
                    boxScore.ThreePointersMade, boxScore.ThreePointersAttempted,
                    boxScore.FreeThrowsMade, boxScore.FreeThrowsAttempted,
                    boxScore.TotalRebounds,
                    boxScore.Assists,
                    boxScore.Steals,
                    boxScore.Blocks,
                    boxScore.Turnovers,
                    boxScore.PersonalFouls);
            }

            private static void AddHeaderCell(VisualElement row, string text, string widthClass)
            {
                var label = new Label(text);
                label.AddToClassList("bs-cell");
                label.AddToClassList("bs-cell--header");
                label.AddToClassList(widthClass);
                row.Add(label);
            }
        }

        private sealed class BoxScoreRowCells
        {
            public VisualElement Root { get; }
            private readonly Label _min;
            private readonly Label _pts;
            private readonly Label _fg;
            private readonly Label _tp;
            private readonly Label _ft;
            private readonly Label _reb;
            private readonly Label _ast;
            private readonly Label _stl;
            private readonly Label _blk;
            private readonly Label _tov;
            private readonly Label _pf;

            public BoxScoreRowCells(string nameText, bool isTotal)
            {
                Root = new VisualElement();
                Root.AddToClassList("bs-row");
                if (isTotal)
                {
                    Root.AddToClassList("bs-row--total");
                }

                var nameLabel = AddCell(Root, nameText, "bs-col-player", isTotal, isPts: false);
                nameLabel.enableRichText = false;
                _min = AddCell(Root, "0:00", "bs-col-min", isTotal, isPts: false);
                _pts = AddCell(Root, "0", "bs-col-pts", isTotal, isPts: true);
                _fg = AddCell(Root, "0-0", "bs-col-shot", isTotal, isPts: false);
                _tp = AddCell(Root, "0-0", "bs-col-shot", isTotal, isPts: false);
                _ft = AddCell(Root, "0-0", "bs-col-shot", isTotal, isPts: false);
                _reb = AddCell(Root, "0", "bs-col-stat", isTotal, isPts: false);
                _ast = AddCell(Root, "0", "bs-col-stat", isTotal, isPts: false);
                _stl = AddCell(Root, "0", "bs-col-stat", isTotal, isPts: false);
                _blk = AddCell(Root, "0", "bs-col-stat", isTotal, isPts: false);
                _tov = AddCell(Root, "0", "bs-col-stat", isTotal, isPts: false);
                _pf = AddCell(Root, "0", "bs-col-stat", isTotal, isPts: false);
            }

            public void Update(
                int seconds, int pts,
                int fgm, int fga,
                int tpm, int tpa,
                int ftm, int fta,
                int reb, int ast, int stl, int blk, int tov, int pf)
            {
                _min.text = FormatTabularDigits(FormatMinutes(seconds));
                _pts.text = FormatTabularDigits(pts.ToString());
                _fg.text = FormatTabularDigits($"{fgm}-{fga}");
                _tp.text = FormatTabularDigits($"{tpm}-{tpa}");
                _ft.text = FormatTabularDigits($"{ftm}-{fta}");
                _reb.text = FormatTabularDigits(reb.ToString());
                _ast.text = FormatTabularDigits(ast.ToString());
                _stl.text = FormatTabularDigits(stl.ToString());
                _blk.text = FormatTabularDigits(blk.ToString());
                _tov.text = FormatTabularDigits(tov.ToString());
                _pf.text = FormatTabularDigits(pf.ToString());
            }

            private static Label AddCell(VisualElement row, string text, string widthClass, bool isTotal, bool isPts)
            {
                var label = new Label(text);
                label.enableRichText = true;
                label.AddToClassList("bs-cell");
                label.AddToClassList(widthClass);
                if (isTotal)
                {
                    label.AddToClassList("bs-cell--total");
                }
                else if (isPts)
                {
                    label.AddToClassList("bs-cell--pts");
                }

                row.Add(label);
                return label;
            }
        }

        private sealed class LineupRowView
        {
            public VisualElement Root { get; }
            public bool IsOnCourt { get; private set; }
            public bool IsFouledOut { get; private set; }

            private readonly Label _jerseyLabel;
            private readonly Label _statsLabel;
            private readonly Label _badgeLabel;

            public LineupRowView(Player player, Action onClicked)
            {
                Root = new VisualElement();
                Root.AddToClassList("lineup-row");
                Root.RegisterCallback<ClickEvent>(_ => onClicked());

                var left = new VisualElement();
                left.AddToClassList("lineup-row-left");

                _jerseyLabel = new Label($"#{player.JerseyNumber}");
                _jerseyLabel.AddToClassList("lineup-jersey");
                left.Add(_jerseyLabel);

                var posLabel = new Label(player.PrimaryPosition.ToString());
                posLabel.AddToClassList("lineup-pos");
                left.Add(posLabel);

                var nameLabel = new Label(player.Name);
                nameLabel.AddToClassList("lineup-name");
                left.Add(nameLabel);

                Root.Add(left);

                _statsLabel = new Label("0:00 · 0P · 0PF");
                _statsLabel.enableRichText = true;
                _statsLabel.AddToClassList("lineup-stats");
                Root.Add(_statsLabel);

                _badgeLabel = new Label();
                _badgeLabel.AddToClassList("lineup-badge");
                _badgeLabel.AddToClassList("is-hidden");
                Root.Add(_badgeLabel);
            }

            public void Update(PlayerBoxScore stats, bool isOnCourt, bool isFouledOut, bool isQueued)
            {
                IsOnCourt = isOnCourt;
                IsFouledOut = isFouledOut;

                _jerseyLabel.EnableInClassList("lineup-jersey--bench", !isOnCourt);
                Root.EnableInClassList("lineup-row--fouled-out", isFouledOut);
                _statsLabel.text = FormatTabularDigits($"{FormatMinutes(stats.SecondsPlayed)} · {stats.Points}P · {stats.PersonalFouls}PF");

                if (isFouledOut)
                {
                    _badgeLabel.text = "OUT";
                    _badgeLabel.AddToClassList("lineup-badge--out");
                    _badgeLabel.RemoveFromClassList("is-hidden");
                }
                else if (isQueued)
                {
                    _badgeLabel.text = "QUEUED";
                    _badgeLabel.RemoveFromClassList("lineup-badge--out");
                    _badgeLabel.RemoveFromClassList("is-hidden");
                }
                else
                {
                    _badgeLabel.AddToClassList("is-hidden");
                }
            }
        }
    }
}
