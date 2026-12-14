extends SceneTree

# M8: writes a real match.full_time envelope (a short seeded CPU-vs-CPU match) to
# schema/fixtures/match_full_time.json, so the app's tests check Godot's MatchResult against
# the shared bridge schema.
#   godot --headless --path godot -s scripts/tools/export_match_result_fixture.gd
const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const OUTPUT: String = "res://../schema/fixtures/match_full_time.json"

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var scene: Node2D = MATCH_SCENE.instantiate()
	get_root().add_child(scene)
	await process_frame
	await process_frame
	var controller: MatchController = scene.get_node("MatchController")
	BreakdownScenarioRunner.freeze_scene_physics(controller)
	var result: Dictionary = StatsFixtureMatch.play(controller, 1, 30.0)
	if result.is_empty():
		push_error("M8: the fixture match did not finish")
		quit(1)
		return
	var file: FileAccess = FileAccess.open(ProjectSettings.globalize_path(OUTPUT), FileAccess.WRITE)
	file.store_string(JSON.stringify({"type": "match.full_time", "payload": result}) + "\n")
	file.close()
	print("Wrote ", ProjectSettings.globalize_path(OUTPUT))
	quit(0)
