extends SceneTree
## Inspect Godot's resource remaps in a private desktop PCK. Called by package_audit.py.

const SHARED := [
    "res://main.tscn", "res://main.gd",
    "res://sound/vo/bus_river_7.ogg", "res://sound/vo/bus_saved_3.ogg"
]
const EXTENDED := [
    "res://campaign/campaign.gd", "res://campaign/desk_art.gd",
    "res://sound/campaign/vo/c4_gravel_word_0.ogg",
    "res://sound/campaign/vo/c4_gravel_word_1.ogg",
    "res://sound/campaign/vo/c6_end_unattended_0.ogg"
]
var faults := 0

func expect(good: bool, detail: String) -> void:
    if not good:
        push_error(detail)
        faults += 1

func _init() -> void:
    var args := OS.get_cmdline_user_args()
    var extended := "--campaign" in args
    expect(ProjectSettings.get_setting("application/config/name", "") == "High Water Hotline", "Unexpected project")
    for path in SHARED:
        expect(ResourceLoader.exists(path), "Missing shared resource " + path)
    for path in EXTENDED:
        expect(ResourceLoader.exists(path) == extended, "Wrong edition for " + path)
    for path in ["res://campaign", "res://sound/campaign/vo"]:
        expect(DirAccess.dir_exists_absolute(path) == extended, "Wrong edition for " + path)
    expect(not DirAccess.dir_exists_absolute("res://tests"), "Test directory in export")
    expect(not ResourceLoader.exists("res://tests/record_test.gd"), "Test scene in export")

    # Compare the exact JSON seen by the game with the requested Git revision.
    var seen := 0
    for arg in args:
        if arg == "--campaign":
            continue
        var pair: PackedStringArray = arg.split("=", true, 1)
        if pair.size() != 2 or not pair[0].begins_with("res://"):
            expect(false, "Invalid resource signature")
            continue
        expect(FileAccess.get_sha256(pair[0]) == pair[1], "Missing or different " + pair[0])
        seen += 1
    expect(seen == (7 if extended else 3), "Incomplete script and document inventory")
    print("EDITION ", "Extended" if extended else "Demo", " / ", faults, " failures")
    quit(int(faults > 0))
