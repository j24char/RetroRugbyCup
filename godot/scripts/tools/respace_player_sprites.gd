extends SceneTree

# One-off migration (2026-12-10): re-lays the painted sheet and the game atlas from 40 x 40
# frames into the current frame size (50 x 50), each old frame bottom-centred so the feet
# stay on the bottom row. Pixels are copied unchanged. Files already at the new size are
# left alone, so it is safe to run twice.
#   godot --headless --path godot -s scripts/tools/respace_player_sprites.gd [-- --paintable=<path>] [-- --skip-atlas]
func _initialize() -> void:
	var paintable: String = PlayerPaintSheet.paintable_path()
	var do_atlas: bool = true
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--paintable="):
			paintable = argument.trim_prefix("--paintable=")
		elif argument == "--skip-atlas":
			do_atlas = false
	var old_frame: int = MatchConstants.LEGACY_PLAYER_SPRITE_FRAME_ART_PX
	var new_frame: int = MatchConstants.PLAYER_SPRITE_FRAME_WIDTH_ART_PX
	var ok: bool = _respace(paintable, old_frame, new_frame, PlayerPaintSheet.PAINTABLE_DIRECTIONS)
	if do_atlas:
		ok = _respace(PlayerPaintSheet.atlas_path(), old_frame, new_frame, MatchConstants.PLAYER_SPRITE_DIRECTION_COUNT) and ok
	quit(0 if ok else 1)

func _respace(path: String, old_frame: int, new_frame: int, rows: int) -> bool:
	var image: Image = Image.load_from_file(path)
	if image == null:
		push_error("Could not read %s" % path)
		return false
	var expected_old: Vector2i = Vector2i(old_frame * MatchConstants.PLAYER_SPRITE_ATLAS_FRAMES, old_frame * rows)
	if image.get_size() == expected_old / old_frame * new_frame:
		print("Already %d x %d frames: %s" % [new_frame, new_frame, path])
		return true
	if image.get_size() != expected_old:
		push_error("%s is %s; expected %s (40 x 40 frames)" % [path, image.get_size(), expected_old])
		return false
	var result: Image = PlayerPaintSheet.respace(image, old_frame, new_frame, rows)
	if result.save_png(path) != OK:
		push_error("Could not save %s" % path)
		return false
	print("Re-laid %s: %s -> %s" % [path, image.get_size(), result.get_size()])
	return true
