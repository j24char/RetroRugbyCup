class_name BridgeTransport
extends RefCounted

signal event_received(type_name: String, payload: Dictionary)

func send(command: Dictionary) -> void:
    push_warning("BridgeTransport.send is abstract")
