class_name LiveMatchHud
extends RefCounted

const TAB_PBP: String = "pbp"
const TAB_BOX_SCORE: String = "boxscore"
const TAB_LINEUP: String = "lineup"
const BEAT_NAMES: Array[String] = ["INBOUND", "ADVANCE", "SET", "PASS", "ACTION", "RESOLVE"]

const COL_BG: Color = Color("#080A0F")
const COL_PANEL: Color = Color("#0D111A")
const COL_HEADER: Color = Color("#07090E")
const COL_BORDER: Color = Color("#252D3F")
const COL_AWAY_BG: Color = Color("#0D1629")
const COL_HOME_BG: Color = Color("#1C1216")
const COL_HOME: Color = Court2D.DEFAULT_HOME_COLOR
const COL_AWAY: Color = Court2D.DEFAULT_AWAY_COLOR
const COL_GOLD: Color = Color("#FBBF24")
const COL_TEXT: Color = Color("#F8FAFC")
const COL_MUTED: Color = Color("#94A3B8")

signal play_pause_toggled
signal speed_selected(speed_multiplier: float)
signal timeout_requested
signal substitution_requested(outgoing_player_id: String, incoming_player_id: String)
signal sim_quarter_requested
signal sim_clutch_requested
signal sim_to_end_requested
signal new_seeded_match_requested

var root_container: VBoxContainer
var _court_view: Court2D

var _away_badge_lbl: Label
var _away_name_lbl: Label
var _away_fouls_lbl: Label
var _away_to_lbl: Label
var _away_bonus_lbl: Label
var _away_score_lbl: Label

var _home_badge_lbl: Label
var _home_name_lbl: Label
var _home_fouls_lbl: Label
var _home_to_lbl: Label
var _home_bonus_lbl: Label
var _home_score_lbl: Label

var _status_pill: Label
var _period_lbl: Label
var _clock_lbl: Label
var _shot_clock_lbl: Label
var _poss_lbl: Label

var _beat_labels: Array[Label] = []
var _speed_buttons: Array[Button] = []
var _play_pause_btn: Button
var _timeout_btn: Button
var _sim_qtr_btn: Button
var _sim_clutch_btn: Button
var _sim_end_btn: Button
var _new_match_btn: Button
var _feedback_lbl: Label

var _final_card: PanelContainer
var _final_headline: Label
var _final_subline: Label

var _tab_pbp_btn: Button
var _tab_box_btn: Button
var _tab_lineup_btn: Button
var _pbp_view: Control
var _box_view: Control
var _lineup_view: Control

var _pbp_count_lbl: Label
var _pbp_scroll: ScrollContainer
var _pbp_list: VBoxContainer

var _home_box_rows: Dictionary = {}
var _home_box_total_lbl: Label
var _away_box_rows: Dictionary = {}
var _away_box_total_lbl: Label

var _lineup_pending_lbl: Label
var _lineup_selection_lbl: Label
var _confirm_sub_btn: Button
var _lineup_court_hdr: Label
var _lineup_bench_hdr: Label
var _lineup_court_list: VBoxContainer
var _lineup_bench_list: VBoxContainer
var _home_lineup_btns: Dictionary = {}
var _home_players_by_id: Dictionary = {}

var _home_abbr: String = BenchmarkLeagueFactory.EXHIBITION_HOME_ABBR
var _away_abbr: String = BenchmarkLeagueFactory.EXHIBITION_AWAY_ABBR
var _home_name: String = BenchmarkLeagueFactory.EXHIBITION_HOME_NAME.to_upper()
var _away_name: String = BenchmarkLeagueFactory.EXHIBITION_AWAY_NAME.to_upper()
var _active_tab: String = TAB_PBP
var _selected_outgoing_id: String = ""
var _selected_incoming_id: String = ""
var _foul_out_limit: int = 6
var _pbp_count: int = 0
var _is_complete: bool = false
var _last_rendered_revision: int = -1
var _on_court_lookup: Dictionary = {}
var _fouled_out_lookup: Dictionary = {}


class RenderSnapshot extends RefCounted:
	var frame: LiveMatchPlayback.LiveMatchFrame
	var box_score: MatchBoxScore
	var home_lineup: Lineup
	var away_lineup: Lineup
	var pending_home_subs: Array[PendingSubstitution] = []
	var is_at_stoppage: bool = false
	var seed_value: int = 0
	var state_revision: int = 0
	var newly_completed_entries: Array[LiveMatchPlayback.PlayByPlayEntry] = []
	var has_feedback: bool = false
	var feedback_message: String = ""
	var feedback_is_error: bool = false
	var clear_sub_selection: bool = false

	func with_feedback(message: String, is_error: bool = false) -> RenderSnapshot:
		has_feedback = true
		feedback_message = message
		feedback_is_error = is_error
		return self

	func with_entries(entries: Array[LiveMatchPlayback.PlayByPlayEntry]) -> RenderSnapshot:
		newly_completed_entries = entries
		return self

	func with_cleared_sub_selection() -> RenderSnapshot:
		clear_sub_selection = true
		return self


func build_ui(parent: Control) -> void:
	root_container = VBoxContainer.new()
	root_container.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_container.add_theme_constant_override("separation", 0)
	parent.add_child(root_container)

	_build_scorebug(root_container)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 0)
	root_container.add_child(body)

	_build_left_column(body)
	_build_right_column(body)

	select_tab(TAB_PBP)


