class_name PlayersTestUI
extends Control

signal button_event(button: String, pressed: bool)
signal settings_update(settings: Dictionary)
signal defense_toggled(defending: bool)
signal camera_target_toggled(follow_ball: bool)
signal stress_toggled(enabled: bool)
signal record_toggled(recording: bool)
signal replay_requested()
signal cycle_requested()
signal ball_move_requested()
signal ball_give_requested()
signal ball_drop_requested()
signal ball_kick_requested()
signal hitbox_toggled(visible: bool)
signal window_preset_requested(size: Vector2i)
signal size_preset_requested(preset_index: int)
signal overlay_toggled(visible: bool)

var input_source: InputSource
var left_handed: bool = false
var controls_scale: float = 1.0
var defending: bool = false
var follow_ball: bool = false
var stress_enabled: bool = false
var recording: bool = false
var hitboxes_visible: bool = false
# Playtest fix (2026-12-14): the debug text (and every player's name) is off by default; F1
# shows it. F2 shows / hides the Mock App panel.
var overlay_visible: bool = false
var _buttons: Dictionary = {}
var _joystick: TouchJoystickControl
var _control_panel: PanelContainer
var _button_layer: Control
var _tap_area: Control
var _debug_label: Label
var _event_label: Label
var _scale_slider: HSlider
var _size_readout: Label
var _size_buttons: Array[Button] = []
var _pass_hold_meter: PassHoldMeter
var _kick_meter: KickMeter
var _kick_type_label: Label
var _cancel_beep: AudioStreamPlayer
var _cancel_tween: Tween
var _pick_up_flash: Panel
var pick_up_flashing: bool = false

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_controls()
	_cancel_beep = AudioStreamPlayer.new()
	_cancel_beep.name = "NoPassSound"
	_cancel_beep.stream = _make_cancel_beep()
	_cancel_beep.volume_db = -12.0
	add_child(_cancel_beep)
	resized.connect(_layout_controls)
	_layout_controls()

func set_input_source(source: InputSource) -> void:
	input_source = source
	if _joystick != null:
		_joystick.input_source = source

func apply_settings(left_value: bool, scale_value: float) -> void:
	left_handed = left_value
	controls_scale = clampf(
		scale_value,
		MatchConstants.CONTROLS_SCALE_MIN,
		MatchConstants.CONTROLS_SCALE_MAX
	)
	if _scale_slider != null:
		_scale_slider.set_value_no_signal(controls_scale)
	_layout_controls()

func set_defending(value: bool) -> void:
	defending = value
	_update_switch_label()

func set_camera_follow_ball(value: bool) -> void:
	follow_ball = value
	var button: Button = _control_panel.get_node_or_null("Controls/Buttons/CameraButton") as Button
	if button != null:
		button.text = "Camera: Ball" if follow_ball else "Camera: Player"

func set_metrics(text: String) -> void:
	_debug_label.text = text

func set_size_preset(preset_index: int) -> void:
	if preset_index < 0 or preset_index >= MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX.size():
		push_error("DEV-14: Invalid player size preset %d" % preset_index)
		return
	var body_height: float = MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX[preset_index]
	var display_scale: float = PlayerScaleModel.display_scale(body_height)
	_size_readout.text = "Body %.0f px (%.1fx) | %.1f%% screen | %.1f mm phone estimate | 1-4" % [
		body_height,
		display_scale,
		PlayerScaleModel.screen_height_percent(body_height),
		PlayerScaleModel.physical_height_mm(body_height)
	]
	for index: int in range(_size_buttons.size()):
		_size_buttons[index].button_pressed = index == preset_index

func set_event_status(text: String) -> void:
	_event_label.text = text

func set_pass_status(status: Dictionary) -> void:
	var state: String = str(status.get("state", ""))
	var hold_duration_s: float = float(status.get("hold_duration_s", 0.0))
	var progress: float = clampf(
		(hold_duration_s - MatchConstants.PASS_TAP_MAX_S)
			/ (MatchConstants.PASS_HOLD_FULL_S - MatchConstants.PASS_TAP_MAX_S),
		0.0,
		1.0
	)
	if state == "holding":
		_pass_hold_meter.set_progress(progress)
	else:
		_pass_hold_meter.clear()
	if state == "cancelled":
		_play_cancel_feedback(str(status.get("message", "NO PASS — ball retained")))
	elif status.has("message"):
		set_event_status(str(status["message"]))

