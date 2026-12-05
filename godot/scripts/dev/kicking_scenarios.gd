extends Control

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
	contents.add_theme_constant_override("separation", MatchConstants.PASS_SCENARIO_MENU_MARGIN_PX * 0.25)
	panel.add_child(contents)
	var title: Label = Label.new()
	title.text = "KICKING SCENARIOS"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", MatchConstants.PASS_SCENARIO_LABEL_FONT_SIZE)
	contents.add_child(title)
	var instructions: Label = Label.new()
	instructions.text = "Each fixture records kick context, input mode, seed, and expected results."
	contents.add_child(instructions)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	contents.add_child(scroll)
	var scenario_list: VBoxContainer = VBoxContainer.new()
	scenario_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(scenario_list)
	var files: PackedStringArray = DirAccess.get_files_at(KickScenarioRunner.SCENARIO_DIR)
	files.sort()
	for file_name: String in files:
		if not file_name.ends_with(".json"):
			continue
		var path: String = KickScenarioRunner.SCENARIO_DIR.path_join(file_name)
		var fixture: Dictionary = KickScenarioRunner.load_fixture(path)
		if fixture.is_empty():
			continue
		var expected: Dictionary = fixture["expected"]
		var button: Button = Button.new()
		button.text = "%s  ->  %s" % [
			str(fixture["id"]),
			"posts" if bool(expected.get("throughPosts", false)) else str(expected.get("reason", "miss"))
		]
		button.custom_minimum_size.y = MatchConstants.PASS_SCENARIO_BUTTON_HEIGHT_PX
		button.pressed.connect(_launch_scenario.bind(path))
		scenario_list.add_child(button)
	var back: Button = Button.new()
	back.text = "Back to DevMain"
	back.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/dev/DevMain.tscn")
	)
	contents.add_child(back)

func _launch_scenario(path: String) -> void:
	KickScenarioRunner.selected_fixture_path = path
	KickTestRunner.clear()
	get_tree().change_scene_to_file("res://scenes/MatchScene.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file("res://scenes/dev/DevMain.tscn")
