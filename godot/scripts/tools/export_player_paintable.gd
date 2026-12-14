extends SceneTree

# Writes the paintable colour sheet and the paint-program palette from the current game
# atlas. Refuses to overwrite an existing painted sheet unless --force is given, so
# hand-painted art is never lost by accident.
#
#   godot --headless --path godot -s scripts/tools/export_player_paintable.gd [-- --force]

func _initialize() -> void:
	var force: bool = OS.get_cmdline_user_args().has("--force")
	var sheet_path: String = PlayerPaintSheet.paintable_path()
	if FileAccess.file_exists(sheet_path) and not force:
		push_error("ART-06: %s already exists. It is the hand-painted source; pass -- --force to overwrite it from the game atlas." % sheet_path)
		quit(1)
		return
	var atlas: Image = Image.new()
	var load_error: Error = atlas.load(PlayerPaintSheet.atlas_path())
	if load_error != OK:
		push_error("ART-06: Could not load the game atlas %s (%d)" % [PlayerPaintSheet.atlas_path(), load_error])
		quit(1)
		return
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(sheet_path.get_base_dir())
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		push_error("ART-06: Could not create %s (%d)" % [sheet_path.get_base_dir(), directory_error])
		quit(1)
		return
	var sheet: Image = PlayerPaintSheet.export_paintable(atlas)
	if sheet.save_png(sheet_path) != OK:
		push_error("ART-06: Could not write %s" % sheet_path)
		quit(1)
		return
	var palette: FileAccess = FileAccess.open(PlayerPaintSheet.palette_path(), FileAccess.WRITE)
	if palette == null:
		push_error("ART-06: Could not write %s" % PlayerPaintSheet.palette_path())
		quit(1)
		return
	palette.store_string(PlayerPaintSheet.palette_gpl_text())
	palette.close()
	print("Exported paintable player sheet: %s (%d x %d)" % [sheet_path, sheet.get_width(), sheet.get_height()])
	print("Exported palette: %s" % PlayerPaintSheet.palette_path())
	quit()
