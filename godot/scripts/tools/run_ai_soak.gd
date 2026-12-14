extends SceneTree

# M7 AI soak: CPU-vs-CPU matches with the real AI, referee, injuries and substitutions.
#   godot --headless --path godot -s scripts/tools/run_ai_soak.gd -- --matches=30 --seed=1 [--half=60] [--difficulty=normal] [--verbose]
const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var matches: int = 30
	var base_seed: int = 1
	var half_s: float = MatchConstants.AI_SOAK_HALF_S
	var difficulty: String = "normal"
	var verbose: bool = false
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--matches="):
			matches = int(argument.trim_prefix("--matches="))
		elif argument.begins_with("--seed="):
			base_seed = int(argument.trim_prefix("--seed="))
		elif argument.begins_with("--half="):
			half_s = float(argument.trim_prefix("--half="))
		elif argument.begins_with("--difficulty="):
			difficulty = argument.trim_prefix("--difficulty=")
		elif argument == "--verbose":
			verbose = true
	var scene: Node2D = MATCH_SCENE.instantiate()
	get_root().add_child(scene)
	await process_frame
	await process_frame
	var controller: MatchController = scene.get_node("MatchController")
	BreakdownScenarioRunner.freeze_scene_physics(controller)
	var summary: Dictionary = MatchAISoak.run(controller, matches, base_seed, half_s, difficulty, verbose)
	print("AI_SOAK ", JSON.stringify(summary))
	quit(0 if int(summary["failures"]) == 0 else 1)
