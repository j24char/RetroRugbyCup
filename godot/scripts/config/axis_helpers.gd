class_name AxisHelpers
extends RefCounted

static func m_to_px_x(meters: float) -> float:
    return (meters - MatchConstants.LEFT_DEAD_BALL_LINE_M) * MatchConstants.PX_PER_METER_X

static func m_to_px_y(meters: float) -> float:
    return meters * MatchConstants.PX_PER_METER_Y

static func m_to_px_dir(unit_vector: Vector2, meters: float) -> Vector2:
    return Vector2(unit_vector.x * meters * MatchConstants.PX_PER_METER_X,
        unit_vector.y * meters * MatchConstants.PX_PER_METER_Y)

static func px_to_m_x(pixels: float) -> float:
    return pixels / MatchConstants.PX_PER_METER_X + MatchConstants.LEFT_DEAD_BALL_LINE_M

static func px_to_m_y(pixels: float) -> float:
    return pixels / MatchConstants.PX_PER_METER_Y