func bind_match(home: Franchise, away: Franchise, foul_out_limit: int) -> void:
	_home_abbr = home.abbreviation.to_upper()
	_away_abbr = away.abbreviation.to_upper()
	_home_name = home.franchise_name.to_upper()
	_away_name = away.franchise_name.to_upper()
	_foul_out_limit = foul_out_limit
	_pbp_count = 0
	_selected_outgoing_id = ""
	_selected_incoming_id = ""
	_is_complete = false
	_last_rendered_revision = -1

	_away_badge_lbl.text = _away_abbr
	_away_name_lbl.text = _away_name
	_home_badge_lbl.text = _home_abbr
	_home_name_lbl.text = _home_name

	_home_players_by_id.clear()
	for p in home.roster.players:
		_home_players_by_id[p.id] = p

	for child in _pbp_list.get_children():
		_pbp_list.remove_child(child)
		child.free()
	_pbp_count_lbl.text = "0"

	_rebuild_box_table(home, true)
	_rebuild_box_table(away, false)
	_rebuild_home_lineup_rows(home)
	_show_coach_feedback("", false)
	_final_card.visible = false
	_court_view.initialize(_home_abbr, COL_HOME, COL_AWAY)


func render(snapshot: RenderSnapshot) -> void:
	if snapshot == null or snapshot.frame == null:
		return
	if snapshot.clear_sub_selection:
		_clear_substitution_selection()
	_court_view.render_frame(snapshot.frame)
	_apply_frame_and_state(snapshot)
	if not snapshot.newly_completed_entries.is_empty():
		_append_play_by_play(snapshot.newly_completed_entries)
	if snapshot.has_feedback:
		_show_coach_feedback(snapshot.feedback_message, snapshot.feedback_is_error)


func _apply_frame_and_state(snapshot: RenderSnapshot) -> void:
	var frame: LiveMatchPlayback.LiveMatchFrame = snapshot.frame
	var sb: LiveMatchPlayback.LiveScorebugState = frame.scorebug
	_is_complete = sb.is_complete

	_away_score_lbl.text = str(sb.away_score)
	_away_fouls_lbl.text = "FOULS %d" % sb.away_period_fouls
	_away_to_lbl.text = "TO %d" % sb.away_timeouts.remaining
	_away_bonus_lbl.visible = sb.away_in_bonus

	_home_score_lbl.text = str(sb.home_score)
	_home_fouls_lbl.text = "FOULS %d" % sb.home_period_fouls
	_home_to_lbl.text = "TO %d" % sb.home_timeouts.remaining
	_home_bonus_lbl.visible = sb.home_in_bonus

	_period_lbl.text = sb.period_label
	_clock_lbl.text = sb.clock_text
	_shot_clock_lbl.text = sb.shot_clock_text
	_poss_lbl.text = "FINAL" if sb.is_complete else "POSS %s" % (_home_abbr if sb.offense_side == FranchiseSide.Side.HOME else _away_abbr)

	if sb.is_complete:
		_status_pill.text = "FINAL"
		_set_pill_color(_status_pill, Color("#334155"), Color.WHITE)
	elif frame.is_paused:
		_status_pill.text = "PAUSED"
		_set_pill_color(_status_pill, COL_GOLD, Color("#090B10"))
	else:
		_status_pill.text = "LIVE"
		_set_pill_color(_status_pill, COL_HOME, Color.WHITE)

	for i in range(_beat_labels.size()):
		var lbl: Label = _beat_labels[i]
		if frame.possession_number == 0:
			_set_label_box(lbl, Color("#121723"), COL_MUTED, COL_BORDER)
		elif sb.is_complete or i < frame.beat_index:
			_set_label_box(lbl, Color("#17253D"), Color("#BFDBFE"), COL_AWAY)
		elif i == frame.beat_index:
			_set_label_box(lbl, COL_HOME, Color.WHITE, Color("#FF737E"))
		else:
			_set_label_box(lbl, Color("#121723"), COL_MUTED, COL_BORDER)

	_play_pause_btn.text = "FINAL" if sb.is_complete else ("PLAY" if frame.is_paused else "PAUSE")
	_play_pause_btn.disabled = sb.is_complete
	_timeout_btn.text = "TIMEOUT (%d)" % sb.home_timeouts.remaining
	_timeout_btn.disabled = sb.is_complete or sb.home_timeouts.remaining <= 0
	_sim_qtr_btn.disabled = sb.is_complete
	_sim_clutch_btn.disabled = sb.is_complete
	_sim_end_btn.disabled = sb.is_complete

	for i in range(LiveMatchPlayback.SUPPORTED_SPEEDS.size()):
		var active: bool = is_equal_approx(frame.speed_multiplier, LiveMatchPlayback.SUPPORTED_SPEEDS[i])
		_style_button(_speed_buttons[i], COL_AWAY if active else Color("#161D2B"), Color.WHITE if active else COL_MUTED)

	if snapshot.state_revision != _last_rendered_revision:
		_last_rendered_revision = snapshot.state_revision
		_update_box_table(snapshot.box_score.home, snapshot.home_lineup, true)
		_update_box_table(snapshot.box_score.away, snapshot.away_lineup, false)
		_update_lineup_panel(snapshot.box_score.home, snapshot.home_lineup, snapshot.pending_home_subs, snapshot.is_at_stoppage)

	if sb.is_complete:
		_final_card.visible = true
		if sb.home_score >= sb.away_score:
			_final_headline.text = "FINAL · %s WIN %d - %d" % [_home_name, sb.home_score, sb.away_score]
		else:
			_final_headline.text = "FINAL · %s WIN %d - %d" % [_away_name, sb.away_score, sb.home_score]
		_final_subline.text = "SEED %d · %s · %d POSSESSIONS" % [snapshot.seed_value, sb.period_label, frame.possession_number]
	else:
		_final_card.visible = false


