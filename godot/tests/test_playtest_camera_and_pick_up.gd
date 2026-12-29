extends GutTest

# Playtest 2026-12-22 (iPhone): the camera was too far away on phones, especially for kicks,
# and users did not notice PICK UP at the ruck.
# - Handheld camera (human decision; PRD proposal FLD-07/CAM-02): closer, follows the ball up
#   and down within the touchlines, and kicks pull out only a little. Desktop is unchanged.
# - The A button flashes while PICK UP is available.

const MATCH_SCENE: PackedScene = preload("res://scenes/MatchScene.tscn")
const FIXTURES: String = "res://tests/scenarios/breakdown/"

func test_handheld_camera_is_closer_and_kicks_pull_out_only_a_little() -> void:
	var width: float = MatchConstants.WINDOW_PRESET_19_5_9_WIDTH
	assert_eq(PitchCameraModel.base_zoom(false), MatchConstants.CAM_BASE_ZOOM, "desktop unchanged")
	assert_eq(PitchCameraModel.kick_zoom(false, width), PitchCameraModel.kick_zoom_for_viewport(width))
	var handheld_base: float = PitchCameraModel.base_zoom(true)
	var handheld_kick: float = PitchCameraModel.kick_zoom(true, width)
	assert_gt(handheld_base, MatchConstants.CAM_BASE_ZOOM, "closer than desktop")
	assert_lt(handheld_kick, handheld_base, "kicks still pull out")
	assert_gt(handheld_kick, PitchCameraModel.kick_zoom_for_viewport(width), "but much less than desktop")

func test_handheld_camera_height_stays_within_the_touch_margins() -> void:
	var height: float = MatchConstants.WINDOW_PRESET_HEIGHT
	var zoom_value: float = MatchConstants.CAM_HANDHELD_ZOOM
	var half: float = PitchCameraModel.visible_world_height(height, zoom_value) / 2.0
	var top: float = AxisHelpers.m_to_px_y(MatchConstants.TOP_TOUCHLINE_M - MatchConstants.CAM_HANDHELD_TOUCH_MARGIN_M)
	var bottom: float = AxisHelpers.m_to_px_y(MatchConstants.BOTTOM_TOUCHLINE_M + MatchConstants.CAM_HANDHELD_TOUCH_MARGIN_M)
	assert_lt(half * 2.0, bottom - top, "the handheld view is narrower than the pitch, so it must follow")
	assert_almost_eq(PitchCameraModel.clamp_camera_y(-100000.0, height, zoom_value), top + half, 0.001)
	assert_almost_eq(PitchCameraModel.clamp_camera_y(100000.0, height, zoom_value), bottom - half, 0.001)
	var middle: float = AxisHelpers.m_to_px_y(35.0)
	assert_almost_eq(PitchCameraModel.clamp_camera_y(middle, height, zoom_value), middle, 0.001)
	# When the whole width fits (desktop zoom), the camera stays centred.
	assert_almost_eq(
		PitchCameraModel.clamp_camera_y(-100000.0, height, 0.5),
		(top + bottom) / 2.0,
		0.001
	)

func test_handheld_camera_follows_the_target_up_and_down() -> void:
	var camera: PitchCamera = PitchCamera.new()
	add_child_autofree(camera)
	await get_tree().process_frame
	camera.handheld = true
	var target: Node2D = Node2D.new()
	add_child_autofree(target)
	target.global_position = Vector2(AxisHelpers.m_to_px_x(50.0), AxisHelpers.m_to_px_y(5.0))
	camera.set_target(target)
	for _frame: int in range(90):
		camera._process(1.0 / 60.0)
	assert_almost_eq(camera.zoom.x, MatchConstants.CAM_HANDHELD_ZOOM, 0.01)
	var expected_y: float = PitchCameraModel.clamp_camera_y(target.global_position.y, camera.get_viewport_rect().size.y, camera.zoom.x)
	assert_lt(camera.global_position.y, AxisHelpers.m_to_px_y(35.0), "moved up toward the top touchline")
	assert_almost_eq(camera.global_position.y, expected_y, 2.0)

func test_a_flashes_while_pick_up_is_available() -> void:
	var scene: Node2D = MATCH_SCENE.instantiate()
	add_child_autofree(scene)
	await get_tree().process_frame
	await get_tree().process_frame
	var controller: MatchController = scene.get_node("MatchController")
	BreakdownScenarioRunner.freeze_scene_physics(controller)
	var fixture: Dictionary = BreakdownScenarioRunner.load_fixture(FIXTURES + "brk-right-05-user-pickup.json")
	fixture["scriptedInputs"] = []
	assert_true(BreakdownScenarioRunner.apply(controller, fixture))
	var ui: PlayersTestUI = scene.ui
	BreakdownScenarioRunner.step_ticks(controller, 10)
	await get_tree().process_frame
	assert_false(ui.pick_up_flashing, "not before the ball can be recovered")
	BreakdownScenarioRunner.step_ticks(controller, BreakdownModel.min_ticks())
	assert_true(controller.flow.breakdown.user_pickup_available())
	await get_tree().process_frame
	assert_true(ui.pick_up_flashing, "flashes as soon as PICK UP is available")
	var flash: Panel = ui.find_child("PickUpFlash", true, false) as Panel
	assert_not_null(flash)
	var seen_on: bool = false
	var seen_off: bool = false
	for _frame: int in range(40):
		await get_tree().process_frame
		seen_on = seen_on or flash.visible
		seen_off = seen_off or not flash.visible
	assert_true(seen_on and seen_off, "it blinks")
	controller.input_source.emit_button("pass", true, controller.simulation_tick)
	BreakdownScenarioRunner.step_ticks(controller, 1)
	await get_tree().process_frame
	assert_false(ui.pick_up_flashing, "stops once the ball is picked up")
	assert_false(flash.visible)
