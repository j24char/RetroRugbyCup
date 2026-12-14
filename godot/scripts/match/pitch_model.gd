class_name PitchModel
extends RefCounted

const STYLE_SOLID: String = "solid"
const STYLE_DASHED: String = "dashed"
const STYLE_BROKEN: String = "broken"
const PIECE_SOLID: String = "solid"
const PIECE_DASHED: String = "dashed"
const ORIENTATION_VERTICAL: String = "vertical"
const ORIENTATION_HORIZONTAL: String = "horizontal"
const ZONE_IN_GOAL_LEFT: String = "IN_GOAL_LEFT"
const ZONE_IN_GOAL_RIGHT: String = "IN_GOAL_RIGHT"
const ZONE_PLAY_AREA: String = "PLAY_AREA"
const ZONE_TOUCH: String = "TOUCH"

# FLD-10/11/14 (revised 2026-12-11 to the human's pitch guide). Each marking is a line with
# "pieces": solid runs and dashed ranges along it, in metres along the line's own axis.
#   across the pitch (vertical on screen): dead-ball, try and 22 m lines and halfway are solid;
#     the 5 m lines are short pieces where they cross the 5 m / 15 m lines and opposite the
#     posts; the 10 m lines are dashed, with solid pieces where they cross the 5 m / 15 m lines.
#   along the pitch: touchlines solid; the 5 m lines dashed from the 5 m line to just past the
#     10 m line, with one piece across halfway; the 15 m lines only as hash marks on the 5 m,
#     22 m, 10 m and halfway lines.
static func markings() -> Array[Dictionary]:
    var lines: Array[Dictionary] = []
    var top: float = MatchConstants.TOP_TOUCHLINE_M
    var bottom: float = MatchConstants.BOTTOM_TOUCHLINE_M
    var cross: float = MatchConstants.MARK_CROSS_HALF_M
    var hash: float = MatchConstants.MARK_HASH_HALF_M
    var gap: float = MatchConstants.DASH_GAP_M
    var lengthwise: Array[float] = [MatchConstants.LINE_5_TOP_M, MatchConstants.LINE_15_TOP_M, MatchConstants.LINE_15_BOTTOM_M, MatchConstants.LINE_5_BOTTOM_M]
    var crossings: Array[Dictionary] = []
    for y: float in lengthwise:
        crossings.append(_solid(y - cross, y + cross))
    var five_m_pieces: Array[Dictionary] = crossings.duplicate()
    five_m_pieces.insert(2, _solid(MatchConstants.GOAL_POST_CENTER_Y_M - MatchConstants.MARK_POST_PIECE_HALF_M, MatchConstants.GOAL_POST_CENTER_Y_M + MatchConstants.MARK_POST_PIECE_HALF_M))
    var ten_m_pieces: Array[Dictionary] = crossings.duplicate()
    ten_m_pieces.append(_dashed(top, MatchConstants.LINE_5_TOP_M - cross - gap))
    ten_m_pieces.append(_dashed(MatchConstants.LINE_15_TOP_M + cross + gap, MatchConstants.LINE_15_BOTTOM_M - cross - gap))
    ten_m_pieces.append(_dashed(MatchConstants.LINE_5_BOTTOM_M + cross + gap, bottom))
    _append_vertical(lines, "dead_ball_left", MatchConstants.LEFT_DEAD_BALL_LINE_M, STYLE_SOLID, [_solid(top, bottom)])
    _append_vertical(lines, "try_left", MatchConstants.LEFT_TRY_LINE_M, STYLE_SOLID, [_solid(top, bottom)])
    _append_vertical(lines, "5_left", MatchConstants.LINE_5_LEFT_M, STYLE_BROKEN, five_m_pieces)
    _append_vertical(lines, "22_left", MatchConstants.LINE_22_LEFT_M, STYLE_SOLID, [_solid(top, bottom)])
    _append_vertical(lines, "10_left", MatchConstants.LINE_10_LEFT_M, STYLE_DASHED, ten_m_pieces)
    _append_vertical(lines, "halfway", MatchConstants.HALFWAY_LINE_M, STYLE_SOLID, [_solid(top, bottom)])
    _append_vertical(lines, "10_right", MatchConstants.LINE_10_RIGHT_M, STYLE_DASHED, ten_m_pieces)
    _append_vertical(lines, "22_right", MatchConstants.LINE_22_RIGHT_M, STYLE_SOLID, [_solid(top, bottom)])
    _append_vertical(lines, "5_right", MatchConstants.LINE_5_RIGHT_M, STYLE_BROKEN, five_m_pieces)
    _append_vertical(lines, "try_right", MatchConstants.RIGHT_TRY_LINE_M, STYLE_SOLID, [_solid(top, bottom)])
    _append_vertical(lines, "dead_ball_right", MatchConstants.RIGHT_DEAD_BALL_LINE_M, STYLE_SOLID, [_solid(top, bottom)])
    var left: float = MatchConstants.LEFT_DEAD_BALL_LINE_M
    var right: float = MatchConstants.RIGHT_DEAD_BALL_LINE_M
    _append_horizontal(lines, "touch_top", top, STYLE_SOLID, left, right, [_solid(left, right)])
    _append_horizontal(lines, "touch_bottom", bottom, STYLE_SOLID, left, right, [_solid(left, right)])
    var half_piece: float = MatchConstants.MARK_HALFWAY_PIECE_HALF_M
    var five_touch_pieces: Array[Dictionary] = [
        _dashed(MatchConstants.LINE_5_LEFT_M, MatchConstants.LINE_10_LEFT_M + hash),
        _solid(MatchConstants.HALFWAY_LINE_M - half_piece, MatchConstants.HALFWAY_LINE_M + half_piece),
        _dashed(MatchConstants.LINE_10_RIGHT_M - hash, MatchConstants.LINE_5_RIGHT_M)
    ]
    var hash_pieces: Array[Dictionary] = [
        _solid(MatchConstants.LINE_5_LEFT_M, MatchConstants.LINE_5_LEFT_M + 2.0 * hash),
        _solid(MatchConstants.LINE_5_RIGHT_M - 2.0 * hash, MatchConstants.LINE_5_RIGHT_M)
    ]
    for x: float in [MatchConstants.LINE_22_LEFT_M, MatchConstants.LINE_10_LEFT_M, MatchConstants.HALFWAY_LINE_M, MatchConstants.LINE_10_RIGHT_M, MatchConstants.LINE_22_RIGHT_M]:
        hash_pieces.append(_solid(x - hash, x + hash))
    _append_horizontal(lines, "5_top", MatchConstants.LINE_5_TOP_M, STYLE_DASHED, MatchConstants.LINE_5_LEFT_M, MatchConstants.LINE_5_RIGHT_M, five_touch_pieces)
    _append_horizontal(lines, "15_top", MatchConstants.LINE_15_TOP_M, STYLE_BROKEN, MatchConstants.LINE_5_LEFT_M, MatchConstants.LINE_5_RIGHT_M, hash_pieces)
    _append_horizontal(lines, "15_bottom", MatchConstants.LINE_15_BOTTOM_M, STYLE_BROKEN, MatchConstants.LINE_5_LEFT_M, MatchConstants.LINE_5_RIGHT_M, hash_pieces)
    _append_horizontal(lines, "5_bottom", MatchConstants.LINE_5_BOTTOM_M, STYLE_DASHED, MatchConstants.LINE_5_LEFT_M, MatchConstants.LINE_5_RIGHT_M, five_touch_pieces)
    return lines

