extends Control

const ANIMATIONS: Array[String] = ["idle", "run", "carry"]
const KICK_ANIMATIONS: Array[String] = ["kick_punt", "kick_place", "kick_drop"]
const DIRECTIONS: Array[String] = PlayerSpriteFactory.DIRECTIONS
const DISPLAY_BODY_HEIGHT: float = MatchConstants.PLAYER_BODY_HEIGHT_PX

var _previews: Array[Dictionary] = []
var _gallery: VBoxContainer
var _raw_panel: VBoxContainer
var _raw_texture: TextureRect
var _atlas_texture: Texture2D
var _zoomed: bool = false

func _ready() -> void:
	_atlas_texture = PlayerSpriteFactory.load_texture()
	if _atlas_texture == null:
		push_error("ART-06: Sprite Viewer requires the generated player atlas")
		return
	_build_ui()

func _process(delta: float) -> void:
	for preview: Dictionary in _previews:
		var elapsed: float = float(preview["elapsed"]) + delta
		var fps: float = float(preview["fps"])
		var frame_count: int = int(preview["frame_count"])
		var frame: int = floori(elapsed * fps)
		if bool(preview["loop"]):
			frame = posmod(frame, frame_count)
		else:
			frame = mini(frame, frame_count - 1)
		preview["elapsed"] = elapsed
		if frame == int(preview["frame"]):
			continue
		preview["frame"] = frame
		var atlas_frame: AtlasTexture = preview["atlas_frame"]
		var region: Rect2 = atlas_frame.region
		region.position.x = (
			int(preview["first_column"]) + frame
		) * MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX
		atlas_frame.region = region

func _build_ui() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var background: ColorRect = ColorRect.new()
	background.color = Color(0.06, 0.08, 0.10)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(background)

	var root: VBoxContainer = VBoxContainer.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 8)
	add_child(root)
	var toolbar: HBoxContainer = HBoxContainer.new()
	root.add_child(toolbar)
	var back_button: Button = Button.new()
	back_button.text = "Back to DevMain"
	back_button.pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/dev/DevMain.tscn")
	)
	toolbar.add_child(back_button)
	var import_button: Button = Button.new()
	import_button.text = "Import painted sheet + reload"
	import_button.tooltip_text = "Converts art/players/player_paintable.png into the game atlas and redraws this viewer."
	import_button.pressed.connect(_on_import_pressed)
	toolbar.add_child(import_button)
	var title: Label = Label.new()
	title.text = "Player Sprite Viewer  |  Indexed palette + live shader"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_font_size_override("font_size", MatchConstants.DEV_PANEL_TITLE_FONT_SIZE)
	toolbar.add_child(title)
	var zoom_toggle: CheckButton = CheckButton.new()
	zoom_toggle.text = "4x zoom"
	zoom_toggle.toggled.connect(_on_zoom_toggled)
	toolbar.add_child(zoom_toggle)
	var raw_toggle: CheckButton = CheckButton.new()
	raw_toggle.text = "Raw palette indices"
	raw_toggle.toggled.connect(_on_raw_toggled)
	toolbar.add_child(raw_toggle)

	var body: HBoxContainer = HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)
	_gallery = VBoxContainer.new()
	_gallery.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_gallery.add_theme_constant_override("separation", 14)
	scroll.add_child(_gallery)
	_raw_panel = VBoxContainer.new()
	_raw_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_raw_panel.visible = false
	body.add_child(_raw_panel)
	_build_raw_panel()
	_build_direction_gallery()
	_build_kick_gallery()
	_build_m4_gallery()
	_build_variant_galleries()

