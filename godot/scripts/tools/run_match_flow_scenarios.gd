extends SceneTree

# Headless runner for the M5 match-flow fixtures (DEV-05).
#   godot --headless --path godot -s scripts/tools/run_match_flow_scenarios.gd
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
	for path: String in MatchFlowScenarioRunner.fixture_paths():
		var fixture: Dictionary = MatchFlowScenarioRunner.load_fixture(path)
		var snapshot: Dictionary = MatchFlowScenarioRunner.run_headless(controller, fixture)
		var problems: Array[String] = MatchFlowScenarioRunner.compare(fixture.get("expected", {}), snapshot)
		failures += 0 if problems.is_empty() else 1
		print("%s %s ticks=%d state=%s/%s score=%d-%d last=%s" % [
			"PASS" if problems.is_empty() else "FAIL", str(fixture["id"]), int(snapshot.get("ticksRun", 0)),
			str(snapshot.get("state", "")), str(snapshot.get("subState", "")),
			int(snapshot.get("homePoints", 0)), int(snapshot.get("awayPoints", 0)), str(snapshot.get("lastEvent", ""))
		])
		for problem: String in problems:
			print("    ", problem)
	print("MATCH_FLOW_SCENARIOS failures=%d" % failures)
	quit(1 if failures > 0 else 0)
