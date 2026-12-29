extends Control

var bridge: BridgeAPI
var event_log: RichTextLabel
var final_result: RichTextLabel
var time_scale_value: float = 1.0
var overlay_visible: bool = false
var overlay: Label

func _ready() -> void:
    if EmbeddedApp.active():
        # Inside the app there is no dev menu: go straight to the match scene.
        get_tree().call_deferred("change_scene_to_file", "res://scenes/MatchScene.tscn")
        return
    ProjectSettings.set_setting("input_devices/pointing/emulate_touch_from_mouse", true)
    get_viewport().size = Vector2i(1280, 720)
    bridge = BridgeAPI.new()
    bridge.use_local_transport()
    add_child(bridge)
    bridge.envelope_received.connect(_on_envelope)
    _build_menu()
    _parse_args()
    call_deferred("_emit_ready")

func _emit_ready() -> void:
    bridge.emit_event("engine.ready", {"version": Engine.get_version_info().string})

func _build_menu() -> void:
    var menu: VBoxContainer = $Menu/MenuItems
    menu.add_theme_constant_override("separation", 8)
    _add_button(menu, "Play match", _play_match)
    _add_button(menu, "Players Test", _players_test)
    _add_button(menu, "Passing Test", _passing_test)
    _add_button(menu, "Kick Test", _kick_test)
    _add_button(menu, "Sprite Viewer", _sprite_viewer)
    _add_button(menu, "Import painted sprites", _import_painted_sprites)
    _add_button(menu, "Pitch Test", _pitch_test)
    _add_button(menu, "Scenarios", _open_scenarios)
    _add_button(menu, "Kicking Scenarios", _open_kicking_scenarios)
    _add_button(menu, "Breakdown Test", func() -> void: get_tree().change_scene_to_file("res://scenes/dev/BreakdownTestSetup.tscn"))
    _add_button(menu, "Breakdown Scenarios", func() -> void: get_tree().change_scene_to_file("res://scenes/dev/BreakdownScenarios.tscn"))
    _add_button(menu, "Match Flow + Referee Scenarios", func() -> void: get_tree().change_scene_to_file("res://scenes/dev/MatchFlowScenarios.tscn"))
    _add_button(menu, "Sim headless", _sim_headless)
    _add_button(menu, "Window 19.5:9", func() -> void: _set_window_preset(MatchConstants.WINDOW_PRESET_19_5_9_WIDTH))
    _add_button(menu, "Window 20:9", func() -> void: _set_window_preset(MatchConstants.WINDOW_PRESET_20_9_WIDTH))
    _add_button(menu, "Window 16:9", func() -> void: _set_window_preset(MatchConstants.WINDOW_PRESET_16_9_WIDTH))
    _add_button(menu, "Window 4:3", func() -> void: _set_window_preset(MatchConstants.WINDOW_PRESET_4_3_WIDTH))
    _add_button(menu, "match.start", func() -> void: _send_sample_start())
    _add_button(menu, "match.pause", func() -> void: bridge.send({"type": "match.pause", "payload": null}))
    _add_button(menu, "match.resume", func() -> void: bridge.send({"type": "match.resume", "payload": null}))
    _add_button(menu, "match.quit", func() -> void: bridge.send({"type": "match.quit", "payload": null}))
    _add_button(menu, "settings.update", func() -> void: bridge.send({"type": "settings.update", "payload": {"sfx": true, "music": true, "haptics": true, "controlsScale": 1.0, "leftHanded": false}}))
    _add_button(menu, "Time scale 0.5x", func() -> void: _set_time_scale(0.5))
    _add_button(menu, "Time scale 1x", func() -> void: _set_time_scale(1.0))
    _add_button(menu, "Time scale 8x", func() -> void: _set_time_scale(8.0))
    _add_button(menu, "Record replay", _record_replay)
    _add_button(menu, "Load replay", _load_replay)

    event_log = RichTextLabel.new()
    event_log.size = Vector2(420, 220)
    event_log.position = Vector2(12, 12)
    event_log.text = "Mock App Event Log"
    add_child(event_log)

    final_result = RichTextLabel.new()
    final_result.size = Vector2(420, 220)
    final_result.position = Vector2(12, 240)
    final_result.text = "MatchResult JSON"
    add_child(final_result)

    overlay = Label.new()
    overlay.position = Vector2(12, 470)
    overlay.size = Vector2(450, 180)
    overlay.text = "F1 developer overlay\nState: BOOT\nClock: 60.0\nTime scale: 1.0x\nN_att/N_def: 0/0"
    overlay.visible = false
    add_child(overlay)

func _add_button(parent: VBoxContainer, text: String, callback: Callable) -> void:
    var button: Button = Button.new()
    button.text = text
    button.pressed.connect(callback)
    parent.add_child(button)

func _parse_args() -> void:
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--seed="):
            seed_from_string(argument.trim_prefix("--seed="))
        elif argument.begins_with("--half="):
            pass
        elif argument.begins_with("--fast="):
            time_scale_value = float(argument.trim_prefix("--fast="))
            Engine.time_scale = time_scale_value