func _build_direction_gallery() -> void:
	_add_section_heading(_gallery, "Every direction and animation (run/carry animate)")
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_gallery.add_child(grid)
	for direction_index: int in range(DIRECTIONS.size()):
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(400.0, 130.0)
		grid.add_child(card)
		var card_body: VBoxContainer = VBoxContainer.new()
		card.add_child(card_body)
		var title: Label = Label.new()
		title.text = "%s  (%s)" % [DIRECTIONS[direction_index].to_upper(), "authored" if direction_index < 5 else "mirrored"]
		card_body.add_child(title)
		var previews: HBoxContainer = HBoxContainer.new()
		card_body.add_child(previews)
		for animation: String in ANIMATIONS:
			var animation_column: VBoxContainer = VBoxContainer.new()
			animation_column.add_theme_constant_override("separation", 2)
			previews.add_child(animation_column)
			var animation_label: Label = Label.new()
			animation_label.text = animation.capitalize()
			animation_column.add_child(animation_label)
			animation_column.add_child(_make_preview(
				_make_player(2, 1, 2, 1),
				Color("#16213E"),
				Color.WHITE,
				direction_index,
				animation
			))
	_build_run_strip()

func _build_run_strip() -> void:
	_add_section_heading(_gallery, "S-facing six-frame run cycle (fixed feet row)")
	var strip: HBoxContainer = HBoxContainer.new()
	strip.add_theme_constant_override("separation", 10)
	_gallery.add_child(strip)
	for frame: int in range(MatchConstants.PLAYER_RUN_FRAME_COUNT):
		var column: VBoxContainer = VBoxContainer.new()
		strip.add_child(column)
		var label: Label = Label.new()
		label.text = "Frame %d" % (frame + 1)
		column.add_child(label)
		column.add_child(_make_static_preview(
			_make_player(2, 1, 2, 1),
			Color("#16213E"),
			Color.WHITE,
			FacingModel.SOUTH,
			MatchConstants.PLAYER_IDLE_FRAME_COUNT + frame
		))

func _build_kick_gallery() -> void:
	_add_section_heading(_gallery, "M3b kick animations (wind-up, contact, follow-through; all directions)")
	var grid: GridContainer = GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 10)
	grid.add_theme_constant_override("v_separation", 10)
	_gallery.add_child(grid)
	for direction_index: int in range(DIRECTIONS.size()):
		var card: PanelContainer = PanelContainer.new()
		card.custom_minimum_size = Vector2(400.0, 130.0)
		grid.add_child(card)
		var card_body: VBoxContainer = VBoxContainer.new()
		card.add_child(card_body)
		var title: Label = Label.new()
		title.text = "%s  (%s)" % [
			DIRECTIONS[direction_index].to_upper(),
			"authored" if direction_index < 5 else "mirrored"
		]
		card_body.add_child(title)
		var previews: HBoxContainer = HBoxContainer.new()
		card_body.add_child(previews)
		for animation: String in KICK_ANIMATIONS:
			var animation_column: VBoxContainer = VBoxContainer.new()
			animation_column.add_theme_constant_override("separation", 2)
			previews.add_child(animation_column)
			var animation_label: Label = Label.new()
			animation_label.text = animation.trim_prefix("kick_").capitalize()
			animation_column.add_child(animation_label)
			var frame_strip: HBoxContainer = HBoxContainer.new()
			frame_strip.add_theme_constant_override("separation", 1)
			animation_column.add_child(frame_strip)
			var first_column: int = (
				MatchConstants.PLAYER_IDLE_FRAME_COUNT
				+ MatchConstants.PLAYER_RUN_FRAME_COUNT
				+ MatchConstants.PLAYER_CARRY_FRAME_COUNT
				+ KICK_ANIMATIONS.find(animation) * MatchConstants.PLAYER_KICK_FRAME_COUNT
			)
			for frame: int in range(MatchConstants.PLAYER_KICK_FRAME_COUNT):
				var preview: TextureRect = _make_static_preview(
					_make_player(2, 1, 2, 1),
					Color("#16213E"),
					Color.WHITE,
					direction_index,
					first_column + frame
				)
				preview.custom_minimum_size = Vector2(
					MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX,
					MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX
				)
				frame_strip.add_child(preview)

var m4_gallery_anchor: Control