func set_kick_status(status: Dictionary) -> void:
	var state: String = str(status.get("state", "idle"))
	var kicking: bool = not (state == "idle" or state == "resolved" or state == "cancelled")
	_kick_meter.visible = kicking
	_kick_type_label.visible = kicking
	if not kicking:
		_kick_meter.clear()
	else:
		_kick_meter.set_value(
			float(status.get("value", 0.0)),
			bool(status.get("locked", false)),
			bool(status.get("charge_mode", false))
		)
	_kick_type_label.text = str(status.get("type_label", ""))
	if status.has("message"):
		set_event_status(str(status["message"]))

# INP-02: the two buttons show what they do right now (A: PASS / SWITCH / MARK / PICK UP,
# B: KICK / DIVE). In drop-goal range B reminds the user that a double-tap drops.
func set_button_actions(a_action: String, b_action: String, drop_in_range: bool = false) -> void:
	var b_text: String = b_action
	if b_action == TackleBreakdownFlow.ACTION_KICK and drop_in_range:
		b_text = "KICK\n2x DROP"
	_set_button_caption("pass", "A", a_action)
	_set_button_caption("kick", "B", b_text)
	_update_pick_up_flash(a_action == TackleBreakdownFlow.ACTION_PICK_UP)

# PICK UP (A) flashes from the moment the 9 can recover the ball until it is picked up.
func _update_pick_up_flash(active: bool) -> void:
	pick_up_flashing = active
	if _pick_up_flash == null:
		return
	if not active:
		_pick_up_flash.visible = false
		return
	var phase: float = fmod(Time.get_ticks_msec() / 1000.0 * MatchConstants.PICK_UP_FLASH_HZ, 1.0)
	_pick_up_flash.visible = phase < 0.5

func button_caption(button_name: String) -> String:
	var button: Button = _buttons.get(button_name) as Button
	return button.text if button != null else ""

func _set_button_caption(button_name: String, letter: String, action: String) -> void:
	var button: Button = _buttons.get(button_name) as Button
	if button == null:
		return
	var text: String = letter + "\n" + (action if not action.is_empty() else "-")
	if button.text != text:
		button.text = text

func set_overlay_visible(value: bool) -> void:
	overlay_visible = value
	_debug_label.visible = value
	RugbyPlayer.show_all_names = value
	overlay_toggled.emit(value)

func set_panel_visible(value: bool) -> void:
	if _control_panel.visible != value:
		_toggle_panel()

func panel_visible() -> bool:
	return _control_panel.visible

# The kick meter and kick-type caption only show while a kick is being taken.
func kick_meter_visible() -> bool:
	return _kick_meter.visible