func seed_from_string(value: String) -> void:
    print("DEV seed=", value)

func _send_sample_start() -> void:
    var file: FileAccess = FileAccess.open("res://data/dev/sample_match_config.json", FileAccess.READ)
    if file == null:
        push_error("Sample match config missing")
        return
    var payload: Variant = JSON.parse_string(file.get_as_text())
    bridge.send({"type": "match.start", "payload": payload})

func _players_test() -> void:
    MatchFlow.play_match_requested = false
    BreakdownScenarioRunner.test_active = false
    BreakdownScenarioRunner.selected_fixture_path = ""
    PassingScenarioRunner.passing_test_mode = false
    PassingScenarioRunner.selected_fixture_path = ""
    get_tree().change_scene_to_file("res://scenes/MatchScene.tscn")

func _play_match() -> void:
    MatchFlow.play_match_requested = true
    BreakdownScenarioRunner.test_active = false
    BreakdownScenarioRunner.selected_fixture_path = ""
    PassingScenarioRunner.passing_test_mode = false
    PassingScenarioRunner.selected_fixture_path = ""
    get_tree().change_scene_to_file("res://scenes/MatchScene.tscn")

func _passing_test() -> void:
    BreakdownScenarioRunner.test_active = false
    BreakdownScenarioRunner.selected_fixture_path = ""
    PassingScenarioRunner.passing_test_mode = true
    PassingScenarioRunner.selected_fixture_path = ""
    get_tree().change_scene_to_file("res://scenes/MatchScene.tscn")

func _kick_test() -> void:
    BreakdownScenarioRunner.test_active = false
    BreakdownScenarioRunner.selected_fixture_path = ""
    PassingScenarioRunner.passing_test_mode = false
    PassingScenarioRunner.selected_fixture_path = ""
    get_tree().change_scene_to_file("res://scenes/dev/KickTestSetup.tscn")

func _open_kicking_scenarios() -> void:
    BreakdownScenarioRunner.test_active = false
    BreakdownScenarioRunner.selected_fixture_path = ""
    get_tree().change_scene_to_file("res://scenes/dev/KickingScenarios.tscn")

func _pitch_test() -> void:
    get_tree().change_scene_to_file("res://scenes/dev/PitchTest.tscn")

func _sprite_viewer() -> void:
    get_tree().change_scene_to_file("res://scenes/dev/SpriteViewer.tscn")

# ART-06: converts art/players/player_paintable.png into the game atlas. Scenes opened
# afterwards (Sprite Viewer, Play match, ...) load the new sprites.
func _import_painted_sprites() -> void:
    var result: Dictionary = PlayerPaintSheet.import_file()
    if bool(result["ok"]):
        final_result.text = "Imported painted sprites from %s\nOpen Sprite Viewer or a match to see them." % PlayerPaintSheet.paintable_path()
        return
    var lines: PackedStringArray = PackedStringArray(["Sprite import FAILED (%d problems); the game atlas was not changed:" % int(result["error_count"])])
    for message: String in result["errors"]:
        lines.append("- " + message)
    final_result.text = "\n".join(lines)
    push_warning(final_result.text)

func _set_window_preset(width: int) -> void:
    get_window().size = Vector2i(width, MatchConstants.WINDOW_PRESET_HEIGHT)

func _open_scenarios() -> void:
    BreakdownScenarioRunner.test_active = false
    BreakdownScenarioRunner.selected_fixture_path = ""
    get_tree().change_scene_to_file("res://scenes/dev/PassingScenarios.tscn")

func _sim_headless() -> void:
    print("Run: godot --headless --path godot -s scripts/tools/run_headless.gd -- --fast=8")

func _set_time_scale(scale: float) -> void:
    time_scale_value = scale
    Engine.time_scale = scale
    overlay.text = "F1 developer overlay\nState: BOOT\nClock: 60.0\nTime scale: %.1fx\nN_att/N_def: 0/0" % scale

func _record_replay() -> void:
    var replay: Dictionary = {"seed": 7, "events": ["match.start", "match.pause", "match.resume"]}
    DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://replays"))
    var file: FileAccess = FileAccess.open("user://replays/m0_replay.json", FileAccess.WRITE)
    if file != null:
        file.store_string(JSON.stringify(replay, "\t"))
        file.close()
        event_log.text += "\nRecorded replay: user://replays/m0_replay.json"

func _load_replay() -> void:
    var file: FileAccess = FileAccess.open("user://replays/m0_replay.json", FileAccess.READ)
    if file == null:
        event_log.text += "\nReplay not found"
        return
    event_log.text += "\nLoaded replay: " + file.get_as_text()

func _on_envelope(envelope: Dictionary) -> void:
    event_log.text += "\n" + JSON.stringify(envelope)
    if envelope["type"] == "match.full_time":
        final_result.text = JSON.stringify(envelope["payload"], "\t")

func _unhandled_input(event: InputEvent) -> void:
    if event is InputEventKey and event.pressed and event.keycode == KEY_F1:
        overlay_visible = !overlay_visible
        overlay.visible = overlay_visible
