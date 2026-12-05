extends Node2D

var attack_dir: Vector2 = Vector2.RIGHT
var target: Node2D
var camera: PitchCamera
var meter_grid: Node2D
var overlay: Label
var grid_enabled: bool = false

func _ready() -> void:
    ProjectSettings.set_setting("input_devices/pointing/emulate_touch_from_mouse", true)
    target = Node2D.new()
    target.name = "Target"
    target.set_script(load("res://scripts/match/pitch_target.gd"))
    target.global_position = PitchModel.meters_to_px(Vector2(MatchConstants.HALFWAY_LINE_M, MatchConstants.GOAL_POST_CENTER_Y_M))
    add_child(target)

    camera = PitchCamera.new()
    camera.name = "PitchCamera"
    camera.position = Vector2(
        AxisHelpers.m_to_px_x(MatchConstants.HALFWAY_LINE_M),
        AxisHelpers.m_to_px_y(MatchConstants.GOAL_POST_CENTER_Y_M)
    )
    add_child(camera)
    camera.set_target(target)
    camera.set_attack_dir(attack_dir)

    meter_grid = Node2D.new()
    meter_grid.set_script(load("res://scripts/match/meter_grid.gd"))
    meter_grid.z_index = 12
    add_child(meter_grid)

    var canvas: CanvasLayer = CanvasLayer.new()
    canvas.layer = 100
    add_child(canvas)
    overlay = Label.new()
    overlay.position = Vector2(16.0, 16.0)
    overlay.add_theme_color_override("font_color", Color("#F7F1DC"))
    canvas.add_child(overlay)

    _update_target_info()

func _process(delta: float) -> void:
    var direction: Vector2 = Vector2.ZERO
    if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_LEFT):
        direction.x -= 1.0
    if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
        direction.x += 1.0
    if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_UP):
        direction.y -= 1.0
    if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
        direction.y += 1.0
    if direction != Vector2.ZERO:
        target.global_position += direction.normalized() * MatchConstants.DEV_TARGET_SPEED_PX_S * delta
        target.global_position = PitchModel.meters_to_px(PitchModel.clamp_to_pitch(
            PitchModel.px_to_m(target.global_position), 0.0))
    _update_target_info()

func _input(event: InputEvent) -> void:
    if event is InputEventMouseMotion:
        target.global_position = get_global_mouse_position()
        _update_target_info()
    elif event is InputEventKey and event.pressed and not event.echo:
        match event.keycode:
            KEY_F1:
                overlay.visible = not overlay.visible
            KEY_F2:
                grid_enabled = not grid_enabled
                meter_grid.set("enabled", grid_enabled)
                meter_grid.queue_redraw()
            KEY_T:
                attack_dir = Vector2.LEFT if attack_dir.x > 0.0 else Vector2.RIGHT
                camera.set_attack_dir(attack_dir)
            KEY_ESCAPE:
                get_tree().change_scene_to_file("res://scenes/dev/DevMain.tscn")

func _update_target_info() -> void:
    var position_m: Vector2 = PitchModel.px_to_m(target.global_position)
    var zone: String = PitchModel.zone_at(position_m)
    var info: String = "Zone: %s  (%.1f m, %.1f m)" % [zone, position_m.x, position_m.y]
    target.set("info_text", info)
    target.queue_redraw()
    var own_try: float = PitchModel.own_try_line_x(attack_dir)
    var opp_try: float = PitchModel.opp_try_line_x(attack_dir)
    overlay.text = "M1 Pitch Test  |  F1 overlay  F2 meter grid  T flip attack  Esc menu\nTarget: %.1f px, %.1f px  |  %.1f m, %.1f m\n%s  |  attackDir: %s  |  own/opp try lines: %.0f / %.0f" % [
        target.global_position.x, target.global_position.y, position_m.x, position_m.y,
        zone, "right" if attack_dir.x > 0.0 else "left", own_try, opp_try
    ]
