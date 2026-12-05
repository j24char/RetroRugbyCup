class_name PitchModel
extends RefCounted

const STYLE_SOLID: String = "solid"
const STYLE_DASHED: String = "dashed"
const ORIENTATION_VERTICAL: String = "vertical"
const ORIENTATION_HORIZONTAL: String = "horizontal"
const ZONE_IN_GOAL_LEFT: String = "IN_GOAL_LEFT"
const ZONE_IN_GOAL_RIGHT: String = "IN_GOAL_RIGHT"
const ZONE_PLAY_AREA: String = "PLAY_AREA"
const ZONE_TOUCH: String = "TOUCH"

static func markings() -> Array[Dictionary]:
    var lines: Array[Dictionary] = []
    _append_vertical(lines, "dead_ball_left", MatchConstants.LEFT_DEAD_BALL_LINE_M, STYLE_SOLID)
    _append_vertical(lines, "try_left", MatchConstants.LEFT_TRY_LINE_M, STYLE_SOLID)
    _append_vertical(lines, "22_left", MatchConstants.LINE_22_LEFT_M, STYLE_SOLID)
    _append_vertical(lines, "10_left", MatchConstants.LINE_10_LEFT_M, STYLE_DASHED)
    _append_vertical(lines, "halfway", MatchConstants.HALFWAY_LINE_M, STYLE_SOLID)
    _append_vertical(lines, "10_right", MatchConstants.LINE_10_RIGHT_M, STYLE_DASHED)
    _append_vertical(lines, "22_right", MatchConstants.LINE_22_RIGHT_M, STYLE_SOLID)
    _append_vertical(lines, "try_right", MatchConstants.RIGHT_TRY_LINE_M, STYLE_SOLID)
    _append_vertical(lines, "dead_ball_right", MatchConstants.RIGHT_DEAD_BALL_LINE_M, STYLE_SOLID)
    _append_horizontal(lines, "touch_top", MatchConstants.TOP_TOUCHLINE_M, STYLE_SOLID,
        MatchConstants.LEFT_DEAD_BALL_LINE_M, MatchConstants.RIGHT_DEAD_BALL_LINE_M)
    _append_horizontal(lines, "touch_bottom", MatchConstants.BOTTOM_TOUCHLINE_M, STYLE_SOLID,
        MatchConstants.LEFT_DEAD_BALL_LINE_M, MatchConstants.RIGHT_DEAD_BALL_LINE_M)
    _append_horizontal(lines, "5_top", MatchConstants.LINE_5_TOP_M, STYLE_DASHED,
        MatchConstants.LEFT_TRY_LINE_M, MatchConstants.RIGHT_TRY_LINE_M)
    _append_horizontal(lines, "15_top", MatchConstants.LINE_15_TOP_M, STYLE_DASHED,
        MatchConstants.LEFT_TRY_LINE_M, MatchConstants.RIGHT_TRY_LINE_M)
    _append_horizontal(lines, "15_bottom", MatchConstants.LINE_15_BOTTOM_M, STYLE_DASHED,
        MatchConstants.LEFT_TRY_LINE_M, MatchConstants.RIGHT_TRY_LINE_M)
    _append_horizontal(lines, "5_bottom", MatchConstants.LINE_5_BOTTOM_M, STYLE_DASHED,
        MatchConstants.LEFT_TRY_LINE_M, MatchConstants.RIGHT_TRY_LINE_M)
    return lines

static func dash_segments_for_line(line: Dictionary) -> Array[Dictionary]:
    var segments: Array[Dictionary] = []
    if line.get("style", STYLE_SOLID) != STYLE_DASHED:
        return segments
    var start_m: Vector2 = line["start_m"]
    var end_m: Vector2 = line["end_m"]
    var total_length_m: float = start_m.distance_to(end_m)
    var cursor_m: float = 0.0
    var direction_m: Vector2 = (end_m - start_m).normalized()
    var segment_index: int = 0
    while cursor_m < total_length_m:
        var dash_end_m: float = minf(cursor_m + MatchConstants.DASH_LENGTH_M, total_length_m)
        var segment_start_m: Vector2 = start_m + direction_m * cursor_m
        var segment_end_m: Vector2 = start_m + direction_m * dash_end_m
        segments.append({
            "index": segment_index,
            "start_m": segment_start_m,
            "end_m": segment_end_m,
            "start_px": meters_to_px(segment_start_m),
            "end_px": meters_to_px(segment_end_m)
        })
        segment_index += 1
        cursor_m = dash_end_m + MatchConstants.DASH_GAP_M
    return segments

