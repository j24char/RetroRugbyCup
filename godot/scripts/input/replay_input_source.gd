class_name ReplayInputSource
extends InputSource

var commands_by_tick: Dictionary = {}

static func load_replay(path: String) -> ReplayInputSource:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DEV-08: Could not open replay: " + path)
		return null
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("seed") or not parsed.has("commands"):
		push_error("DEV-08: Replay must include a seed and commands")
		return null
	if typeof(parsed["commands"]) != TYPE_ARRAY:
		push_error("DEV-08: Replay commands must be an array")
		return null
	var source: ReplayInputSource = ReplayInputSource.new()
	for command: Variant in parsed["commands"]:
		if typeof(command) != TYPE_DICTIONARY or not command.has("tick") or not command.has("move") or not command.has("buttons"):
			push_error("DEV-08: Replay contains an invalid command")
			return null
		source.commands_by_tick[int(command["tick"])] = command
	source.set_meta_seed(int(parsed["seed"]))
	return source

var replay_seed: int = 0

func set_meta_seed(seed_value: int) -> void:
	replay_seed = seed_value

func command_for_tick(tick: int) -> Dictionary:
	if commands_by_tick.has(tick):
		return commands_by_tick[tick].duplicate(true)
	return {
		"tick": tick,
		"move": {"x": 0.0, "y": 0.0, "magnitude": 0.0},
		"buttons": []
	}
