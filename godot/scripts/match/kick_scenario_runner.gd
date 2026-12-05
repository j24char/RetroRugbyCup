class_name KickScenarioRunner
extends RefCounted

static var selected_fixture_path: String = ""
const SCENARIO_DIR: String = "res://tests/scenarios/kicking"

static func load_fixture(path: String) -> Dictionary:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DEV-05: Could not open kicking scenario: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("DEV-05: Kicking scenario must be a JSON object: " + path)
		return {}
	var fixture: Dictionary = parsed
	for field: String in ["id", "requirement", "seed", "attackDir", "context", "kicker", "input", "expected"]:
		if not fixture.has(field):
			push_error("DEV-05: Kicking scenario is missing field " + field)
			return {}
	var input_data: Dictionary = fixture["input"]
	if not input_data.has("aim") or (
		not input_data.has("power") and not input_data.has("chargeSeconds")
	):
		push_error("DEV-05: Kicking scenario input requires aim and power or chargeSeconds")
		return {}
	return fixture

static func target_for_fixture(fixture: Dictionary) -> Dictionary:
	if fixture.is_empty():
		return {}
	var kicker_data: Dictionary = fixture["kicker"]
	var input_data: Dictionary = fixture["input"]
	var kicking: float = float(kicker_data.get("kicking", 50.0))
	var charge: float = (
		KickModel.charge_value(float(input_data["chargeSeconds"]))
		if input_data.has("chargeSeconds")
		else float(input_data["power"])
	)
	var origin_m: Vector2 = Vector2(
		float(kicker_data["positionM"][0]),
		float(kicker_data["positionM"][1])
	)
	var aim_data: Array = input_data["aim"]
	var aim: Vector2 = Vector2(float(aim_data[0]), float(aim_data[1]))
	var kick_distance_m: float = KickModel.distance_for_charge(charge, kicking)
	var target_m: Vector2 = KickModel.target_for_direction(origin_m, aim, kick_distance_m)
	return {
		"origin_m": origin_m,
		"charge": charge,
		"kick_distance_m": kick_distance_m,
		"target_m": target_m,
		"kick_type": KickModel.charge_type(charge) if input_data.has("chargeSeconds") else KickType.Value.PLACE
	}
