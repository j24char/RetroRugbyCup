extends GutTest

func test_inp_04_live_source_records_fixed_tick_button_events() -> void:
	var source: LiveInputSource = LiveInputSource.new()
	source.set_joystick(Vector2.RIGHT, 0.65)
	source.start_recording(20)
	source.emit_button("pass", true, 21)
	var command: Dictionary = source.command_for_tick(21)
	assert_eq(command["tick"], 21)
	assert_eq(command["move"]["x"], 1.0)
	assert_eq(command["move"]["magnitude"], 0.65)
	assert_eq(command["buttons"][0]["tick"], 21)
	assert_eq(source.recorded_commands[0]["tick"], 1)
	assert_eq(source.recorded_commands[0]["buttons"][0]["tick"], 1)

func test_ctl_01_switch_selects_nearest_teammate_to_ball() -> void:
	var positions: Array[Vector2] = [
		Vector2(100.0, 0.0), Vector2(510.0, 10.0), Vector2(490.0, 20.0), Vector2(500.0, 5.0)
	]
	var sides: Array[String] = ["home", "home", "home", "away"]
	assert_eq(ControlSelectionModel.nearest_player_index(
		positions, sides, "home", Vector2(500.0, 0.0)
	), 1)
	assert_eq(ControlSelectionModel.nearest_player_index(
		positions, sides, "away", Vector2(500.0, 0.0)
	), 3)