# ART-06 (M4): every tackle/breakdown animation frame for all eight directions.
func _build_m4_gallery() -> void:
	_add_section_heading(_gallery, "M4 tackle, fall, grounded, get-up, ruck bind, fend and sidestep (all directions)")
	m4_gallery_anchor = _gallery.get_child(_gallery.get_child_count() - 1) as Control
	var legend: Label = Label.new()
	var names: Array[String] = []
	for animation: Dictionary in PlayerSpriteFactory.M4_ANIMATIONS:
		names.append("%s (%d)" % [str(animation["name"]), int(animation["frames"])])
	legend.text = "Columns left to right: " + ", ".join(names)
	_gallery.add_child(legend)
	for direction_index: int in range(DIRECTIONS.size()):
		var row: HBoxContainer = HBoxContainer.new()
		row.add_theme_constant_override("separation", 1)
		_gallery.add_child(row)
		var title: Label = Label.new()
		title.text = "%s %s" % [DIRECTIONS[direction_index].to_upper(), "" if direction_index < 5 else "(mirror)"]
		title.custom_minimum_size.x = 90.0
		row.add_child(title)
		for animation: Dictionary in PlayerSpriteFactory.M4_ANIMATIONS:
			var first_column: int = PlayerSpriteFactory.m4_animation_column(str(animation["name"]))
			for frame: int in range(int(animation["frames"])):
				var preview: TextureRect = _make_static_preview(
					_make_player(2, 1, 2, 1), Color("#16213E"), Color.WHITE, direction_index, first_column + frame
				)
				preview.custom_minimum_size = Vector2(
					MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX, MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX
				)
				row.add_child(preview)
			var spacer: Control = Control.new()
			spacer.custom_minimum_size.x = 8.0
			row.add_child(spacer)

func _build_variant_galleries() -> void:
	var neutral_primary: Color = Color("#183253")
	var neutral_secondary: Color = Color("#D9B548")
	var variants: Array[Dictionary] = []
	for index: int in range(PlayerSpriteFactory.SKIN_COLORS.size()):
		variants.append({"label": "Skin %d" % (index + 1), "skin": index})
	_add_variant_strip(_gallery, "All 6 skin tones", variants, neutral_primary, neutral_secondary)

	variants.clear()
	for index: int in range(PlayerSpriteFactory.HAIR_COLORS.size()):
		variants.append({"label": "Hair %d" % (index + 1), "hair": index})
	_add_variant_strip(_gallery, "All 8 hair colors", variants, neutral_primary, neutral_secondary)

	variants.clear()
	for style: int in range(1, 4):
		variants.append({"label": "Style %d" % style, "style": style})
	_add_variant_strip(_gallery, "Three data-driven hairstyles", variants, neutral_primary, neutral_secondary)

	variants.clear()
	variants.append({"label": "None", "facial_hair": 0})
	variants.append({"label": "Mustache", "facial_hair": 1})
	variants.append({"label": "Goatee", "facial_hair": 2})
	_add_variant_strip(_gallery, "Facial-hair options", variants, neutral_primary, neutral_secondary)

	var dark_home: Color = Color("#16213E")
	var dark_away: Color = Color("#18213D")
	var away_trim: Color = Color("#D8A52B")
	var contrast_swapped_away: Color = KitContrast.away_primary(dark_home, dark_away, away_trim)
	variants.clear()
	variants.append({"label": "NZ colors", "primary": dark_home, "secondary": Color.WHITE})
	variants.append({"label": "AU colors", "primary": dark_away, "secondary": away_trim})
	variants.append({"label": "Contrast pair: home", "primary": dark_home, "secondary": Color.WHITE})
	variants.append({"label": "Contrast pair: swapped away", "primary": contrast_swapped_away, "secondary": dark_away})
	_add_variant_strip(_gallery, "National color palettes and contrast swap", variants, dark_home, away_trim)

