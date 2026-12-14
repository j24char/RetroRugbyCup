extends SceneTree

# M8 visual verification captures (docs/m8-visual-checklist.md).
#   xvfb-run -a godot --path godot -s scripts/tools/capture_m8_screenshots.gd
const SCREENSHOT_DIR: String = "res://../docs/screenshots/m8"
const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const CAPTURE_SEED: int = 1
const CAPTURE_HALF_S: float = 60.0
const LIVE_CAPTURE_TICKS: int = 2400

var controller: MatchController
var scene: Node2D

func _initialize() -> void:
	call_deferred("_capture_all")

func _capture_all() -> void:
	var window: Window = get_root()
	window.size = Vector2i(MatchConstants.WINDOW_PRESET_16_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT)
	scene = MATCH_SCENE.instantiate()
	window.add_child(scene)
	await _settle(12)
	controller = scene.get_node("MatchController")
	var ui: PlayersTestUI = scene.get_node("HUD/PlayersTestUI")
	BreakdownScenarioRunner.freeze_scene_physics(controller)
	ui._control_panel.visible = false
	ui.set_overlay_visible(false)
	controller.camera.set_process(false)
	MatchAISoak.rate_teams(controller, CAPTURE_SEED)
	MatchFlowScenarioRunner.apply(controller, MatchAISoak.fixture_for(CAPTURE_SEED, CAPTURE_HALF_S, "normal"))
	for _tick: int in range(LIVE_CAPTURE_TICKS):
		MatchFlowScenarioRunner.step(controller)
	scene.stats_panel.toggle_live()
	await _settle(3)
	await _save("00-live-stats-f3.png")
	scene.stats_panel.toggle_live()
	var result: Dictionary = StatsFixtureMatch.play(controller, CAPTURE_SEED, CAPTURE_HALF_S)
	scene.match_hud.set_scoreboard(controller.match_flow.scoreboard_text())
	await _settle(3)
	print("capture result home %s away %s" % [result.get("home", {}).get("points", -1), result.get("away", {}).get("points", -1)])
	await _save("01-full-time-stats-panel.png")
	quit()

func _save(file_name: String) -> void:
	await RenderingServer.frame_post_draw
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(SCREENSHOT_DIR))
	get_root().get_texture().get_image().save_png(ProjectSettings.globalize_path(SCREENSHOT_DIR + "/" + file_name))

func _settle(count: int) -> void:
	for _frame: int in range(count):
		await process_frame
