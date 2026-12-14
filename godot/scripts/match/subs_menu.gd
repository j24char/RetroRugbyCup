class_name SubsMenu
extends Control

# M7 SUB-01..03 tactical menu: a SUBS button (top right, shown at stoppages while changes are
# left) and a touch-first overlay listing the user's on-field players (stamina, knocks,
# injuries) and the remaining reserves. Pick a player, then a reserve, to swap them; DONE
# resumes play. With a Match Injury the menu opens by itself at the next whistle and an
# injured player left on is replaced automatically when it closes (INJ-04).

var flow: MatchFlow
var selected: RugbyPlayer
var subs_button: Button
var _panel: PanelContainer
var _title: Label
var _counter: Label
var _on_field: VBoxContainer
var _bench: VBoxContainer
var _done: Button

func setup(match_flow: MatchFlow) -> void:
	flow = match_flow
	flow.sub_menu_requested.connect(func(_team: String, _required: bool) -> void: open())
	flow.sub_menu_closed.connect(func() -> void: _hide_panel())

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	subs_button = Button.new()
	subs_button.name = "SubsButton"
	subs_button.text = "SUBS"
	subs_button.anchor_left = 1.0
	subs_button.anchor_right = 1.0
	subs_button.offset_left = -170.0
	subs_button.offset_right = -20.0
	subs_button.offset_top = 16.0
	subs_button.offset_bottom = 72.0
	subs_button.add_theme_font_size_override("font_size", MatchConstants.HUD_MENU_FONT_SIZE)
	subs_button.focus_mode = Control.FOCUS_NONE
	subs_button.visible = false
	subs_button.pressed.connect(func() -> void: request_open())
	add_child(subs_button)
	_panel = PanelContainer.new()
	_panel.anchor_left = 0.5
	_panel.anchor_right = 0.5
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -560.0
	_panel.offset_right = 560.0
	_panel.offset_top = -330.0
	_panel.offset_bottom = 330.0
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.06, 0.08, 0.11, 0.94)
	style.border_color = Color(1.0, 0.88, 0.3)
	style.set_border_width_all(4)
	style.set_content_margin_all(16)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_panel.add_child(column)
	var header: HBoxContainer = HBoxContainer.new()
	column.add_child(header)
	_title = Label.new()
	_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title.add_theme_font_size_override("font_size", MatchConstants.HUD_MENU_FONT_SIZE)
	_title.add_theme_color_override("font_color", Color(1.0, 0.88, 0.3))
	header.add_child(_title)
	_counter = Label.new()
	_counter.add_theme_font_size_override("font_size", MatchConstants.HUD_SUBS_FONT_SIZE)
	header.add_child(_counter)
	var lists: HBoxContainer = HBoxContainer.new()
	lists.add_theme_constant_override("separation", 16)
	lists.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(lists)
	_on_field = _make_list(lists, "ON THE PITCH")
	_bench = _make_list(lists, "RESERVES")
	_done = Button.new()
	_done.text = "DONE"
	_done.custom_minimum_size = Vector2(240.0, 56.0)
	_done.add_theme_font_size_override("font_size", MatchConstants.HUD_MENU_FONT_SIZE)
	_done.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_done.pressed.connect(func() -> void: flow.close_sub_menu())
	column.add_child(_done)
	_panel.visible = false

func _make_list(parent: Control, heading: String) -> VBoxContainer:
	var box: VBoxContainer = VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(box)
	var label: Label = Label.new()
	label.text = heading
	label.add_theme_font_size_override("font_size", MatchConstants.HUD_SUBS_FONT_SIZE)
	box.add_child(label)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.custom_minimum_size = Vector2(0.0, 480.0)
	box.add_child(scroll)
	var list: VBoxContainer = VBoxContainer.new()
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 4)
	scroll.add_child(list)
	return list

func _physics_process(_delta: float) -> void:
	if flow == null:
		return
	subs_button.visible = not _panel.visible and flow.can_open_tactical()
	if flow.can_open_tactical() or flow.sub_menu_open:
		subs_button.text = "SUBS %d" % (MatchConstants.MAX_SUBS - int(flow.squad.subs_used[flow.user_team()]))

func request_open() -> bool:
	return flow != null and flow.open_tactical_menu()

func is_open() -> bool:
	return _panel.visible

func open() -> void:
	selected = null
	_panel.visible = true
	refresh()

func _hide_panel() -> void:
	_panel.visible = false
	selected = null

func refresh() -> void:
	var team: String = flow.user_team()
	_title.text = "INJURY - SUBSTITUTION REQUIRED" if flow.sub_menu_required else "SUBSTITUTIONS"
	_counter.text = "%d / %d used" % [int(flow.squad.subs_used[team]), MatchConstants.MAX_SUBS]
	for list: VBoxContainer in [_on_field, _bench]:
		for child: Node in list.get_children():
			list.remove_child(child)
			child.queue_free()
	for player: RugbyPlayer in flow.squad.team_players(team):
		if player.off_field:
			continue
		var button: Button = _row_button(player_row_text(player))
		button.toggle_mode = true
		button.button_pressed = player == selected
		if player.is_injured:
			button.add_theme_color_override("font_color", Color(1.0, 0.4, 0.35))
		elif player.current_stamina < MatchConstants.CPU_SUB_STAMINA:
			button.add_theme_color_override("font_color", Color(1.0, 0.75, 0.3))
		var target: RugbyPlayer = player
		button.pressed.connect(func() -> void: select_player(target))
		_on_field.add_child(button)
	var can_sub: bool = flow.squad.can_substitute(team)
	for reserve: PlayerDefinition in flow.squad.available_reserves(team):
		var button: Button = _row_button(reserve_row_text(reserve))
		button.disabled = selected == null or not can_sub
		var chosen: PlayerDefinition = reserve
		button.pressed.connect(func() -> void: choose_reserve(chosen))
		_bench.add_child(button)

func _row_button(text: String) -> Button:
	var button: Button = Button.new()
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0.0, 44.0)
	button.add_theme_font_size_override("font_size", MatchConstants.HUD_SUBS_FONT_SIZE)
	button.focus_mode = Control.FOCUS_NONE
	return button

static func player_row_text(player: RugbyPlayer) -> String:
	var status: String = ""
	if player.is_injured:
		status = "  INJURED"
	elif player.minor_knock_ticks > 0:
		status = "  KNOCK"
	return "%02d %s  %d%%%s" % [player.player_definition.position_number, player.player_definition.player_name, int(round(player.current_stamina)), status]

static func reserve_row_text(reserve: PlayerDefinition) -> String:
	return "%s  SPD %d STR %d TKL %d" % [reserve.player_name, reserve.speed, reserve.strength, reserve.tackling]

func select_player(player: RugbyPlayer) -> void:
	selected = player
	refresh()

func choose_reserve(reserve: PlayerDefinition) -> bool:
	if selected == null:
		return false
	var ok: bool = flow.make_substitution(selected, reserve)
	selected = null
	refresh()
	return ok
