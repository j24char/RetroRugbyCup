extends Control

# DEV-04 Breakdown Test setup panel (M4).

var controls: Dictionary = {}

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel: PanelContainer = PanelContainer.new()
	panel.anchor_left = 0.5
	panel.anchor_top = 0.5
	panel.anchor_right = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -MatchConstants.KICK_DEV_PANEL_WIDTH_PX * 0.6
	panel.offset_top = -MatchConstants.KICK_DEV_PANEL_HEIGHT_PX * 0.5
	panel.offset_right = MatchConstants.KICK_DEV_PANEL_WIDTH_PX * 0.6
	panel.offset_bottom = MatchConstants.KICK_DEV_PANEL_HEIGHT_PX * 0.5
	add_child(panel)
	var scroll: ScrollContainer = ScrollContainer.new()
	panel.add_child(scroll)
	var contents: VBoxContainer = VBoxContainer.new()
	contents.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(contents)
	var title: Label = Label.new()
	title.text = "BREAKDOWN TEST  |  M4"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_font_size_override("font_size", MatchConstants.PASS_SCENARIO_LABEL_FONT_SIZE)
	contents.add_child(title)
	_option(contents, "user_role", "User controls", [["Attacking team (carrier)", "attack"], ["Defending team", "defense"], ["Nobody (CPU vs CPU)", "none"]])
	_option(contents, "carrier_case", "Tackled carrier", [["12 (the 9 recovers)", "12"], ["9 (the 10 recovers)", "9"], ["9, 10 injured (nearest recovers)", "9_no_10"]])
	_option(contents, "attack_dir", "Attack direction", [["Attack right (+x)", 1], ["Attack left (-x)", -1]])
	_option(contents, "difficulty", "Difficulty (AI roll-away failure)", [["Easy (12%)", "easy"], ["Normal (6%)", "normal"], ["Hard (2%)", "hard"]], 1)
	_option(contents, "joiner_mode", "Joiner arrival", [["Run in from support", "run"], ["Instant bind at delay", "instant"]])
	_spin(contents, "n_att", "Attacking joiners (N_att)", 0, MatchConstants.BRK_TEST_MAX_JOINERS, 1, 1)
	_spin(contents, "n_def", "Defending joiners (N_def)", 0, MatchConstants.BRK_TEST_MAX_JOINERS, 1, 2)
	_spin(contents, "att_delay_s", "Attacker delay (s)", 0.0, 5.0, 0.1, MatchConstants.DEV_JOINER_DEFAULT_DELAY_S)
	_spin(contents, "def_delay_s", "Defender delay (s)", 0.0, 5.0, 0.1, MatchConstants.DEV_JOINER_DEFAULT_DELAY_S)
	_spin(contents, "seed", "Seed", 1, 99999, 1, 7)
	_check(contents, "block_flag", "BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED", MatchConstants.BRK_BLOCK_RECOVERY_WHEN_OUTNUMBERED)
	_check(contents, "assisted_roll_away", "assistedRollAway (user tackler)", MatchConstants.ASSISTED_ROLL_AWAY_DEFAULT)
	var help: Label = Label.new()
	help.text = "In match: WASD move, J = A (PASS / SWITCH / MARK / PICK UP), K = B (KICK / DIVE),\nclick the pitch = add a player to the ruck, R restart, F1 overlay, Esc back."
	contents.add_child(help)
	var start: Button = Button.new()
	start.text = "Start Breakdown Test"
	start.custom_minimum_size.y = MatchConstants.PASS_SCENARIO_BUTTON_HEIGHT_PX
	start.pressed.connect(_start)
	contents.add_child(start)
	var back: Button = Button.new()
	back.text = "Back to DevMain"
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/dev/DevMain.tscn"))
	contents.add_child(back)

func _label(parent: Control, text: String) -> void:
	var label: Label = Label.new()
	label.text = text
	parent.add_child(label)

func _option(parent: Control, key: String, text: String, items: Array, selected: int = 0) -> void:
	_label(parent, text)
	var option: OptionButton = OptionButton.new()
	for item: Array in items:
		option.add_item(str(item[0]))
		option.set_item_metadata(option.item_count - 1, item[1])
	option.select(selected)
	parent.add_child(option)
	controls[key] = option

func _spin(parent: Control, key: String, text: String, minimum: float, maximum: float, step: float, value: float) -> void:
	_label(parent, text)
	var spin: SpinBox = SpinBox.new()
	spin.min_value = minimum
	spin.max_value = maximum
	spin.step = step
	spin.value = value
	parent.add_child(spin)
	controls[key] = spin

func _check(parent: Control, key: String, text: String, value: bool) -> void:
	var check: CheckBox = CheckBox.new()
	check.text = text
	check.button_pressed = value
	parent.add_child(check)
	controls[key] = check

func options() -> Dictionary:
	var result: Dictionary = {}
	for key: String in controls:
		var control: Control = controls[key]
		if control is OptionButton:
			var option: OptionButton = control
			result[key] = option.get_item_metadata(option.selected)
		elif control is SpinBox:
			result[key] = (control as SpinBox).value
		elif control is CheckBox:
			result[key] = (control as CheckBox).button_pressed
	return result

func _start() -> void:
	BreakdownScenarioRunner.test_config = BreakdownScenarioRunner.build_test_config(options())
	BreakdownScenarioRunner.test_active = true
	BreakdownScenarioRunner.selected_fixture_path = ""
	PassingScenarioRunner.passing_test_mode = false
	PassingScenarioRunner.selected_fixture_path = ""
	KickTestRunner.clear()
	get_tree().change_scene_to_file("res://scenes/MatchScene.tscn")

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_tree().change_scene_to_file("res://scenes/dev/DevMain.tscn")
