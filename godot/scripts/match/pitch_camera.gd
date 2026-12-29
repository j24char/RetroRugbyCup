class_name PitchCamera
extends Camera2D

var target: Node2D
var attack_dir: Vector2 = Vector2.RIGHT
var kick_zoom_active: bool = false
var handheld: bool = false

func _ready() -> void:
    handheld = PitchCameraModel.is_handheld()
    zoom = Vector2.ONE * PitchCameraModel.base_zoom(handheld)
    global_position.y = AxisHelpers.m_to_px_y(MatchConstants.GOAL_POST_CENTER_Y_M)
    position_smoothing_enabled = false

func set_target(new_target: Node2D) -> void:
    target = new_target

func set_attack_dir(new_attack_dir: Vector2) -> void:
    attack_dir = Vector2.LEFT if new_attack_dir.x < 0.0 else Vector2.RIGHT

func set_kick_zoom(active: bool) -> void:
    kick_zoom_active = active

func _process(delta: float) -> void:
    var desired_zoom: float = (
    	PitchCameraModel.kick_zoom(handheld, get_viewport_rect().size.x)
    	if kick_zoom_active
    	else PitchCameraModel.base_zoom(handheld)
    )
    var zoom_alpha: float = 1.0 - exp(-MatchConstants.CAM_ZOOM_LERP * delta)
    var next_zoom: float = lerpf(zoom.x, desired_zoom, zoom_alpha)
    zoom = Vector2.ONE * next_zoom
    if target == null:
        global_position.y = AxisHelpers.m_to_px_y(MatchConstants.GOAL_POST_CENTER_Y_M)
        return
    var desired_x: float = PitchCameraModel.look_ahead_x(target.global_position.x, attack_dir)
    desired_x = PitchCameraModel.clamp_camera_x(desired_x, get_viewport_rect().size.x, next_zoom)
    var position_alpha: float = 1.0 - exp(-MatchConstants.CAM_LERP * delta)
    global_position.x = lerpf(global_position.x, desired_x, position_alpha)
    if handheld:
        var desired_y: float = PitchCameraModel.clamp_camera_y(target.global_position.y, get_viewport_rect().size.y, next_zoom)
        global_position.y = lerpf(global_position.y, desired_y, position_alpha)
    else:
        global_position.y = AxisHelpers.m_to_px_y(MatchConstants.GOAL_POST_CENTER_Y_M)