func _build_controls() -> void:
	_joystick = TouchJoystickControl.new()
	_joystick.name = "VirtualJoystick"
	_joystick.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_joystick)
	_button_layer = Control.new()
	_button_layer.name = "GameplayButtons"
	_button_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_button_layer)
	# INP-04: taps anywhere outside the controls (ruck joining, scrum push).
	_tap_area = Control.new()
	_tap_area.name = "TapArea"
	_tap_area.mouse_filter = Control.MOUSE_FILTER_STOP
	_tap_area.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_tap_area.gui_input.connect(_on_tap_area_input)
	add_child(_tap_area)
	move_child(_tap_area, 0)
	_add_gameplay_button("pass", "A\nPASS")
	_add_gameplay_button("kick", "B\nKICK")

	_control_panel = PanelContainer.new()
	_control_panel.name = "MockAppPanel"
	_control_panel.position = Vector2(16.0, 16.0)
	_control_panel.custom_minimum_size = Vector2(550.0, 0.0)
	add_child(_control_panel)
	var panel_contents: VBoxContainer = VBoxContainer.new()
	panel_contents.name = "Controls"
	panel_contents.add_theme_constant_override("separation", 6)
	_control_panel.add_child(panel_contents)
	var title: Label = Label.new()
	title.text = "Players Test / Mock App"
	title.add_theme_font_size_override("font_size", MatchConstants.DEV_PANEL_TITLE_FONT_SIZE)
	panel_contents.add_child(title)
	var row_one: HBoxContainer = HBoxContainer.new()
	row_one.name = "Buttons"
	panel_contents.add_child(row_one)
	_add_panel_button(row_one, "CameraButton", "Camera: Player", _toggle_camera)
	_add_panel_button(row_one, "DefenseButton", "Toggle Defense", _toggle_defense)
	_add_panel_button(row_one, "StressButton", "Stress: Off", _toggle_stress)
	var row_two: HBoxContainer = HBoxContainer.new()
	panel_contents.add_child(row_two)
	_add_panel_button(row_two, "RecordButton", "Record", _toggle_recording)
	_add_panel_button(row_two, "ReplayButton", "Replay", func() -> void: replay_requested.emit())
	_add_panel_button(row_two, "CycleButton", "Cycle Player", func() -> void: cycle_requested.emit())
	var row_three: HBoxContainer = HBoxContainer.new()
	panel_contents.add_child(row_three)
	_add_panel_button(row_three, "BallButton", "Move Ball", func() -> void: ball_move_requested.emit())
	_add_panel_button(row_three, "HitboxButton", "Hitboxes: Off", _toggle_hitboxes)
	_add_panel_button(row_three, "Window19Button", "19.5:9", func() -> void:
		window_preset_requested.emit(Vector2i(MatchConstants.WINDOW_PRESET_19_5_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT))
	)
	_add_panel_button(row_three, "Window16Button", "16:9", func() -> void:
		window_preset_requested.emit(Vector2i(MatchConstants.WINDOW_PRESET_16_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT))
	)
	var ball_actions: HBoxContainer = HBoxContainer.new()
	panel_contents.add_child(ball_actions)
	_add_panel_button(ball_actions, "GiveBallButton", "Give ball", func() -> void: ball_give_requested.emit())
	_add_panel_button(ball_actions, "DropBallButton", "Drop ball", func() -> void: ball_drop_requested.emit())
	_add_panel_button(ball_actions, "KickBallButton", "Kick loose", func() -> void: ball_kick_requested.emit())
	var size_row: HBoxContainer = HBoxContainer.new()
	panel_contents.add_child(size_row)
	var size_button_group: ButtonGroup = ButtonGroup.new()
	size_button_group.allow_unpress = false
	for preset_index: int in range(MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX.size()):
		var button_preset_index: int = preset_index
		var height: float = MatchConstants.PLAYER_BODY_HEIGHT_PRESETS_PX[preset_index]
		var size_button: Button = Button.new()
		size_button.text = "%d: %.0f px" % [preset_index + 1, height]
		size_button.focus_mode = Control.FOCUS_NONE
		size_button.toggle_mode = true
		size_button.button_group = size_button_group
		size_button.pressed.connect(func() -> void: size_preset_requested.emit(button_preset_index))
		size_row.add_child(size_button)
		_size_buttons.append(size_button)
	var settings_row: HBoxContainer = HBoxContainer.new()
	panel_contents.add_child(settings_row)
	var hand_toggle: CheckButton = CheckButton.new()
	hand_toggle.text = "Left handed"
	hand_toggle.toggled.connect(_on_left_handed_toggled)
	settings_row.add_child(hand_toggle)
	_scale_slider = HSlider.new()
	_scale_slider.min_value = MatchConstants.CONTROLS_SCALE_MIN
	_scale_slider.max_value = MatchConstants.CONTROLS_SCALE_MAX
	_scale_slider.step = 0.05
	_scale_slider.value = controls_scale
	_scale_slider.custom_minimum_size = Vector2(180.0, 24.0)
	_scale_slider.value_changed.connect(_on_scale_changed)
	settings_row.add_child(_scale_slider)
	var scale_label: Label = Label.new()
	scale_label.text = "Control size"
	settings_row.add_child(scale_label)
	_event_label = Label.new()
	_event_label.text = "Input events appear here"
	panel_contents.add_child(_event_label)
	_size_readout = Label.new()
	panel_contents.add_child(_size_readout)
	set_size_preset(PlayerScaleModel.default_preset_index())
	_add_panel_button(panel_contents, "HidePanelButton", "Hide Mock App panel", _toggle_panel)
	_debug_label = Label.new()
	_debug_label.position = Vector2(16.0, 330.0)
	_debug_label.size = Vector2(
		MatchConstants.PASS_DEBUG_LABEL_WIDTH_PX,
		MatchConstants.PASS_DEBUG_LABEL_HEIGHT_PX
	)
	_debug_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_debug_label.add_theme_font_size_override(
		"font_size",
		MatchConstants.PASS_DEBUG_LABEL_FONT_SIZE
	)
	_debug_label.add_theme_color_override("font_color", Color(1.0, 1.0, 0.9))
	_debug_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.9))
	_debug_label.add_theme_constant_override("shadow_offset_x", 2)
	_debug_label.add_theme_constant_override("shadow_offset_y", 2)
	_debug_label.visible = overlay_visible
	add_child(_debug_label)
	_layout_controls()

