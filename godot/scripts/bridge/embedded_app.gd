class_name EmbeddedApp
extends RefCounted

# True when the game runs inside the Expo app (the Godot web export in the WebView): the
# match comes from the app's match.start, results go back through the bridge, and the desktop
# dev harness (menus, Mock App panel, sample match) is skipped. `--embedded` on the command
# line simulates this on desktop.

static func active() -> bool:
	return OS.has_feature("web") or OS.get_cmdline_user_args().has("--embedded")
