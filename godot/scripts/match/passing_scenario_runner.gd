class_name PassingScenarioRunner
extends RefCounted

static var selected_fixture_path: String = ""
static var passing_test_mode: bool = false

static func load_fixture(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DEV-05: Could not open passing scenario: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DEV-05: Passing scenario must be a JSON object: " + path)
		return {}
	var scenario: Dictionary = parsed
	for field: String in ["id", "seed", "attackDir", "passer", "players", "scriptedInput", "expected"]:
		if not scenario.has(field):
			push_error("DEV-05: Passing scenario is missing field " + field)
			return {}
	return scenario

static func targeting_data(scenario: Dictionary) -> Dictionary:
	if scenario.is_empty():
		return {}
	var passer_data: Dictionary = scenario["passer"]
	var passer: Dictionary = _player_record(passer_data)
	var candidates: Array[Dictionary] = []
	for player_data: Dictionary in scenario["players"]:
		candidates.append(_player_record(player_data))
	return {
		"passer": passer,
		"candidates": candidates,
		"attack_dir": Vector2(float(scenario["attackDir"]), 0.0),
		"scripted_input": scenario["scriptedInput"],
		"expected": scenario["expected"],
		"seed": int(scenario["seed"])
	}

static func _player_record(data: Dictionary) -> Dictionary:
	var position_m: Vector2 = Vector2(
		float(data["positionM"][0]),
		float(data["positionM"][1])
	)
	var velocity_mps: Vector2 = Vector2.ZERO
	if data.has("velocityMps"):
		velocity_mps = Vector2(
			float(data["velocityMps"][0]),
			float(data["velocityMps"][1])
		)
	return {
		"id": str(data["id"]),
		"team_side": str(data["team"]),
		"position_px": PitchModel.meters_to_px(position_m),
		"velocity_px_s": AxisHelpers.m_to_px_dir(
			velocity_mps.normalized(),
			velocity_mps.length()
		),
		"grounded": bool(data.get("grounded", false)),
		"injured": bool(data.get("injured", false)),
		"agility": float(data.get("agility", 50.0)),
		"speed": float(data.get("speed", 50.0))
	}
