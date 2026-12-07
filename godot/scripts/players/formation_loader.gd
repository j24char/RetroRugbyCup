class_name FormationLoader
extends RefCounted

# y_sign mirrors y offsets (lineouts measure y "into the field" from either touchline).
static func load_positions(path: String, attack_dir: int, anchor_m: Vector2, y_sign: float = 1.0) -> Dictionary:
	if attack_dir != -1 and attack_dir != 1:
		push_error("FRM-06: attack_dir must be -1 or 1")
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("FRM-06: Could not open formation: " + path)
		return {}
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY or not parsed.has("positions") or typeof(parsed["positions"]) != TYPE_DICTIONARY:
		push_error("FRM-06: Formation JSON must contain a positions object")
		return {}
	var entries: Dictionary = parsed["positions"]
	if entries.size() != 15:
		push_error("FRM-06: Formation must define all 15 positions")
		return {}
	var positions: Dictionary = {}
	for position: int in range(1, 16):
		var key: String = str(position)
		if not entries.has(key) or typeof(entries[key]) != TYPE_DICTIONARY:
			push_error("FRM-06: Formation is missing position " + key)
			return {}
		var offset: Dictionary = entries[key]
		if not offset.has("x") or not offset.has("y"):
			push_error("FRM-06: Formation offset needs x and y for position " + key)
			return {}
		if typeof(offset["x"]) != TYPE_INT and typeof(offset["x"]) != TYPE_FLOAT:
			push_error("FRM-06: Formation x offset must be numeric")
			return {}
		if typeof(offset["y"]) != TYPE_INT and typeof(offset["y"]) != TYPE_FLOAT:
			push_error("FRM-06: Formation y offset must be numeric")
			return {}
		var mirrored_offset: Vector2 = Vector2(float(offset["x"]) * attack_dir, float(offset["y"]) * y_sign)
		var meter_position: Vector2 = anchor_m + mirrored_offset
		positions[position] = PitchModel.clamp_to_pitch(meter_position, 0.0)
	return positions
