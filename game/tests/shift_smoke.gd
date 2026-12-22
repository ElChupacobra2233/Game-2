extends SceneTree
const Shift = preload("res://sim/shift.gd")

func _initialize() -> void:
    var s = Shift.new()
    for action in [
        "tape", "radio:155.7", "checkin", "map", "directory",
        "dial:6211", "heard:motel_1", "hangup", "file_count", "file", "advance",
        "red", "hangup", "dial:2174", "bus_hazard", "crossing:Cider", "bus_warn", "hangup", "advance",
        "red", "hangup", "radio:154.3", "fire_run", "advance", "advance", "advance",
        "red", "hangup", "radio:154.3", "relay_guide", "photo", "approach:orchard", "radio:155.7", "relay_police", "advance", "advance",
        "red", "heard:self_0", "hangup"
    ]:
        s.act(action)
    s.tick(3)
    s.act("hold")
    var waits: bool = s.ending == "" and s.time < Shift.SELF + Shift.LEAD
    s.tick(Shift.SELF + Shift.LEAD - s.time)
    print(s.ending)
    quit(0 if waits and s.ending_id == "nine_minutes" else 1)
