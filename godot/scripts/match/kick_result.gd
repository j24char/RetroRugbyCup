class_name KickResult
extends RefCounted

var context: KickContext.Value = KickContext.Value.OPEN_PLAY
var kick_type: KickType.Value = KickType.Value.GRUBBER
var kicker: RugbyPlayer
var origin_m: Vector2 = Vector2.ZERO
var intended_target_m: Vector2 = Vector2.ZERO
var landing_point_m: Vector2 = Vector2.ZERO
var lateral_error_deg: float = 0.0
var flight_time_s: float = 0.0
var bounced_before_strike: bool = false
var reached_ko_min: bool = false
var through_posts: bool = false
var posts_side: String = ""
var landing_zone: String = PitchModel.ZONE_PLAY_AREA
var z_at_plane_m: float = 0.0
var y_at_plane_m: float = 0.0
var goal_check_reason: String = "not_at_goal"