func _add_gameplay_button(button_name: String, caption: String) -> void:
	var button: Button = Button.new()
	button.name = button_name
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", MatchConstants.GAMEPLAY_BUTTON_FONT_SIZE)
	button.add_theme_color_override("font_color", Color(0.98, 0.96, 0.86))
	button.add_theme_color_override("font_disabled_color", Color(0.55, 0.56, 0.55))
	if button_name == "pass":
		_pick_up_flash = Panel.new()
		_pick_up_flash.name = "PickUpFlash"
		_pick_up_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pick_up_flash.visible = false
		var flash_style: StyleBoxFlat = StyleBoxFlat.new()
		flash_style.bg_color = MatchConstants.PICK_UP_FLASH_COLOR
		flash_style.border_color = Color(MatchConstants.PICK_UP_FLASH_COLOR, 1.0)
		flash_style.set_border_width_all(MatchConstants.PICK_UP_FLASH_BORDER_PX)
		flash_style.set_corner_radius_all(int(MatchConstants.CONTROL_BUTTON_DIAMETER_PX))
		_pick_up_flash.add_theme_stylebox_override("panel", flash_style)
		_pick_up_flash.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		button.add_child(_pick_up_flash)
		_pass_hold_meter = PassHoldMeter.new()
		_pass_hold_meter.name = "PassHoldMeter"
		_pass_hold_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_pass_hold_meter.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		button.add_child(_pass_hold_meter)
	if button_name == "kick":
		_kick_meter = KickMeter.new()
		_kick_meter.name = "KickMeter"
		_kick_meter.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_kick_meter.visible = false
		button.add_child(_kick_meter)
		_kick_type_label = Label.new()
		_kick_type_label.name = "KickTypeLabel"
		_kick_type_label.visible = false
		_kick_type_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_kick_type_label.add_theme_font_size_override("font_size", MatchConstants.GAMEPLAY_BUTTON_FONT_SIZE)
		_kick_type_label.add_theme_color_override("font_color", Color(0.98, 0.96, 0.86))
		_kick_type_label.add_theme_color_override("font_shadow_color", Color(0.05, 0.06, 0.08))
		_kick_type_label.add_theme_constant_override("shadow_offset_x", 2)
		_kick_type_label.add_theme_constant_override("shadow_offset_y", 2)
		button.add_child(_kick_type_label)
	button.button_down.connect(func() -> void:
		button.modulate = Color(0.78, 0.78, 0.78)
		button_event.emit(button_name, true)
	)
	button.button_up.connect(func() -> void:
		button.modulate = Color.WHITE
		button_event.emit(button_name, false)
	)
	_button_layer.add_child(button)
	_buttons[button_name] = button

func _add_panel_button(parent: Node, node_name: String, caption: String, callback: Callable) -> void:
	var button: Button = Button.new()
	button.name = node_name
	button.text = caption
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(callback)
	parent.add_child(button)