func _append_play_by_play(entries: Array[LiveMatchPlayback.PlayByPlayEntry]) -> void:
	if entries.is_empty():
		return
	for entry in entries:
		var row := PanelContainer.new()
		var accent: Color = COL_HOME if entry.offense_side == FranchiseSide.Side.HOME else COL_AWAY
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#121722")
		style.border_width_left = 3
		style.border_color = accent
		style.content_margin_left = 10
		style.content_margin_right = 10
		style.content_margin_top = 6
		style.content_margin_bottom = 6
		row.add_theme_stylebox_override("panel", style)

		var vb := VBoxContainer.new()
		vb.add_theme_constant_override("separation", 3)
		row.add_child(vb)

		var text_lbl := Label.new()
		text_lbl.text = entry.text
		text_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		text_lbl.add_theme_font_size_override("font_size", 12)
		text_lbl.add_theme_color_override("font_color", COL_TEXT)
		vb.add_child(text_lbl)

		var footer := HBoxContainer.new()
		vb.add_child(footer)

		var poss_lbl := Label.new()
		poss_lbl.text = "POSS #%d" % entry.possession_number
		poss_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		poss_lbl.add_theme_font_size_override("font_size", 10)
		poss_lbl.add_theme_color_override("font_color", COL_MUTED)
		footer.add_child(poss_lbl)

		var score_lbl := Label.new()
		score_lbl.text = entry.score_text
		score_lbl.add_theme_font_size_override("font_size", 10)
		score_lbl.add_theme_color_override("font_color", Color("#E2E8F0"))
		footer.add_child(score_lbl)

		_pbp_list.add_child(row)
		_pbp_count += 1

	_pbp_count_lbl.text = str(_pbp_count)
	_pbp_scroll.call_deferred("set_v_scroll", 9999999)


func select_tab(tab_id: String) -> void:
	if tab_id != TAB_PBP and tab_id != TAB_BOX_SCORE and tab_id != TAB_LINEUP:
		return
	_active_tab = tab_id
	_pbp_view.visible = (tab_id == TAB_PBP)
	_box_view.visible = (tab_id == TAB_BOX_SCORE)
	_lineup_view.visible = (tab_id == TAB_LINEUP)
	_style_button(_tab_pbp_btn, COL_HOME if tab_id == TAB_PBP else Color("#121723"), Color.WHITE if tab_id == TAB_PBP else COL_MUTED)
	_style_button(_tab_box_btn, COL_HOME if tab_id == TAB_BOX_SCORE else Color("#121723"), Color.WHITE if tab_id == TAB_BOX_SCORE else COL_MUTED)
	_style_button(_tab_lineup_btn, COL_HOME if tab_id == TAB_LINEUP else Color("#121723"), Color.WHITE if tab_id == TAB_LINEUP else COL_MUTED)


func _clear_substitution_selection() -> void:
	_selected_outgoing_id = ""
	_selected_incoming_id = ""
	_refresh_lineup_selection()


func _show_coach_feedback(message: String, is_error: bool) -> void:
	if message.strip_edges().is_empty():
		_feedback_lbl.visible = false
		_feedback_lbl.text = ""
		return
	_feedback_lbl.visible = true
	_feedback_lbl.text = message
	_feedback_lbl.add_theme_color_override("font_color", Color("#FCA5A5") if is_error else Color("#86EFAC"))


