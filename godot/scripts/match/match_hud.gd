class_name MatchHud
extends Control

# PRD 11.5 top HUD: team names, score, running clock, period, and score/restart banners.
# M6 adds a persistent status line under the scoreboard (INF-10 "ADVANTAGE").

var _scoreboard: Label
var _banner: Label
var _banner_ticks: int = 0
var _status: Label

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scoreboard = _make_label(MatchConstants.HUD_SCOREBOARD_FONT_SIZE)
	_scoreboard.name = "Scoreboard"
	_scoreboard.anchor_left = 0.5
	_scoreboard.anchor_right = 0.5
	_scoreboard.offset_left = -480.0
	_scoreboard.offset_right = 480.0
	_scoreboard.offset_top = 12.0
	_scoreboard.offset_bottom = 52.0
	add_child(_scoreboard)
	_banner = _make_label(MatchConstants.HUD_BANNER_FONT_SIZE)
	_banner.name = "Banner"
	_banner.anchor_left = 0.5
	_banner.anchor_right = 0.5
	_banner.anchor_top = 0.3
	_banner.anchor_bottom = 0.3
	_banner.offset_left = -480.0
	_banner.offset_right = 480.0
	_banner.offset_top = -40.0
	_banner.offset_bottom = 40.0
	_banner.add_theme_color_override("font_color", Color(1.0, 0.88, 0.3))
	_banner.visible = false
	add_child(_banner)
	_status = _make_label(MatchConstants.HUD_STATUS_FONT_SIZE)
	_status.name = "Status"
	_status.anchor_left = 0.5
	_status.anchor_right = 0.5
	_status.offset_left = -480.0
	_status.offset_right = 480.0
	_status.offset_top = 56.0
	_status.offset_bottom = 96.0
	_status.add_theme_color_override("font_color", Color(1.0, 0.55, 0.3))
	_status.visible = false
	add_child(_status)

func _make_label(font_size: int) -> Label:
	var label: Label = Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_shadow_color", Color(0.05, 0.06, 0.08))
	label.add_theme_constant_override("shadow_offset_x", 3)
	label.add_theme_constant_override("shadow_offset_y", 3)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label

func set_scoreboard(text: String) -> void:
	_scoreboard.text = text
	_scoreboard.visible = not text.is_empty()

func show_banner(text: String) -> void:
	_banner.text = text
	_banner.visible = true
	_banner_ticks = SimTicks.from_seconds(MatchConstants.HUD_BANNER_S)

func set_status(text: String) -> void:
	_status.text = text
	_status.visible = not text.is_empty()

func status_text() -> String:
	return _status.text if _status.visible else ""

func banner_text() -> String:
	return _banner.text if _banner.visible else ""

func _physics_process(_delta: float) -> void:
	if _banner_ticks > 0:
		_banner_ticks -= 1
		if _banner_ticks == 0:
			_banner.visible = false
