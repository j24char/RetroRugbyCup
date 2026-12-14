class_name BreakdownOverlay
extends Node2D

# BRK-06 visuals. LAYER_GROUND (under players): breakdown ellipse, ruck channel, BP marker
# (dev overlay only). LAYER_BAR (above players): the subtle pixel-art turnover bar shown in all
# builds, plus N_att/N_def and timers when the dev overlay is on.

const LAYER_GROUND: String = "ground"
const LAYER_BAR: String = "bar"

var controller: MatchController
var layer_mode: String = LAYER_GROUND
var debug_visible: bool = false
var _font: Font = ThemeDB.fallback_font

func _process(_delta: float) -> void:
	queue_redraw()

func _breakdown() -> BreakdownSystem:
	if controller == null or controller.flow == null:
		return null
	return controller.flow.breakdown

func _draw() -> void:
	var breakdown: BreakdownSystem = _breakdown()
	if breakdown == null or not breakdown.active:
		return
	if layer_mode == LAYER_GROUND:
		_draw_offside_lines(breakdown)
		if debug_visible:
			_draw_ground(breakdown)
	else:
		_draw_bar(breakdown)

# INF-01: each team's ruck offside line, drawn faintly in its team colour during breakdowns.
func _draw_offside_lines(breakdown: BreakdownSystem) -> void:
	var referee: RefereeManager = controller.referee
	if referee == null or not referee.enabled or referee.ruck_lines.is_empty():
		return
	var half_m: float = MatchConstants.RUCK_OFFSIDE_LINE_HALF_LENGTH_M
	for team: String in ["home", "away"]:
		if not referee.ruck_lines.has(team):
			continue
		var x_m: float = float(referee.ruck_lines[team])
		var top: Vector2 = PitchModel.meters_to_px(Vector2(x_m, maxf(breakdown.model.bp_m.y - half_m, MatchConstants.TOP_TOUCHLINE_M)))
		var bottom: Vector2 = PitchModel.meters_to_px(Vector2(x_m, minf(breakdown.model.bp_m.y + half_m, MatchConstants.BOTTOM_TOUCHLINE_M)))
		var kit: Team = controller.home_team if team == "home" else controller.away_team
		var color: Color = Color.WHITE
		if kit != null and not kit.players.is_empty():
			color = kit.players[0].shirt_primary.lightened(0.35)
		color.a = MatchConstants.RUCK_OFFSIDE_LINE_ALPHA
		draw_dashed_line(top, bottom, color, MatchConstants.PITCH_ART_PX, MatchConstants.PITCH_ART_PX * 4.0)

func _draw_ground(breakdown: BreakdownSystem) -> void:
	var model: BreakdownModel = breakdown.model
	var center: Vector2 = PitchModel.meters_to_px(model.bp_m)
	var radii: Vector2 = RuckGeometry.zone_radii_px()
	var points: PackedVector2Array = PackedVector2Array()
	for index: int in range(MatchConstants.BRK_OVERLAY_SEGMENTS + 1):
		var angle: float = TAU * float(index) / float(MatchConstants.BRK_OVERLAY_SEGMENTS)
		points.append(center + Vector2(cos(angle) * radii.x, sin(angle) * radii.y))
	var zone_color: Color = Color(1.0, 0.35, 0.25, 0.85) if model.is_outnumbered() else Color(1.0, 0.92, 0.35, 0.8)
	draw_colored_polygon(points, Color(zone_color.r, zone_color.g, zone_color.b, 0.10))
	draw_polyline(points, zone_color, MatchConstants.BRK_OVERLAY_LINE_WIDTH_PX)
	var channel: Rect2 = RuckGeometry.channel_rect_m(model.ball_m, model.attack_dir)
	var channel_px: Rect2 = Rect2(
		PitchModel.meters_to_px(channel.position),
		Vector2(channel.size.x * MatchConstants.PX_PER_METER_X, channel.size.y * MatchConstants.PX_PER_METER_Y)
	)
	draw_rect(channel_px, Color(0.35, 0.75, 1.0, 0.16), true)
	draw_rect(channel_px, Color(0.35, 0.75, 1.0, 0.8), false, MatchConstants.BRK_OVERLAY_LINE_WIDTH_PX * 0.66)
	var cross: float = MatchConstants.PITCH_ART_PX * 3.0
	draw_line(center - Vector2(cross, cross), center + Vector2(cross, cross), Color.WHITE, MatchConstants.PITCH_ART_PX)
	draw_line(center - Vector2(cross, -cross), center + Vector2(cross, -cross), Color.WHITE, MatchConstants.PITCH_ART_PX)
	if breakdown.recoverer != null:
		draw_arc(
			breakdown.recoverer.global_position, MatchConstants.PICKUP_RADIUS_M * MatchConstants.PX_PER_METER_X,
			0.0, TAU, 24, Color(0.4, 1.0, 0.5, 0.7), MatchConstants.PITCH_ART_PX * 0.66
		)

func _draw_bar(breakdown: BreakdownSystem) -> void:
	var model: BreakdownModel = breakdown.model
	var anchor: Vector2 = PitchModel.meters_to_px(model.bp_m) - Vector2(0.0, MatchConstants.BRK_TIMER_BAR_OFFSET_Y_PX)
	var size: Vector2 = Vector2(MatchConstants.BRK_TIMER_BAR_WIDTH_PX, MatchConstants.BRK_TIMER_BAR_HEIGHT_PX)
	var origin: Vector2 = (anchor - size * 0.5).snapped(Vector2.ONE * MatchConstants.PITCH_ART_PX)
	var border: float = MatchConstants.PITCH_ART_PX
	draw_rect(Rect2(origin - Vector2(border, border), size + Vector2(border, border) * 2.0), Color(0.06, 0.07, 0.09, 0.55), true)
	var fill_width: float = floorf(size.x * model.turnover_progress() / MatchConstants.PITCH_ART_PX) * MatchConstants.PITCH_ART_PX
	if fill_width > 0.0:
		draw_rect(Rect2(origin, Vector2(fill_width, size.y)), Color(0.95, 0.42, 0.25, 0.9), true)
	if debug_visible:
		var text: String = "N_att %d  N_def %d  %d/%dt" % [
			model.n_att, model.n_def, model.turnover_hold_ticks, BreakdownModel.turnover_hold_ticks_required()
		]
		draw_string(_font, origin + Vector2(0.0, -border * 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, MatchConstants.WORLD_LABEL_FONT_SIZE, Color(1.0, 1.0, 0.9))
