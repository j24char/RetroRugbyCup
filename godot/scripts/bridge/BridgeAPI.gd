class_name BridgeAPI
extends Node

signal envelope_received(envelope: Dictionary)

var paused: bool = false
var transport: RefCounted

func use_local_transport() -> void:
    var local: RefCounted = preload("res://scripts/bridge/LocalTransport.gd").new()
    local.bridge = self
    transport = local

func use_native_transport() -> void:
    transport = preload("res://scripts/bridge/NativeTransport.gd").new()

# Inside the app (Godot web export in the WebView): commands come from and events go to JS.
func use_web_transport() -> void:
    var web: WebTransport = WebTransport.new()
    web.attach(self)
    transport = web

func send(command: Dictionary) -> void:
    if transport != null:
        transport.send(command)
    else:
        receive_command(command)

func _ready() -> void:
    call_deferred("_emit_ready")

func _emit_ready() -> void:
    emit_event("engine.ready", {"version": Engine.get_version_info().string})

func receive_command(envelope: Dictionary) -> void:
    if not envelope.has("type") or not envelope.has("payload"):
        emit_event("engine.error", {"code": "INVALID_ENVELOPE", "message": "Invalid bridge envelope"})
        return
    envelope_received.emit(envelope)
    match envelope["type"]:
        "match.start":
            if transport is WebTransport:
                return
            var payload: Dictionary = envelope["payload"]
            var home: Dictionary = payload["home"]
            var away: Dictionary = payload["away"]
            emit_event("match.stats", {
                "possession": {"home": 50, "away": 50},
                "territory": {"home": 50, "away": 50},
                "homeName": home["name"],
                "awayName": away["name"]
            })
        "match.pause":
            paused = true
        "match.resume":
            paused = false

func emit_event(type_name: String, payload: Dictionary) -> void:
    var envelope: Dictionary = {"type": type_name, "payload": payload}
    envelope_received.emit(envelope)
    if transport != null and transport.has_method("forward_event"):
        transport.forward_event(envelope)
