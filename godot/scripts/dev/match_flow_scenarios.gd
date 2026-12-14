extends Control

# DEV-05: lists the M5 match-flow and M6 referee fixtures (godot/tests/scenarios/match_flow/ and
# referee/) and runs one visually in MatchScene.

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -MatchConstants.PASS_SCENARIO_MENU_WIDTH_PX * 0.5
	panel.offset_top = -MatchConstants.PASS_SCENARIO_MENU_HEIGHT_PX * 0.5
	panel.offset_right = MatchConstants.PASS_SCENARIO_MENU_WIDTH_PX * 0.5
	panel.offset_bottom = MatchConstants.PASS_SCENARIO_MENU_HEIGHT_PX * 0.5
	add_child(panel)
	var contents: VBoxContainer = VBoxContainer.new()
	panel.add_child(contents)
	var title: Label = Label.new()
	title.text = "MATCH FLOW + REFEREE SCENARIOS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", MatchConstants.PASS_SCENARIO_LABEL_FONT_SIZE)
	contents.add_child(title)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contents.add_child(scroll)
	var list: VBoxContainer = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	var paths: Array[String] = MatchFlowScenarioRunner.fixture_paths()
	paths.append_array(MatchFlowScenarioRunner.fixture_paths(MatchConstants.REFEREE_SCENARIO_DIR))
	for path: String in paths:
		var fixture: Dictionary = MatchFlowScenarioRunner.load_fixture(path)
		if fixture.is_empty():
			continue
		var button: Button = Button.new()
		button.text = "%s  ->  %s" % [str(fixture["id"]), str(fixture.get("requirement", ""))]
		button.tooltip_text = str(fixture.get("description", ""))
		button.custom_minimum_size.y = MatchConstants.PASS_SCENARIO_BUTTON_HEIGHT_PX
		button.pressed.connect(_launch.bind(path))
		list.add_child(button)
	var back: Button = Button.new()
	back.text = "Back to DevMain"
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/dev/DevMain.tscn"))
	contents.add_child(back)

func _launch(path: String) -> void:
	MatchFlowScenarioRunner.selected_fixture_path = path
	BreakdownScenarioRunner.selected_fixture_path = ""
	BreakdownScenarioRunner.test_active = false
	PassingScenarioRunner.passing_test_mode = false
	PassingScenarioRunner.selected_fixture_path = ""
	KickTestRunner.clear()
	get_tree().change_scene_to_file("res://scenes/MatchScene.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file("res://scenes/dev/DevMain.tscn")
