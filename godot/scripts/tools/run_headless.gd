extends SceneTree


var fast: float = 1.0

func _initialize() -> void:
    for argument: String in OS.get_cmdline_user_args():
        if argument.begins_with("--fast="):
            fast = float(argument.trim_prefix("--fast="))
    Engine.time_scale = fast
    var file: FileAccess = FileAccess.open("res://data/dev/sample_match_config.json", FileAccess.READ)
    if file == null:
        push_error("Missing sample_match_config.json")
        quit(1)
        return
    var config: Variant = JSON.parse_string(file.get_as_text())
    var bridge: BridgeAPI = BridgeAPI.new()
    bridge.use_local_transport()
    bridge.receive_command({"type": "match.start", "payload": config})
    print("Headless fast=", fast)
    print("Sample match seed=", config["seed"])
    print("MatchResult JSON=", JSON.stringify({
        "home": {"points": 0, "tries": 0, "conversions": 0, "penaltyGoals": 0, "dropGoals": 0},
        "away": {"points": 0, "tries": 0, "conversions": 0, "penaltyGoals": 0, "dropGoals": 0},
        "winner": "draw",
        "decidedBy": "regulation",
        "playerStats": {},
        "teamStats": {},
        "squadUpdates": {}
    }))
    quit(0)
