extends SceneTree

# M5 restart-flow soak (replaces the bypassed full-match soak until M7 AI exists).
# Each seeded match is driven by the temporary DevMatchAutopilot: it injects tries, touch,
# kicks, tackles and drop goals while every set piece runs through the real MatchFlow.
# Pass criteria: every match reaches FULL_TIME/final and no state lasts > 30 s.
#   godot --headless --path godot -s scripts/tools/run_match_flow_soak.gd -- --matches=100 --seed=1
const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var matches: int = 100
	var base_seed: int = 1
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--matches="):
			matches = int(argument.trim_prefix("--matches="))
		elif argument.begins_with("--seed="):
			base_seed = int(argument.trim_prefix("--seed="))
	var scene: Node2D = MATCH_SCENE.instantiate()
	get_root().add_child(scene)
	await process_frame
	await process_frame
	var controller: MatchController = scene.get_node("MatchController")
	BreakdownScenarioRunner.freeze_scene_physics(controller)
	var summary: Dictionary = MatchFlowSoak.run(controller, matches, base_seed)
	print("MATCH_FLOW_SOAK ", JSON.stringify(summary))
	quit(0 if int(summary["failures"]) == 0 else 1)
