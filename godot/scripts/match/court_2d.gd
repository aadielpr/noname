class_name Court2D
extends Control

const COURT_ASPECT: float = 94.0 / 50.0 # NBA court feet ratio
const COLOR_BG: Color = Color("#080A0F")
const COLOR_WOOD_A: Color = Color("#C89B65")
const COLOR_WOOD_B: Color = Color("#BD8F59")
const COLOR_APRON: Color = Color("#131823")
const COLOR_LINE: Color = Color(1.0, 1.0, 1.0, 0.88)
const DEFAULT_HOME_COLOR: Color = Color("#D61F2C")
const DEFAULT_AWAY_COLOR: Color = Color("#2563EB")
const PAINT_ALPHA: float = 0.72
const COLOR_BALL: Color = Color("#EA6B1D")
const COLOR_CARRIER_RING: Color = Color("#FBBF24")
const COLOR_SHADOW: Color = Color(0.0, 0.0, 0.0, 0.34)

var _home_abbreviation: String = BenchmarkLeagueFactory.EXHIBITION_HOME_ABBR
var _home_color: Color = DEFAULT_HOME_COLOR
var _away_color: Color = DEFAULT_AWAY_COLOR
var _home_paint_color: Color = Color(DEFAULT_HOME_COLOR.r, DEFAULT_HOME_COLOR.g, DEFAULT_HOME_COLOR.b, PAINT_ALPHA)
var _away_paint_color: Color = Color(DEFAULT_AWAY_COLOR.r, DEFAULT_AWAY_COLOR.g, DEFAULT_AWAY_COLOR.b, PAINT_ALPHA)
var _current_frame: LiveMatchPlayback.LiveMatchFrame


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	clip_contents = true


func initialize(home_abbreviation: String, home_color: Color, away_color: Color) -> void:
	_home_abbreviation = home_abbreviation.to_upper()
	_home_color = home_color
	_away_color = away_color
	_home_paint_color = Color(home_color.r, home_color.g, home_color.b, PAINT_ALPHA)
	_away_paint_color = Color(away_color.r, away_color.g, away_color.b, PAINT_ALPHA)
	queue_redraw()


func render_frame(frame: LiveMatchPlayback.LiveMatchFrame) -> void:
	_current_frame = frame
	queue_redraw()


