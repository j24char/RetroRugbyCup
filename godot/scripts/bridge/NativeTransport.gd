class_name NativeTransport
extends BridgeTransport

func send(command: Dictionary) -> void:
    push_warning("NativeTransport is unavailable in the standalone desktop harness")
