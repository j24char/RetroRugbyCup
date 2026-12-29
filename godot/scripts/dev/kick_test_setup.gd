extends Control

var attack_direction: OptionButton
var difficulty_selector: OptionButton
var kicking_slider: HSlider
var grounding_y_slider: HSlider
var penalty_distance_slider: HSlider

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_viewport().size = Vector2i(MatchConstants.WINDOW_PRESET_16_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT)
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -MatchConstants.KICK_DEV_PANEL_WIDTH_PX * 0.5
	panel.offset_top = -MatchConstants.KICK_DEV_PANEL_HEIGHT_PX * 0.5
	panel.offset_right = MatchConstants.KICK_DEV_PANEL_WIDTH_PX * 0.5
	panel.offset_bottom = MatchConstants.KICK_DEV_PANEL_HEIGHT_PX * 0.5
	add_child(panel)
	var contents: VBoxContainer = VBoxContainer.new()
	contents.add_theme_constant_override("separation", MatchConstants.PASS_SCENARIO_MENU_MARGIN_PX * 0.25)
	panel.add_child(contents)
	var title: Label = Label.new()
	title.text = "KICK TEST  |  M3B"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", MatchConstants.PASS_SCENARIO_LABEL_FONT_SIZE)
	contents.add_child(title)
	var direction_label: Label = Label.new()
	direction_label.text = "Attack direction"
	contents.add_child(direction_label)
	attack_direction = OptionButton.new()
	attack_direction.add_item("Attack right (+x)", 1)
	attack_direction.add_item("Attack left (-x)", -1)
	contents.add_child(attack_direction)
	var difficulty_label: Label = Label.new()
	difficulty_label.text = "Difficulty"
	contents.add_child(difficulty_label)
	difficulty_selector = OptionButton.new()
	difficulty_selector.add_item("Easy")
	difficulty_selector.add_item("Normal")
	difficulty_selector.add_item("Hard")
	difficulty_selector.select(1)
	contents.add_child(difficulty_selector)
	var kicking_label: Label = Label.new()
	kicking_label.text = "Kicking: 75"
	kicking_label.name = "KickingLabel"
	contents.add_child(kicking_label)
	kicking_slider = HSlider.new()
	kicking_slider.min_value = 1.0
	kicking_slider.max_value = 100.0
	kicking_slider.step = 1.0
	kicking_slider.value = 75.0
	kicking_slider.value_changed.connect(func(value: float) -> void:
		kicking_label.text = "Kicking: %d" % roundi(value)
	)
	contents.add_child(kicking_slider)
	var y_label: Label = Label.new()
	y_label.text = "Conversion grounding y: 35.0 m"
	y_label.name = "GroundingYLabel"
	contents.add_child(y_label)
	grounding_y_slider = HSlider.new()
	grounding_y_slider.min_value = MatchConstants.TOP_TOUCHLINE_M
	grounding_y_slider.max_value = MatchConstants.BOTTOM_TOUCHLINE_M
	grounding_y_slider.step = 0.5
	grounding_y_slider.value = MatchConstants.GOAL_POST_CENTER_Y_M
	grounding_y_slider.value_changed.connect(func(value: float) -> void:
		y_label.text = "Conversion grounding y: %.1f m" % value
	)
	contents.add_child(grounding_y_slider)
	var penalty_distance_label: Label = Label.new()
	penalty_distance_label.text = "Penalty spot distance from posts: %.1f m" % MatchConstants.KICK_TEST_PENALTY_DISTANCE_DEFAULT_M
	penalty_distance_label.name = "PenaltyDistanceLabel"
	contents.add_child(penalty_distance_label)
	penalty_distance_slider = HSlider.new()
	penalty_distance_slider.min_value = MatchConstants.KICK_TEST_PENALTY_DISTANCE_MIN_M
	penalty_distance_slider.max_value = MatchConstants.KICK_TEST_PENALTY_DISTANCE_MAX_M
	penalty_distance_slider.step = 0.5
	penalty_distance_slider.value = MatchConstants.KICK_TEST_PENALTY_DISTANCE_DEFAULT_M
	penalty_distance_slider.value_changed.connect(func(value: float) -> void:
		penalty_distance_label.text = "Penalty spot distance from posts: %.1f m" % value
	)
	contents.add_child(penalty_distance_slider)
	var instructions: Label = Label.new()
	instructions.text = "KICKOFF, DROP-OUT, CONVERSION, PENALTY GOAL use the meter.\nOPEN PLAY charges on hold; DROP GOAL uses contextual DROP, bounce, then meter."
	instructions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	contents.add_child(instructions)
	for option: Dictionary in [
		{"label": "Kickoff — center spot", "context": KickContext.Value.KICKOFF},
		{"label": "22 m drop-out", "context": KickContext.Value.DROP_OUT},
		{"label": "Conversion", "context": KickContext.Value.CONVERSION},
		{"label": "Penalty goal", "context": KickContext.Value.PENALTY_GOAL},
		{"label": "Drop goal — double-tap B in range", "context": KickContext.Value.DROP_GOAL},
		{"label": "Open-play carrier", "context": KickContext.Value.OPEN_PLAY}
	]:
		var button: Button = Button.new()
		button.text = str(option["label"])
		button.custom_minimum_size.y = MatchConstants.PASS_SCENARIO_BUTTON_HEIGHT_PX
		button.pressed.connect(_start_context.bind(option["context"]))
		contents.add_child(button)
	var back: Button = Button.new()
	back.text = "Back to DevMain"
	back.pressed.connect(func() -> void:
		KickTestRunner.clear()
		get_tree().change_scene_to_file("res://scenes/dev/DevMain.tscn")
	)
	contents.add_child(back)

func _start_context(context: KickContext.Value) -> void:
	var difficulty: String = ["easy", "normal", "hard"][difficulty_selector.selected]
	KickTestRunner.begin_test(
		context,
		int(attack_direction.get_selected_id()),
		kicking_slider.value,
		difficulty,
		grounding_y_slider.value,
		penalty_distance_slider.value
	)
	PassingScenarioRunner.passing_test_mode = false
	PassingScenarioRunner.selected_fixture_path = ""
	get_tree().change_scene_to_file("res://scenes/MatchScene.tscn")