static func _solid(from_m: float, to_m: float) -> Dictionary:
    return {"kind": PIECE_SOLID, "from_m": from_m, "to_m": to_m}

static func _dashed(from_m: float, to_m: float) -> Dictionary:
    return {"kind": PIECE_DASHED, "from_m": from_m, "to_m": to_m}

# Every painted segment of a marking: solid pieces whole, dashed ranges as dashes centred in
# their range. Each: {"index", "kind", "start_m", "end_m", "start_px", "end_px"}.
static func segments_for_line(line: Dictionary) -> Array[Dictionary]:
    var segments: Array[Dictionary] = []
    var along_x: bool = line["orientation"] == ORIENTATION_HORIZONTAL
    var fixed: float = float(line["start_m"].y) if along_x else float(line["start_m"].x)
    var dash: float = MatchConstants.DASH_ALONG_LENGTH_M if along_x else MatchConstants.DASH_LENGTH_M
    var gap: float = MatchConstants.DASH_ALONG_GAP_M if along_x else MatchConstants.DASH_GAP_M
    for piece: Dictionary in line["pieces"]:
        var from_m: float = float(piece["from_m"])
        var to_m: float = float(piece["to_m"])
        if to_m <= from_m:
            continue
        var runs: Array[Vector2] = []
        if piece["kind"] == PIECE_SOLID:
            runs.append(Vector2(from_m, to_m))
        else:
            var length: float = to_m - from_m
            var count: int = maxi(1, int(floor((length + gap) / (dash + gap))))
            var used: float = minf(length, float(count) * dash + float(count - 1) * gap)
            var cursor: float = from_m + (length - used) / 2.0
            for _index: int in range(count):
                runs.append(Vector2(cursor, minf(cursor + dash, to_m)))
                cursor += dash + gap
        for run: Vector2 in runs:
            var start_m: Vector2 = Vector2(run.x, fixed) if along_x else Vector2(fixed, run.x)
            var end_m: Vector2 = Vector2(run.y, fixed) if along_x else Vector2(fixed, run.y)
            segments.append({
                "index": segments.size(),
                "kind": piece["kind"],
                "start_m": start_m,
                "end_m": end_m,
                "start_px": meters_to_px(start_m),
                "end_px": meters_to_px(end_m)
            })
    return segments

