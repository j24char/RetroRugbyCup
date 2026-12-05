extends GutTest


func test_scenario_fixture_loads() -> void:
    var file: FileAccess = FileAccess.open("res://tests/scenarios/m0_bridge_smoke.json", FileAccess.READ)
    assert_not_null(file)
    if file == null:
        return
    var parsed: Variant = JSON.parse_string(file.get_as_text())
    assert_typeof(parsed, TYPE_DICTIONARY)
    if typeof(parsed) == TYPE_DICTIONARY:
        var scenario: Dictionary = parsed
        assert_eq(scenario["seed"], 7)
        assert_eq(scenario["expectedOutcome"], "ball_resumes")
