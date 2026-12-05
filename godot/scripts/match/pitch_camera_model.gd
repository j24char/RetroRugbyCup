class_name PitchCameraModel
extends RefCounted

static func look_ahead_x(target_x: float, attack_dir: Vector2) -> float:
    var sign_x: float = -1.0 if attack_dir.x < 0.0 else 1.0
    return target_x + sign_x * MatchConstants.CAM_LOOKAHEAD_PX

static func clamp_camera_x(target_x: float, viewport_width_px: float, zoom: float) -> float:
    var safe_zoom: float = maxf(zoom, 0.001)
    var half_view_width: float = viewport_width_px / safe_zoom / 2.0
    var backdrop_left: float = AxisHelpers.m_to_px_x(MatchConstants.LEFT_DEAD_BALL_LINE_M - MatchConstants.BACKDROP_MARGIN_M)
    var backdrop_right: float = AxisHelpers.m_to_px_x(MatchConstants.RIGHT_DEAD_BALL_LINE_M + MatchConstants.BACKDROP_MARGIN_M)
    var min_x: float = backdrop_left + half_view_width
    var max_x: float = backdrop_right - half_view_width
    if min_x > max_x:
        return (backdrop_left + backdrop_right) / 2.0
    return clampf(target_x, min_x, max_x)

static func visible_world_height(viewport_height_px: float, zoom: float) -> float:
    return viewport_height_px / maxf(zoom, 0.001)

static func kick_zoom_for_viewport(viewport_width_px: float) -> float:
    var full_pitch_zoom: float = viewport_width_px / MatchConstants.FIELD_LENGTH_PX
    return minf(MatchConstants.CAM_KICK_ZOOM, full_pitch_zoom)
