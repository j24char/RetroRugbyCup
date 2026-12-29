class_name WebTransport
extends BridgeTransport

# ADR 0001 / INP-07: the bridge inside the app. The Godot web export runs in the app's WebView;
# the app calls window.receiveCommand(envelope) and Godot answers through
# window.ReactNativeWebView.postMessage(json). Commands that arrive before the engine has
# started are queued by the page (window.__pendingCommands) and replayed here.

var bridge: Variant
var _callback: JavaScriptObject

static func available() -> bool:
	return OS.has_feature("web")

func attach(target_bridge: Variant) -> void:
	bridge = target_bridge
	if not available():
		return
	_callback = JavaScriptBridge.create_callback(_on_js_command)
	var window: JavaScriptObject = JavaScriptBridge.get_interface("window")
	window.godotReceiveCommand = _callback

# Called once the scene is ready to handle commands: from now on commands go straight to Godot,
# and any the app sent while the engine was loading are replayed in order.
func flush_pending() -> void:
	if not available():
		return
	JavaScriptBridge.eval("""
		window.receiveCommand = function (message) {
			window.godotReceiveCommand(typeof message === 'string' ? message : JSON.stringify(message));
		};
		var queued = window.__pendingCommands || [];
		window.__pendingCommands = [];
		queued.forEach(function (command) { window.receiveCommand(command); });
	""", true)

# App -> Godot.
func send(command: Dictionary) -> void:
	if bridge != null:
		bridge.receive_command(command)

func _on_js_command(arguments: Array) -> void:
	if arguments.is_empty():
		return
	var parsed: Variant = JSON.parse_string(str(arguments[0]))
	if typeof(parsed) != TYPE_DICTIONARY:
		bridge.emit_event("engine.error", {"code": "INVALID_JSON", "message": "Command is not a JSON object"})
		return
	bridge.receive_command(parsed)

# Godot -> app.
func forward_event(envelope: Dictionary) -> void:
	if not available():
		return
	var text: String = JSON.stringify(JSON.stringify(envelope))
	JavaScriptBridge.eval("window.ReactNativeWebView && window.ReactNativeWebView.postMessage(%s);" % text, true)
