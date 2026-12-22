extends SceneTree
## Dialogue reachability lint. Probe the public menus at authored decision
## points. A new scene needs at least one plausible route that actually plays it.
const Shift = preload("res://sim/shift.gd")
const CHANNELS := ["radio:155.7", "radio:154.3", "radio:162.4", "radio:150.9"]
const NUMBERS := ["6211", "3103", "2174", "0009", "0188", "9999"]
var catalog: Dictionary
var seen := {}
var commands := {}
var errors := {}
var probes := 0
var last_lines := []

func _check(ok: bool, message: String) -> void:
    if not ok:
        errors[message] = true

func _heard(id: String, speaker: String, caption: String) -> void:
    last_lines.append(id)
    var key := id.rsplit("_", true, 1)[0]
    if not catalog.has(key):
        _check(false, "Scene not in catalog " + key)
        return
    var index := id.rsplit("_", true, 1)[1].to_int()
    var clip: Dictionary = catalog[key][index]
    _check(clip.speaker == speaker and clip.text == caption, "Speaker or caption drift " + id)
    seen[key] = true

func _probe_menu(s, context: String) -> void:
    var data: Dictionary = s.dump()
    var choices: Dictionary = s.options(context)
    for action in choices:
        s.restore(data)
        var label: String = choices[action]
        _check(not label.is_empty() and label.length() <= 54, "Missing or long menu label " + action)
        _check(not "|" in action, "Reserved UI delimiter " + action)
        commands[action] = true
        last_lines.clear()
        s.act(action)
        probes += 1
        _check(s.dump() != data or not last_lines.is_empty() or action == "approach:"+data.state.approach or action in ["police_status", "fire_status", "archive", "dead_air", "tape", "checkin"], "No effect for " + action)
    s.restore(data)

func _probe(s) -> void:
    _check(s.state.contact == "", "Probe starts on hook")
    var data: Dictionary = s.dump()
    for context in CHANNELS + ["crt", "cabinet", "door", "photo"]:
        s.restore(data)
        if context.begins_with("radio:"):
            s.act(context)
        _probe_menu(s, context)
    for number in NUMBERS:
        s.restore(data)
        s.act("dial:" + number)
        _probe_menu(s, "call")
    s.restore(data)
    s.act("red")
    s.restore(data)
    if s.ringing == "beige":
        s.act("beige")
        _probe_menu(s, "call")
        s.restore(data)

func _route(actions: Array) -> void:
    var s = Shift.new()
    s.line.connect(_heard)
    for step in actions:
        if step is float or step is int:
            _check(step >= s.time, "Non-monotonic fixture")
            s.tick(step - s.time)
        elif step == "?":
            _probe(s)
        else:
            s.act(step)

func _validate() -> void:
    var printed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://art/transcripts.json"))
    for item in ["Cider Bridge", "Quarry Bridge", "Ridge Cut", "Crossing bell", "double siren", "packing", "six minutes on foot"]:
        _check(item in printed.map, "Missing accessible road clue " + item)
    for number in NUMBERS.slice(0, 4):
        _check(number in printed.directory, "Missing contact " + number)
    for channel in CHANNELS:
        var frequency: String = channel.trim_prefix("radio:")
        _check(frequency in printed.directory, "Missing VHF channel " + frequency)
    for photo in [printed.photo,printed.photo_late]:
        for item in ["apple","window","truck","steps","service meter","double doors"]:
            _check(item in photo.to_lower(),"Missing exchange location clue "+item)
    for item in ["breaker", "Battery", "tower"]:
        _check(item in printed.directory, "Missing accessible power clue " + item)
    for item in ["0009", "150.9", "first entry", "bolt the door"]:
        _check(item in printed.archive, "Missing accessible archive clue " + item)
    var bus_cues := []
    for scene_id in catalog:
        _check(catalog[scene_id] is Array and not catalog[scene_id].is_empty(), "Empty scene " + scene_id)
        for line in catalog[scene_id]:
            _check(not line.text.strip_edges().is_empty(), "Empty caption " + scene_id)
            if line.speaker.is_empty():
                var close: int = line.text.find("]")
                var background: String = line.text.substr(close+1).strip_edges()
                var quoted := background.begins_with("“") and background.ends_with("”") and background.length() > 2
                _check(line.has("cue") and line.text.begins_with("[") and close > 1 and (background.is_empty() or quoted), "Unidentified sound " + scene_id)
            if scene_id == "bus_river" and line.has("cue"):
                bus_cues.append(line.cue)
                if line.cue == "glass":
                    _check("Children cry" in line.text and "I can’t get up!" in line.text, "Child missing from bus caption")
    for cue in ["rail", "water", "glass", "crying", "siren"]:
        _check(cue in bus_cues, "Missing bridge cue " + cue)

