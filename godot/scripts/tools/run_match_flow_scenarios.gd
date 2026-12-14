extends SceneTree

# Headless runner for the M5 match-flow and M6 referee fixtures (DEV-05).
#   godot --headless --path godot -s scripts/tools/run_match_flow_scenarios.gd [-- --dir=referee|match_flow|injury|stats|all]
#   [-- --only=<id substring>] [-- --verbose]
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
	var which: String = "all"
	var only: String = ""
	var verbose: bool = false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--dir="):
			which = argument.trim_prefix("--dir=")
		elif argument.begins_with("--only="):
			only = argument.trim_prefix("--only=")
		elif argument == "--verbose":
			verbose = true
	var paths: Array[String] = []
	if which == "all" or which == "match_flow":
		paths.append_array(MatchFlowScenarioRunner.fixture_paths())
	if which == "all" or which == "referee":
		paths.append_array(MatchFlowScenarioRunner.fixture_paths(MatchConstants.REFEREE_SCENARIO_DIR))
	if which == "all" or which == "injury":
		paths.append_array(MatchFlowScenarioRunner.fixture_paths(MatchConstants.INJURY_SCENARIO_DIR))
	if which == "all" or which == "stats":
		paths.append_array(MatchFlowScenarioRunner.fixture_paths(MatchConstants.STATS_SCENARIO_DIR))
	for path: String in paths:
		if not only.is_empty() and not path.contains(only):
			continue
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
		if verbose:
			print("    states=", snapshot.get("states", []))
			print("    infraction=%s/%s count=%d whistle=%s/%s adv_over=%s choice=%s options=%s fumble=%s" % [
				str(snapshot.get("lastInfraction", "")), str(snapshot.get("lastInfractionOffending", "")),
				int(snapshot.get("infractionsCount", 0)), str(snapshot.get("whistleAward", "")), str(snapshot.get("whistleReason", "")),
				str(snapshot.get("advantageOver", [])), str(snapshot.get("choice", "")), str(snapshot.get("options", [])), str(snapshot.get("fumble", ""))
			])
			print("    carrier=%s%d possession=%s nearestOpp=%.1f clockPaused=%s" % [
				str(snapshot.get("carrierTeam", "")), int(snapshot.get("carrierPosition", 0)), str(snapshot.get("possession", "")),
				float(snapshot.get("nearestOpponentToBallM", 0.0)), str(snapshot.get("clockPaused", false))
			])
	print("MATCH_FLOW_SCENARIOS (%s) failures=%d" % [which, failures])
	quit(1 if failures > 0 else 0)
