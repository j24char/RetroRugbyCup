class_name MatchRng
extends RefCounted

var _source: RandomNumberGenerator

func configure(source: RandomNumberGenerator) -> void:
	if source == null:
		push_error("DEV-08: MatchRng requires MatchController's seeded RNG")
		return
	_source = source

func randf() -> float:
	assert(_source != null, "DEV-08: MatchRng must be configured")
	return _source.randf()

func randf_range(from: float, to: float) -> float:
	assert(_source != null, "DEV-08: MatchRng must be configured")
	return _source.randf_range(from, to)

func randi_range(from: int, to: int) -> int:
	assert(_source != null, "DEV-08: MatchRng must be configured")
	return _source.randi_range(from, to)
