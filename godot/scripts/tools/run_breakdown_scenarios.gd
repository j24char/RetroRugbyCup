extends SceneTree

# Headless runner for the M4 breakdown fixtures (DEV-05). Prints each snapshot and any mismatch.
#   godot --headless --path godot -s scripts/tools/run_breakdown_scenarios.gd
const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene: Node2D = MATCH_SCENE.instantiate()
	get_root().add_child(scene)
	await process_frame
	await process_frame
	var controller: MatchController = scene.get_node("MatchController")
	BreakdownScenarioRunner.freeze_scene_physics(controller)
	var failures: int = 0
	for path: String in BreakdownScenarioRunner.fixture_paths():
		var fixture: Dictionary = BreakdownScenarioRunner.load_fixture(path)
		var snapshot: Dictionary = BreakdownScenarioRunner.run_headless(controller, fixture)
		var problems: Array[String] = BreakdownScenarioRunner.compare(fixture.get("expected", {}), snapshot)
		failures += 1 if not problems.is_empty() else 0
		print("%s %s %s" % ["PASS" if problems.is_empty() else "FAIL", str(fixture["id"]), JSON.stringify(snapshot)])
		for problem: String in problems:
			print("    ", problem)
	print("BREAKDOWN_SCENARIOS failures=%d" % failures)
	quit(1 if failures > 0 else 0)
