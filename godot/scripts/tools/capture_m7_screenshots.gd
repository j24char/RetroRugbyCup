extends SceneTree

# M7 visual verification captures (docs/m7-visual-checklist.md).
#   xvfb-run -a godot --path godot -s scripts/tools/capture_m7_screenshots.gd
const SCREENSHOT_DIR: String = "res://../docs/screenshots/m7"
const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const FIXTURES: String = "res://tests/scenarios/injury/"

var controller: MatchController
var scene: Node2D
var ui: PlayersTestUI

func _initialize() -> void:
	call_deferred("_capture_all")

func _sm() -> MatchStateMachine:
	return controller.flow.state_machine

func _capture_all() -> void:
	var window: Window = get_root()
	window.size = Vector2i(MatchConstants.WINDOW_PRESET_16_9_WIDTH, MatchConstants.WINDOW_PRESET_HEIGHT)
	scene = MATCH_SCENE.instantiate()
	window.add_child(scene)
	await _settle(12)
	controller = scene.get_node("MatchController")
	ui = scene.get_node("HUD/PlayersTestUI")
	BreakdownScenarioRunner.freeze_scene_physics(controller)
	ui._control_panel.visible = false
	ui.set_overlay_visible(false)
	controller.camera.set_process(false)
	var ai_match: Dictionary = MatchAISoak.fixture_for(3, 60.0, "normal")
	await _run(ai_match, func() -> bool: return _sm().sub_state == "after_lineout" and controller.ball.carrier != null and controller.ball.carrier.player_definition.position_number != 2, 0.75, 40)
	await _save("00-ai-attack-shape-and-defensive-line.png")
	await _run(ai_match, func() -> bool: return controller.flow.breakdown.active and controller.flow.breakdown.model.elapsed_ticks > 40, 0.9, 0)
	await _save("01-ai-ruck-joiners-pillars-and-line.png")
	await _run(ai_match, func() -> bool: return controller.kick_active_in_flight and _sm().state == MatchStateMachine.OPEN_PLAY and controller.ball.flight.stage == BallFlight.Stage.FLIGHT, 0.7, 20)
	await _save("02-ai-kick-receivers-and-chasers.png")
	await _run(_file("inj-03-menu-pauses-match"), func() -> bool: return controller.match_flow.injuries.events.size() > 0, 1.4, 10, "home", 6)
	await _save("03-match-injury-player-down.png")
	await _run(_file("inj-03-menu-pauses-match"), func() -> bool: return controller.match_flow.sub_menu_open, 1.0, 5)
	await _save("04-required-subs-menu.png")
	await _run(_file("inj-06-tactical-sub-cannot-return"), func() -> bool: return _sm().state == MatchStateMachine.BALL_IN_TOUCH, 1.0, 5)
	scene.subs_menu._physics_process(0.0)
	await _settle(2)
	await _save("05-subs-button-at-stoppage.png")
	scene.subs_menu.request_open()
	scene.subs_menu.select_player(controller.match_flow.player_by_number("home", 10))
	await _settle(3)
	await _save("06-tactical-subs-menu-player-selected.png")
	await _run(_file("inj-05-no-reserves-plays-short"), func() -> bool: return _sm().state == MatchStateMachine.LINEOUT_IN_FLIGHT, 1.0, 5)
	await _save("07-playing-short-lineout.png")
	quit()

func _file(fixture_id: String) -> Dictionary:
	return MatchFlowScenarioRunner.load_fixture(FIXTURES + fixture_id + ".json")

func _run(fixture: Dictionary, condition: Callable, zoom: float, extra_ticks: int = 0, focus_team: String = "", focus_number: int = 0) -> void:
	if str(fixture.get("requirement", "")) == "M7-soak":
		MatchAISoak.rate_teams(controller, int(fixture["seed"]))
	MatchFlowScenarioRunner.apply(controller, fixture)
	var ticks: int = 0
	while not condition.call() and ticks < 20000:
		MatchFlowScenarioRunner.step(controller)
		ticks += 1
	for _index: int in range(extra_ticks):
		MatchFlowScenarioRunner.step(controller)
	var focus: Vector2 = controller.ball.global_position
	if controller.ball.carrier != null:
		focus = controller.ball.carrier.global_position
	if not focus_team.is_empty():
		focus = controller.match_flow.player_by_number(focus_team, focus_number).global_position
	controller.camera.global_position = focus
	controller.camera.zoom = Vector2.ONE * zoom
	scene.match_hud.set_scoreboard(controller.match_flow.scoreboard_text())
	await _settle(3)

func _settle(count: int) -> void:
	for _frame: int in range(count):
		await process_frame

func _save(file_name: String) -> void:
	var absolute_dir: String = ProjectSettings.globalize_path(SCREENSHOT_DIR)
	DirAccess.make_dir_recursive_absolute(absolute_dir)
	await RenderingServer.frame_post_draw
	var image: Image = get_root().get_texture().get_image()
	if image.save_png(absolute_dir.path_join(file_name)) == OK:
		print("Saved M7 screenshot: ", file_name)
