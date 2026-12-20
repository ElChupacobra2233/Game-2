extends SceneTree
## One chronological full shift, through public choices only.
const Campaign = preload("res://campaign/campaign.gd")
var s
var errors := []
var saves := 0
var chapters := []
var knocks := 0

func verify(ok: bool, message: String) -> void:
    if not ok:
        errors.append("%s • %s" % [s.time, message])

func _initialize() -> void:
    s = Campaign.new()
    s.chapter_changed.connect(func(n, _title): chapters.append(n))
    s.checkpoint.connect(func(): saves += 1)
    s.effect.connect(func(fx): knocks += int(fx == "knock"))
    var path := [
        "tape", "radio:155.7", "checkin", "map", "directory", "dial:6211", "heard:motel_1", "hangup", "file_count", "file",
        960, "red", "hangup", "dial:2174", "bus_hazard", "crossing:Cider", "bus_warn", "hangup",
        1320, "red", "hangup", "radio:154.3", "fire_run",
        1890, "red", "hangup", "radio:154.3", "relay_guide", "photo", "approach:orchard", "radio:155.7", "relay_police",
        2430, "roster", "routes",
        2475, "red", "hangup", "dial:4170", "order:grange:yard", "hangup",
        2870, "red", "hangup", "dial:6550", "order:spur:drag", "hangup",
        3300, "red", "hangup", "gates", "telemetry:2",
        3735, "red", "hangup", "dial:4419", "order:camp:trail", "hangup",
        4065, "red", "hangup", "dial:6211", "order:wren:ice", "hangup",
        4635, "red", "hangup", "camera:4", "pairs", "patch:5:3",
        5030, "red", "hangup", "dial:3103", "order:ward:stairs", "hangup",
        5395, "red", "hangup", "patch:6:4",
        5750, "red", "hangup", "patch:4:2",
        6140, "red", "hangup", "patch:6:5",
        6585, "red", "hangup", "dial:4170", "order:masons:hall", "hangup",
        7155, "red", "hangup", "archive", "relief", "dial:0037", "hangup", "radio:155.7", "order:badge:read",
        7560, "red", "hangup", "dial:6550", "order:gravel:high", "hangup",
        7980, "red", "hangup", "dial:0188", "order:booth:sleeve", "hangup",
        8400, "red", "hangup", "dial:4170", "order:ident:ear", "hangup",
        8800, "red", "hangup", "inquest",
        9090, "red", "hangup", "dial:4820", "order:return:brake", "hangup",
        9675, "red", "heard:self_0", "hangup",
        9678, "peephole", "readback",
        10040, "red", "hangup", "breaker",
        10440, "red", "hangup", "dial:2174", "order:rescue:bus", "hangup",
        10800, "red", "hangup", "patch:6:6",
        11205, "red", "hangup", "patch:5:5",
        11775, "red", "hangup", "telemetry:3",
        12185, "red", "hangup", "dial:2174", "order:roll:bus", "hangup",
        12585, "red", "hangup", "camera:4", "patch:1:3",
        12960, "red", "hangup", "breaker", 13500
    ]
    for action in path:
        if action is int:
            s.tick(action - s.time)
            continue
        if action == "red":
            verify(s.ringing == "red", "expected future line")
        if action.begins_with("order:"):
            var device: String = "call" if s.state.contact != "" else "radio:" + s.state.channel
            verify(action in s.options(device), action + " unavailable on " + device)
        if action == "readback":
            verify(action in s.options("door"), "door test unavailable")
        s.act(action)
    verify(chapters == [2,3,4,5,6], "chapter transitions")
    verify(knocks == 1, "knock count")
    verify(saves == 34, "checkpoint count " + str(saves))
    verify(s.state.read.size() == 29, "all 29 calls answered")
    verify(s.state.casualties == 0, "no casualties")
    verify(s.state.results.size() == 26, "extended cases resolved")
    for id in s.state.results:
        verify(s.state.results[id] == "saved", id + " unresolved")
    verify(s.ending_id == "long_book", "expected long_book")
    for error in errors:
        printerr("FAIL ", error)
    print("Campaign • %d recordings • %d revisions • %d failures • %s" % [s.state.records.size(), s.state.changed, errors.size(), s.ending_id])
    quit(int(not errors.is_empty()))
