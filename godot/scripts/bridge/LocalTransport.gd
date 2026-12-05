class_name LocalTransport
extends BridgeTransport

var bridge: Variant

func send(command: Dictionary) -> void:
    if bridge != null:
        bridge.receive_command(command)
