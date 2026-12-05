class_name InputSource
extends RefCounted

var joystick_direction: Vector2 = Vector2.ZERO
var joystick_magnitude: float = 0.0
var pending_events: Array[Dictionary] = []
var recording: bool = false
var recording_start_tick: int = 0
var recorded_commands: Array[Dictionary] = []

func set_joystick(direction: Vector2, magnitude: float) -> void:
	joystick_direction = direction.normalized() if not direction.is_zero_approx() else Vector2.ZERO
	joystick_magnitude = clampf(magnitude, 0.0, 1.0)

func emit_button(button: String, pressed: bool, tick: int) -> void:
	pending_events.append({
		"button": button,
		"pressed": pressed,
		"tick": tick
	})

func command_for_tick(tick: int) -> Dictionary:
	var events: Array[Dictionary] = []
	var remaining_events: Array[Dictionary] = []
	for event: Dictionary in pending_events:
		if int(event["tick"]) <= tick:
			events.append(event.duplicate(true))
		else:
			remaining_events.append(event)
	pending_events = remaining_events
	var movement: Dictionary = movement_for_tick()
	var command: Dictionary = {
		"tick": tick,
		"move": {
			"x": float(movement["direction"].x),
			"y": float(movement["direction"].y),
			"magnitude": float(movement["magnitude"])
		},
		"buttons": events
	}
	if recording:
		var saved_command: Dictionary = command.duplicate(true)
		saved_command["tick"] = tick - recording_start_tick
		for event: Dictionary in saved_command["buttons"]:
			event["tick"] = int(event["tick"]) - recording_start_tick
		recorded_commands.append(saved_command)
	return command

func movement_for_tick() -> Dictionary:
	return {"direction": joystick_direction, "magnitude": joystick_magnitude}

func start_recording(tick: int) -> void:
	recording = true
	recording_start_tick = tick
	recorded_commands.clear()

func finish_recording(path: String, seed: int) -> bool:
	if not recording:
		push_error("DEV-08: Cannot save a replay when recording is stopped")
		return false
	recording = false
	var absolute_path: String = ProjectSettings.globalize_path(path)
	var directory: String = absolute_path.get_base_dir()
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(directory)
	if directory_error != OK:
		push_error("DEV-08: Could not create replay directory: " + directory)
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("DEV-08: Could not write replay: " + path)
		return false
	file.store_string(JSON.stringify({"seed": seed, "commands": recorded_commands}, "\t"))
	file.close()
	return true