static func dash_segments_for_line(line: Dictionary) -> Array[Dictionary]:
    var dashes: Array[Dictionary] = []
    for segment: Dictionary in segments_for_line(line):
        if segment["kind"] == PIECE_DASHED:
            dashes.append(segment)
    return dashes

# FLD-12 (revised 2026-12-11 to the human's pitch guide): H-shaped posts on each try line.
# Height is drawn almost straight up the screen (GOAL_POST_LEAN_DEG out over the in-goal), so
# the two uprights rise from their bases on the try line and the crossbar joins them at 3 m.
# Each upright has padding at its base; the posts' shadow (uprights and crossbar) falls across
# the in-goal at GOAL_POST_SHADOW_ANGLE_DEG.
static func goal_post_height_vector_px(side: String) -> Vector2:
    var outward: float = -1.0 if side == "left" else 1.0
    var lean: float = deg_to_rad(MatchConstants.GOAL_POST_LEAN_DEG)
    return Vector2(outward * sin(lean), -cos(lean)) * MatchConstants.PX_PER_METER_Z

static func goal_post_geometry() -> Array[Dictionary]:
    var posts: Array[Dictionary] = []
    for side: String in ["left", "right"]:
        var try_x: float = try_line_x(side)
        var upper_y: float = MatchConstants.GOAL_POST_CENTER_Y_M - MatchConstants.GOAL_POST_HALF_SPACING_M
        var lower_y: float = MatchConstants.GOAL_POST_CENTER_Y_M + MatchConstants.GOAL_POST_HALF_SPACING_M
        var up: Vector2 = goal_post_height_vector_px(side)
        var outward: float = -1.0 if side == "left" else 1.0
        var bases: PackedVector2Array = PackedVector2Array([
            meters_to_px(Vector2(try_x, upper_y)),
            meters_to_px(Vector2(try_x, lower_y))
        ])
        var tops: PackedVector2Array = PackedVector2Array()
        var crossbar: PackedVector2Array = PackedVector2Array()
        var pad_tops: PackedVector2Array = PackedVector2Array()
        var shadow_ends: PackedVector2Array = PackedVector2Array()
        var shadow_crossbar: PackedVector2Array = PackedVector2Array()
        var shadow_angle: float = deg_to_rad(MatchConstants.GOAL_POST_SHADOW_ANGLE_DEG)
        # Shadow on the grass per metre of post height: falls out across the in-goal at an angle.
        var shadow_step: Vector2 = Vector2(outward * sin(shadow_angle), -cos(shadow_angle)) * MatchConstants.PX_PER_METER_Z * MatchConstants.GOAL_POST_SHADOW_LENGTH_FACTOR
        for base: Vector2 in bases:
            tops.append(base + up * MatchConstants.GOAL_POST_UPRIGHT_HEIGHT_M)
            crossbar.append(base + up * MatchConstants.GOAL_POST_CROSSBAR_HEIGHT_M)
            pad_tops.append(base + up * MatchConstants.GOAL_POST_PAD_HEIGHT_M)
            shadow_ends.append(base + shadow_step * MatchConstants.GOAL_POST_UPRIGHT_HEIGHT_M)
            shadow_crossbar.append(base + shadow_step * MatchConstants.GOAL_POST_CROSSBAR_HEIGHT_M)
        posts.append({
            "side": side,
            "try_line_m": try_x,
            "center_y_m": MatchConstants.GOAL_POST_CENTER_Y_M,
            "upright_y_m": PackedFloat32Array([upper_y, lower_y]),
            "upright_px": bases,
            "upright_top_px": tops,
            "crossbar_px": crossbar,
            "pad_top_px": pad_tops,
            "shadow_end_px": shadow_ends,
            "shadow_crossbar_px": shadow_crossbar,
            "height_vector_px": up,
            "crossbar_height_m": MatchConstants.GOAL_POST_CROSSBAR_HEIGHT_M,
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

static func _append_vertical(lines: Array[Dictionary], id: String, x_m: float, style: String, pieces: Array[Dictionary]) -> void:
    _append_line(lines, id, ORIENTATION_VERTICAL, style,
        Vector2(x_m, MatchConstants.TOP_TOUCHLINE_M),
        Vector2(x_m, MatchConstants.BOTTOM_TOUCHLINE_M), pieces)

static func _append_horizontal(lines: Array[Dictionary], id: String, y_m: float, style: String, start_x_m: float, end_x_m: float, pieces: Array[Dictionary]) -> void:
    _append_line(lines, id, ORIENTATION_HORIZONTAL, style,
        Vector2(start_x_m, y_m), Vector2(end_x_m, y_m), pieces)

static func _append_line(lines: Array[Dictionary], id: String, orientation: String, style: String, start_m: Vector2, end_m: Vector2, pieces: Array[Dictionary]) -> void:
    lines.append({
        "id": id,
        "orientation": orientation,
        "style": style,
        "pieces": pieces,
        "start_m": start_m,
        "end_m": end_m,
        "start_px": meters_to_px(start_m),
        "end_px": meters_to_px(end_m)
    })
