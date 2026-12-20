extends SceneTree
const Shift := preload("res://sim/shift.gd")
func _initialize():
    var s = Shift.new()
    print(s.screen)
    for id in ["tape", "checkin", "map", "directory", "dial:6211", "hangup", "file", "advance", "red", "hangup", "dial:2174", "bus_warn", "hangup", "advance", "red", "hangup", "fire_run", "advance", "red", "hangup", "relay_police", "advance", "red", "heard:self_0"]:
        s.act(id)
        print(id, "   ", s.time, "   ", s.objective)
    s.tick(3)
    s.act("hold")
    print(s.ending)
    quit(0 if s.ending_id == "nine_minutes" else 1)