func _build_scorebug(parent: VBoxContainer) -> void:
	var panel := PanelContainer.new()
	var sb_style := StyleBoxFlat.new()
	sb_style.bg_color = COL_HEADER
	sb_style.border_width_top = 3
	sb_style.border_width_bottom = 1
	sb_style.border_color = COL_HOME
	panel.add_theme_stylebox_override("panel", sb_style)
	panel.custom_minimum_size = Vector2(0, 76)
	parent.add_child(panel)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 0)
	panel.add_child(hbox)

	# Away side
	var away_panel := _make_side_panel(COL_AWAY_BG, COL_BORDER, true)
	away_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(away_panel)
	var away_row := HBoxContainer.new()
	away_row.add_theme_constant_override("separation", 12)
	away_panel.add_child(away_row)

	var away_badge := _make_badge(COL_AWAY)
	away_row.add_child(away_badge)
	_away_badge_lbl = away_badge.get_child(0) as Label

	var away_meta := VBoxContainer.new()
	away_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	away_meta.alignment = BoxContainer.ALIGNMENT_CENTER
	away_row.add_child(away_meta)
	_away_name_lbl = _make_label(_away_name, 14, Color("#93C5FD"))
	away_meta.add_child(_away_name_lbl)
	var away_chips := HBoxContainer.new()
	away_chips.add_theme_constant_override("separation", 6)
	away_meta.add_child(away_chips)
	_away_fouls_lbl = _make_chip("FOULS 0", Color("#142238"), Color("#DCE7F7"))
	_away_to_lbl = _make_chip("TO 7", Color("#142238"), Color("#DCE7F7"))
	_away_bonus_lbl = _make_chip("BONUS", COL_GOLD, Color("#090B10"))
	_away_bonus_lbl.visible = false
	away_chips.add_child(_away_fouls_lbl)
	away_chips.add_child(_away_to_lbl)
	away_chips.add_child(_away_bonus_lbl)

	_away_score_lbl = _make_label("0", 38, Color.WHITE)
	_away_score_lbl.custom_minimum_size = Vector2(78, 0)
	_away_score_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	away_row.add_child(_away_score_lbl)

	# Center clock block
	var center_box := VBoxContainer.new()
	center_box.custom_minimum_size = Vector2(260, 0)
	center_box.alignment = BoxContainer.ALIGNMENT_CENTER
	center_box.add_theme_constant_override("separation", 2)
	hbox.add_child(center_box)

	var top_pills := HBoxContainer.new()
	top_pills.alignment = BoxContainer.ALIGNMENT_CENTER
	top_pills.add_theme_constant_override("separation", 8)
	center_box.add_child(top_pills)
	_status_pill = _make_chip("LIVE", COL_HOME, Color.WHITE)
	_period_lbl = _make_label("Q1", 14, Color.WHITE)
	_poss_lbl = _make_chip("POSS %s" % BenchmarkLeagueFactory.EXHIBITION_HOME_ABBR, Color("#1E293B"), Color("#E2E8F0"))
	top_pills.add_child(_status_pill)
	top_pills.add_child(_period_lbl)
	top_pills.add_child(_poss_lbl)

	var clocks := HBoxContainer.new()
	clocks.alignment = BoxContainer.ALIGNMENT_CENTER
	clocks.add_theme_constant_override("separation", 10)
	center_box.add_child(clocks)
	_clock_lbl = _make_label("12:00", 24, Color.WHITE)
	_shot_clock_lbl = _make_label(":24", 18, COL_GOLD)
	clocks.add_child(_clock_lbl)
	clocks.add_child(_shot_clock_lbl)

	# Home side
	var home_panel := _make_side_panel(COL_HOME_BG, COL_BORDER, false)
	home_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hbox.add_child(home_panel)
	var home_row := HBoxContainer.new()
	home_row.add_theme_constant_override("separation", 12)
	home_panel.add_child(home_row)

	_home_score_lbl = _make_label("0", 38, Color.WHITE)
	_home_score_lbl.custom_minimum_size = Vector2(78, 0)
	home_row.add_child(_home_score_lbl)

	var home_meta := VBoxContainer.new()
	home_meta.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	home_meta.alignment = BoxContainer.ALIGNMENT_CENTER
	home_row.add_child(home_meta)
	_home_name_lbl = _make_label(_home_name, 14, Color("#FF8B94"))
	_home_name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	home_meta.add_child(_home_name_lbl)
	var home_chips := HBoxContainer.new()
	home_chips.alignment = BoxContainer.ALIGNMENT_END
	home_chips.add_theme_constant_override("separation", 6)
	home_meta.add_child(home_chips)
	_home_bonus_lbl = _make_chip("BONUS", COL_GOLD, Color("#090B10"))
	_home_bonus_lbl.visible = false
	_home_to_lbl = _make_chip("TO 7", Color("#2B171D"), Color("#FDE4E6"))
	_home_fouls_lbl = _make_chip("FOULS 0", Color("#2B171D"), Color("#FDE4E6"))
	home_chips.add_child(_home_bonus_lbl)
	home_chips.add_child(_home_to_lbl)
	home_chips.add_child(_home_fouls_lbl)

	var home_badge := _make_badge(COL_HOME)
	home_row.add_child(home_badge)
	_home_badge_lbl = home_badge.get_child(0) as Label