func _add_variant_strip(
	parent: VBoxContainer,
	heading: String,
	variants: Array[Dictionary],
	primary: Color,
	secondary: Color
) -> void:
	_add_section_heading(parent, heading)
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size.y = 115.0
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	parent.add_child(scroll)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	scroll.add_child(row)
	for item: Dictionary in variants:
		var column: VBoxContainer = VBoxContainer.new()
		column.add_theme_constant_override("separation", 2)
		row.add_child(column)
		var caption: Label = Label.new()
		caption.text = item["label"]
		column.add_child(caption)
		var player: PlayerDefinition = _make_player(
			int(item.get("skin", 2)),
			int(item.get("hair", 1)),
			int(item.get("style", 2)),
			int(item.get("facial_hair", 1))
		)
		var sample_primary: Color = item.get("primary", primary)
		var sample_secondary: Color = item.get("secondary", secondary)
		column.add_child(_make_preview(player, sample_primary, sample_secondary, 4, "run"))

func _build_raw_panel() -> void:
	var heading: Label = Label.new()
	heading.text = "Raw indexed sheet: grayscale encodes the palette-index alpha channel"
	_raw_panel.add_child(heading)
	var image: Image = Image.new()
	var result: Error = image.load(ProjectSettings.globalize_path(PlayerSpriteFactory.ATLAS_PATH))
	if result != OK:
		push_error("ART-06: Cannot load indexed atlas for Sprite Viewer (%s)" % result)
		heading.text = "ERROR: indexed atlas could not be loaded"
		return
	for y: int in range(image.get_height()):
		for x: int in range(image.get_width()):
			var index: int = roundi(image.get_pixel(x, y).a * 255.0)
			if index == 0:
				image.set_pixel(x, y, Color(0.04, 0.05, 0.07, 1.0))
			else:
				var value: float = float(index) / 36.0
				image.set_pixel(x, y, Color(value, value, value, 1.0))
	var debug_texture: ImageTexture = ImageTexture.create_from_image(image)
	_raw_texture = TextureRect.new()
	_raw_texture.texture = debug_texture
	_raw_texture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_raw_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_raw_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_raw_texture.custom_minimum_size = Vector2(
		MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX * MatchConstants.PLAYER_SPRITE_ATLAS_FRAMES * 2.0,
		MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX * MatchConstants.PLAYER_SPRITE_DIRECTION_COUNT * 2.0
	)
	_raw_panel.add_child(_raw_texture)

func _make_preview(
	player: PlayerDefinition,
	primary: Color,
	secondary: Color,
	direction: int,
	animation: String
) -> TextureRect:
	var first_column: int = 0
	var frame_count: int = MatchConstants.PLAYER_IDLE_FRAME_COUNT
	var fps: float = MatchConstants.PLAYER_IDLE_ANIMATION_FPS
	var loop: bool = true
	if animation == "run":
		first_column = MatchConstants.PLAYER_IDLE_FRAME_COUNT
		frame_count = MatchConstants.PLAYER_RUN_FRAME_COUNT
		fps = MatchConstants.PLAYER_RUN_ANIMATION_FPS
	elif animation == "carry":
		first_column = MatchConstants.PLAYER_IDLE_FRAME_COUNT + MatchConstants.PLAYER_RUN_FRAME_COUNT
		frame_count = MatchConstants.PLAYER_CARRY_FRAME_COUNT
		fps = MatchConstants.PLAYER_RUN_ANIMATION_FPS
	elif animation == "kick_punt":
		first_column = (
			MatchConstants.PLAYER_IDLE_FRAME_COUNT
			+ MatchConstants.PLAYER_RUN_FRAME_COUNT
			+ MatchConstants.PLAYER_CARRY_FRAME_COUNT
		)
		frame_count = MatchConstants.PLAYER_KICK_FRAME_COUNT
		fps = MatchConstants.PLAYER_KICK_ANIMATION_FPS
		loop = false
	elif animation == "kick_place":
		first_column = (
			MatchConstants.PLAYER_IDLE_FRAME_COUNT
			+ MatchConstants.PLAYER_RUN_FRAME_COUNT
			+ MatchConstants.PLAYER_CARRY_FRAME_COUNT
			+ MatchConstants.PLAYER_KICK_FRAME_COUNT
		)
		frame_count = MatchConstants.PLAYER_KICK_FRAME_COUNT
		fps = MatchConstants.PLAYER_KICK_ANIMATION_FPS
		loop = false
	elif animation == "kick_drop":
		first_column = (
			MatchConstants.PLAYER_IDLE_FRAME_COUNT
			+ MatchConstants.PLAYER_RUN_FRAME_COUNT
			+ MatchConstants.PLAYER_CARRY_FRAME_COUNT
			+ MatchConstants.PLAYER_KICK_FRAME_COUNT * 2
		)
		frame_count = MatchConstants.PLAYER_KICK_FRAME_COUNT
		fps = MatchConstants.PLAYER_KICK_ANIMATION_FPS
		loop = false

	return _make_animated_preview(
		player,
		primary,
		secondary,
		direction,
		first_column,
		frame_count,
		fps,
		loop
	)

