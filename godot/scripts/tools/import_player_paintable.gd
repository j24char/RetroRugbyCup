extends SceneTree

# Converts the hand-painted colour sheet into the game atlas. Every pixel must be fully
# transparent or one of the palette colours; mirrored directions (SW, W, NW) are rebuilt
# from SE, E and NE. Nothing is written if any pixel is wrong.
#
#   godot --headless --path godot -s scripts/tools/import_player_paintable.gd [-- --sheet=PATH]

func _initialize() -> void:
	var sheet_path: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--sheet="):
			sheet_path = argument.trim_prefix("--sheet=")
	var result: Dictionary = PlayerPaintSheet.import_file(sheet_path)
	if not bool(result["ok"]):
		printerr("Player sprite import FAILED (%d problem pixels or errors). The game atlas was not changed." % int(result["error_count"]))
		for message: String in result["errors"]:
			printerr("  - " + message)
		quit(1)
		return
	print("Imported player sprites into %s" % PlayerPaintSheet.atlas_path())
	quit()