func _build_left_column(parent: HBoxContainer) -> void:
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.65
	left.add_theme_constant_override("separation", 0)
	parent.add_child(left)

	var court_wrap := Control.new()
	court_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	court_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.add_child(court_wrap)

	_court_view = Court2D.new()
	_court_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_court_view.initialize(_home_abbr, COL_HOME, COL_AWAY)
	court_wrap.add_child(_court_view)

	# Final summary banner overlaid at center-bottom of court
	_final_card = PanelContainer.new()
	_final_card.visible = false
	var fc_style := StyleBoxFlat.new()
	fc_style.bg_color = Color(0.03, 0.04, 0.07, 0.94)
	fc_style.border_width_top = 2
	fc_style.border_width_bottom = 2
	fc_style.border_width_left = 2
	fc_style.border_width_right = 2
	fc_style.border_color = COL_GOLD
	fc_style.content_margin_left = 18
	fc_style.content_margin_right = 18
	fc_style.content_margin_top = 12
	fc_style.content_margin_bottom = 12
	_final_card.add_theme_stylebox_override("panel", fc_style)
	_final_card.set_anchors_preset(Control.PRESET_CENTER)
	_final_card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_final_card.grow_vertical = Control.GROW_DIRECTION_BOTH
	court_wrap.add_child(_final_card)
	var fc_vb := VBoxContainer.new()
	fc_vb.add_theme_constant_override("separation", 4)
	_final_card.add_child(fc_vb)
	_final_headline = _make_label("FINAL", 18, Color.WHITE)
	_final_headline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_final_subline = _make_label("", 12, COL_GOLD)
	_final_subline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fc_vb.add_child(_final_headline)
	fc_vb.add_child(_final_subline)

	# 6-Beat strip
	var beat_bar := PanelContainer.new()
	var bb_style := StyleBoxFlat.new()
	bb_style.bg_color = COL_HEADER
	bb_style.border_width_top = 1
	bb_style.border_color = COL_BORDER
	bb_style.content_margin_left = 10
	bb_style.content_margin_right = 10
	bb_style.content_margin_top = 6
	bb_style.content_margin_bottom = 6
	beat_bar.add_theme_stylebox_override("panel", bb_style)
	left.add_child(beat_bar)

	var beat_row := HBoxContainer.new()
	beat_row.add_theme_constant_override("separation", 6)
	beat_bar.add_child(beat_row)
	for name in BEAT_NAMES:
		var lbl := _make_chip(name, Color("#121723"), COL_MUTED)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_beat_labels.append(lbl)
		beat_row.add_child(lbl)

	# Coach & playback control bar
	var ctrl_bar := PanelContainer.new()
	var cb_style := StyleBoxFlat.new()
	cb_style.bg_color = COL_PANEL
	cb_style.border_width_top = 1
	cb_style.border_color = COL_BORDER
	cb_style.content_margin_left = 12
	cb_style.content_margin_right = 12
	cb_style.content_margin_top = 8
	cb_style.content_margin_bottom = 8
	ctrl_bar.add_theme_stylebox_override("panel", cb_style)
	left.add_child(ctrl_bar)

	var ctrl_vb := VBoxContainer.new()
	ctrl_vb.add_theme_constant_override("separation", 6)
	ctrl_bar.add_child(ctrl_vb)

	var ctrl_row := HBoxContainer.new()
	ctrl_row.add_theme_constant_override("separation", 6)
	ctrl_vb.add_child(ctrl_row)

	_play_pause_btn = _make_button("PAUSE", Color("#1E293B"), Color.WHITE)
	_play_pause_btn.pressed.connect(func() -> void: play_pause_toggled.emit())
	ctrl_row.add_child(_play_pause_btn)

	for speed in LiveMatchPlayback.SUPPORTED_SPEEDS:
		var spd: float = speed
		var btn := _make_button("%dx" % int(spd), Color("#161D2B"), COL_MUTED)
		btn.pressed.connect(func() -> void: speed_selected.emit(spd))
		_speed_buttons.append(btn)
		ctrl_row.add_child(btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ctrl_row.add_child(spacer)

	_timeout_btn = _make_button("TIMEOUT (7)", COL_HOME, Color.WHITE)
	_timeout_btn.pressed.connect(func() -> void: timeout_requested.emit())
	ctrl_row.add_child(_timeout_btn)

	_sim_qtr_btn = _make_button("SIM QTR", Color("#1E293B"), Color.WHITE)
	_sim_qtr_btn.pressed.connect(func() -> void: sim_quarter_requested.emit())
	ctrl_row.add_child(_sim_qtr_btn)

	_sim_clutch_btn = _make_button("SIM CLUTCH", Color("#1E293B"), Color.WHITE)
	_sim_clutch_btn.pressed.connect(func() -> void: sim_clutch_requested.emit())
	ctrl_row.add_child(_sim_clutch_btn)

	_sim_end_btn = _make_button("SIM TO END", Color("#1E293B"), Color.WHITE)
	_sim_end_btn.pressed.connect(func() -> void: sim_to_end_requested.emit())
	ctrl_row.add_child(_sim_end_btn)

	_new_match_btn = _make_button("NEW MATCH", Color("#1E293B"), Color.WHITE)
	_new_match_btn.pressed.connect(func() -> void: new_seeded_match_requested.emit())
	ctrl_row.add_child(_new_match_btn)

	_feedback_lbl = _make_label("", 11, Color("#86EFAC"))
	_feedback_lbl.visible = false
	ctrl_vb.add_child(_feedback_lbl)


func _build_right_column(parent: HBoxContainer) -> void:
	var right_panel := PanelContainer.new()
	var rp_style := StyleBoxFlat.new()
	rp_style.bg_color = COL_PANEL
	rp_style.border_width_left = 1
	rp_style.border_color = COL_BORDER
	right_panel.add_theme_stylebox_override("panel", rp_style)
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.0
	right_panel.custom_minimum_size = Vector2(400, 0)
	parent.add_child(right_panel)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 0)
	right_panel.add_child(vb)

	var tab_row := HBoxContainer.new()
	tab_row.add_theme_constant_override("separation", 2)
	vb.add_child(tab_row)
	_tab_pbp_btn = _make_button("PLAY-BY-PLAY", COL_HOME, Color.WHITE)
	_tab_pbp_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_pbp_btn.pressed.connect(func() -> void: select_tab(TAB_PBP))
	_tab_box_btn = _make_button("BOX SCORE", Color("#121723"), COL_MUTED)
	_tab_box_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_box_btn.pressed.connect(func() -> void: select_tab(TAB_BOX_SCORE))
	_tab_lineup_btn = _make_button("LINEUP", Color("#121723"), COL_MUTED)
	_tab_lineup_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tab_lineup_btn.pressed.connect(func() -> void: select_tab(TAB_LINEUP))
	tab_row.add_child(_tab_pbp_btn)
	tab_row.add_child(_tab_box_btn)
	tab_row.add_child(_tab_lineup_btn)

	# Play-by-Play tab
	var pbp_root := VBoxContainer.new()
	pbp_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(pbp_root)
	_pbp_view = pbp_root

	var pbp_hdr := HBoxContainer.new()
	var pbp_hdr_pad := MarginContainer.new()
	pbp_hdr_pad.add_theme_constant_override("margin_left", 10)
	pbp_hdr_pad.add_theme_constant_override("margin_right", 10)
	pbp_hdr_pad.add_theme_constant_override("margin_top", 6)
	pbp_hdr_pad.add_theme_constant_override("margin_bottom", 6)
	pbp_hdr_pad.add_child(pbp_hdr)
	pbp_root.add_child(pbp_hdr_pad)
	var pbp_title := _make_label("POSSESSION FEED", 11, COL_MUTED)
	pbp_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pbp_count_lbl = _make_chip("0", Color("#1E293B"), Color.WHITE)
	pbp_hdr.add_child(pbp_title)
	pbp_hdr.add_child(_pbp_count_lbl)

	_pbp_scroll = ScrollContainer.new()
	_pbp_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pbp_root.add_child(_pbp_scroll)
	_pbp_list = VBoxContainer.new()
	_pbp_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_pbp_list.add_theme_constant_override("separation", 4)
	_pbp_scroll.add_child(_pbp_list)

	# Box Score tab
	var box_scroll := ScrollContainer.new()
	box_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(box_scroll)
	_box_view = box_scroll
	var box_vb := VBoxContainer.new()
	box_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box_vb.add_theme_constant_override("separation", 10)
	box_scroll.add_child(box_vb)
	box_vb.name = "BoxScoreRoot"

	# Lineup tab
	var lineup_root := VBoxContainer.new()
	lineup_root.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lineup_root.add_theme_constant_override("separation", 6)
	var lineup_pad := MarginContainer.new()
	lineup_pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lineup_pad.add_theme_constant_override("margin_left", 10)
	lineup_pad.add_theme_constant_override("margin_right", 10)
	lineup_pad.add_theme_constant_override("margin_top", 8)
	lineup_pad.add_theme_constant_override("margin_bottom", 8)
	lineup_pad.add_child(lineup_root)
	vb.add_child(lineup_pad)
	_lineup_view = lineup_pad

	_lineup_pending_lbl = _make_label("No pending substitutions", 11, COL_GOLD)
	lineup_root.add_child(_lineup_pending_lbl)

	var sel_row := HBoxContainer.new()
	sel_row.add_theme_constant_override("separation", 6)
	lineup_root.add_child(sel_row)
	_lineup_selection_lbl = _make_label("Select 1 on-court & 1 bench player", 11, COL_MUTED)
	_lineup_selection_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_confirm_sub_btn = _make_button("QUEUE SUB", COL_AWAY, Color.WHITE)
	_confirm_sub_btn.disabled = true
	_confirm_sub_btn.pressed.connect(_on_confirm_sub_pressed)
	sel_row.add_child(_lineup_selection_lbl)
	sel_row.add_child(_confirm_sub_btn)

	var l_scroll := ScrollContainer.new()
	l_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lineup_root.add_child(l_scroll)
	var l_vb := VBoxContainer.new()
	l_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l_vb.add_theme_constant_override("separation", 6)
	l_scroll.add_child(l_vb)

	_lineup_court_hdr = _make_label("ON COURT (5)", 11, Color("#86EFAC"))
	l_vb.add_child(_lineup_court_hdr)
	_lineup_court_list = VBoxContainer.new()
	_lineup_court_list.add_theme_constant_override("separation", 4)
	l_vb.add_child(_lineup_court_list)

	_lineup_bench_hdr = _make_label("BENCH (7)", 11, COL_MUTED)
	l_vb.add_child(_lineup_bench_hdr)
	_lineup_bench_list = VBoxContainer.new()
	_lineup_bench_list.add_theme_constant_override("separation", 4)
	l_vb.add_child(_lineup_bench_list)


