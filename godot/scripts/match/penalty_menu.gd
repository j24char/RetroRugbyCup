class_name PenaltyMenu
extends Control

# PEN-01 / PEN-03 / INP-07: touch-first overlay for the user's penalty and free-kick options.
# The clock is paused while it is open (PEN-02). Keys 1-4 pick an option on desktop.

signal option_chosen(option: String)

var options: Array = []
var _panel: PanelContainer
var _title: Label
var _list: VBoxContainer

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.62
	_panel.anchor_bottom = 0.62
	_panel.offset_left = -220.0
	_panel.offset_right = 220.0
	_panel.offset_top = -170.0
	_panel.offset_bottom = 170.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.11, 0.92)
	style.border_color = Color(1.0, 0.88, 0.3)
	style.set_border_width_all(4)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	_panel.add_child(column)
	_title = Label.new()
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_theme_font_size_override("font_size", MatchConstants.HUD_MENU_FONT_SIZE)
	_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.3))
	column.add_child(_title)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	column.add_child(_list)
	visible = false

func open(option_ids: Array, labels: Array, is_free_kick: bool) -> void:
	options = option_ids.duplicate()
	_title.text = "FREE KICK" if is_free_kick else "PENALTY"
	for child: Node in _list.get_children():
		child.queue_free()
	for index: int in range(option_ids.size()):
		var button: Button = Button.new()
		button.text = "%d  %s" % [index + 1, str(labels[index])]
		button.custom_minimum_size = Vector2(380.0, 56.0)
		button.add_theme_font_size_override("font_size", MatchConstants.HUD_MENU_FONT_SIZE)
		var option: String = str(option_ids[index])
		button.pressed.connect(func() -> void: option_chosen.emit(option))
		_list.add_child(button)
	visible = true

func close() -> void:
	visible = false
	options.clear()

func choose_index(index: int) -> bool:
	if not visible or index < 0 or index >= options.size():
		return false
	option_chosen.emit(str(options[index]))
	return true