func _initialize() -> void:
    catalog = JSON.parse_string(FileAccess.get_file_as_string(Shift.SOURCE))
    _validate()
    var desk = Shift.new()
    desk.line.connect(_heard)
    for action in ["dial:6211","heard:motel_1"]:
        desk.act(action)
    _probe_menu(desk,"call")
    desk.act("hangup")
    desk.act("file_count")
    _probe_menu(desk,"crt")
    var caller = Shift.new()
    caller.line.connect(_heard)
    caller.tick(Shift.BUS)
    for action in ["red","hangup","dial:2174","bus_hazard"]:
        caller.act(action)
    _probe_menu(caller,"call")
    caller.act("crossing:Cider")
    _probe_menu(caller,"call")
    _route([960,"red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup",
        1160,"replay:bus","window_warning"])
    _route(["dial:6211","heard:motel_1","hangup","file_count","file",1320,
        "radio:154.3","fire_run",1890,"lamp","dial:0009","operator"])
    _route([960,"red","hangup","dial:2174","bus_hazard","crossing:Cider","bus_warn","hangup",
        "replay:bus","dial:3103","ridge_access","heard:ridge_access_1","hangup","?"])
    _route([2200,"red","hangup","photo","approach:orchard","radio:155.7","relay_police"])
    for dispatch in ["relay_fire","relay_police"]:
        _route([1890,"red","hangup","relay_guide","photo","approach:meter","?",2150,dispatch])
    # Numbers are absolute shift seconds. A ? visits each menu choice or
    # extension independently and then restores the prior instant.
    _route(["?", "tape", "checkin", "?", "dial:6211", "heard:motel_1", "hangup", "file_count", "file", "?", 960,
        "red", "hangup", "?", "dial:2174", "hangup", "pin:Quarry", "?", "pin:Ridge", "?",
        "pin:Pine", "?", "pin:Cider", "?", "intercept", 1090, "?", 1320, "red", "hangup", "?",
        "notes", "?", "photo", "?", "fire_run", "?", 1700, "?", 1890, "red", "hangup", "lamp", "photo", "approach:orchard", "?",
        "breaker", "?", 2460, "red", "heard:self_0", "hangup", 2463, "peephole", "archive", "dead_air", "?"])
    _route([960, "red", "hangup", 1320, "red", "hangup", "?", "dial:3103", "medic_go", "hangup",
        "?", 1381, "?", 1890, "red", "hangup", "photo", "approach:orchard", "?", "relay_fire", "?", 2250, "?", 2460, "?"])
    _route([960, "red", "hangup", "dial:2174", "bus_hazard", "crossing:Quarry", "crossing:Ridge", "crossing:Cider", "bus_warn", "hangup", 1320, "red", "hangup",
        1460, "?", 1500, "?", 1512, "?", "beige", "motel_clinic", "hangup", "?", 1600, "?", 1890,
        "red", "hangup", "photo", "approach:orchard", "relay_police", "?", 2460, "?"])
    _route([1512, "red", "hangup", "?", "beige", "motel_clinic", "hangup", "?"])
    _route([1771, "?", 1890, "red", "hangup", "?", 2200, "?", 2460, "?"])
    for scene_id in catalog:
        _check(seen.has(scene_id), "No route to " + scene_id)
    for problem in errors:
        printerr("FAIL ", problem)
    print("Authoring • %d/%d scenes heard • %d menu probes • %d failures" % [seen.size(), catalog.size(), probes, errors.size()])
    quit(1 if not errors.is_empty() else 0)
