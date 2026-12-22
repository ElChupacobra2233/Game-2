extends SceneTree
const Shift = preload("res://sim/shift.gd")

func _initialize() -> void:
    var s = Shift.new()
    var rang := []
    for action in [
        "tape", "radio:155.7", "checkin", "map", "directory",
        "dial:6211", "heard:motel_1", "hangup", "file_count", "file", "until:960",
        "red", "hangup", "dial:2174", "bus_hazard", "crossing:Cider", "bus_warn", "hangup", "until:1320",
        "red", "hangup", "radio:154.3", "fire_run", "until:1890",
        "red", "hangup", "radio:154.3", "relay_guide", "photo", "approach:orchard", "radio:155.7", "relay_police", "until:2460",
        "red", "heard:self_0", "hangup"
    ]:
        if not action.begins_with("until:"):
            s.act(action)
            continue
        # Wait at the CRT and answer whoever rings back on the way.
        var stop := float(action.trim_prefix("until:"))
        while s.time < stop:
            var before: float = s.time
            s.act("advance")
            if s.time <= before:
                break
            if s.called_back != "":
                rang.append(s.called_back)
                s.act(s.ringing)
                s.act("hangup")
    s.tick(3)
    s.act("hold")
    var waits: bool = s.ending == "" and s.time < Shift.SELF + Shift.LEAD
    s.tick(Shift.SELF + Shift.LEAD - s.time)
    print(s.ending)
    quit(0 if waits and rang == ["medic","2174","relay"] and s.ending_id == "nine_minutes" else 1)