func _rebuild_box_table(franchise: Franchise, is_home: bool) -> void:
	var box_vb: VBoxContainer = _box_view.get_node("BoxScoreRoot") as VBoxContainer
	var section_name: String = "HomeSection" if is_home else "AwaySection"
	if box_vb.has_node(section_name):
		var old: Node = box_vb.get_node(section_name)
		box_vb.remove_child(old)
		old.free()

	var sec := VBoxContainer.new()
	sec.name = section_name
	sec.add_theme_constant_override("separation", 2)
	box_vb.add_child(sec)

	var title := _make_label(
		"%s (%s)" % [franchise.franchise_name.to_upper(), franchise.abbreviation.to_upper()],
		12,
		Color("#FF8B94") if is_home else Color("#93C5FD")
	)
	sec.add_child(title)

	var hdr := _make_label("PLAYER            MIN   PTS  FG    3PT   FT    REB AST PF", 10, COL_MUTED)
	sec.add_child(hdr)

	var target_dict: Dictionary = _home_box_rows if is_home else _away_box_rows
	target_dict.clear()
	for p in franchise.roster.players:
		var lbl := _make_label("", 11, COL_TEXT)
		sec.add_child(lbl)
		target_dict[p.id] = lbl

	var total_lbl := _make_label("", 11, COL_GOLD)
	sec.add_child(total_lbl)
	if is_home:
		_home_box_total_lbl = total_lbl
	else:
		_away_box_total_lbl = total_lbl