func _make_static_preview(
	player: PlayerDefinition,
	primary: Color,
	secondary: Color,
	direction: int,
	column: int
) -> TextureRect:
	var preview: TextureRect = _make_animated_preview(player, primary, secondary, direction, column, 1, 1.0)
	return preview

func _make_animated_preview(
	player: PlayerDefinition,
	primary: Color,
	secondary: Color,
	direction: int,
	first_column: int,
	frame_count: int,
	fps: float,
	loop: bool = true
) -> TextureRect:
	var atlas_frame: AtlasTexture = AtlasTexture.new()
	atlas_frame.atlas = _atlas_texture
	atlas_frame.filter_clip = true
	atlas_frame.region = Rect2(
		first_column * MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX,
		direction * MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX,
		MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX,
		MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX
	)
	var preview: TextureRect = TextureRect.new()
	preview.texture = atlas_frame
	preview.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	preview.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	preview.material = PlayerSpriteFactory.create_material(player, primary, secondary)
	preview.custom_minimum_size = _preview_size()
	_previews.append({
		"texture_rect": preview,
		"atlas_frame": atlas_frame,
		"first_column": first_column,
		"frame_count": frame_count,
		"fps": fps,
		"loop": loop,
		"elapsed": 0.0,
		"frame": 0
	})
	return preview

func _make_player(skin_tone: int, hair_color: int, hair_style: int, facial_hair: int) -> PlayerDefinition:
	var player: PlayerDefinition = PlayerDefinition.new()
	player.skin_tone = skin_tone
	player.hair_color = hair_color
	player.hair_style = hair_style
	player.facial_hair = facial_hair
	return player

func _add_section_heading(parent: VBoxContainer, text: String) -> void:
	var heading: Label = Label.new()
	heading.text = text
	heading.add_theme_font_size_override("font_size", MatchConstants.DEV_OVERLAY_FONT_SIZE)
	parent.add_child(heading)

func _preview_size() -> Vector2:
	var scale: float = PlayerScaleModel.display_scale(DISPLAY_BODY_HEIGHT) * (4.0 if _zoomed else 1.0)
	return Vector2(
		MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX * scale,
		MatchConstants.PLAYER_SPRITE_FRAME_HEIGHT_ART_PX * scale
	)

# ART-06: paint -> save -> click. On failure the old atlas stays and the problems are listed.
func _on_import_pressed() -> void:
	var result: Dictionary = PlayerPaintSheet.import_file()
	if not bool(result["ok"]):
		var lines: PackedStringArray = PackedStringArray(["Sprite import FAILED (%d problems); nothing changed:" % int(result["error_count"])])
		for message: String in result["errors"]:
			lines.append("- " + message)
		var dialog: AcceptDialog = AcceptDialog.new()
		dialog.title = "Painted sprite import"
		dialog.dialog_text = "\n".join(lines)
		add_child(dialog)
		dialog.popup_centered(Vector2i(900, 500))
		push_warning(dialog.dialog_text)
		return
	get_tree().reload_current_scene()

func _on_zoom_toggled(enabled: bool) -> void:
	_zoomed = enabled
	for preview: Dictionary in _previews:
		var texture_rect: TextureRect = preview.get("texture_rect")
		if texture_rect != null:
			texture_rect.custom_minimum_size = _preview_size()

func _on_raw_toggled(enabled: bool) -> void:
	_gallery.visible = not enabled
	_raw_panel.visible = enabled
