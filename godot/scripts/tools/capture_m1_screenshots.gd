extends SceneTree

const SCREENSHOT_DIR: String = "res://../docs/screenshots/m1"
const PITCH_TEST_SCENE: PackedScene = preload("res://scenes/dev/PitchTest.tscn")

func _initialize() -> void:
    call_deferred("_capture_all")

func _capture_all() -> void:
    var window: Window = get_root()
    window.size = Vector2i(MatchConstants.REFERENCE_VIEWPORT_WIDTH, MatchConstants.REFERENCE_VIEWPORT_HEIGHT)
    var scene: Node2D = PITCH_TEST_SCENE.instantiate()
    get_root().add_child(scene)
    await process_frame
    await process_frame
    var camera: PitchCamera = scene.get_node("PitchCamera")
    var target: Node2D = scene.get_node("Target")
    var overlay: Label = scene.get("overlay")
    scene.set_process(false)
    camera.set_process(false)
    camera.set_target(target)

    camera.zoom = Vector2.ONE * MatchConstants.CAM_FULL_PITCH_INSPECTION_ZOOM
    target.global_position = PitchModel.meters_to_px(Vector2(MatchConstants.HALFWAY_LINE_M, MatchConstants.GOAL_POST_CENTER_Y_M))
    target.set("info_text", "")
    target.visible = false
    overlay.visible = false
    _place_camera(camera, target)
    await _settle_frames()
    await _save_capture("01-full-pitch-16-9.png")

    camera.zoom = Vector2.ONE * MatchConstants.CAM_BASE_ZOOM
    var captures: Array[Dictionary] = [
        {"name": "02-left-in-goal.png", "position": Vector2(-5.0, MatchConstants.GOAL_POST_CENTER_Y_M)},
        {"name": "03-right-in-goal.png", "position": Vector2(105.0, MatchConstants.GOAL_POST_CENTER_Y_M)},
        {"name": "04-halfway.png", "position": Vector2(MatchConstants.HALFWAY_LINE_M, MatchConstants.GOAL_POST_CENTER_Y_M)},
        {"name": "05-touchline-closeup.png", "position": Vector2(MatchConstants.HALFWAY_LINE_M, 1.0)},
        {"name": "06-dashed-lines-closeup.png", "position": Vector2(40.0, 15.0)},
        {"name": "07-goal-post.png", "position": Vector2(MatchConstants.LEFT_TRY_LINE_M, MatchConstants.GOAL_POST_CENTER_Y_M),
            "zoom": MatchConstants.CAM_DETAIL_INSPECTION_ZOOM}
    ]
    for capture: Dictionary in captures:
        target.global_position = PitchModel.meters_to_px(capture["position"])
        target.set("info_text", "")
        var capture_zoom: float = MatchConstants.CAM_BASE_ZOOM
        if capture.has("zoom"):
            capture_zoom = capture["zoom"]
        camera.zoom = Vector2.ONE * capture_zoom
        _place_camera(camera, target)
        await _settle_frames()
        await _save_capture(capture["name"])
    quit(0)

func _settle_frames() -> void:
    for frame_index: int in range(24):
        await process_frame

func _save_capture(file_name: String) -> void:
    var absolute_dir: String = ProjectSettings.globalize_path(SCREENSHOT_DIR)
    DirAccess.make_dir_recursive_absolute(absolute_dir)
    await RenderingServer.frame_post_draw
    var screenshot: Image = get_root().get_texture().get_image()
    var result: Error = screenshot.save_png(absolute_dir.path_join(file_name))
    if result != OK:
        push_error("Could not save M1 screenshot: " + file_name)
    else:
        print("Saved M1 screenshot: ", file_name)

func _place_camera(camera: PitchCamera, target: Node2D) -> void:
    var desired_x: float = PitchCameraModel.look_ahead_x(target.global_position.x, Vector2.RIGHT)
    desired_x = PitchCameraModel.clamp_camera_x(desired_x, MatchConstants.REFERENCE_VIEWPORT_WIDTH, camera.zoom.x)
    camera.global_position = Vector2(desired_x, AxisHelpers.m_to_px_y(MatchConstants.GOAL_POST_CENTER_Y_M))
