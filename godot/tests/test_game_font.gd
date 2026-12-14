extends GutTest

# All game text uses Press Start 2P (human request, 2026-12-14): the project theme sets it as
# the default font, so Labels, Buttons and every draw_string through ThemeDB.fallback_font use it.

const FONT_NAME: String = "Press Start 2P"
const FONT_PATH: String = "res://assets/fonts/PressStart2P-Regular.ttf"
const PIXEL_GRID: int = 8

func test_project_default_font_is_press_start_2p() -> void:
	assert_true(ResourceLoader.exists(FONT_PATH))
	assert_eq(ThemeDB.fallback_font.get_font_name(), FONT_NAME, "draw_string text")
	var label: Label = Label.new()
	add_child_autofree(label)
	assert_eq(label.get_theme_font("font").get_font_name(), FONT_NAME, "Label text")
	var button: Button = Button.new()
	add_child_autofree(button)
	assert_eq(button.get_theme_font("font").get_font_name(), FONT_NAME, "Button text")

func test_hud_font_sizes_sit_on_the_pixel_grid() -> void:
	for size: int in [
		MatchConstants.HUD_SCOREBOARD_FONT_SIZE,
		MatchConstants.HUD_BANNER_FONT_SIZE,
		MatchConstants.HUD_STATUS_FONT_SIZE,
		MatchConstants.HUD_MENU_FONT_SIZE,
		MatchConstants.HUD_SUBS_FONT_SIZE,
		MatchConstants.GAMEPLAY_BUTTON_FONT_SIZE,
		MatchConstants.KICK_METER_FONT_SIZE,
		MatchConstants.PLAYER_NAME_FONT_SIZE,
		MatchConstants.WORLD_LABEL_FONT_SIZE,
		MatchConstants.PASS_DEBUG_LABEL_FONT_SIZE,
		MatchConstants.DEV_OVERLAY_FONT_SIZE,
	]:
		assert_eq(size % PIXEL_GRID, 0, "font size %d is a multiple of 8" % size)