func _draw() -> void:
	var full_rect := Rect2(Vector2.ZERO, size)
	draw_rect(full_rect, COLOR_BG)

	if size.x < 40.0 or size.y < 40.0:
		return

	var pad: float = 14.0
	var avail_w: float = maxf(10.0, size.x - pad * 2.0)
	var avail_h: float = maxf(10.0, size.y - pad * 2.0)
	var court_w: float = avail_w
	var court_h: float = court_w / COURT_ASPECT
	if court_h > avail_h:
		court_h = avail_h
		court_w = court_h * COURT_ASPECT

	var origin := Vector2((size.x - court_w) * 0.5, (size.y - court_h) * 0.5)
	var court_rect := Rect2(origin, Vector2(court_w, court_h))
	var apron_rect := court_rect.grow(8.0)
	draw_rect(apron_rect, COLOR_APRON)

	# Alternating hardwood plank strips
	var strip_count: int = 18
	var strip_h: float = court_h / float(strip_count)
	for i in range(strip_count):
		var y: float = origin.y + float(i) * strip_h
		var strip_color: Color = COLOR_WOOD_A if (i % 2 == 0) else COLOR_WOOD_B
		draw_rect(Rect2(origin.x, y, court_w, strip_h + 0.5), strip_color)

	# Subtle court sheen border
	var lw: float = maxf(1.5, court_w * 0.0026)
	var scale_ft_x: float = court_w / 94.0
	var scale_ft_y: float = court_h / 50.0
	var center: Vector2 = origin + Vector2(court_w * 0.5, court_h * 0.5)

	# Paint areas (19ft x 16ft)
	var key_w: float = 19.0 * scale_ft_x
	var key_h: float = 16.0 * scale_ft_y
	var key_y: float = center.y - key_h * 0.5
	draw_rect(Rect2(origin.x, key_y, key_w, key_h), _away_paint_color)
	draw_rect(Rect2(origin.x + court_w - key_w, key_y, key_w, key_h), _home_paint_color)

	# Center circle & crest
	var mid_radius: float = 6.0 * scale_ft_y
	draw_circle(center, mid_radius, Color("#0B101B"))
	draw_arc(center, mid_radius, 0.0, TAU, 48, COLOR_LINE, lw, true)
	draw_line(Vector2(center.x, origin.y), Vector2(center.x, origin.y + court_h), COLOR_LINE, lw, true)

	var default_font: Font = ThemeDB.fallback_font
	if default_font != null:
		var crest_size: int = maxi(12, int(mid_radius * 0.62))
		var crest_text_size: Vector2 = default_font.get_string_size(_home_abbreviation, HORIZONTAL_ALIGNMENT_CENTER, -1, crest_size)
		var crest_pos := Vector2(center.x - crest_text_size.x * 0.5, center.y + crest_size * 0.35)
		draw_string(default_font, crest_pos, _home_abbreviation, HORIZONTAL_ALIGNMENT_LEFT, -1, crest_size, Color(1.0, 1.0, 1.0, 0.85))

	# Outer boundary
	draw_rect(court_rect, COLOR_LINE, false, lw)

	# Key outlines & FT circles
	draw_rect(Rect2(origin.x, key_y, key_w, key_h), COLOR_LINE, false, lw)
	draw_rect(Rect2(origin.x + court_w - key_w, key_y, key_w, key_h), COLOR_LINE, false, lw)
	var ft_radius: float = 6.0 * scale_ft_y
	draw_arc(Vector2(origin.x + key_w, center.y), ft_radius, -PI * 0.5, PI * 0.5, 32, COLOR_LINE, lw, true)
	draw_arc(Vector2(origin.x + court_w - key_w, center.y), ft_radius, PI * 0.5, PI * 1.5, 32, COLOR_LINE, lw, true)

	# Hoops & 3-point arcs
	var hoop_offset_x: float = 5.25 * scale_ft_x
	var left_hoop := Vector2(origin.x + hoop_offset_x, center.y)
	var right_hoop := Vector2(origin.x + court_w - hoop_offset_x, center.y)
	var three_r: float = 23.75 * scale_ft_y
	var corner_y_off: float = 22.0 * scale_ft_y
	var corner_angle: float = asin(clampf(corner_y_off / three_r, -1.0, 1.0))
	var corner_x_reach: float = cos(corner_angle) * three_r

	# Left 3pt line
	draw_line(Vector2(origin.x, center.y - corner_y_off), Vector2(left_hoop.x + corner_x_reach, center.y - corner_y_off), COLOR_LINE, lw, true)
	draw_line(Vector2(origin.x, center.y + corner_y_off), Vector2(left_hoop.x + corner_x_reach, center.y + corner_y_off), COLOR_LINE, lw, true)
	draw_arc(left_hoop, three_r, -corner_angle, corner_angle, 48, COLOR_LINE, lw, true)

	# Right 3pt line
	draw_line(Vector2(origin.x + court_w, center.y - corner_y_off), Vector2(right_hoop.x - corner_x_reach, center.y - corner_y_off), COLOR_LINE, lw, true)
	draw_line(Vector2(origin.x + court_w, center.y + corner_y_off), Vector2(right_hoop.x - corner_x_reach, center.y + corner_y_off), COLOR_LINE, lw, true)
	draw_arc(right_hoop, three_r, PI - corner_angle, PI + corner_angle, 48, COLOR_LINE, lw, true)

	# Backboards & rims
	var bb_half: float = 3.0 * scale_ft_y
	draw_line(Vector2(origin.x + 4.0 * scale_ft_x, center.y - bb_half), Vector2(origin.x + 4.0 * scale_ft_x, center.y + bb_half), Color.WHITE, lw * 1.4, true)
	draw_line(Vector2(origin.x + court_w - 4.0 * scale_ft_x, center.y - bb_half), Vector2(origin.x + court_w - 4.0 * scale_ft_x, center.y + bb_half), Color.WHITE, lw * 1.4, true)
	draw_arc(left_hoop, maxf(3.0, 0.75 * scale_ft_y), 0.0, TAU, 20, COLOR_BALL, lw * 1.2, true)
	draw_arc(right_hoop, maxf(3.0, 0.75 * scale_ft_y), 0.0, TAU, 20, COLOR_BALL, lw * 1.2, true)

	if _current_frame == null:
		return

	# Draw player jersey tokens
	var token_r: float = clampf(court_h * 0.044, 11.0, 22.0)
	var num_font_size: int = maxi(10, int(token_r * 0.95))
	for player in _current_frame.players:
		var pos := Vector2(origin.x + player.position.x * court_w, origin.y + player.position.y * court_h)
		draw_circle(pos + Vector2(0.0, token_r * 0.25), token_r * 0.98, COLOR_SHADOW)
		if player.has_ball:
			draw_arc(pos, token_r + 3.5, 0.0, TAU, 32, COLOR_CARRIER_RING, 2.8, true)
		var fill: Color = _home_color if player.side == FranchiseSide.Side.HOME else _away_color
		draw_circle(pos, token_r, fill)
		draw_arc(pos, token_r, 0.0, TAU, 28, Color.WHITE, 1.8, true)
		if default_font != null:
			var label: String = str(player.jersey_number)
			var text_sz: Vector2 = default_font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, num_font_size)
			draw_string(
				default_font,
				Vector2(pos.x - text_sz.x * 0.5, pos.y + num_font_size * 0.36),
				label,
				HORIZONTAL_ALIGNMENT_LEFT,
				-1,
				num_font_size,
				Color.WHITE
			)

	# Draw basketball + arc shadow
	var ball_ground := Vector2(
		origin.x + _current_frame.ball_position.x * court_w,
		origin.y + _current_frame.ball_position.y * court_h
	)
	var arc: float = _current_frame.ball_arc_height
	var ball_r: float = clampf(court_h * 0.019, 5.5, 10.5) * (1.0 + arc * 0.35)
	var shadow_r: float = lerpf(ball_r * 0.95, ball_r * 0.5, clampf(arc, 0.0, 1.0))
	draw_circle(ball_ground + Vector2(0.0, 3.0), shadow_r, COLOR_SHADOW)

	var ball_pos := Vector2(ball_ground.x, ball_ground.y - arc * court_h * 0.08)
	draw_circle(ball_pos, ball_r, COLOR_BALL)
	draw_arc(ball_pos, ball_r, 0.0, TAU, 20, Color("#241208"), 1.3, true)