static func goal_post_geometry() -> Array[Dictionary]:
    var posts: Array[Dictionary] = []
    for side: String in ["left", "right"]:
        var try_x: float = try_line_x(side)
        var upper_y: float = MatchConstants.GOAL_POST_CENTER_Y_M - MatchConstants.GOAL_POST_HALF_SPACING_M
        var lower_y: float = MatchConstants.GOAL_POST_CENTER_Y_M + MatchConstants.GOAL_POST_HALF_SPACING_M
        var inward_sign: float = 1.0 if side == "left" else -1.0
        var base_x_px: float = AxisHelpers.m_to_px_x(try_x)
        var crossbar_x_px: float = (
            base_x_px
            + inward_sign * MatchConstants.GOAL_POST_CROSSBAR_HEIGHT_M * MatchConstants.PX_PER_METER_Z
        )
        var upright_top_x_px: float = (
            base_x_px
            + inward_sign * MatchConstants.GOAL_POST_UPRIGHT_HEIGHT_M * MatchConstants.PX_PER_METER_Z
        )
        posts.append({
            "side": side,
            "try_line_m": try_x,
            "center_y_m": MatchConstants.GOAL_POST_CENTER_Y_M,
            "upright_y_m": PackedFloat32Array([upper_y, lower_y]),
            "upright_px": PackedVector2Array([
                meters_to_px(Vector2(try_x, upper_y)),
                meters_to_px(Vector2(try_x, lower_y))
            ]),
            "crossbar_height_m": MatchConstants.GOAL_POST_CROSSBAR_HEIGHT_M,
            "crossbar_x_px": crossbar_x_px,
            "upright_top_x_px": upright_top_x_px,
            "upright_height_m": MatchConstants.GOAL_POST_UPRIGHT_HEIGHT_M,
            "upright_height_px": MatchConstants.GOAL_POST_UPRIGHT_HEIGHT_M * MatchConstants.PX_PER_METER_Z,
            "span_m": MatchConstants.GOAL_POST_UPRIGHT_SPACING_M
        })
    return posts

static func zone_at(position_m: Vector2) -> String:
    if is_in_touch(position_m):
        return ZONE_TOUCH
    if position_m.x <= MatchConstants.LEFT_TRY_LINE_M:
        return ZONE_IN_GOAL_LEFT
    if position_m.x >= MatchConstants.RIGHT_TRY_LINE_M:
        return ZONE_IN_GOAL_RIGHT
    return ZONE_PLAY_AREA

static func is_in_touch(position_m: Vector2) -> bool:
    return position_m.y <= MatchConstants.TOP_TOUCHLINE_M or position_m.y >= MatchConstants.BOTTOM_TOUCHLINE_M

static func clamp_to_pitch(position_m: Vector2, margin_m: float) -> Vector2:
    var safe_margin_x: float = clampf(margin_m, 0.0, MatchConstants.PITCH_METERS_LONG / 2.0)
    var safe_margin_y: float = clampf(margin_m, 0.0, MatchConstants.PITCH_METERS_WIDE / 2.0)
    return Vector2(
        clampf(position_m.x, MatchConstants.LEFT_DEAD_BALL_LINE_M + safe_margin_x, MatchConstants.RIGHT_DEAD_BALL_LINE_M - safe_margin_x),
        clampf(position_m.y, MatchConstants.TOP_TOUCHLINE_M + safe_margin_y, MatchConstants.BOTTOM_TOUCHLINE_M - safe_margin_y)
    )

static func meters_to_px(position_m: Vector2) -> Vector2:
    return Vector2(AxisHelpers.m_to_px_x(position_m.x), AxisHelpers.m_to_px_y(position_m.y))

static func px_to_m(position_px: Vector2) -> Vector2:
    return Vector2(AxisHelpers.px_to_m_x(position_px.x), AxisHelpers.px_to_m_y(position_px.y))

static func try_line_x(side: String) -> float:
    return MatchConstants.LEFT_TRY_LINE_M if side == "left" else MatchConstants.RIGHT_TRY_LINE_M

static func own_try_line_x(attack_dir: Vector2) -> float:
    return MatchConstants.LEFT_TRY_LINE_M if attack_dir.x >= 0.0 else MatchConstants.RIGHT_TRY_LINE_M

static func opp_try_line_x(attack_dir: Vector2) -> float:
    return MatchConstants.RIGHT_TRY_LINE_M if attack_dir.x >= 0.0 else MatchConstants.LEFT_TRY_LINE_M

static func _append_vertical(lines: Array[Dictionary], id: String, x_m: float, style: String) -> void:
    _append_line(lines, id, ORIENTATION_VERTICAL, style,
        Vector2(x_m, MatchConstants.TOP_TOUCHLINE_M),
        Vector2(x_m, MatchConstants.BOTTOM_TOUCHLINE_M))

static func _append_horizontal(lines: Array[Dictionary], id: String, y_m: float, style: String, start_x_m: float, end_x_m: float) -> void:
    _append_line(lines, id, ORIENTATION_HORIZONTAL, style,
        Vector2(start_x_m, y_m), Vector2(end_x_m, y_m))

static func _append_line(lines: Array[Dictionary], id: String, orientation: String, style: String, start_m: Vector2, end_m: Vector2) -> void:
    lines.append({
        "id": id,
        "orientation": orientation,
        "style": style,
        "start_m": start_m,
        "end_m": end_m,
        "start_px": meters_to_px(start_m),
        "end_px": meters_to_px(end_m)
    })