func _layout_controls() -> void:
	if _joystick == null:
		return
	var viewport_size: Vector2 = get_viewport_rect().size
	var joystick_center: Vector2 = JoystickModel.center(viewport_size, left_handed)
	_joystick.configure(input_source, joystick_center, controls_scale)
	var diameter: float = MatchConstants.CONTROL_BUTTON_DIAMETER_PX * controls_scale
	var button_size: Vector2 = Vector2.ONE * diameter
	var margin: float = MatchConstants.CONTROL_EDGE_MARGIN_PX
	var gap: float = MatchConstants.GAMEPLAY_BUTTON_GAP_PX * controls_scale
	var left_side: bool = left_handed
	var first_x: float = margin if left_side else viewport_size.x - margin - diameter * 2.0 - gap
	var second_x: float = first_x + diameter + gap
	var bottom_y: float = viewport_size.y - MatchConstants.CONTROL_BOTTOM_MARGIN_PX - diameter
	# Two buttons on a diagonal, like a handheld's A / B (B a little higher).
	var top_y: float = bottom_y - diameter * MatchConstants.GAMEPLAY_BUTTON_B_RAISE
	var placements: Dictionary = {
		"pass": Vector2(first_x, bottom_y),
		"kick": Vector2(second_x, top_y)
	}
	for button_name: String in placements:
		var button: Button = _buttons[button_name]
		button.size = button_size
		button.position = placements[button_name]
		button.custom_minimum_size = button_size
		button.add_theme_stylebox_override("normal", _button_style(Color(0.10, 0.14, 0.22, 0.88), diameter))
		button.add_theme_stylebox_override("pressed", _button_style(Color(0.76, 0.48, 0.16, 0.96), diameter))
		button.add_theme_stylebox_override("disabled", _button_style(Color(0.13, 0.14, 0.16, 0.72), diameter))
	if _kick_meter != null:
		_kick_meter.size = Vector2(
			MatchConstants.KICK_METER_WIDTH_PX * controls_scale,
			MatchConstants.KICK_METER_HEIGHT_PX * controls_scale
		)
		var kick_button: Button = _buttons["kick"] as Button
		var meter_left: float = clampf(
			kick_button.position.x + (diameter - _kick_meter.size.x) * 0.5,
			margin,
			viewport_size.x - margin - _kick_meter.size.x
		)
		_kick_meter.position = Vector2(
			meter_left - kick_button.position.x,
			-MatchConstants.KICK_METER_HEIGHT_PX * controls_scale - MatchConstants.KICK_METER_MARGIN_PX * controls_scale
		)
		var label_width: float = MatchConstants.KICK_METER_WIDTH_PX * 1.3 * controls_scale
		var label_left: float = clampf(
			meter_left + (_kick_meter.size.x - label_width) * 0.5,
			margin,
			viewport_size.x - margin - label_width
		)
		_kick_type_label.size = Vector2(
			label_width,
			MatchConstants.GAMEPLAY_BUTTON_FONT_SIZE * 1.5 * controls_scale
		)
		_kick_type_label.position = Vector2(
			label_left - kick_button.position.x,
			_kick_meter.position.y
				- _kick_type_label.size.y
				- MatchConstants.KICK_TYPE_LABEL_GAP_PX * controls_scale
		)

func _button_style(color: Color, diameter: float) -> StyleBoxFlat:
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = color
	var corner_radius: int = int(diameter / 2.0)
	style.corner_radius_top_left = corner_radius
	style.corner_radius_top_right = corner_radius
	style.corner_radius_bottom_left = corner_radius
	style.corner_radius_bottom_right = corner_radius
	style.border_width_left = MatchConstants.GAMEPLAY_BUTTON_BORDER_PX
	style.border_width_top = MatchConstants.GAMEPLAY_BUTTON_BORDER_PX
	style.border_width_right = MatchConstants.GAMEPLAY_BUTTON_BORDER_PX
	style.border_width_bottom = MatchConstants.GAMEPLAY_BUTTON_BORDER_PX
	style.border_color = Color(0.92, 0.87, 0.63)
	return style

func _toggle_camera() -> void:
	follow_ball = not follow_ball
	camera_target_toggled.emit(follow_ball)
	set_camera_follow_ball(follow_ball)

