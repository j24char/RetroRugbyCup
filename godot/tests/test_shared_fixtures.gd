extends GutTest


func test_shared_bridge_fixtures_have_valid_envelopes() -> void:
    var fixture_names: Array[String] = [
        "res://../schema/fixtures/engine_ready.json",
        "res://../schema/fixtures/match_pause.json",
        "res://../schema/fixtures/match_resume.json",
        "res://../schema/fixtures/match_stats.json"
    ]
    for fixture_path: String in fixture_names:
        var file: FileAccess = FileAccess.open(fixture_path, FileAccess.READ)
        assert_not_null(file, fixture_path)
        if file != null:
            var parsed: Variant = JSON.parse_string(file.get_as_text())
            assert_typeof(parsed, TYPE_DICTIONARY)
            if typeof(parsed) == TYPE_DICTIONARY:
                var envelope: Dictionary = parsed
                assert_true(envelope.has("type"), fixture_path)
                assert_true(envelope.has("payload"), fixture_path)
                assert_true(envelope["type"].length() > 0, fixture_path)
