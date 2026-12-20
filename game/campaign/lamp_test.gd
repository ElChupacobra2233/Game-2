extends RefCounted
## A battery test of the tower's spare pair. The first answer depends on
## the live carrier. The second keeps shining even with the lead removed.
const INITIAL := {"stage":"idle","source":0,"sent":-1.0,"north":-1.0,
    "darkened":-1.0,"west":-1.0,"dialed":-1.0}

static func sync(s) -> void:
    var probe:Dictionary = s.state.lamp
    var flags:Dictionary = s.state.flags
    var in_service:bool = s.time >= s.book.tower.at and s.time < s.book.booth.at
    if probe.stage!="done":
        if not in_service:
            probe.stage = "idle"
            probe.source = 0
        elif not probe.stage in ["lot","booth"]:
            var src := 1 if s._flag("dark_pair") else 5
            var working:bool = "tower" in s.state.active or s.state.results.get("tower")=="saved"
            if not working or s.state.patch[src-1] != 3:
                probe.stage = "idle"
                probe.source = 0
            elif probe.stage=="idle":
                probe.stage = "ready"
                probe.source = src
    flags.ridge_reply = probe.stage in ["ridge","seen"]
    flags.lot_reply = probe.stage in ["lot","booth"]

static func test(s,src:int) -> bool:
    var probe:Dictionary = s.state.lamp
    if probe.source != src:
        return false
    match probe.stage:
        "ready":
            probe.sent = s.time
            probe.stage = "ridge"
            s._log("Tower test on   /   check ridge from north window")
            s.effect.emit("lamp_relay")
            s.alert.emit("Test on. Check the north window.")
        "ridge":
            s.alert.emit("Test still on. Check the north window.")
        "seen":
            probe.darkened = s.time
            probe.stage = "lot"
            s._log("Tower test off   /   light on the west wall")
            s.effect.emit("lamp_relay")
            s.alert.emit("Test off. Light against the west window.")
        _:
            return false
    return true

static func look(s,west:bool) -> void:
    var probe:Dictionary = s.state.lamp
    if not west and probe.stage in ["ridge","seen"]:
        if probe.stage=="ridge":
            probe.north = s.time
            probe.stage = "seen"
            s._log("Ridge   /   two white lamps below the red marker")
        s.alert.emit("[ Two white lamps below the red tower light. ]")
    elif west and probe.stage in ["lot","booth"]:
        if probe.stage=="lot":
            probe.west = s.time
            probe.stage = "booth"
            s.state.flags.lamp_trace = true
            s._log("West booth   /   0188   /   same two lamps. TEST OFF.")
            s.effect.emit("lamp_glass")
        s.alert.emit("[ Two white lamps over the empty booth. 0188. ]")
    elif not west and probe.stage in ["lot","booth"]:
        s.alert.emit("[ Only the red tower light remains. ]")

static func dial(s) -> void:
    if s.state.lamp.stage=="booth":
        s.state.lamp.stage = "done"
        s.state.lamp.dialed = s.time
        s._log("West booth   /   lamps out when the line opened")

static func hint(s) -> String:
    var probe:Dictionary = s.state.lamp
    if probe.stage=="ready":
        if s.time<4740 or s.time>4960:
            return ""
        return "Optional • Check the tower using TEST %02d on the patch board." % probe.source
    match probe.stage:
        "ridge": return "Tower test • Look through the north window behind the desk."
        "seen": return "Two white lamps. Press TEST %02d again to switch them off." % probe.source
        "lot": return "The test is off. Check the west window by the parking lot."
        "booth": return "Optional • Dial the empty booth on 0188."
    return ""