func _toggle_defense() -> void:
	defending = not defending
	defense_toggled.emit(defending)
	_update_switch_label()

func _toggle_stress() -> void:
	stress_enabled = not stress_enabled
	stress_toggled.emit(stress_enabled)
	var button: Button = _control_panel.get_node("Controls/Buttons/StressButton") as Button
	button.text = "Stress: On" if stress_enabled else "Stress: Off"

func _toggle_recording() -> void:
	recording = not recording
	record_toggled.emit(recording)
	var button: Button = _control_panel.get_node("Controls/Buttons/RecordButton") as Button
	button.text = "Stop Recording" if recording else "Record"

func _toggle_hitboxes() -> void:
	hitboxes_visible = not hitboxes_visible
	hitbox_toggled.emit(hitboxes_visible)
	var button: Button = _control_panel.get_node("Controls/Buttons/HitboxButton") as Button
	button.text = "Hitboxes: On" if hitboxes_visible else "Hitboxes: Off"

func _toggle_panel() -> void:
	_control_panel.visible = not _control_panel.visible
	var button: Button = _control_panel.get_node("Controls/HidePanelButton") as Button
	button.text = "Hide Mock App panel" if _control_panel.visible else "Show Mock App panel"

func _on_left_handed_toggled(value: bool) -> void:
	left_handed = value
	_layout_controls()
	settings_update.emit({"leftHanded": left_handed, "controlsScale": controls_scale})

func _on_scale_changed(value: float) -> void:
	controls_scale = value
	_layout_controls()
	settings_update.emit({"leftHanded": left_handed, "controlsScale": controls_scale})

func _update_switch_label() -> void:
	pass

# Only mouse-button events count: on phones Godot turns each touch into one (emulated) mouse
# press, so listening to InputEventScreenTouch as well would count every tap twice.
func _on_tap_area_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton:
		return
	var mouse: InputEventMouseButton = event as InputEventMouseButton
	if mouse.pressed and mouse.button_index == MOUSE_BUTTON_LEFT:
		button_event.emit("tap", true)
		button_event.emit("tap", false)

func _play_cancel_feedback(message: String) -> void:
	set_event_status(message)
	if _cancel_beep != null:
		_cancel_beep.play()
	var pass_button: Button = _buttons.get("pass") as Button
	if pass_button == null:
		return
	if _cancel_tween != null and _cancel_tween.is_running():
		_cancel_tween.kill()
	var original_position: Vector2 = pass_button.position
	_cancel_tween = create_tween()
	for direction: float in [1.0, -1.0, 1.0, -1.0]:
		_cancel_tween.tween_property(
			pass_button,
			"position",
			original_position + Vector2(
				direction * MatchConstants.PASS_CANCEL_SHAKE_OFFSET_PX,
				0.0
			),
			MatchConstants.PASS_CANCEL_SHAKE_STEP_S
		)
	_cancel_tween.tween_property(
		pass_button,
		"position",
		original_position,
		MatchConstants.PASS_CANCEL_SHAKE_STEP_S
	)

func _make_cancel_beep() -> AudioStreamWAV:
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.mix_rate = MatchConstants.PASS_CANCEL_BEEP_SAMPLE_RATE
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	var sample_count: int = roundi(
		MatchConstants.PASS_CANCEL_BEEP_SAMPLE_RATE
		* MatchConstants.PASS_CANCEL_BEEP_DURATION_S
	)
	var data: PackedByteArray = PackedByteArray()
	data.resize(sample_count * 2)
	for index: int in range(sample_count):
		var phase: float = (
			TAU * MatchConstants.PASS_CANCEL_BEEP_HZ * float(index)
			/ MatchConstants.PASS_CANCEL_BEEP_SAMPLE_RATE
		)
		var envelope: float = 1.0 - float(index) / float(sample_count)
		var sample: float = sin(phase) * MatchConstants.PASS_CANCEL_BEEP_AMPLITUDE * envelope
		data.encode_s16(index * 2, roundi(sample * 32767.0))
	stream.data = data
	return stream