func _update_box_table(box: FranchiseBoxScore, lineup: Lineup, is_home: bool) -> void:
	var target_dict: Dictionary = _home_box_rows if is_home else _away_box_rows
	for p in box.players:
		if not target_dict.has(p.player_id):
			continue
		var lbl: Label = target_dict[p.player_id] as Label
		var marker: String = "*" if lineup.contains(p.player_id) else " "
		var mins: int = int(p.seconds_played / 60.0)
		var secs: int = p.seconds_played % 60
		var name_short: String = _short_name(p.player_name).substr(0, 14).rpad(14, " ")
		lbl.text = "%s#%02d %s %02d:%02d %3d  %2d-%-2d %2d-%-2d %2d-%-2d %3d %3d %2d" % [
			marker, p.jersey_number, name_short, mins, secs,
			p.points, p.field_goals_made, p.field_goals_attempted,
			p.three_pointers_made, p.three_pointers_attempted,
			p.free_throws_made, p.free_throws_attempted,
			p.total_rebounds, p.assists, p.personal_fouls,
		]
		lbl.add_theme_color_override("font_color", Color.WHITE if lineup.contains(p.player_id) else COL_MUTED)

	var total_lbl: Label = _home_box_total_lbl if is_home else _away_box_total_lbl
	total_lbl.text = "TOTAL %s: %d PTS | FG %d-%d | 3PT %d-%d | FT %d-%d | REB %d | AST %d | TO %d" % [
		box.abbreviation, box.points, box.field_goals_made, box.field_goals_attempted,
		box.three_pointers_made, box.three_pointers_attempted,
		box.free_throws_made, box.free_throws_attempted,
		box.total_rebounds, box.assists, box.turnovers,
	]


func _rebuild_home_lineup_rows(home: Franchise) -> void:
	_home_lineup_btns.clear()
	for child in _lineup_court_list.get_children():
		_lineup_court_list.remove_child(child)
		child.free()
	for child in _lineup_bench_list.get_children():
		_lineup_bench_list.remove_child(child)
		child.free()

	for p in home.roster.players:
		var pid: String = p.id
		var btn := _make_button("#%d %s" % [p.jersey_number, p.player_name], Color("#161D2B"), COL_TEXT)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.pressed.connect(func() -> void: _on_lineup_player_clicked(pid))
		_home_lineup_btns[pid] = btn
		_lineup_bench_list.add_child(btn)


func _on_lineup_player_clicked(player_id: String) -> void:
	if _on_court_lookup.get(player_id, false):
		_selected_outgoing_id = "" if _selected_outgoing_id == player_id else player_id
	elif not _fouled_out_lookup.get(player_id, false):
		_selected_incoming_id = "" if _selected_incoming_id == player_id else player_id
	_refresh_lineup_selection()


func _update_lineup_panel(
	home_box: FranchiseBoxScore,
	home_lineup: Lineup,
	pending_subs: Array[PendingSubstitution],
	is_at_stoppage: bool
) -> void:
	var queued_ids: Dictionary = {}
	if pending_subs.is_empty():
		_lineup_pending_lbl.text = "STOPPAGE · Substitutions apply immediately" if is_at_stoppage else "No pending substitutions"
	else:
		var parts: PackedStringArray = PackedStringArray()
		for sub in pending_subs:
			queued_ids[sub.outgoing_player_id] = true
			queued_ids[sub.incoming_player_id] = true
			var out_p: Player = _home_players_by_id.get(sub.outgoing_player_id)
			var in_p: Player = _home_players_by_id.get(sub.incoming_player_id)
			var out_num: String = "#%d" % out_p.jersey_number if out_p != null else sub.outgoing_player_id
			var in_num: String = "#%d" % in_p.jersey_number if in_p != null else sub.incoming_player_id
			parts.append("%s->%s" % [out_num, in_num])
		_lineup_pending_lbl.text = "PENDING: " + " · ".join(parts)

	var stats_by_id: Dictionary = {}
	for ps in home_box.players:
		stats_by_id[ps.player_id] = ps

	if not _selected_outgoing_id.is_empty() and not home_lineup.contains(_selected_outgoing_id):
		_selected_outgoing_id = ""
	if not _selected_incoming_id.is_empty():
		var in_ps: PlayerBoxScore = stats_by_id.get(_selected_incoming_id)
		if home_lineup.contains(_selected_incoming_id) or (in_ps != null and in_ps.personal_fouls >= _foul_out_limit):
			_selected_incoming_id = ""

	var court_count: int = 0
	var bench_count: int = 0
	_on_court_lookup.clear()
	_fouled_out_lookup.clear()

	for ps in home_box.players:
		if not _home_lineup_btns.has(ps.player_id):
			continue
		var btn: Button = _home_lineup_btns[ps.player_id] as Button
		var on_court: bool = home_lineup.contains(ps.player_id)
		var fouled_out: bool = ps.personal_fouls >= _foul_out_limit
		_on_court_lookup[ps.player_id] = on_court
		_fouled_out_lookup[ps.player_id] = fouled_out

		var tag: String = " [OUT]" if fouled_out else (" [Q]" if queued_ids.has(ps.player_id) else "")
		btn.text = "#%d %s (%s)  %d PTS  %d PF%s" % [
			ps.jersey_number, _short_name(ps.player_name),
			PrimaryPosition.to_code(ps.primary_position),
			ps.points, ps.personal_fouls, tag,
		]
		btn.disabled = fouled_out

		var target_list: VBoxContainer = _lineup_court_list if on_court else _lineup_bench_list
		if btn.get_parent() != target_list:
			if btn.get_parent() != null:
				btn.get_parent().remove_child(btn)
			target_list.add_child(btn)

		if on_court:
			court_count += 1
		else:
			bench_count += 1

	_lineup_court_hdr.text = "ON COURT (%d)" % court_count
	_lineup_bench_hdr.text = "BENCH (%d)" % bench_count
	_confirm_sub_btn.text = "SUB NOW" if is_at_stoppage else "QUEUE SUB"
	_refresh_lineup_selection()


func _refresh_lineup_selection() -> void:
	for pid in _home_lineup_btns.keys():
		var btn: Button = _home_lineup_btns[pid] as Button
		if pid == _selected_outgoing_id:
			_style_button(btn, Color("#5C1D24"), Color.WHITE)
		elif pid == _selected_incoming_id:
			_style_button(btn, Color("#1D3B6E"), Color.WHITE)
		else:
			_style_button(btn, Color("#161D2B"), COL_MUTED if _fouled_out_lookup.get(pid, false) else COL_TEXT)

	if not _selected_outgoing_id.is_empty() and not _selected_incoming_id.is_empty():
		var out_p: Player = _home_players_by_id.get(_selected_outgoing_id)
		var in_p: Player = _home_players_by_id.get(_selected_incoming_id)
		_lineup_selection_lbl.text = "OUT #%d %s -> IN #%d %s" % [out_p.jersey_number, _short_name(out_p.player_name), in_p.jersey_number, _short_name(in_p.player_name)]
	elif not _selected_outgoing_id.is_empty():
		var out_p: Player = _home_players_by_id.get(_selected_outgoing_id)
		_lineup_selection_lbl.text = "OUT #%d %s · pick bench player" % [out_p.jersey_number, _short_name(out_p.player_name)]
	elif not _selected_incoming_id.is_empty():
		var in_p: Player = _home_players_by_id.get(_selected_incoming_id)
		_lineup_selection_lbl.text = "IN #%d %s · pick on-court player" % [in_p.jersey_number, _short_name(in_p.player_name)]
	else:
		_lineup_selection_lbl.text = "Select 1 on-court & 1 bench player"

	_confirm_sub_btn.disabled = _is_complete or _selected_outgoing_id.is_empty() or _selected_incoming_id.is_empty()


func _on_confirm_sub_pressed() -> void:
	if not _selected_outgoing_id.is_empty() and not _selected_incoming_id.is_empty():
		substitution_requested.emit(_selected_outgoing_id, _selected_incoming_id)


static func _short_name(full_name: String) -> String:
	var parts: PackedStringArray = full_name.split(" ")
	if parts.size() >= 2:
		return "%s. %s" % [parts[0].substr(0, 1), parts[parts.size() - 1]]
	return full_name


static func _make_label(text: String, font_size: int, color: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	return lbl


static func _make_chip(text: String, bg: Color, fg: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 10)
	_set_label_box(lbl, bg, fg, bg.lightened(0.22))
	return lbl


static func _set_label_box(lbl: Label, bg: Color, fg: Color, border: Color) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_width_left = 1
	style.border_width_right = 1
	style.border_width_top = 1
	style.border_width_bottom = 1
	style.border_color = border
	style.content_margin_left = 7
	style.content_margin_right = 7
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	lbl.add_theme_stylebox_override("normal", style)
	lbl.add_theme_color_override("font_color", fg)


static func _set_pill_color(lbl: Label, bg: Color, fg: Color) -> void:
	_set_label_box(lbl, bg, fg, bg.lightened(0.2))


static func _make_button(text: String, bg: Color, fg: Color) -> Button:
	var btn := Button.new()
	btn.text = text
	btn.add_theme_font_size_override("font_size", 11)
	_style_button(btn, bg, fg)
	return btn


static func _style_button(btn: Button, bg: Color, fg: Color) -> void:
	var normal := StyleBoxFlat.new()
	normal.bg_color = bg
	normal.border_width_left = 1
	normal.border_width_right = 1
	normal.border_width_top = 1
	normal.border_width_bottom = 1
	normal.border_color = bg.lightened(0.2)
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 6
	normal.content_margin_bottom = 6
	btn.add_theme_stylebox_override("normal", normal)
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.12)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_color_override("font_color", fg)


static func _make_side_panel(bg: Color, border: Color, is_away: bool) -> PanelContainer:
	var p := PanelContainer.new()
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	if is_away:
		s.border_width_right = 1
	else:
		s.border_width_left = 1
	s.border_color = border
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	p.add_theme_stylebox_override("panel", s)
	return p


static func _make_badge(bg: Color) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = Vector2(46, 46)
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_width_left = 1
	s.border_width_right = 1
	s.border_width_top = 1
	s.border_width_bottom = 1
	s.border_color = Color(1.0, 1.0, 1.0, 0.25)
	p.add_theme_stylebox_override("panel", s)
	var lbl := _make_label("TEAM", 13, Color.WHITE)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.add_child(lbl)
	return p
